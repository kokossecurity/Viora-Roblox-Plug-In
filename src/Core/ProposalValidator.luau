--!strict
-- Pure validation of the versioned proposal format. No Studio dependencies.
local Proposal = {}

local baseKeys: { [string]: boolean } = table.freeze({
    parent = true, class = true, name = true, x = true, y = true, w = true, h = true,
    background = true, transparency = true,
})
local textKeys: { [string]: boolean } = table.freeze({ text = true, textColor = true, textSize = true })

local function integer(value: any, low: number, high: number): boolean
    return type(value) == "number" and value >= low and value <= high and value % 1 == 0
end

local function boundedText(value: any, maxBytes: number, nonblank: boolean): boolean
    if type(value) ~= "string" or #value > maxBytes or string.find(value, "%c") then return false end
    local ok, length = pcall(utf8.len, value)
    return ok and length ~= nil and (not nonblank or string.find(value, "[^ ]") ~= nil)
end

local function color(value: any): boolean
    return type(value) == "string" and string.match(value, "^#%x%x%x%x%x%x$") ~= nil
end

local function exact(value: any, keys: {string}): boolean
    if type(value) ~= "table" then return false end
    for _, key in keys do
        if value[key] == nil then return false end
    end
    for key in value do
        if not table.find(keys, key) then return false end
    end
    return true
end

local function validStyle(style: any, class: string): boolean
    if type(style) ~= "table" or next(style) == nil then return false end
    for key, v in style do
        if key == "corner" then
            if not integer(v, 0, 500) then return false end
        elseif key == "stroke" then
            if not exact(v, {"color", "thickness", "transparency"}) or not color(v.color)
                or not integer(v.thickness, 1, 8) or not integer(v.transparency, 0, 100) then return false end
        elseif key == "gradient" then
            if not exact(v, {"start", "end", "rotation"}) or not color(v.start)
                or not color(v["end"]) or not integer(v.rotation, -180, 180) then return false end
        elseif key == "padding" then
            if not exact(v, {"left", "right", "top", "bottom"}) then return false end
            for _, n in v do if not integer(n, 0, 200) then return false end end
        elseif key == "layout" then
            if class ~= "Frame" or not exact(v, {"direction", "gap", "align"})
                or (v.direction ~= "vertical" and v.direction ~= "horizontal")
                or (v.align ~= "start" and v.align ~= "center" and v.align ~= "end")
                or not integer(v.gap, 0, 100) then return false end
        else
            return false
        end
    end
    return true
end

local function fitsLayouts(nodes: any): boolean
    for index, node in nodes do
        local style = node.style or {}
        local pad = style.padding or {}
        local horizontal = (pad.left or 0) + (pad.right or 0)
        local vertical = (pad.top or 0) + (pad.bottom or 0)
        local layout = style.layout
        local count, total = 0, 0
        for childIndex = index + 1, #nodes do
            local child = nodes[childIndex]
            if child.parent == index then
                if layout then
                    if child.x ~= 0 or child.y ~= 0 then return false end
                    count += 1
                    if layout.direction == "vertical" then
                        total += child.h
                        if child.w + horizontal > 1000 then return false end
                    else
                        total += child.w
                        if child.h + vertical > 1000 then return false end
                    end
                elseif child.x + child.w + horizontal > 1000 or child.y + child.h + vertical > 1000 then
                    return false
                end
            end
        end
        if layout then
            local inset = if layout.direction == "vertical" then vertical else horizontal
            if total + math.max(0, count - 1) * layout.gap + inset > 1000 then return false end
        end
    end
    return true
end

function Proposal.validate(value: any): boolean
    if type(value) ~= "table" or not integer(value.version, 1, 2)
        or not boundedText(value.summary, 240, true) or type(value.nodes) ~= "table" then
        return false
    end
    for key in value do
        if key ~= "version" and key ~= "summary" and key ~= "nodes" then return false end
    end
    local nodes = value.nodes
    local count = #nodes
    if count < 1 or count > 20 then return false end
    local seen = 0
    for key in nodes do
        if not integer(key, 1, count) then return false end
        seen += 1
    end
    if seen ~= count then return false end

    local depths: { number } = {}
    for index = 1, count do
        local node = nodes[index]
        if type(node) ~= "table" then return false end
        local class = node.class
        if class ~= "Frame" and class ~= "TextLabel" and class ~= "TextButton" then return false end
        local isText = class ~= "Frame"
        for key in node do
            if type(key) ~= "string" or (not baseKeys[key] and not (isText and textKeys[key]) and not (value.version == 2 and key == "style")) then return false end
        end
        if node.style ~= nil and not validStyle(node.style, class) then return false end
        local name = node.name
        if type(name) ~= "string" or #name > 48 or not string.match(name, "^[a-zA-Z0-9 _%-]+$")
            or not string.find(name, "[^ ]") then
            return false
        end
        local parent, x, y, w, h = node.parent, node.x, node.y, node.w, node.h
        if not integer(parent, 0, index - 1) or not integer(x, 0, 1000) or not integer(y, 0, 1000)
            or not integer(w, 1, 1000) or not integer(h, 1, 1000)
            or x + w > 1000 or y + h > 1000 then return false end
        local depth = 0
        if index == 1 then
            if class ~= "Frame" or parent ~= 0 or x ~= 0 or y ~= 0 or w ~= 1000 or h ~= 1000 then return false end
        else
            if parent == 0 or nodes[parent].class ~= "Frame" then return false end
            depth = depths[parent] + 1
        end
        if depth > 4 then return false end
        depths[index] = depth
        if not color(node.background) or not integer(node.transparency, 0, 100) then return false end
        if isText and (not boundedText(node.text, 200, false) or not color(node.textColor)
            or not integer(node.textSize, 10, 36)) then return false end
    end
    return fitsLayouts(nodes)
end

function Proposal.validResponse(value: any): boolean
    if type(value) ~= "table" or value.status ~= "done" or not Proposal.validate(value.proposal) then return false end
    for key in value do
        if key ~= "status" and key ~= "proposal" then return false end
    end
    return true
end

return table.freeze(Proposal)
