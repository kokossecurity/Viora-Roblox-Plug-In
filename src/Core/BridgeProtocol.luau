--!strict
local Protocol = {}
Protocol.DefaultAiMode = "proposal"

function Protocol.promptControls(ready: boolean, busy: boolean): (boolean, boolean)
    -- Drafting is local; sending and switching modes require an authorized provider.
    return not busy, ready and not busy
end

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

local function validModel(value: any): boolean
    return type(value) == "string" and #value <= 120
        and string.match(value, "^[a-zA-Z0-9][a-zA-Z0-9._:/%-]*$") ~= nil
end

function Protocol.validProvider(value: any): boolean
    if type(value) ~= "table" then return false end
    if value.kind ~= "router" then
        return (value.kind == "local" or value.kind == "openai") and validModel(value.model)
    end
    for key in value do
        if key ~= "kind" and key ~= "routes" then return false end
    end
    if type(value.routes) ~= "table" or #value.routes < 1 or #value.routes > 3 then return false end
    local seen: {[string]: boolean} = {}
    local count = 0
    for index, route in value.routes do
        if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #value.routes then return false end
        if type(route) ~= "table" or route.kind ~= "local" or not validModel(route.model)
            or type(route.port) ~= "number" or route.port % 1 ~= 0
            or route.port < 1 or route.port > 65535 or route.port == 47681 then return false end
        for key in route do
            if key ~= "kind" and key ~= "model" and key ~= "port" then return false end
        end
        local id = tostring(route.port) .. ":" .. route.model
        if seen[id] then return false end
        seen[id] = true
        count += 1
    end
    return count == #value.routes
end

-- Extract only an advertised active route; response validators still check
-- the original strict advice/proposal payload after removing this metadata.
function Protocol.routeIndex(info: any, index: any): boolean
    return Protocol.validProvider(info) and info.kind == "router"
        and type(index) == "number" and index % 1 == 0
        and index >= 1 and index <= #info.routes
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
