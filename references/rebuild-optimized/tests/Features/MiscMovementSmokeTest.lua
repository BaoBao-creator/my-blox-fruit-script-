-- Walk on Water and Noclip controller smoke test.
-- Run in a live Roblox client; the test restores character collision state before exit.

local SOURCE = "https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/feature/full-script-optimization/src/MiscMovement.lua"
local chunk, compileError = loadstring(game:HttpGet(SOURCE .. "?test=" .. tostring(os.clock())))
assert(chunk, compileError)
local miscMovementFactory = chunk()

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
assert(LocalPlayer and LocalPlayer.Character, "Join a live character before running this test.")

local trackedConnections = {}
local cleanupCallbacks = {}
local State = {
    Generation = 12,
    IsShuttingDown = false,
}
local Config = {
    WalkOnWaterEnabled = false,
    NoclipEnabled = false,
    AutoFarmEnabled = false,
}
local Context = {
    LocalPlayer = LocalPlayer,
    Workspace = workspace,
    RunService = game:GetService("RunService"),
    Config = Config,
    State = State,
    Generation = State.Generation,
    KeepUIConnection = function(connection)
        trackedConnections[#trackedConnections + 1] = connection
    end,
    RegisterCleanup = function(callback)
        cleanupCallbacks[#cleanupCallbacks + 1] = callback
    end,
}

local controller = miscMovementFactory(Context)
assert(type(controller.Destroy) == "function", "MiscMovement should expose Destroy().")
assert(#trackedConnections == 4, "Water, Noclip and character lifecycle connections should be tracked.")
assert(#cleanupCallbacks == 1, "MiscMovement should register one shutdown cleanup.")

local platformName = "BF_WaterWalkPlatform"
Config.WalkOnWaterEnabled = true
local platformDeadline = os.clock() + 2
local platform
repeat
    platform = workspace:FindFirstChild(platformName)
    task.wait(0.05)
until platform or os.clock() >= platformDeadline
assert(platform, "Walk on Water should create its invisible platform when enabled.")
assert(platform.Anchored and platform.Transparency == 1,
    "Walk on Water platform should be anchored and invisible.")
assert(platform.Size == Vector3.new(100, 1, 100),
    "Walk on Water platform should retain the original 100x1x100 dimensions.")
assert(math.abs(platform.Position.Y + 0.5) < 0.01,
    "Walk on Water platform top face should stay at sea level Y=0.")

Config.WalkOnWaterEnabled = false
task.wait(0.2)
assert(not workspace:FindFirstChild(platformName),
    "Disabling Walk on Water should remove the platform.")

local character = LocalPlayer.Character
local originalCollision = {}
for _, descendant in ipairs(character:GetDescendants()) do
    if descendant:IsA("BasePart") then
        originalCollision[descendant] = descendant.CanCollide
    end
end
assert(next(originalCollision) ~= nil, "The character should contain BaseParts for Noclip testing.")

Config.NoclipEnabled = true
task.wait(0.2)
for part in pairs(originalCollision) do
    if part.Parent then
        assert(part.CanCollide == false, "Manual Noclip should disable collision on tracked character parts.")
    end
end

Config.NoclipEnabled = false
task.wait(0.2)
for part, original in pairs(originalCollision) do
    if part.Parent then
        assert(part.CanCollide == original, "Disabling Noclip should restore each part's original CanCollide value.")
    end
end

Config.AutoFarmEnabled = true
task.wait(0.2)
for part in pairs(originalCollision) do
    if part.Parent then
        assert(part.CanCollide == false, "Auto Farm should continue to force Noclip while running.")
    end
end
Config.AutoFarmEnabled = false
task.wait(0.2)

State.Generation = State.Generation + 1
for index = #cleanupCallbacks, 1, -1 do
    cleanupCallbacks[index]()
end
for index = #trackedConnections, 1, -1 do
    local connection = trackedConnections[index]
    if connection and connection.Connected then
        connection:Disconnect()
    end
end
assert(not workspace:FindFirstChild(platformName),
    "Runtime cleanup should remove the Walk on Water platform.")
for part, original in pairs(originalCollision) do
    if part.Parent then
        assert(part.CanCollide == original, "Runtime cleanup should restore Noclip collision state.")
    end
end
assert(controller:Destroy() == false, "Cleanup should leave Destroy idempotent.")

print("[BF Misc Movement Test] Walk on Water, Noclip, Auto Farm override and cleanup passed.")
