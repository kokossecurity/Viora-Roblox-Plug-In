--!strict
local Theme = require(script.Parent.Theme)
local Style = require(script.Parent.ProposalStyleAdapter)
local View = {}

export type Controls = {
    SetPlan: (any, string?) -> boolean,
    Apply: TextButton,
    Discard: TextButton,
}

local function label(parent: GuiObject, order: number, value: string): TextLabel
    local item = Instance.new("TextLabel")
    item.Size = UDim2.new(1, 0, 0, 0)
    item.AutomaticSize = Enum.AutomaticSize.Y
    item.LayoutOrder = order
    item.BackgroundTransparency = 1
    item.TextColor3 = Theme.Text
    item.TextWrapped = true
    item.RichText = false
    item.TextXAlignment = Enum.TextXAlignment.Left
    item.TextSize = 12
    item.Font = Enum.Font.Gotham
    item.Text = value
    item.Parent = parent
    return item
end

local function display(value: any): string
    if type(value) == "table" then
        return string.format("%.3f, %d, %.3f, %d", value.xs / 1000, value.xo, value.ys / 1000, value.yo)
    end
    return tostring(value)
end

function View.mount(parent: GuiObject, order: number): Controls
    local section = Instance.new("Frame")
    section.Name = "SelectedGuiReview"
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
    local heading = label(section, 1, "")
    heading.Font = Enum.Font.GothamBold
    heading.TextSize = 14
    local summary = label(section, 2, "")
    local function canvas(orderValue: number)
        local box = Instance.new("Frame")
        box.LayoutOrder = orderValue
        box.Size = UDim2.new(1, 0, 0, 125)
        box.BackgroundColor3 = Theme.Background
        box.BorderSizePixel = 0
        box.ClipsDescendants = true
        box.Parent = section
        local aspect = Instance.new("UIAspectRatioConstraint")
        aspect.AspectRatio = 16 / 9
        aspect.DominantAxis = Enum.DominantAxis.Width
        aspect.Parent = box
        return box
    end
    label(section, 3, "Before")
    local before = canvas(4)
    label(section, 5, "After")
    local after = canvas(6)
    label(section, 7, "Approximate selected-object preview on an 800 × 450 reference parent. Existing children, decorations, layout constraints and fonts are not rendered; layouts may override position or size. Exact proposed values are listed below.")
    local changes = label(section, 8, "")
    local function button(name: string, text: string, orderValue: number): TextButton
        local item = Instance.new("TextButton")
        item.Name = name
        item.Text = text
        item.LayoutOrder = orderValue
        item.Size = UDim2.new(1, 0, 0, 40)
        item.BackgroundColor3 = Theme.Button
        item.TextColor3 = Theme.Text
        item.TextSize = 13
        item.TextWrapped = true
        item.Font = Enum.Font.GothamMedium
        item.Parent = section
        return item
    end
    local discard = button("DiscardGuiEdit", "Discard changes", 9)
    local apply = button("ApproveGuiEdit", "Approve changes to selected GUI", 10)
    local allocations: {Instance} = {}
    local function clear()
        for i = #allocations, 1, -1 do pcall(function() allocations[i]:Destroy() end) end
        table.clear(allocations)
        section.Visible = false
        changes.Text = ""
        heading.Text = ""
        summary.Text = ""
    end
    local function draw(box: Frame, class: string, values: any)
        if not values.Visible then
            table.insert(allocations, label(box, 1, "Hidden"))
            return
        end
        local item: GuiObject
        if class == "Frame" then
            item = Instance.new("Frame")
            table.insert(allocations, item)
        else
            local text = Instance.new("TextLabel")
            table.insert(allocations, text)
            text.Text = values.Text
            text.TextColor3 = Style.color(values.TextColor3)
            text.TextTransparency = values.TextTransparency / 1000
            text.RichText = false
            text.Font = Enum.Font.Gotham
            text.TextScaled = true
            text.TextWrapped = true
            item = text
        end
        item.BackgroundColor3 = Style.color(values.BackgroundColor3)
        item.BackgroundTransparency = values.BackgroundTransparency / 1000
        item.BorderSizePixel = 0
        item.Active = false
        item.Selectable = false
        item.ClipsDescendants = true
        local p, s = values.Position, values.Size
        item.Position = UDim2.fromScale(p.xs / 1000 + p.xo / 800, p.ys / 1000 + p.yo / 450)
        item.Size = UDim2.fromScale(math.max(0, s.xs / 1000 + s.xo / 800), math.max(0, s.ys / 1000 + s.yo / 450))
        item.Parent = box
        if item:IsA("TextLabel") then
            local constraint = Instance.new("UITextSizeConstraint")
            table.insert(allocations, constraint)
            constraint.MinTextSize = 1
            constraint.MaxTextSize = values.TextSize
            constraint.Parent = item
        end
    end
    local function setPlan(plan: any, name: string?): boolean
        clear()
        if not plan then return false end
        local ok = pcall(function()
            heading.Text = "Review edits · " .. (name or "Selected GUI")
            summary.Text = plan.summary
            draw(before, plan.before.class, plan.before.values)
            draw(after, plan.before.class, plan.after)
            local lines = {}
            for key, value in plan.changes do
                table.insert(lines, key .. ": " .. display(plan.before.values[key]) .. " → " .. display(value))
            end
            table.sort(lines)
            changes.Text = table.concat(lines, "\n\n")
        end)
        if not ok then clear(); return false end
        section.Visible = true
        return true
    end
    return {SetPlan = setPlan, Apply = apply, Discard = discard}
end

return table.freeze(View)
