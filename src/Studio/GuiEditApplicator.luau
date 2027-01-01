--!strict
local Edit = require(script.Parent.Parent.Core.GuiEditPlan)
local History = require(script.Parent.Parent.Core.HistoryTransaction)
local Mutator = require(script.Parent.GuiMutator)
local Applicator = {}
local Selection = game:GetService("Selection")
local RunService = game:GetService("RunService")

local function encode(key: string, value: any): any
    if key == "BackgroundColor3" or key == "TextColor3" then return "#" .. string.upper(value:ToHex()) end
    if key == "BackgroundTransparency" or key == "TextTransparency" then return math.round(value * 1000) end
    if key == "TextSize" then return math.round(value) end
    if key == "Position" or key == "Size" then
        return {xs = math.round(value.X.Scale * 1000), xo = value.X.Offset,
            ys = math.round(value.Y.Scale * 1000), yo = value.Y.Offset}
    end
    return value
end

local function decode(key: string, value: any): any
    if key == "BackgroundColor3" or key == "TextColor3" then
        return Color3.fromRGB(tonumber(string.sub(value, 2, 3), 16) or 0,
            tonumber(string.sub(value, 4, 5), 16) or 0, tonumber(string.sub(value, 6, 7), 16) or 0)
    end
    if key == "BackgroundTransparency" or key == "TextTransparency" then return value / 1000 end
    if key == "Position" or key == "Size" then return UDim2.new(value.xs / 1000, value.xo, value.ys / 1000, value.yo) end
    return value
end

local function chain(target: Instance, root: Instance): {Instance}
    local result = {}
    local parent = target.Parent
    while parent and parent ~= root do
        table.insert(result, parent)
        parent = parent.Parent
    end
    return result
end

function Applicator.capture(): (any, string?)
    if not RunService:IsEdit() then return nil, "Stop the playtest first." end
    local selected = Selection:Get()
    local root = game:GetService("StarterGui")
    local target = selected[1]
    if #selected ~= 1 or not target or not Mutator.inScope(root, target) then
        return nil, "Select exactly one Frame, TextLabel or TextButton in StarterGui."
    end
    local keys = Edit.keys(target.ClassName)
    if #keys == 0 then return nil, "Select a Frame, TextLabel or TextButton." end
    if target.ClassName ~= "Frame" and (target :: any).RichText then
        return nil, "RichText objects are not supported by AI editing."
    end
    local values, raw = {}, {}
    for _, key in keys do
        raw[key] = (target :: any)[key]
        values[key] = encode(key, raw[key])
    end
    local wire = {class = target.ClassName, values = values}
    if not Edit.validTarget(wire) then return nil, "Selected properties exceed the supported edit bounds." end
    return {target = target, root = root, name = target.Name, ancestors = chain(target, root),
        raw = raw, wire = wire}, nil
end

local function inPlace(capture: any): boolean
    local target, root = capture.target, capture.root
    if root ~= game:GetService("StarterGui") or not Mutator.inScope(root, target)
        or target.Name ~= capture.name or target.ClassName ~= capture.wire.class then return false end
    local ancestors = chain(target, root)
    if #ancestors ~= #capture.ancestors then return false end
    for i, ancestor in ancestors do if ancestor ~= capture.ancestors[i] then return false end end
    return true
end

function Applicator.current(capture: any): boolean
    if not RunService:IsEdit() or not inPlace(capture) then return false end
    local selected = Selection:Get()
    if #selected ~= 1 or selected[1] ~= capture.target then return false end
    local target = capture.target
    if target.ClassName ~= "Frame" and (target :: any).RichText then return false end
    for key, value in capture.raw do if (target :: any)[key] ~= value then return false end end
    return true
end

function Applicator.apply(plan: any, capture: any, approved: boolean): (boolean, string)
    return Edit.apply(plan, capture, approved, {
        current = Applicator.current,
        record = function(label: string, operation: () -> any)
            return History.run(game:GetService("ChangeHistoryService"), label, operation,
                Enum.FinishRecordingOperation.Commit, Enum.FinishRecordingOperation.Cancel)
        end,
        write = function(current: any, key: string, value: any)
            if not inPlace(current) then error("Selected GUI moved.", 0) end
            (current.target :: any)[key] = decode(key, value)
        end,
        restore = function(current: any, key: string)
            if not inPlace(current) then error("Selected GUI moved during rollback.", 0) end
            (current.target :: any)[key] = current.raw[key]
        end,
    })
end

return table.freeze(Applicator)
