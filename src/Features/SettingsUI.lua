-- Setting tab adapter. Feature behavior stays in its controller.

return function(Context)
    local Window = assert(Context.Window, "SettingsUI requires the shared Window.")
    local FastAttack = assert(Context.FastAttack, "SettingsUI requires FastAttack.")

    local tab = Window:CreateTab({ Name = "Setting" })
    local farmSection = tab:CreateSection({ Name = "Farm Setting" })

    local fastAttackToggle = farmSection:Toggle({
        Name = "Fast Attack",
        Default = FastAttack:IsEnabled(),
        Callback = function(enabled)
            if not FastAttack:SetEnabled(enabled) then
                warn("[UI] Fast Attack could not change state.")
            end
        end,
    })

    return {
        Tab = tab,
        FarmSection = farmSection,
        FastAttackToggle = fastAttackToggle,
    }
end
