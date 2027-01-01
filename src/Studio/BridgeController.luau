--!strict
local Config = require(script.Parent.Parent.Core.Config)
local Protocol = require(script.Parent.Parent.Core.BridgeProtocol)
local Proposal = require(script.Parent.Parent.Core.ProposalValidator)
local Generation = require(script.Parent.Parent.Core.ProposalGeneration)
local Applicator = require(script.Parent.ProposalApplicator)
local Edit = require(script.Parent.Parent.Core.GuiEditPlan)
local EditApplicator = require(script.Parent.GuiEditApplicator)
local HierarchyModel = require(script.Parent.Parent.Core.HierarchyModel)
local BridgeView = require(script.Parent.Parent.UI.BridgeView)
local Controller = {}

-- The only configured network destination; never accept user-supplied URLs.
local BASE = "http://127.0.0.1:47681"
local HTTP = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local function request(path: string, token: string, payload: any): (boolean, any)
    local ok, response = pcall(function()
        return HTTP:RequestAsync({
            Url = BASE .. path,
            Method = "POST",
            Headers = {
                ["Content-Type"] = "application/json",
                ["Authorization"] = "Bearer " .. token,
            },
            Body = HTTP:JSONEncode(payload),
        })
    end)
    if not ok or not response.Success or #response.Body > 524288 then
        return false, nil
    end
    local decoded, data = pcall(function()
        return HTTP:JSONDecode(response.Body)
    end)
    return decoded and type(data) == "table", data
end

local function snapshot(tool: string): any
    local root = game:GetService("StarterGui")
    local found = HierarchyModel.scan(root, Config.MaxHierarchyRows, Config.MaxHierarchyDepth)
    local selected: { [Instance]: boolean } = {}
    if tool == "get_selection" then
        for _, instance in game:GetService("Selection"):Get() do
            selected[instance] = true
        end
    end
    local rows = {}
    for _, row in found.Rows do
        if tool == "get_gui_hierarchy" or selected[row.Instance] then
            table.insert(rows, {
                name = Protocol.boundedName(row.Name),
                class = row.ClassName,
                depth = row.Depth,
            })
        end
    end
    return { rows = rows, truncated = found.Truncated }
end

function Controller.attach(widget: DockWidgetPluginGui, view: BridgeView.View): () -> ()
    local connections: { RBXScriptConnection } = {}
    local disposed = false
    local active = false
    local generation = 0
    local secret: string? = nil
    local session: string? = nil
    local providerReady = false
    local providerInfo: any = nil
    local asking = false
    local mode = Protocol.DefaultAiMode
    local reviewedEdit: any = nil
    local capturedEdit: any = nil
    local selectionRevision = 0
    local reviewed: any = nil
    local applying = false

    local function release(token: string, id: string)
        -- Best effort; the companion also expires an abandoned session.
        task.spawn(function()
            request("/disconnect", token, { session = id })
        end)
    end

    local function stop(message: string, ok: boolean)
        generation += 1
        active = false
        providerReady = false
        providerInfo = nil
        asking = false
        mode = Protocol.DefaultAiMode
        reviewedEdit, capturedEdit = nil, nil
        reviewed = nil
        local token, id = secret, session
        secret, session = nil, nil
        if token and id then release(token, id) end
        if not disposed then
            view.Token.Text = ""
            view.SetActive(false)
            view.SetBusy(false)
            view.SetMode(Protocol.DefaultAiMode)
            view.SetProvider(nil)
            view.SetStatus(message, ok)
        end
    end

    local function alive(ticket: number): boolean
        return not disposed and active and generation == ticket and widget.Enabled and RunService:IsEdit()
    end

    local function start()
        if disposed or not widget.Enabled or active then return end
        if not RunService:IsEdit() then
            view.SetStatus("Stop the playtest before connecting.", false)
            return
        end
        local token = view.Token.Text
        view.Token.Text = ""
        if not Protocol.validToken(token) then
            view.SetStatus("Enter the 64-character local authorization token.", false)
            return
        end
        generation += 1
        local ticket = generation
        active = true
        secret = token
        view.SetActive(true)
        view.SetStatus("Connecting to local companion…", true)
        task.spawn(function()
            local ok, data = request("/connect", token, { protocol = 1 })
            local id = if ok and Protocol.validToken(data.session) then data.session else nil
            if generation ~= ticket or disposed then
                if id then release(token, id) end
                return
            end
            if not id then
                stop("Connection failed. Check companion, token and Studio permission.", false)
                return
            end
            session = id
            if not alive(ticket) then stop("Disconnected.", true); return end
            local info = data.provider
            providerReady = Protocol.validProvider(info)
            providerInfo = if providerReady then info else nil
            view.SetProvider(providerInfo)
            view.SetStatus(if providerReady then "Connected · AI available (local approval for edits)" else "Connected · read-only (no AI provider)", true)
            while alive(ticket) do
                local polled, response = request("/poll", token, { session = id })
                if not alive(ticket) then break end
                if not polled then
                    stop("Local companion disconnected or session expired.", false)
                    return
                end
                local job = response.job
                if job ~= nil then
                    if not Protocol.validJob(job) then
                        stop("Invalid local inspection request.", false)
                        return
                    end
                    local built, result = pcall(snapshot, job.tool)
                    if not alive(ticket) then break end
                    if not built then
                        stop("Inspection failed; session disconnected.", false)
                        return
                    end
                    local sent = request("/result", token, { session = id, id = job.id, result = result })
                    if not alive(ticket) then break end
                    if not sent then
                        stop("Inspection response rejected; reconnect if needed.", false)
                        return
                    end
                end
                task.wait(1)
            end
            if generation == ticket and not disposed then
                stop("Disconnected.", true)
            end
        end)
    end

    local function ask(shareHierarchy: boolean)
        local token, id = secret, session
        local ticket = generation
        if not providerReady or asking or applying or not token or not id or not alive(ticket) then return end
        local prompt = view.Prompt.Text
        if not Protocol.validPrompt(prompt) then
            view.SetAnswer("Enter a question of 1–2000 characters.")
            return
        end
        local proposing = mode == "proposal"
        local editing = mode == "edit"
        local captured: any = nil
        local selectionTicket = selectionRevision
        local payload: any = { session = id, prompt = prompt, consent = true, mode = mode }
        if editing then
            if shareHierarchy then return end
            local ok, value, reason = pcall(EditApplicator.capture)
            if not ok or not value then
                view.SetAnswer(if ok then (reason or "Unsupported selection.") else "Could not read the selected GUI.")
                return
            end
            captured = value
            payload.snapshot = captured.wire
        end
        local routing = providerInfo ~= nil and providerInfo.kind == "router"
        if routing then payload.routeConsent = true end
        if shareHierarchy then
            local ok, metadata = pcall(snapshot, "get_gui_hierarchy")
            if not ok then
                view.SetAnswer("Could not inspect the GUI. Nothing sent.")
                return
            end
            payload.snapshot = metadata
        end
        asking = true
        reviewed = nil
        reviewedEdit, capturedEdit = nil, nil
        view.Edit.SetPlan(nil, nil)
        view.Prompt.Text = ""
        view.SetBusy(true)
        view.Proposal.SetProposal(nil)
        view.SetRoute(nil)
        view.SetAnswer("Waiting for provider…")
        task.spawn(function()
            local sent, response = request("/ai/start", token, payload)
            if not alive(ticket) then return end
            local requestId = if sent and Protocol.validRequestId(response.id) then response.id else nil
            if not requestId then
                asking = false
                view.SetBusy(false)
                view.SetAnswer("Request rejected or provider busy. Check the companion.")
                return
            end
            local deadline = os.clock() + (if routing then 210 else 90)
            while alive(ticket) and os.clock() < deadline do
                local ok, result = request("/ai/status", token, { session = id, id = requestId })
                if not alive(ticket) then return end
                if ok and result.route ~= nil then
                    if not routing or not Protocol.routeIndex(providerInfo, result.route) then
                        stop("Invalid active route; reconnect if needed.", false)
                        return
                    end
                    view.SetRoute(providerInfo.routes[result.route])
                    result.route = nil
                elseif ok and routing and result.status == "done" then
                    stop("Missing active route; reconnect if needed.", false)
                    return
                end
                local valid = ok and (if proposing and result.status == "done"
                    then Proposal.validResponse(result) elseif editing and result.status == "done"
                    then Edit.validResponse(result, captured.wire) else Protocol.validAnswer(result))
                if not valid then
                    stop("AI response rejected; reconnect if needed.", false)
                    return
                end
                if result.status ~= "pending" then
                    asking = false
                    view.SetBusy(false)
                    if editing and result.status == "done" then
                        if selectionTicket ~= selectionRevision or not EditApplicator.current(captured) then
                            view.SetAnswer("Selection or properties changed. Request a fresh edit.")
                        else
                            local plan = Edit.review(result.edit, captured.wire)
                            if plan and view.Edit.SetPlan(plan, captured.name) then
                                reviewedEdit, capturedEdit = plan, captured
                                view.SetAnswer("Review the proposed changes. Nothing was edited.")
                            else
                                view.SetAnswer("No applicable changes or preview could not be rendered.")
                            end
                        end
                    elseif proposing and result.status == "done" then
                        local candidate = Generation.review(result.proposal, Proposal.validate)
                        if candidate and view.Proposal.SetProposal(candidate) then
                            reviewed = candidate
                            view.SetAnswer("Proposal ready for review. Nothing changed in your place.")
                        else
                            view.SetAnswer("Preview could not be rendered. Nothing changed.")
                        end
                    else
                        view.SetAnswer(result.text)
                    end
                    return
                end
                task.wait(1)
            end
            if alive(ticket) then stop("AI request timed out; reconnect if needed.", false) end
        end)
    end

    table.insert(connections, view.Mode.Activated:Connect(function()
        if asking or applying or not providerReady or not alive(generation) then return end
        mode = if mode == "advice" then "proposal" elseif mode == "proposal" then "edit" else "advice"
        reviewed = nil
        reviewedEdit, capturedEdit = nil, nil
        view.Edit.SetPlan(nil, nil)
        view.SetMode(mode)
        view.Proposal.SetProposal(nil)
        view.SetAnswer("")
    end))
    table.insert(connections, view.Proposal.Discard.Activated:Connect(function()
        if not asking and not applying then
            reviewed = nil
            view.Proposal.SetProposal(nil)
            view.SetAnswer("Proposal discarded.")
        end
    end))
    table.insert(connections, view.Proposal.Apply.Activated:Connect(function()
        if asking or applying or mode ~= "proposal" or not reviewed or not alive(generation) then return end
        -- The explicit local button is the only approval path. Consume the
        -- immutable reviewed snapshot before mutation so double clicks cannot repeat it.
        local approved = reviewed
        reviewed = nil
        applying = true
        view.SetBusy(true)
        view.Proposal.SetProposal(nil)
        local called, ok, result = pcall(Applicator.apply, approved, true)
        applying = false
        view.SetBusy(false)
        if called and ok then
            view.SetAnswer("Created " .. result.Name .. " in StarterGui. Use Studio Undo / Redo.")
        elseif called then
            view.SetAnswer("GUI creation failed: " .. tostring(result))
        else
            view.SetAnswer("GUI creation failed unexpectedly. Review StarterGui and Studio history.")
        end
    end))
    table.insert(connections, view.Edit.Discard.Activated:Connect(function()
        if not asking and not applying then
            reviewedEdit, capturedEdit = nil, nil
            view.Edit.SetPlan(nil, nil)
            view.SetAnswer("Edit discarded.")
        end
    end))
    table.insert(connections, view.Edit.Apply.Activated:Connect(function()
        if asking or applying or mode ~= "edit" or not reviewedEdit or not capturedEdit or not alive(generation) then return end
        local plan, capture = reviewedEdit, capturedEdit
        reviewedEdit, capturedEdit = nil, nil
        applying = true
        view.SetBusy(true)
        view.Edit.SetPlan(nil, nil)
        local called, ok, reason = pcall(EditApplicator.apply, plan, capture, true)
        applying = false
        view.SetBusy(false)
        view.SetAnswer(if called then tostring(reason) else "Edit failed unexpectedly; review the GUI and history.")
    end))
    table.insert(connections, game:GetService("Selection").SelectionChanged:Connect(function()
        selectionRevision += 1
        if reviewedEdit then
            reviewedEdit, capturedEdit = nil, nil
            view.Edit.SetPlan(nil, nil)
            view.SetAnswer("Selection changed. Request a fresh edit.")
        end
    end))
    table.insert(connections, view.Ask.Activated:Connect(function() ask(false) end))
    table.insert(connections, view.AskWithHierarchy.Activated:Connect(function() ask(true) end))
    table.insert(connections, view.Toggle.Activated:Connect(function()
        if active then stop("Disconnected.", true) else start() end
    end))
    table.insert(connections, widget:GetPropertyChangedSignal("Enabled"):Connect(function()
        if not widget.Enabled then stop("Disconnected.", true) end
    end))
    return function()
        if disposed then return end
        disposed = true
        stop("Disconnected.", true)
        for _, connection in connections do connection:Disconnect() end
        table.clear(connections)
    end
end

return table.freeze(Controller)
