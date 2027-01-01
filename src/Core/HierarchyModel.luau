--!strict
-- Read-only snapshot of authored UI. No Studio services or mutations.
local HierarchyModel = {}

export type Row = {
    Instance: Instance,
    Name: string,
    ClassName: string,
    Depth: number,
}
export type Snapshot = { Rows: { Row }, Truncated: boolean }

local function isInspectable(instance: Instance): boolean
    return instance:IsA("LayerCollector")
        or instance:IsA("GuiObject")
        or instance:IsA("UIComponent")
        or instance:IsA("Folder")
end

function HierarchyModel.scan(root: Instance, maxRows: number, maxDepth: number): Snapshot
    assert(maxRows >= 1 and maxDepth >= 0, "Invalid hierarchy limits")
    local rows: { Row } = {}
    local truncated = false

    local function visit(parent: Instance, depth: number)
        local children = parent:GetChildren()
        table.sort(children, function(a, b)
            if a.Name == b.Name then
                return a.ClassName < b.ClassName
            end
            return a.Name < b.Name
        end)
        for _, child in children do
            if isInspectable(child) then
                if #rows >= maxRows or depth > maxDepth then
                    truncated = true
                    return
                end
                table.insert(rows, {
                    Instance = child,
                    Name = child.Name,
                    ClassName = child.ClassName,
                    Depth = depth,
                })
                visit(child, depth + 1)
                if #rows >= maxRows and truncated then
                    return
                end
            end
        end
    end

    visit(root, 0)
    return { Rows = rows, Truncated = truncated }
end

return table.freeze(HierarchyModel)
