--!strict
-- Dependency-injected, create-only generation. No network or Studio globals.
local Generation = {}

local function immutableCopy(value: any): any
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, field in value do copy[key] = immutableCopy(field) end
    return table.freeze(copy)
end

function Generation.review(value: any, validate: (any) -> boolean): any
    if not validate(value) then return nil end
    return immutableCopy(value)
end

function Generation.apply(value: any, approved: boolean, deps: any): (boolean, any)
    if approved ~= true or not deps.validate(value) then
        return false, "A reviewed, valid proposal and explicit approval are required."
    end
    if not deps.isEdit() then return false, "Stop the playtest before creating a GUI." end
    local created: {any} = {}
    local function new(class: string): any
        local item = deps.new(class)
        table.insert(created, item)
        return item
    end
    local function cleanup(): boolean
        local clean = true
        for index = #created, 1, -1 do
            local ok = pcall(function() created[index]:Destroy() end)
            if not ok then clean = false end
        end
        return clean
    end

    local called, ok, result = pcall(deps.record, "Viora: Create GUI proposal", function()
        if not deps.isEdit() then error("Studio is no longer in edit mode.", 0) end
        local root = deps.root()
        local base = value.nodes[1].name .. "Gui"
        local name = base
        local suffix = 1
        while root:FindFirstChild(name) do
            suffix += 1
            if suffix > 1000 then error("No available GUI name.", 0) end
            name = base .. tostring(suffix)
        end
        -- Build under an unparented ScreenGui. The only authored-place write
        -- is the final publication of the entire validated tree.
        local screen = new("ScreenGui")
        screen.Name = name
        screen.ZIndexBehavior = deps.sibling
        local objects: {any} = {}
        for index, node in value.nodes do
            local item
            if node.class == "Frame" then
                item = new("Frame")
            elseif node.class == "TextLabel" then
                item = new("TextLabel")
            elseif node.class == "TextButton" then
                item = new("TextButton")
            else
                error("Unsupported GUI class.", 0)
            end
            item.Name = node.name
            item.BorderSizePixel = 0
            item.BackgroundColor3 = deps.color(node.background)
            item.BackgroundTransparency = node.transparency / 100
            item.Position = deps.scale(node.x / 1000, node.y / 1000)
            item.Size = deps.scale(node.w / 1000, node.h / 1000)
            item.ClipsDescendants = true
            item.ZIndex = index + 1
            item.LayoutOrder = index
            if node.class ~= "Frame" then
                item.RichText = false
                item.Text = node.text
                item.TextColor3 = deps.color(node.textColor)
                item.Font = deps.font
                item.TextWrapped = true
                item.TextSize = node.textSize
                item.TextScaled = true
                local constraint = new("UITextSizeConstraint")
                constraint.MinTextSize = 1
                constraint.MaxTextSize = node.textSize
                constraint.Parent = item
            end
            if node.style then deps.decorate(node, item, new) end
            item.Parent = if index == 1 then screen else objects[node.parent]
            objects[index] = item
        end
        if not deps.isEdit() or root ~= deps.root() or root:FindFirstChild(name) then
            error("Destination changed; request the proposal again.", 0)
        end
        screen.Parent = root
        return screen
    end)
    if not called or not ok then
        -- History cancellation alone is not assumed to undo partial changes.
        -- Explicitly destroy only objects allocated by this operation.
        if not cleanup() then
            return false, "GUI generation failed and cleanup could not be confirmed. Review StarterGui and Studio history."
        end
        return false, if called then result else "Studio history failed unexpectedly; review the place."
    end
    return true, result
end

return table.freeze(Generation)
