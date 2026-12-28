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
assert(first.Values.FastAttackEnabled == true, "Fast Attack must default to ON.")
assert(first.Values.BringEnabled == true, "Bring must default to ON.")
assert(first.Values.LockMobEnabled == true, "Lock Mob must default to ON.")
assert(first.Values.AllowPaidSubmarineTravel == false, "Paid routes must default to OFF.")
assert(first:GetFilePath() == settingsPath, "Settings must be stored by Roblox UserId.")
assert(folders["BF Script"] == true, "The settings folder should be created during initialization.")

assert(first:SetFastAttackEnabled(false), "Fast Attack preference should update.")
assert(first:SetBringEnabled(false), "Bring preference should update.")
assert(first:SetLockMobEnabled(false), "Lock Mob preference should update.")
assert(first:SetAllowPaidSubmarineTravel(true), "Paid route preference should update.")

local saved = HttpService:JSONDecode(files[settingsPath])
assert(saved.Version == 3, "Settings should use schema version 3.")
assert(saved.UserId == 123456789, "Saved settings should identify the Roblox UserId.")
assert(saved.FastAttackEnabled == false, "Fast Attack state should be written to JSON.")
assert(saved.BringEnabled == false, "Bring state should be written to JSON.")
assert(saved.LockMobEnabled == false, "Lock Mob state should be written to JSON.")
assert(saved.AllowPaidSubmarineTravel == true, "Paid route state should be written to JSON.")
assert(saved.PriorityTargets == nil, "Script-owned PriorityTargets must not be stored in user settings.")

local second = settingsFactory(context)
assert(second.Values.FastAttackEnabled == false, "Fast Attack preference should persist.")
assert(second.Values.BringEnabled == false, "Bring preference should persist.")
assert(second.Values.LockMobEnabled == false, "Lock Mob preference should persist.")
assert(second.Values.AllowPaidSubmarineTravel == true, "Paid route preference should persist.")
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
assert(migrated.Values.FastAttackEnabled == false, "Legacy Fast Attack setting should migrate.")
assert(migrated.Values.PriorityTargets == nil, "Legacy PriorityTargets must not enter settings.")
assert(migrated.Values.BringEnabled == true, "Missing legacy Bring preference should use the new default.")
assert(migrated.Values.LockMobEnabled == true, "Missing legacy Lock Mob preference should use the new default.")
assert(migrated.Values.AllowPaidSubmarineTravel == false, "Missing legacy paid route preference should use OFF.")

print("[BF Settings Test] Per-UserId settings persistence passed.")
