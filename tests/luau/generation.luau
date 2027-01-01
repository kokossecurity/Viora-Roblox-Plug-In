local Generation = require("../../src/Core/ProposalGeneration")
local Validator = require("../../src/Core/ProposalValidator")
local History = require("../../src/Core/HistoryTransaction")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local valid = serde.decode("json", fs.readFile("tests/fixtures/proposals.json"))[1].proposal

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
