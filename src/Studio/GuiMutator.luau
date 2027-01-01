--!strict
local Rules = require(script.Parent.Parent.Core.PropertyRules)
local HistoryTransaction = require(script.Parent.Parent.Core.HistoryTransaction)
local Mutator = {}

local classes = table.freeze({
    "ScreenGui", "Frame", "TextLabel", "TextButton", "TextBox",
    "ImageLabel", "ImageButton", "ScrollingFrame",
    "UICorner", "UIStroke", "UIListLayout", "UIPadding",
})

local allowedClasses: { [string]: boolean } = {}
for _, class in classes do
    allowedClasses[class] = true
end
table.freeze(allowedClasses)
Mutator.Classes = classes

local function isGui(instance: Instance): boolean
    return instance:IsA("LayerCollector") or instance:IsA("GuiObject") or instance:IsA("UIComponent")
end

local function isContainer(instance: Instance): boolean
    return isGui(instance) or instance:IsA("Folder")
end

function Mutator.inScope(root: Instance, target: Instance): boolean
    if target == root or not target:IsDescendantOf(root) or not isGui(target) then
        return false
    end
    local current = target.Parent
    while current and current ~= root do
        if not isContainer(current) then
            return false
        end
        current = current.Parent
    end
    return current == root
end

function Mutator.properties(target: Instance): { string }
    local properties = { "Name" }
    if target:IsA("LayerCollector") then
        table.insert(properties, "Enabled")
    elseif target:IsA("GuiObject") then
        for _, name in { "Visible", "BackgroundTransparency", "BackgroundColor3", "Position", "Size" } do
            table.insert(properties, name)
        end
        if target:IsA("TextLabel") or target:IsA("TextButton") or target:IsA("TextBox") then
            for _, name in { "Text", "TextSize", "TextColor3", "TextTransparency" } do
                table.insert(properties, name)
            end
        end
    end
    return properties
end

function Mutator.read(target: Instance, property: string): string
    if not table.find(Mutator.properties(target), property) then
        return ""
    end
    local value = (target :: any)[property]
    if typeof(value) == "Color3" then
        return "#" .. value:ToHex()
    elseif typeof(value) == "UDim2" then
        return string.format("%.6g, %d, %.6g, %d", value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset)
    end
    return tostring(value)
end

local function record(label: string, operation: () -> any): (boolean, any)
    if not game:GetService("RunService"):IsEdit() then
        return false, "Stop the playtest before editing."
    end
    return HistoryTransaction.run(game:GetService("ChangeHistoryService"), label, operation,
        Enum.FinishRecordingOperation.Commit, Enum.FinishRecordingOperation.Cancel)
end

function Mutator.canCreate(root: Instance, parent: Instance, class: string): boolean
    if not allowedClasses[class] then return false end
    if class == "ScreenGui" then return parent == root end
    if not Mutator.inScope(root, parent) then return false end
    if class == "UICorner" or class == "UIStroke" or class == "UIListLayout" or class == "UIPadding" then
        return parent:IsA("GuiObject")
    end
    return parent:IsA("LayerCollector") or parent:IsA("GuiObject")
end

function Mutator.create(root: Instance, parent: Instance, class: string): (boolean, any)
    if not Mutator.canCreate(root, parent, class) then
        return false, "Select a compatible parent in StarterGui."
    end
    return record("Viora: Create " .. class, function()
        local created = Instance.new(class)
        local ok, err = pcall(function()
            if created:IsA("GuiObject") then
                created.Size = UDim2.fromOffset(160, 44)
            end
            created.Parent = parent
        end)
        if not ok then
            created:Destroy()
            error(err, 0)
        end
        return created
    end)
end

function Mutator.edit(root: Instance, target: Instance, property: string, raw: string): (boolean, any)
    if not Mutator.inScope(root, target) or not table.find(Mutator.properties(target), property) then
        return false, "This property cannot be edited on the selected instance."
    end
    local valid, value = Rules.parse(property, raw)
    if not valid then return false, value end
    local kind = Rules.kind(property)
    if kind == "color" then
        value = Color3.fromRGB(value[1], value[2], value[3])
    elseif kind == "position" or kind == "size" then
        value = UDim2.new(value[1], value[2], value[3], value[4])
    end
    if (target :: any)[property] == value then
        return true, "No change needed."
    end
    return record("Viora: Edit " .. property, function()
        (target :: any)[property] = value
        return "Updated " .. property .. "."
    end)
end

export type DeletePlan = {
    Target: Instance,
    Parent: Instance,
    Name: string,
    Descendants: { [Instance]: boolean },
    Count: number,
}

function Mutator.planDelete(root: Instance, target: Instance): (DeletePlan?, string?)
    if not Mutator.inScope(root, target) then return nil, "Select a GUI instance." end
    local parent = target.Parent
    if not parent then return nil, "The selected instance was removed." end
    local descendants: { [Instance]: boolean } = {}
    local count = 0
    for _, child in target:GetDescendants() do
        -- Never delete a script or unrelated object indirectly.
        if not isContainer(child) then return nil, "Deletion blocked: the selection contains non-GUI objects or scripts." end
        descendants[child] = true
        count += 1
    end
    return { Target = target, Parent = parent, Name = target.Name, Descendants = descendants, Count = count }, nil
end

function Mutator.delete(root: Instance, plan: DeletePlan): (boolean, any)
    local current, reason = Mutator.planDelete(root, plan.Target)
    if not current then return false, reason end
    if current.Parent ~= plan.Parent or current.Name ~= plan.Name or current.Count ~= plan.Count then
        return false, "The selection changed; request deletion again."
    end
    for descendant in current.Descendants do
        if not plan.Descendants[descendant] then return false, "The hierarchy changed; request deletion again." end
    end
    return record("Viora: Delete " .. plan.Name, function()
        plan.Target:Destroy()
        return "Deleted " .. plan.Name .. "."
    end)
end

return table.freeze(Mutator)
