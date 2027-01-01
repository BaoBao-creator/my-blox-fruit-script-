-- FastAttack worker lifecycle regression test.
-- Run in a Roblox executor. This test does not fire any game remotes.

local SOURCE = "https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/main/src/FastAttack.lua"
local source = game:HttpGet(SOURCE .. "?test=" .. tostring(os.clock()))
local chunk, compileError = loadstring(source)
assert(chunk, compileError)

local factory = chunk()
local spawned = {}
local cancelled = {}
local registerAttackCalls = 0
local registerHitCalls = 0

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
        FireServer = function()
            registerAttackCalls = registerAttackCalls + 1
        end,
    },
    RegisterHit = {
        FireServer = function()
            registerHitCalls = registerHitCalls + 1
        end,
    },
    TargetSelector = {
        Select = function(candidates)
            return candidates[1]
        end,
    },
    PriorityTargets = {},
    State = state,
    Generation = 1,
    SpawnTracked = function(callback)
        local handle = { Callback = callback }
        spawned[#spawned + 1] = handle
        return handle
    end,
    CancelTracked = function(handle)
        cancelled[#cancelled + 1] = handle
        return true
    end,
    Wait = function()
        error("The lifecycle test should not need to run a worker loop.")
    end,
}

local fastAttack = factory(context)

assert(not fastAttack:IsEnabled(), "Fast Attack must start OFF.")
assert(not fastAttack:GetStatus().WorkerActive,
    "Fast Attack OFF must not create a worker.")
assert(#spawned == 0, "Startup OFF must create zero tracked tasks.")

assert(fastAttack:SetEnabled(true), "Fast Attack should enable.")
assert(#spawned == 1, "Enabling should create exactly one worker.")
local staleWorker = spawned[1]
local staleCallback = staleWorker.Callback

assert(fastAttack:SetEnabled(true), "Repeated enable should be idempotent.")
assert(#spawned == 1, "Repeated enable must not create duplicate workers.")

assert(fastAttack:SetEnabled(false), "Fast Attack should disable.")
assert(not fastAttack:IsEnabled(), "Fast Attack should report OFF.")
assert(not fastAttack:GetStatus().WorkerActive,
    "Disabling must clear the worker handle.")
assert(#cancelled == 1 and cancelled[1] == staleWorker,
    "Disabling must cancel and unregister the old worker.")

assert(fastAttack:SetEnabled(true), "Fast Attack should re-enable.")
assert(#spawned == 2, "Re-enable should create one new worker.")
staleCallback()
assert(fastAttack:GetStatus().WorkerActive,
    "A stale worker must not clear or replace the new worker.")
assert(registerAttackCalls == 0 and registerHitCalls == 0,
    "This lifecycle test must not submit attack remotes.")

assert(fastAttack:Destroy(), "Fast Attack should destroy cleanly.")
assert(not fastAttack:GetStatus().WorkerActive,
    "Destroy must clear the worker handle.")
assert(#cancelled == 2 and cancelled[2] == spawned[2],
    "Destroy must cancel the current worker.")
assert(not fastAttack:SetEnabled(true),
    "A destroyed controller must reject future enable requests.")

print("[FastAttack Lifecycle Test] Passed. OFF creates no worker; ON is single-instance; OFF/Destroy cancel it.")
