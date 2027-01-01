--!strict
-- Data-only edit validation and transaction; all authored access is injected.
local Edit = {}
local base = table.freeze({"BackgroundColor3", "BackgroundTransparency", "Visible", "Position", "Size"})
local text = table.freeze({"Text", "TextColor3", "TextSize", "TextTransparency"})

function Edit.keys(class: string): {string}
    if class == "Frame" then return table.clone(base) end
    if class == "TextLabel" or class == "TextButton" then
        local keys = table.clone(base)
        for _, key in text do table.insert(keys, key) end
        return keys
    end
    return {}
end

local function integer(v: any, low: number, high: number): boolean
    return type(v) == "number" and v >= low and v <= high and v % 1 == 0
end

local function bounded(v: any, limit: number, nonblank: boolean): boolean
    if type(v) ~= "string" or #v > limit or string.find(v, "%c") then return false end
    local ok, n = pcall(utf8.len, v)
    return ok and n ~= nil and (not nonblank or string.find(v, "[^ ]") ~= nil)
end

local function exact(v: any, keys: {string}): boolean
    if type(v) ~= "table" then return false end
    for _, key in keys do if v[key] == nil then return false end end
    for key in v do if not table.find(keys, key) then return false end end
    return true
end

local function validProperty(key: string, v: any): boolean
    if key == "BackgroundColor3" or key == "TextColor3" then
        return type(v) == "string" and string.match(v, "^#%x%x%x%x%x%x$") ~= nil
    elseif key == "BackgroundTransparency" or key == "TextTransparency" then
        return integer(v, 0, 1000)
    elseif key == "Visible" then
        return type(v) == "boolean"
    elseif key == "Text" then
        return bounded(v, 200, false)
    elseif key == "TextSize" then
        return integer(v, 1, 100)
    elseif key == "Position" or key == "Size" then
        if not exact(v, {"xs", "xo", "ys", "yo"}) then return false end
        local low = if key == "Size" then 0 else -10000
        return integer(v.xs, low, 10000) and integer(v.ys, low, 10000)
            and integer(v.xo, -100000, 100000) and integer(v.yo, -100000, 100000)
            and (key ~= "Size" or ((v.xs ~= 0 or v.xo >= 0) and (v.ys ~= 0 or v.yo >= 0)))
    end
    return false
end

function Edit.validTarget(target: any): boolean
    if not exact(target, {"class", "values"}) or type(target.class) ~= "string" then return false end
    local keys = Edit.keys(target.class)
    if #keys == 0 or not exact(target.values, keys) then return false end
    for key, v in target.values do if not validProperty(key, v) then return false end end
    return true
end

function Edit.validate(value: any, target: any): boolean
    if not Edit.validTarget(target) or not exact(value, {"version", "summary", "changes"})
        or value.version ~= 1 or not bounded(value.summary, 240, true)
        or type(value.changes) ~= "table" or next(value.changes) == nil then return false end
    for key, v in value.changes do
        if target.values[key] == nil or not validProperty(key, v) then return false end
    end
    return true
end

function Edit.validResponse(value: any, target: any): boolean
    return exact(value, {"status", "edit"}) and value.status == "done" and Edit.validate(value.edit, target)
end

local function copy(v: any): any
    if type(v) ~= "table" then return v end
    local result = {}
    for key, field in v do result[key] = copy(field) end
    return table.freeze(result)
end

local function equal(a: any, b: any): boolean
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in a do if not equal(v, b[k]) then return false end end
    for k in b do if a[k] == nil then return false end end
    return true
end

function Edit.review(value: any, target: any): any
    if not Edit.validate(value, target) then return nil end
    local after = table.clone(target.values)
    local changes = {}
    for key, v in value.changes do
        if key == "BackgroundColor3" or key == "TextColor3" then v = string.upper(v) end
        if not equal(v, target.values[key]) then
            changes[key] = v
            after[key] = v
        end
    end
    if next(changes) == nil then return nil end
    return copy({version = 1, summary = value.summary, changes = changes, before = target, after = after})
end

function Edit.apply(plan: any, capture: any, approved: boolean, deps: any): (boolean, string)
    if approved ~= true or type(plan) ~= "table" or not capture
        or not Edit.validate({version = plan.version, summary = plan.summary, changes = plan.changes}, capture.wire)
        or not equal(plan.before, capture.wire) then
        return false, "A reviewed change proposal and approval are required."
    end
    if not deps.current(capture) then return false, "Selection or properties changed; request a fresh edit." end
    local attempted = {}
    local called, ok, reason = pcall(deps.record, "Viora: Apply AI GUI edit", function()
        if not deps.current(capture) then error("Selection or properties changed.", 0) end
        for _, key in Edit.keys(capture.wire.class) do
            if plan.changes[key] ~= nil then
                table.insert(attempted, key)
                deps.write(capture, key, plan.changes[key])
            end
        end
        return "Updated selected GUI. Use Studio Undo / Redo."
    end)
    if called and ok then return true, reason end
    local restored = true
    for index = #attempted, 1, -1 do
        local key = attempted[index]
        if not pcall(deps.restore, capture, key) then restored = false end
    end
    if not restored then return false, "Edit failed and rollback could not be confirmed. Review the GUI and history." end
    return false, if called then tostring(reason) else "Studio history failed; review the place."
end

return table.freeze(Edit)
