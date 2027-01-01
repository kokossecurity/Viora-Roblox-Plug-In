--!strict
local Protocol = require(script.Parent.Parent.Core.BridgeProtocol)
local Theme = require(script.Parent.Theme)
local ProposalView = require(script.Parent.ProposalView)
local GuiEditView = require(script.Parent.GuiEditView)
local BridgeView = {}

export type View = {
    Token: TextBox,
    Toggle: TextButton,
    SetStatus: (string, boolean) -> (),
    SetActive: (boolean) -> (),
    Prompt: TextBox,
    Ask: TextButton,
    AskWithHierarchy: TextButton,
    SetProvider: (any) -> (),
    SetRoute: (any) -> (),
    SetBusy: (boolean) -> (),
    SetAnswer: (string) -> (),
    Mode: TextButton,
    SetMode: (string) -> (),
    Proposal: ProposalView.View,
    Edit: GuiEditView.Controls,
}

local function label(parent: GuiObject, order: number, value: string): TextLabel
    local item = Instance.new("TextLabel")
    item.LayoutOrder = order
    item.Size = UDim2.new(1, 0, 0, 0)
    item.AutomaticSize = Enum.AutomaticSize.Y
    item.BackgroundTransparency = 1
    item.TextWrapped = true
    item.TextXAlignment = Enum.TextXAlignment.Left
    item.TextColor3 = Theme.Muted
    item.TextSize = 12
    item.Font = Enum.Font.Gotham
    item.Text = value
    item.Parent = parent
    return item
end

function BridgeView.mount(parent: GuiObject, order: number): View
    local section = Instance.new("Frame")
    section.Name = "LocalBridge"
    section.LayoutOrder = order
    section.Size = UDim2.new(1, 0, 0, 0)
    section.AutomaticSize = Enum.AutomaticSize.Y
    section.BackgroundTransparency = 1
    section.Parent = parent
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 6)
    layout.Parent = section
    local heading = label(section, 1, "Prompt to GUI")
    heading.TextColor3 = Theme.Text
    heading.TextSize = 16
    heading.Font = Enum.Font.GothamBold
    label(section, 2, "Connect the local AI companion below. MCP inspection stays read-only; GUI changes require your approval.")
    local token = Instance.new("TextBox")
    token.Name = "BridgeToken"
    token.LayoutOrder = 3
    token.Size = UDim2.new(1, 0, 0, 32)
    token.BackgroundColor3 = Theme.Surface
    token.BorderSizePixel = 0
    token.TextColor3 = Theme.Text
    token.PlaceholderColor3 = Theme.Muted
    token.PlaceholderText = "Paste local bridge token"
    token.Text = ""
    token.ClearTextOnFocus = false
    token.TextSize = 12
    token.Font = Enum.Font.Gotham
    token.Parent = section
    local toggle = Instance.new("TextButton")
    toggle.Name = "BridgeToggle"
    toggle.LayoutOrder = 4
    toggle.Size = UDim2.new(1, 0, 0, 34)
    toggle.BackgroundColor3 = Theme.Button
    toggle.BorderSizePixel = 0
    toggle.TextColor3 = Theme.Text
    toggle.TextSize = 13
    toggle.Font = Enum.Font.GothamMedium
    toggle.Text = "Authorize read-only session"
    toggle.Parent = section
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = toggle
    local status = label(section, 5, "Disconnected")
    local ai = Instance.new("Frame")
    ai.Name = "ProviderControls"
    ai.LayoutOrder = 6
    ai.Size = UDim2.new(1, 0, 0, 0)
    ai.AutomaticSize = Enum.AutomaticSize.Y
    ai.BackgroundTransparency = 1
    ai.Visible = true
    ai.Parent = section
    local aiLayout = Instance.new("UIListLayout")
    aiLayout.SortOrder = Enum.SortOrder.LayoutOrder
    aiLayout.Padding = UDim.new(0, 6)
    aiLayout.Parent = ai
    local provider = label(ai, 1, "")
    provider.TextColor3 = Theme.Text
    local consent = label(ai, 2, "")
    local routed = false
    local ready = false
    local busy = false
    local prompt = Instance.new("TextBox")
    prompt.Name = "AiPrompt"
    prompt.LayoutOrder = 3
    prompt.Size = UDim2.new(1, 0, 0, 76)
    prompt.BackgroundColor3 = Theme.Surface
    prompt.BorderSizePixel = 0
    prompt.TextColor3 = Theme.Text
    prompt.PlaceholderColor3 = Theme.Muted
    prompt.PlaceholderText = "Ask for UI design advice (no secrets)"
    prompt.Text = ""
    prompt.ClearTextOnFocus = false
    prompt.TextWrapped = true
    prompt.MultiLine = true
    prompt.TextXAlignment = Enum.TextXAlignment.Left
    prompt.TextYAlignment = Enum.TextYAlignment.Top
    prompt.TextSize = 13
    prompt.Font = Enum.Font.Gotham
    prompt.Parent = ai
    local function askButton(name: string, order: number, title: string): TextButton
        local button = Instance.new("TextButton")
        button.Name = name
        button.LayoutOrder = order
        button.Size = UDim2.new(1, 0, 0, 44)
        button.BackgroundColor3 = Theme.Button
        button.BorderSizePixel = 0
        button.TextColor3 = Theme.Text
        button.TextSize = 13
        button.Font = Enum.Font.GothamMedium
        button.TextWrapped = true
        button.Text = title
        button.Parent = ai
        local rounded = Instance.new("UICorner")
        rounded.CornerRadius = UDim.new(0, 6)
        rounded.Parent = button
        return button
    end
    local mode = askButton("AiMode", 4, "Mode: GUI proposal (preview)")
    local ask = askButton("AskAI", 5, "Send prompt only")
    local askWithHierarchy = askButton("AskWithHierarchy", 6, "Send prompt + GUI hierarchy")
    local answer = label(ai, 7, "")
    local proposal = ProposalView.mount(ai, 8)
    local edit = GuiEditView.mount(ai, 9)
    local function setMode(current: string)
        local proposing = current == "proposal"
        local editing = current == "edit"
        mode.Text = if editing then "Mode: Edit selected GUI" elseif proposing then "Mode: GUI proposal (preview)" else "Mode: Design advice"
        local suffix = if routed then " (allow fallback)" else ""
        ask.Text = (if editing then "Send prompt + selected properties & text" elseif proposing then "Preview from prompt only" else "Send prompt only") .. suffix
        askWithHierarchy.Text = (if proposing then "Preview from prompt + GUI hierarchy" else "Send prompt + GUI hierarchy") .. suffix
        askWithHierarchy.Visible = not editing
        prompt.PlaceholderText = if editing then "Describe edits (selected properties and text will be shared)" elseif proposing then "Describe a new UI design (no secrets)" else "Ask for UI design advice (no secrets)"
    end
    local function refreshControls()
        local editable, sendEnabled = Protocol.promptControls(ready, busy)
        prompt.TextEditable = editable
        for _, button in {mode, ask, askWithHierarchy} do
            button.Active = sendEnabled
            button.AutoButtonColor = sendEnabled
            button.TextColor3 = if sendEnabled then Theme.Text else Theme.Muted
        end
    end
    setMode(Protocol.DefaultAiMode)
    provider.Text = "AI not connected"
    consent.Text = "You can draft a prompt now. Start a configured local companion, paste its authorization token above and connect before sending. No prompt is sent while disconnected."
    refreshControls()
    answer.TextColor3 = Theme.Text
    answer.RichText = false
    return {
        Token = token,
        Toggle = toggle,
        Prompt = prompt,
        Ask = ask,
        AskWithHierarchy = askWithHierarchy,
        Mode = mode,
        Proposal = proposal,
        Edit = edit,
        SetMode = setMode,
        SetProvider = function(info)
            -- Keep the composer present and preserve unsent drafts on connection changes.
            ready = Protocol.validProvider(info)
            busy = false
            answer.Text = ""
            proposal.SetProposal(nil)
            edit.SetPlan(nil, nil)
            routed = info ~= nil and info.kind == "router"
            setMode(Protocol.DefaultAiMode)
            refreshControls()
            if routed then
                provider.Text = "Router · ready"
                local names = {}
                for index, route in info.routes do
                    table.insert(names, tostring(index) .. ". " .. route.model .. " (local :" .. tostring(route.port) .. ")")
                end
                consent.Text = "Ranked local routes:\n" .. table.concat(names, "\n")
                    .. "\nSend buttons authorize forwarding to these routes in order, including fallback. "
                    .. "Hierarchy sharing includes GUI names, classes and nesting. Only use trusted local services; they may relay data."
            elseif info then
                provider.Text = (if info.kind == "openai" then "OpenAI (cloud)" else "Local model service") .. " · " .. info.model
                consent.Text = (if info.kind == "openai" then "Sends data to OpenAI; charges may apply. " else "Sends data to the configured local service; it may relay data. ")
                    .. "Click a send button to consent. Hierarchy sharing includes GUI names, classes and nesting. Replies are advice or proposals that require review and approval."
            else
                provider.Text = "AI unavailable"
                consent.Text = "No authorized AI provider. Configure and start the local companion with a supported model, then connect or reconnect above. Your draft stays local."
            end
        end,
        SetRoute = function(route)
            if routed then
                provider.Text = if route then "Active route · local :" .. tostring(route.port) .. " · " .. route.model else "Router · waiting"
            end
        end,
        SetBusy = function(value)
            busy = value
            refreshControls()
        end,
        SetAnswer = function(message)
            answer.Text = message
        end,
        SetStatus = function(message, ok)
            status.Text = message
            status.TextColor3 = if ok then Theme.Accent else Color3.fromRGB(255, 175, 175)
        end,
        SetActive = function(active)
            toggle.Text = if active then "Disconnect" else "Authorize read-only session"
            token.TextEditable = not active
        end,
    }
end

return table.freeze(BridgeView)
