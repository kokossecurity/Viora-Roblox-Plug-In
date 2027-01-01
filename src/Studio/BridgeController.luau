--!strict
local Config = require(script.Parent.Parent.Core.Config)
local Protocol = require(script.Parent.Parent.Core.BridgeProtocol)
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

    local function release(token: string, id: string)
        -- Best effort; the companion also expires an abandoned session.
        task.spawn(function()
            request("/disconnect", token, { session = id })
        end)
    end

    local function stop(message: string, ok: boolean)
        generation += 1
        active = false
        local token, id = secret, session
        secret, session = nil, nil
        if token and id then release(token, id) end
        if not disposed then
            view.Token.Text = ""
            view.SetActive(false)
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
            view.SetStatus("Connected · read-only", true)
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
