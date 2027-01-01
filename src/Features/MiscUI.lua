-- Misc tab adapter. Only root script lifecycle controls live here.

return function(Context)
    local Window = assert(Context.Window, "MiscUI requires the shared Window.")
    local Lifecycle = assert(Context.Lifecycle, "MiscUI requires the lifecycle API.")

    local tab = Window:CreateTab({ Name = "Misc" })
    local scriptSection = tab:CreateSection({ Name = "Script" })

    local reloadButton = scriptSection:Button({
        Name = "Reload",
        Callback = function()
            if not Lifecycle.Reload() then
                warn("[UI] Reload is already in progress.")
            end
        end,
    })

    local closeButton = scriptSection:Button({
        Name = "Close",
        Callback = function()
            Lifecycle.Close()
        end,
    })

    return {
        Tab = tab,
        ScriptSection = scriptSection,
        ReloadButton = reloadButton,
        CloseButton = closeButton,
    }
end
