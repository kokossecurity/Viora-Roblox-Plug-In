--!strict
local Theme = require(script.Parent.Theme)
local EditorView = {}

export type View = {
    ClassButton: TextButton,
    CreateButton: TextButton,
    PropertyButton: TextButton,
    Value: TextBox,
    ApplyButton: TextButton,
    DeleteButton: TextButton,
    ConfirmButton: TextButton,
    CancelButton: TextButton,
    SetTarget: (string) -> (),
    SetStatus: (string, boolean) -> (),
    SetConfirmation: (string?) -> (),
}

local function label(parent: GuiObject, order: number, value: string): TextLabel
    local item = Instance.new("TextLabel")
    item.Size = UDim2.new(1, 0, 0, 0)
    item.AutomaticSize = Enum.AutomaticSize.Y
    item.BackgroundTransparency = 1
    item.TextWrapped = true
    item.TextXAlignment = Enum.TextXAlignment.Left
    item.TextColor3 = Theme.Muted
    item.Font = Enum.Font.Gotham
    item.TextSize = 12
    item.Text = value
    item.LayoutOrder = order
    item.Parent = parent
    return item
end

local function button(parent: GuiObject, order: number, name: string, value: string): TextButton
    local item = Instance.new("TextButton")
    item.Name = name
    item.Size = UDim2.new(1, 0, 0, 32)
    item.BackgroundColor3 = Theme.Button
    item.BorderSizePixel = 0
    item.TextColor3 = Theme.Text
    item.TextSize = 13
    item.TextWrapped = true
    item.Font = Enum.Font.GothamMedium
    item.Text = value
    item.LayoutOrder = order
    item.Parent = parent
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = item
    return item
end

function EditorView.mount(parent: GuiObject, order: number): View
    local section = Instance.new("Frame")
    section.Name = "GuiEditor"
    section.LayoutOrder = order
    section.Size = UDim2.new(1, 0, 0, 0)
    section.AutomaticSize = Enum.AutomaticSize.Y
    section.BackgroundTransparency = 1
    section.Parent = parent
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 6)
    layout.Parent = section

    local heading = label(section, 1, "Edit GUI")
    heading.TextColor3 = Theme.Text
    heading.TextSize = 16
    heading.Font = Enum.Font.GothamBold
    local target = label(section, 2, "No selection")
    local classButton = button(section, 3, "Class", "Class: ScreenGui")
    local create = button(section, 4, "Create", "Create child")
    local property = button(section, 5, "Property", "Property: none")
    local value = Instance.new("TextBox")
    value.Name = "Value"
    value.LayoutOrder = 6
    value.Size = UDim2.new(1, 0, 0, 36)
    value.BackgroundColor3 = Theme.Surface
    value.BorderSizePixel = 0
    value.TextColor3 = Theme.Text
    value.PlaceholderColor3 = Theme.Muted
    value.TextSize = 13
    value.Font = Enum.Font.Gotham
    value.ClearTextOnFocus = false
    value.PlaceholderText = "Property value"
    value.Text = ""
    value.TextXAlignment = Enum.TextXAlignment.Left
    value.Parent = section
    local inset = Instance.new("UIPadding")
    inset.PaddingLeft = UDim.new(0, 8)
    inset.PaddingRight = UDim.new(0, 8)
    inset.Parent = value
    local apply = button(section, 7, "Apply", "Apply property")
    local requestDelete = button(section, 8, "Delete", "Delete selected GUI…")
    requestDelete.BackgroundColor3 = Color3.fromRGB(90, 43, 53)
    local warning = label(section, 9, "")
    warning.TextColor3 = Color3.fromRGB(255, 175, 175)
    local confirm = button(section, 10, "ConfirmDelete", "Confirm deletion")
    confirm.BackgroundColor3 = requestDelete.BackgroundColor3
    local cancel = button(section, 11, "CancelDelete", "Cancel")
    local status = label(section, 12, "Select an element to edit it.")
    label(section, 13, "Changes use Studio’s Undo / Redo history.")

    local function setConfirmation(message: string?)
        warning.Text = message or ""
        warning.Visible = message ~= nil
        confirm.Visible = message ~= nil
        cancel.Visible = message ~= nil
    end
    setConfirmation(nil)

    return {
        ClassButton = classButton, CreateButton = create,
        PropertyButton = property, Value = value, ApplyButton = apply,
        DeleteButton = requestDelete, ConfirmButton = confirm, CancelButton = cancel,
        SetTarget = function(message) target.Text = message end,
        SetStatus = function(message, ok)
            status.Text = message
            status.TextColor3 = if ok then Theme.Accent else Color3.fromRGB(255, 175, 175)
        end,
        SetConfirmation = setConfirmation,
    }
end

return table.freeze(EditorView)
