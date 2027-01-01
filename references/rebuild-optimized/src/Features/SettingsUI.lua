-- Settings-tab adapters for independent feature controls.
return function(Context)
    local SettingsTab = assert(Context.SettingsTab, "SettingsUI requires the shared Settings Tab.")
    local Settings = assert(Context.Settings, "SettingsUI requires Settings.")
    local Config = assert(Context.Config, "SettingsUI requires Config.")
    local Bring = assert(Context.Bring, "SettingsUI requires the Bring controller.")
    local State = assert(Context.State, "SettingsUI requires the runtime State.")

    local FarmSection = SettingsTab:CreateSection({ Name = "Farm Setting" })
    local farmWeaponDropdown = FarmSection:Dropdown({
        Name = "Farm Weapon",
        Options = { "Melee", "Sword", "Blox Fruit", "Gun" },
        Default = Settings.Values.FarmWeapon or "Melee",
        Callback = function(category)
            Config.FarmWeapon = category
            Settings:SetFarmWeapon(category)
        end,
    })
    local fastAttackToggle = FarmSection:Toggle({
        Name = "Fast Attack",
        Default = Settings.Values.FastAttackEnabled == true,
        Callback = function(enabled)
            Settings:SetFastAttackEnabled(enabled)
            if type(State.RefreshFarmFastAttack) == "function" then
                State.RefreshFarmFastAttack()
            end
        end,
    })
    local bringToggle = FarmSection:Toggle({
        Name = "Bring",
        Default = Settings.Values.BringEnabled == true,
        Callback = function(enabled) Bring:SetEnabled(enabled) end,
    })
    local bringOnlySelectedToggle = FarmSection:Toggle({
        Name = "Bring Only Selected Mob",
        Default = Settings.Values.BringOnlySelectedMobs == true,
        Callback = function(enabled) Bring:SetOnlySelectedMobs(enabled) end,
    })
    local lockMobToggle = FarmSection:Toggle({
        Name = "Lock Mob",
        Default = Settings.Values.LockMobEnabled == true,
        Callback = function(enabled) Bring:SetLockEnabled(enabled) end,
    })
    local autoHakiToggle = FarmSection:Toggle({
        Name = "Auto Haki",
        Default = Config.AutoHakiEnabled == true,
        Callback = function(enabled)
            Config.AutoHakiEnabled = enabled == true
            Settings:SetAutoHakiEnabled(enabled)
        end,
    })

    local TweenSection = SettingsTab:CreateSection({ Name = "Tween" })
    local paidRoutesToggle = TweenSection:Toggle({
        Name = "Allow Paid Submarine Route",
        Default = Settings.Values.AllowPaidSubmarineTravel == true,
        Callback = function(enabled)
            Config.AllowPaidSubmarineTravel = enabled
            Settings:SetAllowPaidSubmarineTravel(enabled)
        end,
    })

    return {
        Tab = SettingsTab,
        FarmSection = FarmSection,
        FarmWeaponDropdown = farmWeaponDropdown,
        FastAttackToggle = fastAttackToggle,
        BringToggle = bringToggle,
        BringOnlySelectedToggle = bringOnlySelectedToggle,
        LockMobToggle = lockMobToggle,
        AutoHakiToggle = autoHakiToggle,
        TweenSection = TweenSection,
        PaidRoutesToggle = paidRoutesToggle,
    }
end
