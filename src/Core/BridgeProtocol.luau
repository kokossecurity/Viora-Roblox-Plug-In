--!strict
local Protocol = {}

function Protocol.validToken(value: any): boolean
    return type(value) == "string" and #value == 64 and string.match(value, "^[a-f0-9]+$") ~= nil
end

function Protocol.validJob(value: any): boolean
    if type(value) ~= "table" or type(value.id) ~= "string" or #value.id ~= 32
        or not string.match(value.id, "^[a-f0-9]+$") then
        return false
    end
    if value.tool ~= "get_gui_hierarchy" and value.tool ~= "get_selection" then
        return false
    end
    for key in value do
        if key ~= "id" and key ~= "tool" then return false end
    end
    return true
end

function Protocol.boundedName(name: string): string
    local ok, length = pcall(utf8.len, name)
    if not ok or not length then return "[invalid name]" end
    if length <= 100 then return name end
    local offset = utf8.offset(name, 101)
    return if offset then string.sub(name, 1, offset - 1) else "[invalid name]"
end

function Protocol.validProvider(value: any): boolean
    if type(value) ~= "table" or (value.kind ~= "local" and value.kind ~= "openai") then
        return false
    end
    return type(value.model) == "string" and #value.model <= 120
        and string.match(value.model, "^[a-zA-Z0-9][a-zA-Z0-9._:/%-]*$") ~= nil
end

function Protocol.validPrompt(value: any): boolean
    if type(value) ~= "string" or not string.match(value, "%S") or #value > 8000 then return false end
    local ok, length = pcall(utf8.len, value)
    return ok and length ~= nil and length <= 2000
end

function Protocol.validRequestId(value: any): boolean
    return type(value) == "string" and #value == 32 and string.match(value, "^[a-f0-9]+$") ~= nil
end

function Protocol.validAnswer(value: any): boolean
    if type(value) ~= "table" then return false end
    for key in value do
        if key ~= "status" and key ~= "text" then return false end
    end
    if value.status == "pending" then return value.text == nil end
    if value.status ~= "done" and value.status ~= "error" then return false end
    if type(value.text) ~= "string" or #value.text > 32000 then return false end
    local ok, length = pcall(utf8.len, value.text)
    return ok and length ~= nil and length <= 8000
end

return table.freeze(Protocol)
