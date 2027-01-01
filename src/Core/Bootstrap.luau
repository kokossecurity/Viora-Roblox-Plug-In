--!strict
local Config = require(script.Parent.Config)
local Logger = require(script.Parent.Logger)
local DockController = require(script.Parent.Parent.Studio.DockController)
local Bootstrap = {}
local initialized = false

function Bootstrap.start(studioPlugin: Plugin)
    assert(studioPlugin ~= nil, "Viora must run as a Roblox Studio plugin")
    if initialized then
        return
    end
    initialized = true
    local ok, err = pcall(DockController.start, studioPlugin)
    if not ok then
        initialized = false
        Logger.warn("Unable to initialize the Studio panel: " .. tostring(err))
        return
    end
    Logger.info(string.format("%s %s loaded", Config.Name, Config.Version))
end

return table.freeze(Bootstrap)
