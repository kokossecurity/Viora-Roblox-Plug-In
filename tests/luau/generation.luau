local Generation = require("../../src/Core/ProposalGeneration")
local Style = require("../../src/Core/ProposalStyle")
local Validator = require("../../src/Core/ProposalValidator")
local History = require("../../src/Core/HistoryTransaction")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local cases = serde.decode("json", fs.readFile("tests/fixtures/proposals.json"))
local valid = cases[1].proposal
local styled, wide
for _, case in cases do
    if case.name == "v2 styled vertical layout" then styled = case.proposal end
    if case.name == "v2 styled horizontal layout" then wide = case.proposal end
end
assert(styled and wide)
local styleApi = {
    udim = function(v) return v end,
    color = function(hex) return hex end,
    sequence = function(first, last) return {first, last} end,
    border = "Border", vertical = "Vertical", horizontal = "Horizontal", layoutOrder = "LayoutOrder",
    alignX = {start = "Left", center = "Center", ["end"] = "Right"},
    alignY = {start = "Top", center = "Center", ["end"] = "Bottom"},
}

local function harness(options)
    options = options or {}
    local objects, calls = {}, {}
    local root = {Name = "StarterGui"}
    local existing = {Name = valid.nodes[1].name .. "Gui", Parent = root}
    table.insert(objects, existing)
    function root:FindFirstChild(name)
        for _, object in objects do
            if object.Parent == root and object.Name == name then return object end
        end
        return nil
    end
    local history = {}
    function history:TryBeginRecording()
        table.insert(calls, "begin")
        return if options.reject then nil else "id"
    end
    function history:FinishRecording(id, action)
        assert(id == "id")
        table.insert(calls, action)
        if action == "commit" and options.commitFails then error("commit failed") end
        if action == "cancel" and options.cancelFails then error("cancel failed") end
    end
    local deps = {
        validate = Validator.validate,
        isEdit = function() return not options.play end,
        root = function() return root end,
        record = function(label, operation) return History.run(history, label, operation, "commit", "cancel") end,
        new = function(class)
            if options.failAt and #objects == options.failAt then error("creation failed") end
            local item = {ClassName = class}
            function item:Destroy() self.Parent = nil; self.Destroyed = true end
            table.insert(objects, item)
            return item
        end,
        color = function(hex) return hex end,
        scale = function(x, y) return {x, y} end,
        sibling = "Sibling",
        font = "Gotham",
        decorate = function(node, item, new) Style.apply(node, item, new, styleApi) end,
    }
    return deps, root, existing, objects, calls
end

local function countPublished(root, objects)
    local n = 0
    for _, object in objects do if object.Parent == root then n += 1 end end
    return n
end

local draft = Generation.review(valid, Validator.validate)
assert(draft and table.isfrozen(draft) and table.isfrozen(draft.nodes) and table.isfrozen(draft.nodes[1]))
assert(draft.nodes[1] ~= valid.nodes[1])
assert(not Generation.review({version = 1}, Validator.validate))
assert(not pcall(function() draft.nodes[1].name = "Changed" end))

do
    local deps, root, existing, objects, calls = harness()
    assert(not Generation.apply(draft, false, deps))
    assert(not Generation.apply({version = 1}, true, deps))
    assert(#calls == 0 and #objects == 1)
    local ok, screen = Generation.apply(draft, true, deps)
    assert(ok and screen.ClassName == "ScreenGui" and screen.Parent == root)
    assert(screen.Name == existing.Name .. "2" and existing.Parent == root)
    assert(countPublished(root, objects) == 2)
    assert(table.concat(calls, ",") == "begin,commit")
    local nodes = {}
    for _, obj in objects do
        if obj.ClassName == "Frame" or obj.ClassName == "TextLabel" or obj.ClassName == "TextButton" then
            table.insert(nodes, obj)
        end
    end
    assert(#nodes == #draft.nodes)
    for i, node in draft.nodes do
        local obj = nodes[i]
        assert(obj.Name == node.name and obj.ClassName == node.class)
        assert(obj.Parent == (if i == 1 then screen else nodes[node.parent]))
        assert(obj.BackgroundColor3 == node.background and obj.BackgroundTransparency == node.transparency / 100)
        assert(obj.Position[1] == node.x / 1000 and obj.Size[2] == node.h / 1000)
        if node.class ~= "Frame" then
            assert(obj.Text == node.text and obj.RichText == false and obj.TextSize == node.textSize)
            local found = false
            for _, item in objects do
                if item.Parent == obj and item.ClassName == "UITextSizeConstraint" then
                    found = item.MaxTextSize == node.textSize
                end
            end
            assert(found)
        end
    end
    -- Mock history/publishing contract, not the Roblox engine's undo implementation.
    screen.Parent = nil
    assert(countPublished(root, objects) == 1 and existing.Parent == root)
    screen.Parent = root
    assert(countPublished(root, objects) == 2)
end

for _, options in {{reject = true}, {play = true}, {failAt = 3}, {commitFails = true}, {commitFails = true, cancelFails = true}} do
    local deps, root, existing, objects, calls = harness(options)
    local ok = Generation.apply(draft, true, deps)
    assert(not ok)
    assert(countPublished(root, objects) == 1 and existing.Parent == root and not existing.Destroyed)
    for index = 2, #objects do assert(objects[index].Destroyed) end
    if options.failAt or options.commitFails then assert(calls[#calls] == "cancel") end
    if options.play then assert(#calls == 0) end
end
print("Generation tests passed: frozen review, consent, hierarchy, properties, one recording, collision, rollback and edit-mode guard")


local function childOf(objects, parent, class)
    for _, obj in objects do
        if obj.Parent == parent and obj.ClassName == class then return obj end
    end
    error("Missing " .. class)
end

for _, proposal in {styled, wide} do
    local reviewed = Generation.review(proposal, Validator.validate)
    assert(reviewed and table.isfrozen(reviewed.nodes[2].style) and table.isfrozen(reviewed.nodes[2].style.stroke))
    assert(reviewed.nodes[2].style.stroke ~= proposal.nodes[2].style.stroke)
    assert(not pcall(function() reviewed.nodes[2].style.stroke.thickness = 8 end))
    local deps, root, existing, objects, calls = harness()
    local ok, screen = Generation.apply(reviewed, true, deps)
    assert(ok and screen.Parent == root and existing.Parent == root)
    assert(table.concat(calls, ",") == "begin,commit")
    local rootFrame = childOf(objects, screen, "Frame")
    local card = childOf(objects, rootFrame, "Frame")
    local corner = childOf(objects, card, "UICorner")
    local stroke = childOf(objects, card, "UIStroke")
    local gradient = childOf(objects, card, "UIGradient")
    local padding = childOf(objects, card, "UIPadding")
    local layout = childOf(objects, card, "UIListLayout")
    assert(corner.CornerRadius == 0.075)
    assert(stroke.ApplyStrokeMode == "Border" and stroke.Thickness == 2 and stroke.Transparency == .25 and stroke.Color == "#AABBCC")
    assert(gradient.Color[1] == "#FFFFFF" and gradient.Color[2] == "#555555" and gradient.Rotation == 45)
    assert(padding.PaddingLeft == .05 and padding.PaddingRight == .05 and padding.PaddingTop == .05 and padding.PaddingBottom == .05)
    assert(layout.Padding == .025 and layout.SortOrder == "LayoutOrder")
    local vertical = proposal == styled
    assert(layout.FillDirection == (if vertical then "Vertical" else "Horizontal"))
    assert(layout.HorizontalAlignment == (if vertical then "Center" else "Left"))
    assert(layout.VerticalAlignment == (if vertical then "Top" else "Center"))
    local button = childOf(objects, card, "TextButton")
    assert(button.LayoutOrder == 3 and button.Position[1] == 0)
    assert(childOf(objects, button, "UICorner").CornerRadius == .1)
    assert(childOf(objects, button, "UIPadding").PaddingBottom == .04)
    local description = Style.describe(reviewed.nodes[2])
    for _, term in {"Corner radius", "Stroke", "Gradient", "Padding", "Layout"} do
        assert(string.find(description, term, 1, true))
    end
end

-- Force failure midway through decoration and once at commit; neither may
-- leave a partial GUI or any unattached allocated decoration behind.
for _, options in {{failAt = 6}, {commitFails = true}} do
    local deps, root, existing, objects, calls = harness(options)
    assert(not Generation.apply(styled, true, deps))
    assert(countPublished(root, objects) == 1 and existing.Parent == root)
    assert(calls[#calls] == "cancel")
    for index = 2, #objects do assert(objects[index].Destroyed) end
end
print("Advanced generation tests passed: shared style mapping, nested immutable review, both layout axes, decorations and rollback")
