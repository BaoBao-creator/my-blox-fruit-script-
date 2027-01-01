-- Fast Attack isolation smoke test.
-- Run in the Roblox executor after updating the rebuild branch.

local SOURCE = "https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/feature/full-script-optimization/src/FastAttack.lua"
local chunk, compileError = loadstring(game:HttpGet(SOURCE .. "?test=" .. tostring(os.clock())))
assert(chunk, compileError)

local fastAttackFactory = chunk()
local worker = nil
local settings = {
    Values = {
        FastAttackEnabled = true,
    },
    SetFastAttackEnabled = function(self, enabled)
        self.Values.FastAttackEnabled = enabled == true
    end,
}
local state = {
    Generation = 1,
    IsShuttingDown = false,
}

local context = {
    LocalPlayer = {},
    Enemies = {
        GetChildren = function()
            return {}
        end,
    },
    RegisterAttack = {
        FireServer = function() end,
    },
    RegisterHit = {
        FireServer = function() end,
    },
    Settings = settings,
    TargetSelector = {
        Select = function(candidates)
            return candidates[1]
        end,
    },
    PriorityTargets = { "Boss" },
    State = state,
    Generation = 1,
    SpawnTracked = function(callback)
        worker = callback
    end,
    -- Context.Bring and Context.SettingsTab are intentionally absent.
}

local fastAttack = fastAttackFactory(context)
assert(type(fastAttack.SetEnabled) == "function", "Fast Attack must expose SetEnabled().")
assert(type(fastAttack.SetPriorityTargets) == "function", "Fast Attack must expose SetPriorityTargets().")
assert(fastAttack.Toggle == nil and fastAttack.Tab == nil,
    "Fast Attack must not own a Settings UI control.")
assert(fastAttack.BringToggle == nil and fastAttack.LockMobToggle == nil,
    "Fast Attack must not create Bring or Lock Mob controls.")
assert(type(worker) == "function", "Fast Attack must own its tracked worker.")
assert(settings.Values.FastAttackEnabled == true,
    "Initializing the worker must not change the saved Fast Attack preference.")

assert(fastAttack:SetEnabled(true), "External enable request should be accepted.")
assert(fastAttack:SetEnabled(false), "External disable request should be accepted.")
assert(fastAttack:SetPriorityTargets({ "Boss", "Elite" }),
    "Fast Attack should accept a replacement priority list.")
assert(fastAttack:SetPriorityTargets(nil),
    "Passing nil should restore the script-owned default priority list.")

assert(fastAttack:Destroy(), "Fast Attack should shut down cleanly.")
assert(not fastAttack:SetEnabled(true), "A destroyed Fast Attack controller must reject enable requests.")
assert(not fastAttack:SetPriorityTargets({ "Boss" }),
    "A destroyed Fast Attack controller must reject priority updates.")

print("[FastAttack Isolation Test] Passed.")
