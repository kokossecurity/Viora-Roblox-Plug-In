--!strict
local Config = require(script.Parent.Parent.Core.Config)
local Theme = require(script.Parent.Theme)
local HierarchyView = require(script.Parent.HierarchyView)
local EditorView = require(script.Parent.EditorView)
local BridgeView = require(script.Parent.BridgeView)
local Panel = {}

local function vertical(parent: GuiObject, spacing: number)
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, spacing)
    layout.Parent = parent
end

local function padding(parent: GuiObject, amount: number)
    local inset = Instance.new("UIPadding")
    inset.PaddingTop = UDim.new(0, amount)
    inset.PaddingBottom = UDim.new(0, amount)
    inset.PaddingLeft = UDim.new(0, amount)
    inset.PaddingRight = UDim.new(0, amount)
    inset.Parent = parent
end

local function corners(parent: GuiObject)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = parent
end

local function label(parent: GuiObject, name: string, value: string, order: number, size: number, color: Color3, font: Enum.Font)
    local item = Instance.new("TextLabel")
    item.Name = name
    item.LayoutOrder = order
    item.BackgroundTransparency = 1
    item.Size = UDim2.new(1, 0, 0, 0)
    item.AutomaticSize = Enum.AutomaticSize.Y
    item.TextWrapped = true
    item.TextXAlignment = Enum.TextXAlignment.Left
    item.TextYAlignment = Enum.TextYAlignment.Top
    item.Font = font
    item.TextSize = size
    item.TextColor3 = color
    item.Text = value
    item.Parent = parent
end

function Panel.mount(widget: DockWidgetPluginGui): { CloseButton: TextButton, Hierarchy: HierarchyView.View, Editor: EditorView.View, Bridge: BridgeView.View }
    local root = Instance.new("ScrollingFrame")
    root.Name = "VioraWorkspace"
    root.Size = UDim2.fromScale(1, 1)
    root.BackgroundColor3 = Theme.Background
    root.BorderSizePixel = 0
    root.CanvasSize = UDim2.fromOffset(0, 0)
    root.AutomaticCanvasSize = Enum.AutomaticSize.Y
    root.ScrollingDirection = Enum.ScrollingDirection.Y
    root.ScrollBarThickness = 5
    root.ScrollBarImageColor3 = Theme.Muted
    root.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
    padding(root, Theme.Padding)
    vertical(root, 12)
    root.Parent = widget

    label(root, "Title", Config.Name, 1, 26, Theme.Text, Enum.Font.GothamBold)
    label(root, "Subtitle", "Roblox UI workspace", 2, 14, Theme.Muted, Enum.Font.Gotham)

    local card = Instance.new("Frame")
    card.Name = "Status"
    card.LayoutOrder = 3
    card.Size = UDim2.new(1, 0, 0, 0)
    card.AutomaticSize = Enum.AutomaticSize.Y
    card.BackgroundColor3 = Theme.Surface
    card.BorderSizePixel = 0
    card.Parent = root
    padding(card, 14)
    vertical(card, 8)
    corners(card)
    local stroke = Instance.new("UIStroke")
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Color = Theme.Border
    stroke.Thickness = 1
    stroke.Parent = card
    label(card, "StatusHeading", "Workspace ready", 1, 16, Theme.Accent, Enum.Font.GothamBold)
    label(card, "StatusText", "Inspect and edit authored GUI with Studio history.", 2, 13, Theme.Text, Enum.Font.Gotham)
    label(card, "ProviderStatus", "AI provider: not connected", 3, 12, Theme.Muted, Enum.Font.Gotham)

    local close = Instance.new("TextButton")
    close.Name = "ClosePanel"
    close.LayoutOrder = 7
    close.Size = UDim2.new(1, 0, 0, 36)
    close.BackgroundColor3 = Theme.Button
    close.BorderSizePixel = 0
    close.TextColor3 = Theme.Text
    close.Text = "Hide panel"
    close.TextSize = 14
    close.Font = Enum.Font.GothamMedium
    close.AutoButtonColor = true
    close.Parent = root
    corners(close)
    label(root, "Version", Config.Version, 8, 11, Theme.Muted, Enum.Font.Gotham)
    local hierarchy = HierarchyView.mount(root, 6)
    local editor = EditorView.mount(root, 5)
    local bridge = BridgeView.mount(root, 4)
    -- Keep editing controls above the potentially long hierarchy list.

    return { CloseButton = close, Hierarchy = hierarchy, Editor = editor, Bridge = bridge }
end

return table.freeze(Panel)
