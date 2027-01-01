-- Manual executor smoke test for the active runtime shutdown controller.
-- This intentionally closes the currently loaded script after checking cleanup.

local Environment = _G
if type(getgenv) == "function" then
    local success, result = pcall(getgenv)
    if success and type(result) == "table" then
        Environment = result
    end
end

local state = assert(Environment.BloxFruitRuntimeState, "The rebuilt script must be loaded first.")
assert(type(state.Shutdown) == "function", "Runtime must expose Shutdown().")
assert(type(state.SpawnTracked) == "function", "Runtime must track worker threads.")
assert(type(state.Threads) == "table", "Runtime worker registry is unavailable.")

local window = state.Window
local oldGeneration = state.Generation

assert(state:Shutdown("runtime-shutdown-smoke-test"),
    "The first Shutdown call should perform cleanup.")
assert(state.IsShuttingDown, "Runtime should enter the shutting-down state.")
assert(state.Generation > oldGeneration, "Shutdown should invalidate the current runtime generation.")
assert(next(state.Threads) == nil, "All tracked worker threads should be cancelled and cleared.")
assert(#state.UIConnections == 0, "All shared runtime connections should be disconnected.")
assert(not window or window:IsDestroyed(), "The main Window should be destroyed.")
assert(Environment.BloxFruitRuntimeState == nil, "The environment should no longer expose the stopped runtime.")
assert(Environment.BloxFruitFastAttack == nil, "The stopped FastAttack instance should be cleared.")
assert(Environment.BloxFruitBring == nil, "The stopped Bring instance should be cleared.")
assert(Environment.BloxFruitSettings == nil, "The stopped Settings instance should be cleared.")
assert(Environment.MyBloxFruitScriptUIWindow == nil, "The shared UI Window reference should be cleared.")
assert(not state:Shutdown("second-call"), "Shutdown should be idempotent.")

print("[Runtime Test] Workers, feature controllers, connections and UI were shut down successfully.")
