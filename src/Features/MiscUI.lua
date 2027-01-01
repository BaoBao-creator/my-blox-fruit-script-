-- Misc tab adapter: local loader actions only.

return function(Context)
    local Window = assert(Context.Window, "MiscUI requires the shared Window.")
    local ReloadScript = assert(Context.ReloadScript, "MiscUI requires ReloadScript.")
    local CloseScript = assert(Context.CloseScript, "MiscUI requires CloseScript.")

    local tab = Window:CreateTab({ Name = "Misc" })
    local scriptSection = tab:CreateSection({ Name = "Script" })

    local reloadButton = scriptSection:Button({
        Name = "Reload",
        Callback = function()
            if not ReloadScript() then
                warn("[UI] Reload is already in progress.")
            end
        end,
    })

    local closeButton = scriptSection:Button({
        Name = "Close",
        Callback = function()
            CloseScript()
        end,
    })

    return {
        Tab = tab,
        ScriptSection = scriptSection,
        ReloadButton = reloadButton,
        CloseButton = closeButton,
    }
end
