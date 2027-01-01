--!strict
local Config = require(script.Parent.Parent.Core.Config)
local Panel = require(script.Parent.Parent.UI.Panel)
local HierarchyController = require(script.Parent.HierarchyController)
local EditorController = require(script.Parent.EditorController)
local BridgeController = require(script.Parent.BridgeController)
local DockController = {}

function DockController.start(studioPlugin: Plugin)
    local connections: { RBXScriptConnection } = {}
    local widget: DockWidgetPluginGui? = nil
    local toolbar: PluginToolbar? = nil
    local disposed = false
    local stopInspection: (() -> ())? = nil
    local stopEditor: (() -> ())? = nil
    local stopBridge: (() -> ())? = nil

    local function track(connection: RBXScriptConnection)
        table.insert(connections, connection)
    end

    local function dispose()
        if disposed then
            return
        end
        disposed = true
        if stopBridge then
            stopBridge()
            stopBridge = nil
        end
        if stopEditor then
            stopEditor()
            stopEditor = nil
        end
        if stopInspection then
            stopInspection()
            stopInspection = nil
        end
        for _, connection in connections do
            connection:Disconnect()
        end
        table.clear(connections)
        if widget then
            widget:Destroy()
            widget = nil
        end
        if toolbar then
            toolbar:Destroy()
            toolbar = nil
        end
    end

    -- Register before asynchronous creation can yield.
    track(studioPlugin.Unloading:Connect(dispose))
    local ok, err = pcall(function()
        local info = DockWidgetPluginGuiInfo.new(
            Enum.InitialDockState.Right,
            false, -- Closed on first installation.
            false, -- Restore Studio's previous state if available.
            Config.DefaultWidth, Config.DefaultHeight,
            Config.MinWidth, Config.MinHeight
        )
        local createdWidget = studioPlugin:CreateDockWidgetPluginGuiAsync(Config.WidgetId, info)
        if disposed then
            createdWidget:Destroy()
            return
        end
        widget = createdWidget
        createdWidget.Title = Config.Name
        createdWidget.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

        local createdToolbar = studioPlugin:CreateToolbar(Config.Name)
        toolbar = createdToolbar
        local button = createdToolbar:CreateButton(
            Config.ToolbarButtonId, "Open or close Viora", "", Config.Name
        )
        button.ClickableWhenViewportHidden = true

        local function setVisible(visible: boolean)
            if not disposed then
                createdWidget.Enabled = visible
            end
        end

        local function syncButton()
            if not disposed then
                button:SetActive(createdWidget.Enabled)
            end
        end

        local view = Panel.mount(createdWidget)
        stopInspection = HierarchyController.attach(createdWidget, view.Hierarchy)
        stopEditor = EditorController.attach(createdWidget, view.Editor)
        stopBridge = BridgeController.attach(createdWidget, view.Bridge)
        track(view.CloseButton.Activated:Connect(function()
            setVisible(false)
        end))
        track(button.Click:Connect(function()
            setVisible(not createdWidget.Enabled)
        end))
        track(createdWidget:GetPropertyChangedSignal("Enabled"):Connect(syncButton))
        createdWidget:BindToClose(function()
            setVisible(false)
        end)
        syncButton()
    end)
    if not ok then
        dispose()
        error(err, 0)
    end
end

return table.freeze(DockController)
