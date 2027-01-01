-- Manual smoke test for preferred and manual team selection.
-- Uses a mocked CommF RemoteFunction and does not invoke the live game remote.

local SOURCE = "https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/feature/full-script-optimization/src/TeamSelection.lua"
local chunk, compileError = loadstring(game:HttpGet(SOURCE .. "?test=" .. tostring(os.clock())))
assert(chunk, compileError)
local factory = chunk()

local function CreateController(enabled, preferredTeam, initialTeam)
    local player = { Team = initialTeam }
    local calls = {}
    local settings = {
        Values = {
            AutoSelectTeamEnabled = enabled,
            AutoSelectTeam = preferredTeam or "Marines",
        },
        SetAutoSelectTeamEnabled = function(self, value)
            self.Values.AutoSelectTeamEnabled = value
        end,
        SetAutoSelectTeam = function(self, value)
            self.Values.AutoSelectTeam = value
        end,
    }
    local state = { IsShuttingDown = false }
    local context = {
        LocalPlayer = player,
        CommF = {
            InvokeServer = function(_, command, team)
                calls[#calls + 1] = { command, team }
                player.Team = { Name = team }
                return true
            end,
        },
        Settings = settings,
        State = state,
        SpawnTracked = function(callback)
            callback()
            return {}
        end,
    }
    return factory(context), player, calls, settings
end

local autoMarines, marinesPlayer, marinesCalls = CreateController(true, "Marines", nil)
assert(autoMarines:Start(), "Enabled Auto Select Team should start.")
assert(#marinesCalls == 1, "An unassigned player should trigger one request when the mock assigns immediately.")
assert(marinesCalls[1][1] == "SetTeam2" and marinesCalls[1][2] == "Marines",
    "The default automatic preference should request Marines.")
assert(marinesPlayer.Team and marinesPlayer.Team.Name == "Marines",
    "The mocked server should assign Marines.")

local autoPirates, piratesPlayer, piratesCalls = CreateController(true, "Pirates", nil)
assert(autoPirates:Start(), "Automatic Pirates selection should start.")
assert(#piratesCalls == 1 and piratesCalls[1][2] == "Pirates",
    "The selected automatic preference should request Pirates.")
assert(piratesPlayer.Team and piratesPlayer.Team.Name == "Pirates",
    "The mocked server should assign Pirates.")

local disabled, _, disabledCalls = CreateController(false, "Pirates", nil)
assert(disabled:Start() == false, "Disabled Auto Select Team should not start.")
assert(#disabledCalls == 0, "Disabled automatic selection must not call the remote.")

local assigned, _, assignedCalls = CreateController(true, "Marines", { Name = "Pirates" })
assert(assigned:Start() == false, "An already assigned team should not trigger auto-selection.")
assert(#assignedCalls == 0, "Automatic selection must not switch an assigned team.")

local manualMarines, manualMarinesPlayer, manualMarinesCalls = CreateController(false, "Pirates", { Name = "Pirates" })
local success = manualMarines:SelectTeam("Marines")
assert(success and #manualMarinesCalls == 1, "Join Marines should send a manual request.")
assert(manualMarinesCalls[1][1] == "SetTeam2" and manualMarinesCalls[1][2] == "Marines",
    "Join Marines must use SetTeam2 with Marines.")
assert(manualMarinesPlayer.Team.Name == "Marines",
    "Manual Join Marines should switch a player currently on Pirates.")

local manualPirates, manualPiratesPlayer, manualPiratesCalls = CreateController(false, "Marines", { Name = "Marines" })
success = manualPirates:SelectTeam("Pirates")
assert(success and #manualPiratesCalls == 1, "Join Pirates should send a manual request.")
assert(manualPiratesCalls[1][1] == "SetTeam2" and manualPiratesCalls[1][2] == "Pirates",
    "Join Pirates must use SetTeam2 with Pirates.")
assert(manualPiratesPlayer.Team.Name == "Pirates",
    "Manual Join Pirates should switch a player currently on Marines.")

local preference, preferencePlayer, preferenceCalls, preferenceSettings = CreateController(true, "Marines", nil)
assert(preference:SetPreferredTeam("Pirates"), "Changing preferred team should succeed.")
assert(preferenceSettings.Values.AutoSelectTeam == "Pirates", "Preferred team should be saved.")
assert(#preferenceCalls == 1 and preferenceCalls[1][2] == "Pirates",
    "Changing the preference while unassigned and auto-enabled should select it immediately.")
assert(preferencePlayer.Team.Name == "Pirates", "Preferred team change should assign Pirates.")

print("[BF Team Test] Automatic preference and manual team switching passed.")
