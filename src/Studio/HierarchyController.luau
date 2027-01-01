--!strict
local Config = require(script.Parent.Parent.Core.Config)
local HierarchyModel = require(script.Parent.Parent.Core.HierarchyModel)
local HierarchyView = require(script.Parent.Parent.UI.HierarchyView)
local HierarchyController = {}

function HierarchyController.attach(widget: DockWidgetPluginGui, view: HierarchyView.View): () -> ()
    local root = game:GetService("StarterGui")
    local selection = game:GetService("Selection")
    local connections: { RBXScriptConnection } = {}
    local nodeConnections: { RBXScriptConnection } = {}
    local disposed = false
    local queued = false
    local generation = 0

    local function disconnectAll(items: { RBXScriptConnection })
        for _, connection in items do
            connection:Disconnect()
        end
        table.clear(items)
    end

    local function dispose()
        if disposed then
            return
        end
        disposed = true
        generation += 1
        disconnectAll(connections)
        disconnectAll(nodeConnections)
    end

    local function syncSelection()
        if not disposed and widget.Enabled then
            view.UpdateSelection(selection:Get())
        end
    end

    local schedule: () -> ()
    local function refresh()
        if disposed or not widget.Enabled then
            return
        end
        disconnectAll(nodeConnections)
        local snapshot = HierarchyModel.scan(root, Config.MaxHierarchyRows, Config.MaxHierarchyDepth)
        view.Render(snapshot, function(target)
            if not disposed and widget.Enabled and target:IsDescendantOf(root) then
                selection:Set({ target })
                syncSelection()
            else
                schedule()
            end
        end)
        for _, row in snapshot.Rows do
            table.insert(nodeConnections, row.Instance:GetPropertyChangedSignal("Name"):Connect(schedule))
            table.insert(nodeConnections, row.Instance.AncestryChanged:Connect(schedule))
        end
        syncSelection()
    end

    schedule = function()
        if disposed or not widget.Enabled or queued then
            return
        end
        queued = true
        local ticket = generation
        -- Coalesce bursts and allow removal signals to finish before scanning.
        task.delay(0.1, function()
            if disposed or ticket ~= generation then
                return
            end
            queued = false
            refresh()
        end)
    end

    local ok, err = pcall(function()
        table.insert(connections, root.DescendantAdded:Connect(schedule))
        table.insert(connections, root.DescendantRemoving:Connect(schedule))
        table.insert(connections, selection.SelectionChanged:Connect(syncSelection))
        table.insert(connections, view.RefreshButton.Activated:Connect(schedule))
        table.insert(connections, widget:GetPropertyChangedSignal("Enabled"):Connect(function()
            generation += 1
            queued = false
            if widget.Enabled then
                refresh()
            else
                disconnectAll(nodeConnections)
            end
        end))
        if widget.Enabled then
            refresh()
        end
    end)
    if not ok then
        dispose()
        error(err, 0)
    end
    return dispose
end

return table.freeze(HierarchyController)
