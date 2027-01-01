--!strict
-- Dependency-injected recording wrapper so failure paths can be exercised
-- outside Studio. No changes are attempted if recording cannot begin.
local HistoryTransaction = {}

function HistoryTransaction.run(history: any, label: string, operation: () -> any, commit: any, cancel: any): (boolean, any)
    local began, identifier = pcall(function()
        return history:TryBeginRecording("Viora.GuiEdit", label)
    end)
    if not began or not identifier then
        return false, "Studio history is unavailable; no edit was made."
    end

    local ok, result = pcall(operation)
    if ok then
        local committed, commitError = pcall(function()
            history:FinishRecording(identifier, commit)
        end)
        if committed then
            return true, result
        end
        result = commitError
    end

    local cancelled, cancelError = pcall(function()
        history:FinishRecording(identifier, cancel)
    end)
    if not cancelled then
        return false, "History cancellation failed; review the place in Studio: " .. tostring(cancelError)
    end
    return false, "Edit cancelled: " .. tostring(result)
end

return table.freeze(HistoryTransaction)
