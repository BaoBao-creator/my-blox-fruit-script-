-- Misc UI section and callback smoke test.
-- Uses fake Tab/Section hosts without starting gameplay workers.

local SOURCE = "https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/feature/full-script-optimization/src/Features/MiscUI.lua"
local chunk, compileError = loadstring(game:HttpGet(SOURCE .. "?test=" .. tostring(os.clock())))
assert(chunk, compileError)
local miscUIFactory = chunk()

local sections = {}
local controls = {}
local function createHost(name)
    local host = { Name = name }
    function host:Dropdown(options)
        local control = { Host = self.Name, Kind = "Dropdown", Options = options }
        controls[options.Name] = control
        return control
    end
    function host:Toggle(options)
        local control = { Host = self.Name, Kind = "Toggle", Options = options }
        controls[options.Name] = control
        return control
    end
    function host:Button(options)
        local control = { Host = self.Name, Kind = "Button", Options = options }
        controls[options.Name] = control
        return control
    end
    function host:Label(options)
        local control = { Host = self.Name, Kind = "Label", Options = options }
        controls[options.Text] = control
        return control
    end
    return host
end

local tab = createHost("Misc Tab")
function tab:CreateSection(options)
    sections[#sections + 1] = options.Name
    return createHost(options.Name)
end
local window = { CreateTab = function(_, options)
    assert(options.Name == "Misc")
    return tab
end }

local config = { WalkOnWaterEnabled = false, NoclipEnabled = false }
local settingsValues = {
    AutoSelectTeam = "Marines",
    AutoSelectTeamEnabled = true,
    WalkOnWaterEnabled = false,
    NoclipEnabled = false,
    AutoLoadAfterTeleport = true,
}
local settings = {
    Values = settingsValues,
    SetWalkOnWaterEnabled = function(_, value) settingsValues.WalkOnWaterEnabled = value end,
    SetNoclipEnabled = function(_, value) settingsValues.NoclipEnabled = value end,
    SetAutoLoadAfterTeleport = function(_, value) settingsValues.AutoLoadAfterTeleport = value end,
}
local teamCalls = {}
local team = {
    SetPreferredTeam = function(_, value) teamCalls.Preferred = value end,
    SetEnabled = function(_, value) teamCalls.Auto = value end,
    SelectTeam = function(_, value) teamCalls.Join = value end,
}
local shutdownCalls = 0
local reloadCalls = 0
local autoLoadCalls = {}

local result = miscUIFactory({
    Window = window,
    State = { Shutdown = function() shutdownCalls = shutdownCalls + 1 end },
    Settings = settings,
    Config = config,
    TeamSelection = team,
    ReloadScript = function() reloadCalls = reloadCalls + 1 end,
    SetAutoLoadAfterTeleport = function(enabled) autoLoadCalls[#autoLoadCalls + 1] = enabled end,
})

assert(table.concat(sections, ",") == "Stat,Team Selection,Movement,Script",
    "Misc should group its controls into Stat, Team Selection, Movement and Script sections.")
for _, name in ipairs({ "Preferred Team", "Auto Select Team", "Join Marines", "Join Pirates" }) do
    assert(controls[name].Host == "Team Selection", name .. " must belong to Team Selection.")
end
assert(controls["Walk on Water"].Host == "Movement", "Walk on Water must belong to Movement.")
assert(controls["Noclip"].Host == "Movement", "Noclip must belong to Movement.")
assert(controls["Auto Load Script"].Host == "Script", "Auto Load Script must belong to Script.")
assert(controls["Reload Script"].Host == "Script", "Reload Script must belong to Script.")
assert(controls["Close Script"].Host == "Script", "Close Script must belong to Script.")
assert(result.StatSection and result.TeamSection and result.MovementSection and result.ScriptSection,
    "Misc should expose its four Section handles.")
assert(result.AutoLoadScriptToggle == controls["Auto Load Script"],
    "Misc should expose the Auto Load Script toggle.")

controls["Preferred Team"].Options.Callback("Pirates")
controls["Auto Select Team"].Options.Callback(false)
controls["Join Marines"].Options.Callback()
controls["Join Pirates"].Options.Callback()
assert(teamCalls.Preferred == "Pirates" and teamCalls.Auto == false and teamCalls.Join == "Pirates",
    "Team controls should use the existing TeamSelection controller.")

controls["Walk on Water"].Options.Callback(true)
controls["Noclip"].Options.Callback(true)
assert(config.WalkOnWaterEnabled and config.NoclipEnabled
    and settingsValues.WalkOnWaterEnabled and settingsValues.NoclipEnabled,
    "Movement toggles should update runtime Config and persisted settings.")

controls["Auto Load Script"].Options.Callback(false)
assert(settingsValues.AutoLoadAfterTeleport == false and #autoLoadCalls == 1 and autoLoadCalls[1] == false,
    "Auto Load Script should persist its value and update the teleport queue callback.")

controls["Reload Script"].Options.Callback()
controls["Close Script"].Options.Callback()
assert(reloadCalls == 1 and shutdownCalls == 1,
    "Script controls should trigger Reload Script and Shutdown.")

print("[BF Misc UI Test] Section layout and callbacks passed.")
