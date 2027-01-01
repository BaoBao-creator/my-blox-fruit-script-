-- Per-UserId settings persistence smoke test.
-- Uses mocked executor file APIs and does not write to the real executor filesystem.

local SOURCE = "https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/feature/full-script-optimization/src/Settings.lua"
local chunk, compileError = loadstring(game:HttpGet(SOURCE .. "?test=" .. tostring(os.clock())))
assert(chunk, compileError)

local settingsFactory = chunk()
local files = {}
local folders = {}
local HttpService = game:GetService("HttpService")
local settingsPath = "BF Script/123456789.json"

local environment = {
    isfolder = function(path)
        return folders[path] == true
    end,
    makefolder = function(path)
        folders[path] = true
    end,
    readfile = function(path)
        assert(files[path], "file not found")
        return files[path]
    end,
    writefile = function(path, content)
        files[path] = content
    end,
}

local context = {
    LocalPlayer = { UserId = 123456789 },
    Env = environment,
    HttpService = HttpService,
}

local first = settingsFactory(context)
assert(first.Values.FarmWeapon == "Melee", "Farm Weapon must default to Melee.")
assert(first.Values.AutoHakiEnabled == true, "Auto Haki must default to ON.")
assert(first.Values.WalkOnWaterEnabled == false, "Walk on Water must default to OFF.")
assert(first.Values.NoclipEnabled == false, "Noclip must default to OFF.")
assert(first.Values.AutoStatAmount == 1, "Auto Stat batch size must default to 1.")
assert(table.concat(first.Values.AutoStatPriority, ",") == "Melee,Defense,Sword",
    "Auto Stat priority must use the expected defaults.")
assert(first.Values.FastAttackEnabled == true, "Fast Attack must default to ON.")
assert(first.Values.BringEnabled == true, "Bring must default to ON.")
assert(first.Values.BringOnlySelectedMobs == true, "Bring Only Selected Mobs must default to ON.")
assert(first.Values.LockMobEnabled == true, "Lock Mob must default to ON.")
assert(first.Values.AllowPaidSubmarineTravel == false, "Paid routes must default to OFF.")
assert(first.Values.AutoLoadAfterTeleport == true, "Auto Load After Server Change must default to ON.")
assert(first.Values.AutoSelectTeamEnabled == true, "Auto Select Team must default to ON.")
assert(first.Values.AutoSelectTeam == "Marines", "Preferred team must default to Marines.")
assert(first:GetFilePath() == settingsPath, "Settings must be stored by Roblox UserId.")
assert(folders["BF Script"] == true, "The settings folder should be created during initialization.")

assert(first:SetFarmWeapon("Blox Fruit"), "Farm Weapon preference should update.")
assert(first:SetAutoHakiEnabled(false), "Auto Haki preference should update.")
assert(first:SetWalkOnWaterEnabled(true), "Walk on Water preference should update.")
assert(first:SetNoclipEnabled(true), "Noclip preference should update.")
assert(first:SetAutoStatAmount(25), "Auto Stat batch size should update.")
assert(first:SetAutoStatPriority({ "Defense", "Demon Fruit", "None" }),
    "Auto Stat priority should update.")
assert(not pcall(function() first:SetFarmWeapon("Unknown") end), "Unsupported Farm Weapon categories must be rejected.")
assert(first:SetFastAttackEnabled(false), "Fast Attack preference should update.")
assert(first:SetBringEnabled(false), "Bring preference should update.")
assert(first:SetBringOnlySelectedMobs(false), "Bring Only Selected Mobs preference should update.")
assert(first:SetLockMobEnabled(false), "Lock Mob preference should update.")
assert(first:SetAllowPaidSubmarineTravel(true), "Paid route preference should update.")
assert(first:SetAutoLoadAfterTeleport(false), "Auto Load After Server Change preference should update.")
assert(first:SetAutoSelectTeamEnabled(false), "Auto Select Team preference should update.")
assert(first:SetAutoSelectTeam("Pirates"), "Preferred team should update.")

local saved = HttpService:JSONDecode(files[settingsPath])
assert(saved.Version == 9, "Settings should use schema version 9.")
assert(saved.UserId == 123456789, "Saved settings should identify the Roblox UserId.")
assert(saved.FarmWeapon == "Blox Fruit", "Farm Weapon should be written to JSON.")
assert(saved.AutoHakiEnabled == false, "Auto Haki should be written to JSON.")
assert(saved.WalkOnWaterEnabled == true, "Walk on Water should be written to JSON.")
assert(saved.NoclipEnabled == true, "Noclip should be written to JSON.")
assert(saved.AutoStatAmount == 25, "Auto Stat batch size should be written to JSON.")
assert(table.concat(saved.AutoStatPriority, ",") == "Defense,Demon Fruit,None",
    "Auto Stat priority should be written to JSON.")
assert(saved.FastAttackEnabled == false, "Fast Attack state should be written to JSON.")
assert(saved.BringEnabled == false, "Bring state should be written to JSON.")
assert(saved.BringOnlySelectedMobs == false, "Bring Only Selected Mobs should be written to JSON.")
assert(saved.LockMobEnabled == false, "Lock Mob state should be written to JSON.")
assert(saved.AllowPaidSubmarineTravel == true, "Paid route state should be written to JSON.")
assert(saved.AutoLoadAfterTeleport == false, "Auto Load After Server Change state should be written to JSON.")
assert(saved.AutoSelectTeamEnabled == false, "Auto Select Team state should be written to JSON.")
assert(saved.AutoSelectTeam == "Pirates", "Preferred team should be written to JSON.")
assert(saved.PriorityTargets == nil, "Script-owned PriorityTargets must not be stored in user settings.")

local second = settingsFactory(context)
assert(second.Values.FarmWeapon == "Blox Fruit", "Farm Weapon preference should persist.")
assert(second.Values.AutoHakiEnabled == false, "Auto Haki preference should persist.")
assert(second.Values.WalkOnWaterEnabled == true, "Walk on Water preference should persist.")
assert(second.Values.NoclipEnabled == true, "Noclip preference should persist.")
assert(second.Values.AutoStatAmount == 25, "Auto Stat batch size should persist.")
assert(table.concat(second.Values.AutoStatPriority, ",") == "Defense,Demon Fruit,None",
    "Auto Stat priority should persist.")
assert(second.Values.FastAttackEnabled == false, "Fast Attack preference should persist.")
assert(second.Values.BringEnabled == false, "Bring preference should persist.")
assert(second.Values.BringOnlySelectedMobs == false, "Bring Only Selected Mobs preference should persist.")
assert(second.Values.LockMobEnabled == false, "Lock Mob preference should persist.")
assert(second.Values.AllowPaidSubmarineTravel == true, "Paid route preference should persist.")
assert(second.Values.AutoLoadAfterTeleport == false, "Auto Load After Server Change preference should persist.")
assert(second.Values.AutoSelectTeamEnabled == false, "Auto Select Team preference should persist.")
assert(second.Values.AutoSelectTeam == "Pirates", "Preferred team should persist.")
assert(second.Values.PriorityTargets == nil, "Settings must not own a PriorityTargets list.")
assert(second.AddPriorityTarget == nil, "Settings must not expose user priority-list editing.")

-- Older settings remain readable. Legacy PriorityTargets fields are ignored.
files[settingsPath] = HttpService:JSONEncode({
    Version = 1,
    UserId = 123456789,
    FastAttackEnabled = false,
    PriorityTargets = { "Legacy NPC" },
})
local migrated = settingsFactory(context)
assert(migrated.Values.FarmWeapon == "Melee", "Legacy settings without Farm Weapon should use the default.")
assert(migrated.Values.AutoHakiEnabled == true, "Legacy settings without Auto Haki should use the ON default.")
assert(migrated.Values.WalkOnWaterEnabled == false, "Legacy settings without Walk on Water should use the OFF default.")
assert(migrated.Values.NoclipEnabled == false, "Legacy settings without Noclip should use the OFF default.")
assert(migrated.Values.AutoStatAmount == 1, "Legacy settings without Auto Stat amount should use 1.")
assert(table.concat(migrated.Values.AutoStatPriority, ",") == "Melee,Defense,Sword",
    "Legacy settings without Auto Stat priority should use defaults.")
assert(migrated.Values.FastAttackEnabled == false, "Legacy Fast Attack setting should migrate.")
assert(migrated.Values.PriorityTargets == nil, "Legacy PriorityTargets must not enter settings.")
assert(migrated.Values.BringEnabled == true, "Missing legacy Bring preference should use the new default.")
assert(migrated.Values.BringOnlySelectedMobs == true, "Missing legacy Bring filter preference should default to ON.")
assert(migrated.Values.LockMobEnabled == true, "Missing legacy Lock Mob preference should use the new default.")
assert(migrated.Values.AllowPaidSubmarineTravel == false, "Missing legacy paid route preference should use OFF.")
assert(migrated.Values.AutoLoadAfterTeleport == true, "Missing legacy auto-reload preference should use ON.")
assert(migrated.Values.AutoSelectTeamEnabled == true, "Missing legacy Auto Select Team preference should default to ON.")
assert(migrated.Values.AutoSelectTeam == "Marines", "Missing legacy preferred team should default to Marines.")

print("[BF Settings Test] Per-UserId settings persistence passed.")
