--!strict
-- Roblox value constructors shared by preview and authored generation.
local function rgb(hex: string): Color3
    return Color3.fromRGB(tonumber(string.sub(hex, 2, 3), 16) or 0,
        tonumber(string.sub(hex, 4, 5), 16) or 0, tonumber(string.sub(hex, 6, 7), 16) or 0)
end

return table.freeze({
    color = rgb,
    udim = function(scale: number): UDim return UDim.new(scale, 0) end,
    sequence = function(first: Color3, last: Color3): ColorSequence return ColorSequence.new(first, last) end,
    border = Enum.ApplyStrokeMode.Border,
    vertical = Enum.FillDirection.Vertical,
    horizontal = Enum.FillDirection.Horizontal,
    layoutOrder = Enum.SortOrder.LayoutOrder,
    alignX = table.freeze({start = Enum.HorizontalAlignment.Left, center = Enum.HorizontalAlignment.Center, ["end"] = Enum.HorizontalAlignment.Right}),
    alignY = table.freeze({start = Enum.VerticalAlignment.Top, center = Enum.VerticalAlignment.Center, ["end"] = Enum.VerticalAlignment.Bottom}),
})
