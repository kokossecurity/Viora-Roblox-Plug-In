--!strict
local Mutator = require(script.Parent.GuiMutator)
local EditorView = require(script.Parent.Parent.UI.EditorView)
local Controller = {}

function Controller.attach(widget: DockWidgetPluginGui, view: EditorView.View): () -> ()
    local root = game:GetService("StarterGui")
    local selection = game:GetService("Selection")
    local history = game:GetService("ChangeHistoryService")
    local connections: { RBXScriptConnection } = {}
    local disposed = false
    local selected: Instance? = nil
    local parent: Instance? = nil
    local classes: { string } = {}
    local properties: { string } = {}
    local classIndex = 1
    local propertyIndex = 1
    local pending: Mutator.DeletePlan? = nil

    local function track(connection: RBXScriptConnection)
        table.insert(connections, connection)
    end

    local function cancelDelete()
        pending = nil
        view.SetConfirmation(nil)
    end

    local function dispose()
        if disposed then return end
        disposed = true
        pending = nil
        for _, connection in connections do connection:Disconnect() end
        table.clear(connections)
    end

    local function displayClass()
        local class = classes[classIndex]
        view.ClassButton.Text = if class then "Class: " .. class .. "  ›" else "No compatible class"
        view.ClassButton.Active = class ~= nil
        view.CreateButton.Active = class ~= nil
    end

    local function displayProperty()
        local property = properties[propertyIndex]
        view.PropertyButton.Text = if property then "Property: " .. property .. "  ›" else "No editable property"
        view.PropertyButton.Active = property ~= nil
        view.ApplyButton.Active = property ~= nil
        view.Value.TextEditable = property ~= nil
        local target = selected
        view.Value.Text = if target and property then Mutator.read(target, property) else ""
    end

    local function sync()
        cancelDelete()
        selected = nil
        parent = nil
        table.clear(classes)
        table.clear(properties)
        classIndex = 1
        propertyIndex = 1
        local items = selection:Get()
        if #items == 0 or (#items == 1 and items[1] == root) then
            parent = root
            view.SetTarget("Parent: StarterGui")
        elseif #items == 1 and Mutator.inScope(root, items[1]) then
            selected = items[1]
            parent = items[1]
            properties = Mutator.properties(items[1])
            view.SetTarget(items[1].Name .. " · " .. items[1].ClassName)
        else
            view.SetTarget("Select one supported GUI instance in StarterGui.")
        end
        if parent then
            for _, class in Mutator.Classes do
                if Mutator.canCreate(root, parent, class) then
                    table.insert(classes, class)
                end
            end
        end
        displayClass()
        displayProperty()
        view.DeleteButton.Active = selected ~= nil
    end

    local function validSelection(): boolean
        if disposed or not widget.Enabled then return false end
        local items = selection:Get()
        local same = if selected then #items == 1 and items[1] == selected and Mutator.inScope(root, selected)
            else parent == root and (#items == 0 or (#items == 1 and items[1] == root))
        if not same then
            sync()
            view.SetStatus("Selection changed. Choose an action again.", false)
        end
        return same
    end

    local ok, err = pcall(function()
        track(selection.SelectionChanged:Connect(function()
            if widget.Enabled and not disposed then sync() end
        end))
        track(widget:GetPropertyChangedSignal("Enabled"):Connect(function()
            if disposed then return end
            if widget.Enabled then sync() else cancelDelete() end
        end))
        track(history.OnUndo:Connect(function()
            if widget.Enabled and not disposed then sync() end
        end))
        track(history.OnRedo:Connect(function()
            if widget.Enabled and not disposed then sync() end
        end))
        track(view.ClassButton.Activated:Connect(function()
            if not validSelection() or #classes == 0 then return end
            classIndex = classIndex % #classes + 1
            cancelDelete()
            displayClass()
        end))
        track(view.PropertyButton.Activated:Connect(function()
            if not validSelection() or #properties == 0 then return end
            propertyIndex = propertyIndex % #properties + 1
            cancelDelete()
            displayProperty()
        end))
        track(view.CreateButton.Activated:Connect(function()
            if not validSelection() then return end
            cancelDelete()
            local destination, class = parent, classes[classIndex]
            if not destination or not class then return end
            local success, result = Mutator.create(root, destination, class)
            if success then
                selection:Set({ result })
                sync()
                view.SetStatus("Created " .. class .. ".", true)
            else
                view.SetStatus(tostring(result), false)
            end
        end))
        track(view.ApplyButton.Activated:Connect(function()
            if not validSelection() then return end
            cancelDelete()
            local target, property = selected, properties[propertyIndex]
            if not target or not property then return end
            local success, result = Mutator.edit(root, target, property, view.Value.Text)
            if success then
                view.SetTarget(target.Name .. " · " .. target.ClassName)
                displayProperty()
            end
            view.SetStatus(tostring(result), success)
        end))
        track(view.DeleteButton.Activated:Connect(function()
            if not validSelection() or not selected then return end
            cancelDelete()
            local plan, reason = Mutator.planDelete(root, selected)
            if not plan then
                view.SetStatus(reason or "Cannot delete selection.", false)
                return
            end
            pending = plan
            view.SetConfirmation(string.format("Delete %s (%s) and %d descendants? This is undoable using Studio history.",
                plan.Name, plan.Target.ClassName, plan.Count))
        end))
        track(view.CancelButton.Activated:Connect(cancelDelete))
        track(view.ConfirmButton.Activated:Connect(function()
            if not validSelection() then return end
            local plan = pending
            cancelDelete()
            if not plan or plan.Target ~= selected then return end
            local success, result = Mutator.delete(root, plan)
            if success then
                selection:Set({})
                sync()
            end
            view.SetStatus(tostring(result), success)
        end))
        if widget.Enabled then sync() end
    end)
    if not ok then
        dispose()
        error(err, 0)
    end
    return dispose
end

return table.freeze(Controller)
