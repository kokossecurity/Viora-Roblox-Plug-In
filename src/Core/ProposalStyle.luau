--!strict
-- Shared component mapping for reviewed v2 data. The caller validates first.
local Style = {}

function Style.apply(node: any, item: any, new: (string) -> any, api: any)
    local style = node.style
    if not style then return end
    if style.corner ~= nil then
        local corner = new("UICorner")
        corner.CornerRadius = api.udim(style.corner / 1000)
        corner.Parent = item
    end
    if style.stroke then
        local stroke = new("UIStroke")
        stroke.ApplyStrokeMode = api.border
        stroke.Color = api.color(style.stroke.color)
        stroke.Thickness = style.stroke.thickness
        stroke.Transparency = style.stroke.transparency / 100
        stroke.Parent = item
    end
    if style.gradient then
        local gradient = new("UIGradient")
        gradient.Color = api.sequence(api.color(style.gradient.start), api.color(style.gradient["end"]))
        gradient.Rotation = style.gradient.rotation
        gradient.Parent = item
    end
    if style.padding then
        local padding = new("UIPadding")
        padding.PaddingLeft = api.udim(style.padding.left / 1000)
        padding.PaddingRight = api.udim(style.padding.right / 1000)
        padding.PaddingTop = api.udim(style.padding.top / 1000)
        padding.PaddingBottom = api.udim(style.padding.bottom / 1000)
        padding.Parent = item
    end
    if style.layout then
        local layout = new("UIListLayout")
        local vertical = style.layout.direction == "vertical"
        layout.FillDirection = if vertical then api.vertical else api.horizontal
        layout.SortOrder = api.layoutOrder
        layout.Padding = api.udim(style.layout.gap / 1000)
        layout.HorizontalAlignment = api.alignX[if vertical then style.layout.align else "start"]
        layout.VerticalAlignment = api.alignY[if vertical then "start" else style.layout.align]
        layout.Parent = item
    end
end

function Style.describe(node: any): string
    local s = node.style
    if not s then return "" end
    local lines = {}
    if s.corner ~= nil then table.insert(lines, string.format("Corner radius: %d / 1000", s.corner)) end
    if s.stroke then table.insert(lines, string.format("Stroke: %s · %d px · %d%% transparent", s.stroke.color, s.stroke.thickness, s.stroke.transparency)) end
    if s.gradient then table.insert(lines, string.format("Gradient: %s to %s · %d°", s.gradient.start, s.gradient["end"], s.gradient.rotation)) end
    if s.padding then table.insert(lines, string.format("Padding L/R/T/B: %d/%d/%d/%d / 1000", s.padding.left, s.padding.right, s.padding.top, s.padding.bottom)) end
    if s.layout then table.insert(lines, string.format("Layout: %s · gap %d / 1000 · align %s", s.layout.direction, s.layout.gap, s.layout.align)) end
    return "\n" .. table.concat(lines, "\n")
end

return table.freeze(Style)
