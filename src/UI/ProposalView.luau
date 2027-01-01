--!strict
local Validator = require(script.Parent.Parent.Core.ProposalValidator)
local Style = require(script.Parent.Parent.Core.ProposalStyle)
local StyleAdapter = require(script.Parent.ProposalStyleAdapter)
local Theme = require(script.Parent.Theme)
local ProposalView = {}

export type View = {
    SetProposal: (any) -> boolean,
    Discard: TextButton,
    Apply: TextButton,
}

local function label(parent: GuiObject, order: number, text: string): TextLabel
    local item = Instance.new("TextLabel")
    item.LayoutOrder = order
    item.Size = UDim2.new(1, 0, 0, 0)
    item.AutomaticSize = Enum.AutomaticSize.Y
    item.BackgroundTransparency = 1
    item.TextColor3 = Theme.Text
    item.TextWrapped = true
    item.RichText = false
    item.TextXAlignment = Enum.TextXAlignment.Left
    item.TextYAlignment = Enum.TextYAlignment.Top
    item.TextSize = 12
    item.Font = Enum.Font.Gotham
    item.Text = text
    item.Parent = parent
    return item
end

local function rgb(hex: string): Color3
    return Color3.fromRGB(tonumber(string.sub(hex, 2, 3), 16) or 0,
        tonumber(string.sub(hex, 4, 5), 16) or 0, tonumber(string.sub(hex, 6, 7), 16) or 0)
end

function ProposalView.mount(parent: GuiObject, order: number): View
    local section = Instance.new("Frame")
    section.Name = "ProposalReview"
    section.LayoutOrder = order
    section.Size = UDim2.new(1, 0, 0, 0)
    section.AutomaticSize = Enum.AutomaticSize.Y
    section.BackgroundTransparency = 1
    section.Visible = false
    section.Parent = parent
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 6)
    layout.Parent = section
    local heading = label(section, 1, "Proposed design · review before creating")
    heading.TextSize = 16
    heading.Font = Enum.Font.GothamBold
    local summary = label(section, 2, "")
    local canvas = Instance.new("Frame")
    canvas.Name = "ProposalCanvas"
    canvas.LayoutOrder = 3
    canvas.Size = UDim2.new(1, 0, 0, 180)
    canvas.BorderSizePixel = 0
    canvas.BackgroundColor3 = Theme.Background
    canvas.ClipsDescendants = true
    canvas.Parent = section
    local aspect = Instance.new("UIAspectRatioConstraint")
    aspect.AspectRatio = 16 / 9
    aspect.DominantAxis = Enum.DominantAxis.Width
    aspect.Parent = canvas
    local device = Instance.new("TextButton")
    device.Name = "PreviewAspect"
    device.LayoutOrder = 4
    device.Size = UDim2.new(1, 0, 0, 30)
    device.BackgroundColor3 = Theme.Button
    device.BorderSizePixel = 0
    device.TextColor3 = Theme.Text
    device.Font = Enum.Font.GothamMedium
    device.TextSize = 12
    device.Text = "Preview: desktop (16:9)"
    device.Parent = section
    local portrait = false
    device.Activated:Connect(function()
        portrait = not portrait
        aspect.AspectRatio = if portrait then 9 / 16 else 16 / 9
        canvas.Size = UDim2.new(if portrait then 0.6 else 1, 0, 0, 180)
        device.Text = if portrait then "Preview: portrait (9:16)" else "Preview: desktop (16:9)"
    end)
    label(section, 5, "Review layout and properties below. Buttons are inert; no changes have been applied.")
    local details = label(section, 6, "")
    local discard = Instance.new("TextButton")
    discard.Name = "DiscardProposal"
    discard.LayoutOrder = 7
    discard.Size = UDim2.new(1, 0, 0, 34)
    discard.BackgroundColor3 = Theme.Button
    discard.BorderSizePixel = 0
    discard.TextColor3 = Theme.Text
    discard.TextSize = 13
    discard.Font = Enum.Font.GothamMedium
    discard.Text = "Discard proposal"
    discard.Parent = section
    local apply = Instance.new("TextButton")
    apply.Name = "ApplyProposal"
    apply.LayoutOrder = 8
    apply.Size = UDim2.new(1, 0, 0, 44)
    apply.BackgroundColor3 = Theme.Button
    apply.BorderSizePixel = 0
    apply.TextColor3 = Theme.Text
    apply.TextSize = 13
    apply.TextWrapped = true
    apply.Font = Enum.Font.GothamMedium
    apply.Text = "Approve and create new ScreenGui"
    apply.Parent = section
    label(section, 9, "Creates a separate GUI in StarterGui. Existing GUIs are not replaced. Undo / Redo in Studio.")

    local previewObjects: {Instance} = {}
    local function previewNew(class: string): any
        local item = Instance.new(class)
        table.insert(previewObjects, item)
        return item
    end
    local function clear()
        -- Destroy only instances allocated by this preview, including on partial failure.
        for index = #previewObjects, 1, -1 do
            pcall(function() previewObjects[index]:Destroy() end)
        end
        table.clear(previewObjects)
        summary.Text = ""
        details.Text = ""
        section.Visible = false
    end

    local function setProposal(value: any): boolean
        clear()
        if not Validator.validate(value) then return false end
        local ok = pcall(function()
            local objects: { GuiObject } = {}
            local descriptions: { string } = {}
            for index = 1, #value.nodes do
                local node = value.nodes[index]
                -- A proposed TextButton is visualized with an inert TextLabel.
                -- Never instantiate a model-provided class name or any executable object.
                local item: GuiObject
                if node.class == "Frame" then
                    item = previewNew("Frame")
                else
                    local text = previewNew("TextLabel")
                    text.RichText = false
                    text.Text = node.text
                    text.TextColor3 = rgb(node.textColor)
                    text.Font = Enum.Font.Gotham
                    text.TextWrapped = true
                    text.TextScaled = true
                    local constraint = previewNew("UITextSizeConstraint")
                    constraint.MinTextSize = 1
                    constraint.MaxTextSize = node.textSize
                    constraint.Parent = text
                    item = text
                end
                item.Name = "PreviewNode"
                item.Active = false
                item.Selectable = false
                item.BorderSizePixel = 0
                item.BackgroundColor3 = rgb(node.background)
                item.BackgroundTransparency = node.transparency / 100
                item.Position = UDim2.fromScale(node.x / 1000, node.y / 1000)
                item.Size = UDim2.fromScale(node.w / 1000, node.h / 1000)
                item.ClipsDescendants = true
                item.ZIndex = index + 1
                item.LayoutOrder = index
                Style.apply(node, item, previewNew, StyleAdapter)
                item.Parent = if index == 1 then canvas else objects[node.parent]
                objects[index] = item
                local description = string.format("%d. %s · %s (parent %d)\nPosition %d,%d · size %d,%d / 1000\nBackground %s · transparency %d%%",
                    index, node.name, node.class, node.parent, node.x, node.y, node.w, node.h, node.background, node.transparency)
                if node.class ~= "Frame" then
                    description ..= string.format("\nText: %s · %s · size %d", node.text, node.textColor, node.textSize)
                end
                table.insert(descriptions, description .. Style.describe(node))
            end
            summary.Text = string.format("%s\n%d proposed elements", value.summary, #value.nodes)
            details.Text = table.concat(descriptions, "\n\n")
        end)
        if not ok then clear(); return false end
        section.Visible = true
        return true
    end

    return { SetProposal = setProposal, Discard = discard, Apply = apply }
end

return table.freeze(ProposalView)
