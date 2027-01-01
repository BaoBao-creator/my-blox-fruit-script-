-- Misc tab: stat allocation, team selection, movement and script controls.

return function(Context)
    local Window = assert(Context.Window, "MiscUI requires the shared Window.")
    local State = assert(Context.State, "MiscUI requires the runtime State.")
    local Settings = assert(Context.Settings, "MiscUI requires Settings.")
    local Config = assert(Context.Config, "MiscUI requires Config.")
    local TeamSelection = assert(Context.TeamSelection, "MiscUI requires TeamSelection.")
    local ReloadScript = assert(Context.ReloadScript, "MiscUI requires ReloadScript.")

    local tab = Window:CreateTab({ Name = "Misc" })

    local statSection = tab:CreateSection({ Name = "Stat" })

    local teamSection = tab:CreateSection({ Name = "Team Selection" })
    local preferredTeamDropdown = teamSection:Dropdown({
        Name = "Preferred Team",
        Options = { "Marines", "Pirates" },
        Default = Settings.Values.AutoSelectTeam or "Marines",
        Callback = function(team)
            TeamSelection:SetPreferredTeam(team)
        end,
    })
    local autoSelectTeamToggle = teamSection:Toggle({
        Name = "Auto Select Team",
        Default = Settings.Values.AutoSelectTeamEnabled == true,
        Callback = function(enabled)
            TeamSelection:SetEnabled(enabled)
        end,
    })
    local joinMarinesButton = teamSection:Button({
        Name = "Join Marines",
        Callback = function()
            TeamSelection:SelectTeam("Marines")
        end,
    })
    local joinPiratesButton = teamSection:Button({
        Name = "Join Pirates",
        Callback = function()
            TeamSelection:SelectTeam("Pirates")
        end,
    })

    local movementSection = tab:CreateSection({ Name = "Movement" })
    local walkOnWaterToggle = movementSection:Toggle({
        Name = "Walk on Water",
        Default = Config.WalkOnWaterEnabled == true,
        Callback = function(enabled)
            Config.WalkOnWaterEnabled = enabled == true
            Settings:SetWalkOnWaterEnabled(enabled)
        end,
    })
    local noclipToggle = movementSection:Toggle({
        Name = "Noclip",
        Default = Config.NoclipEnabled == true,
        Callback = function(enabled)
            Config.NoclipEnabled = enabled == true
            Settings:SetNoclipEnabled(enabled)
        end,
    })
    local noclipInfoLabel = movementSection:Label({
        Text = "Auto Farm also enables Noclip while running.",
    })

    local scriptSection = tab:CreateSection({ Name = "Script" })
    local autoLoadScriptToggle = scriptSection:Toggle({
        Name = "Auto Load Script",
        Default = Settings.Values.AutoLoadAfterTeleport == true,
        Callback = function(enabled)
            Settings:SetAutoLoadAfterTeleport(enabled)
            if type(Context.SetAutoLoadAfterTeleport) == "function" then
                Context.SetAutoLoadAfterTeleport(enabled)
            end
        end,
    })
    local reloadButton = scriptSection:Button({
        Name = "Reload Script",
        Callback = function()
            ReloadScript()
        end,
    })
    local closeButton = scriptSection:Button({
        Name = "Close Script",
        Callback = function()
            if type(State.Shutdown) == "function" then
                State:Shutdown("close")
            end
        end,
    })

    return {
        Tab = tab,
        StatSection = statSection,
        TeamSection = teamSection,
        PreferredTeamDropdown = preferredTeamDropdown,
        AutoSelectTeamToggle = autoSelectTeamToggle,
        JoinMarinesButton = joinMarinesButton,
        JoinPiratesButton = joinPiratesButton,
        MovementSection = movementSection,
        WalkOnWaterToggle = walkOnWaterToggle,
        NoclipToggle = noclipToggle,
        NoclipInfoLabel = noclipInfoLabel,
        ScriptSection = scriptSection,
        AutoLoadScriptToggle = autoLoadScriptToggle,
        ReloadButton = reloadButton,
        CloseButton = closeButton,
    }
end
