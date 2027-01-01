--!strict
-- Pure validation; Roblox datatypes are constructed only by the mutation layer.
local Rules = {}

local kinds: { [string]: string } = table.freeze({
    Name = "name",
    Text = "text",
    Visible = "boolean",
    Enabled = "boolean",
    BackgroundTransparency = "fraction",
    TextTransparency = "fraction",
    TextSize = "textSize",
    BackgroundColor3 = "color",
    TextColor3 = "color",
    Position = "position",
    Size = "size",
})

local function number(raw: string): number?
    local value = tonumber(raw)
    if value == nil or value ~= value or math.abs(value) == math.huge then
        return nil
    end
    return value
end

function Rules.kind(property: string): string?
    return kinds[property]
end

function Rules.parse(property: string, raw: string): (boolean, any)
    local kind = kinds[property]
    if not kind then
        return false, "Unsupported property."
    end
    if kind == "name" then
        if #raw == 0 or #raw > 100 or not string.find(raw, "%S") or string.find(raw, "%c") then
            return false, "Enter a nonblank name of 1–100 bytes without control characters."
        end
        return true, raw
    elseif kind == "text" then
        if #raw > 2000 then
            return false, "Text is limited to 2,000 bytes."
        end
        return true, raw
    elseif kind == "boolean" then
        local value = string.lower(string.match(raw, "^%s*(.-)%s*$") or "")
        if value == "true" then return true, true end
        if value == "false" then return true, false end
        return false, "Enter true or false."
    elseif kind == "fraction" or kind == "textSize" then
        local value = number(raw)
        local min = if kind == "fraction" then 0 else 1
        local max = if kind == "fraction" then 1 else 100
        if not value or value < min or value > max then
            return false, string.format("Enter a finite number from %d to %d.", min, max)
        end
        return true, value
    elseif kind == "color" then
        local hex = string.match(raw, "^%s*#?(%x%x%x%x%x%x)%s*$")
        if not hex then
            return false, "Enter a six-digit RGB hex color, e.g. #A080FF."
        end
        return true, {
            tonumber(string.sub(hex, 1, 2), 16),
            tonumber(string.sub(hex, 3, 4), 16),
            tonumber(string.sub(hex, 5, 6), 16),
        }
    elseif kind == "position" or kind == "size" then
        local parts = string.split(raw, ",")
        if #parts ~= 4 then
            return false, "Enter xScale, xOffset, yScale, yOffset."
        end
        local values: { number } = {}
        for index, part in parts do
            local value = number(part)
            local isOffset = index % 2 == 0
            local limit = if isOffset then 100000 else 10
            if not value or math.abs(value) > limit or (isOffset and value % 1 ~= 0) then
                return false, "Scales must be within ±10; offsets must be integers within ±100000."
            end
            table.insert(values, value)
        end
        return true, values
    end
    return false, "Unsupported property."
end

return table.freeze(Rules)
