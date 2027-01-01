--!strict

local Logger = {}

function Logger.info(message: string)
    print(string.format("[Viora] %s", message))
end

function Logger.warn(message: string)
    warn(string.format("[Viora] %s", message))
end

return table.freeze(Logger)
