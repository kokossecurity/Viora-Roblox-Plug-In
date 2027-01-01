--!strict
local Validator = require(script.Parent.Parent.Core.ProposalValidator)
local Generation = require(script.Parent.Parent.Core.ProposalGeneration)
local History = require(script.Parent.Parent.Core.HistoryTransaction)
local Style = require(script.Parent.Parent.Core.ProposalStyle)
local StyleAdapter = require(script.Parent.Parent.UI.ProposalStyleAdapter)
local Applicator = {}

local function rgb(hex: string): Color3
    return Color3.fromRGB(tonumber(string.sub(hex, 2, 3), 16) or 0,
        tonumber(string.sub(hex, 4, 5), 16) or 0, tonumber(string.sub(hex, 6, 7), 16) or 0)
end

function Applicator.apply(value: any, approved: boolean): (boolean, any)
    return Generation.apply(value, approved, {
        validate = Validator.validate,
        isEdit = function() return game:GetService("RunService"):IsEdit() end,
        root = function() return game:GetService("StarterGui") end,
        record = function(label: string, operation: () -> any)
            return History.run(game:GetService("ChangeHistoryService"), label, operation,
                Enum.FinishRecordingOperation.Commit, Enum.FinishRecordingOperation.Cancel)
        end,
        new = function(class: string) return Instance.new(class) end,
        color = rgb,
        scale = UDim2.fromScale,
        sibling = Enum.ZIndexBehavior.Sibling,
        font = Enum.Font.Gotham,
        decorate = function(node: any, item: any, new: (string) -> any)
            Style.apply(node, item, new, StyleAdapter)
        end,
    })
end

return table.freeze(Applicator)
