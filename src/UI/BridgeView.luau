--!strict
local Theme = require(script.Parent.Theme)
local BridgeView = {}

export type View = {
    Token: TextBox,
    Toggle: TextButton,
    SetStatus: (string, boolean) -> (),
    SetActive: (boolean) -> (),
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
    local heading = label(section, 1, "Local MCP connection")
    heading.TextColor3 = Theme.Text
    heading.TextSize = 16
    heading.Font = Enum.Font.GothamBold
    label(section, 2, "Optional. Allows a local client to read GUI names, classes, nesting and selection only. No code or edits. Hiding this panel disconnects.")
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
    return {
        Token = token,
        Toggle = toggle,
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
