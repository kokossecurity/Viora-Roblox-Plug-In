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

return table.freeze(Protocol)
