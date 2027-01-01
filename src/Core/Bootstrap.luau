--!strict

local Config = require(script.Parent.Config)
local Logger = require(script.Parent.Logger)

local Bootstrap = {}
local initialized = false

function Bootstrap.start(studioPlugin: Plugin)
    assert(studioPlugin ~= nil, "Viora must run as a Roblox Studio plugin")

    if initialized then
        return
    end

    initialized = true
    Logger.info(string.format("%s %s foundation loaded", Config.Name, Config.Version))

    -- The Studio dock widget and its lifecycle will be connected here.
    -- No UI instances, network requests, or edits to the current place yet.
end

return table.freeze(Bootstrap)
