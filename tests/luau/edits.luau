local Edit = require("../../src/Core/GuiEditPlan")
local History = require("../../src/Core/HistoryTransaction")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local cases = serde.decode("json", fs.readFile("tests/fixtures/edits.json"))
for _, case in cases do
    assert(Edit.validTarget(case.target) == case.targetValid, case.name .. " target")
    assert(Edit.validate(case.edit, case.target) == case.valid, case.name .. " proposal")
end
local target, proposal = cases[1].target, cases[1].edit
local plan = Edit.review(proposal, target)
assert(plan and table.isfrozen(plan) and table.isfrozen(plan.changes.Size))
assert(plan.before.values.Visible and not plan.after.Visible)
assert(plan.changes.Size ~= proposal.changes.Size)
assert(not pcall(function() plan.changes.Size.xs = 12 end))
assert(Edit.validResponse({status = "done", edit = proposal}, target))
assert(not Edit.validResponse({status = "done", edit = proposal, apply = true}, target))
assert(not Edit.review({version = 1, summary = "noop", changes = {Visible = true}}, target))

local function harness(options)
    options = options or {}
    local raw = table.clone(target.values)
    local capture = {wire = target, raw = table.clone(raw)}
    local calls = {}
    local history = {}
    function history:TryBeginRecording()
        table.insert(calls, "begin")
        return if options.reject then nil else "id"
    end
    function history:FinishRecording(id, action)
        table.insert(calls, action)
        assert(id == "id")
        if action == "commit" and options.commitFails then error("commit failed") end
        if action == "cancel" and options.cancelFails then error("cancel failed") end
    end
    local deps = {
        current = function()
            if options.stale then return false end
            for key, value in capture.raw do if raw[key] ~= value then return false end end
            return true
        end,
        record = function(label, op) return History.run(history, label, op, "commit", "cancel") end,
        write = function(_, key, value)
            table.insert(calls, key)
            raw[key] = value
            if options.failKey == key then error("write failed") end
        end,
        restore = function(_, key)
            if options.rollbackFails then error("rollback failed") end
            raw[key] = capture.raw[key]
        end,
    }
    return deps, capture, raw, calls
end
do
    local deps, capture, raw, calls = harness()
    assert(not Edit.apply(plan, capture, false, deps))
    assert(#calls == 0)
    assert(Edit.apply(plan, capture, true, deps))
    assert(raw.BackgroundColor3 == "#9876FF" and raw.Visible == false and raw.Size.xs == 750)
    assert(raw.Position == capture.raw.Position)
    assert(table.concat(calls, ",") == "begin,BackgroundColor3,Visible,Size,commit")
    assert(not Edit.apply(plan, capture, true, deps)) -- stale original values
end
for _, options in {{stale=true}, {reject=true}, {failKey="Visible"}, {commitFails=true}, {commitFails=true,cancelFails=true}} do
    local deps, capture, raw, calls = harness(options)
    assert(not Edit.apply(plan, capture, true, deps))
    for key, value in capture.raw do assert(raw[key] == value, key) end
    if options.stale then assert(#calls == 0) end
    if options.failKey or options.commitFails then assert(calls[#calls] == "cancel") end
end
do
    local deps, capture = harness({failKey="Visible", rollbackFails=true})
    local ok, reason = Edit.apply(plan, capture, true, deps)
    assert(not ok and string.find(reason, "rollback could not be confirmed", 1, true))
end
print(string.format("%d edit fixtures plus local review, consent, stale selection and rollback behavior passed", #cases))
