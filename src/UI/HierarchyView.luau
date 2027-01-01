--!strict
local Theme = require(script.Parent.Theme)
local HierarchyModel = require(script.Parent.Parent.Core.HierarchyModel)

export type View = {
    RefreshButton: TextButton,
    Render: (snapshot: HierarchyModel.Snapshot, onSelect: (Instance) -> ()) -> (),
    UpdateSelection: (selected: { Instance }) -> (),
}

local HierarchyView = {}

local function list(parent: GuiObject, gap: number)
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, gap)
    layout.Parent = parent
end

local function label(parent: GuiObject, name: string, text: string, size: number, order: number): TextLabel
    local item = Instance.new("TextLabel")
    item.Name = name
    item.LayoutOrder = order
    item.BackgroundTransparency = 1
    item.Size = UDim2.new(1, 0, 0, 0)
    item.AutomaticSize = Enum.AutomaticSize.Y
    item.TextWrapped = true
    item.TextXAlignment = Enum.TextXAlignment.Left
    item.Font = Enum.Font.Gotham
    item.TextSize = size
    item.TextColor3 = Theme.Muted
    item.Text = text
    item.Parent = parent
    return item
end

local function round(parent: GuiObject)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = parent
end

function HierarchyView.mount(parent: GuiObject, order: number): View
    local section = Instance.new("Frame")
    section.Name = "Hierarchy"
    section.LayoutOrder = order
    section.BackgroundTransparency = 1
    section.Size = UDim2.new(1, 0, 0, 0)
    section.AutomaticSize = Enum.AutomaticSize.Y
    section.Parent = parent
    list(section, 6)

    local heading = label(section, "Heading", "GUI hierarchy  /  StarterGui", 15, 1)
    heading.TextColor3 = Theme.Text
    heading.Font = Enum.Font.GothamBold
    local count = label(section, "Count", "Waiting for inspection", 12, 2)
    local selection = label(section, "Selection", "No selection", 12, 3)

    local refresh = Instance.new("TextButton")
    refresh.Name = "Refresh"
    refresh.LayoutOrder = 4
    refresh.Size = UDim2.new(1, 0, 0, 30)
    refresh.BackgroundColor3 = Theme.Button
    refresh.BorderSizePixel = 0
    refresh.TextColor3 = Theme.Text
    refresh.TextSize = 13
    refresh.Font = Enum.Font.GothamMedium
    refresh.Text = "Refresh hierarchy"
    refresh.Parent = section
    round(refresh)

    local rows = Instance.new("Frame")
    rows.Name = "Rows"
    rows.BackgroundTransparency = 1
    rows.LayoutOrder = 5
    rows.Size = UDim2.new(1, 0, 0, 0)
    rows.AutomaticSize = Enum.AutomaticSize.Y
    rows.Parent = section
    list(rows, 3)

    local buttons: { [Instance]: TextButton } = {}

    local function render(snapshot: HierarchyModel.Snapshot, onSelect: (Instance) -> ())
        -- Destroy only controls created by Viora, never inspected game instances.
        for _, button in buttons do
            button:Destroy()
        end
        table.clear(buttons)
        count.Text = string.format("%d items%s", #snapshot.Rows, if snapshot.Truncated then " (display limit reached)" else "")
        if #snapshot.Rows == 0 then
            count.Text = "No GUI elements in StarterGui"
        end
        for index, row in snapshot.Rows do
            local target = row.Instance
            local button = Instance.new("TextButton")
            button.Name = "HierarchyRow"
            button.LayoutOrder = index
            button.BackgroundColor3 = Theme.Surface
            button.BorderSizePixel = 0
            button.Size = UDim2.new(1, 0, 0, 42)
            button.Text = row.Name .. "\n" .. row.ClassName
            button.TextWrapped = false
            button.TextTruncate = Enum.TextTruncate.AtEnd
            button.TextXAlignment = Enum.TextXAlignment.Left
            button.TextSize = 12
            button.Font = Enum.Font.Gotham
            button.TextColor3 = Theme.Text
            local padding = Instance.new("UIPadding")
            padding.PaddingLeft = UDim.new(0, 8 + math.min(row.Depth, 7) * 10)
            padding.PaddingRight = UDim.new(0, 8)
            padding.Parent = button
            round(button)
            button.Parent = rows
            buttons[target] = button
            button.Activated:Connect(function()
                onSelect(target)
            end)
        end
    end

    local function updateSelection(selected: { Instance })
        local selectedSet: { [Instance]: boolean } = {}
        local visible = 0
        for _, instance in selected do
            selectedSet[instance] = true
            if buttons[instance] then
                visible += 1
            end
        end
        for instance, button in buttons do
            local active = selectedSet[instance] == true
            button.BackgroundColor3 = if active then Theme.Button else Theme.Surface
            button.TextColor3 = if active then Theme.Accent else Theme.Text
        end
        if #selected == 0 then
            selection.Text = "No selection"
        else
            selection.Text = string.format("%d selected in Studio · %d shown", #selected, visible)
        end
    end

    return { RefreshButton = refresh, Render = render, UpdateSelection = updateSelection }
end

return table.freeze(HierarchyView)
