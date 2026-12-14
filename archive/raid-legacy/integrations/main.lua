-- Blox Fruits | Modular Client Loader

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local Enemies = workspace:WaitForChild("Enemies")
local Net = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Net")

local RegisterAttack = Net:WaitForChild("RE/RegisterAttack")
local RegisterHit = Net:WaitForChild("RE/RegisterHit")
local CommF = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CommF_")

local Env = (type(getgenv) == "function" and getgenv()) or _G
local MODULE_BASE = "https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/main/src/"
local MAIN_URL = "https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/main/main.lua"
local MODULE_BUILD = "20261213-raid-init-diagnostics-71"

local LoaderToken = (tonumber(Env.BloxFruitLoaderToken) or 0) + 1
Env.BloxFruitLoaderToken = LoaderToken

local function ReloadScript(OnFinished)
    if Env.BloxFruitReloadBusy == true then
        return false
    end

    Env.BloxFruitReloadBusy = true
    task.spawn(function()
        local Success, ErrorMessage = pcall(function()
            local CacheKey = tostring(os.time()) .. "-" .. tostring(math.floor(os.clock() * 1000))
            local Source = game:HttpGet(MAIN_URL .. "?reload=" .. CacheKey)
            local Chunk, CompileError = loadstring(Source)
            assert(Chunk, CompileError or "loader compile failed")
            Chunk()
        end)

        Env.BloxFruitReloadBusy = false
        if not Success then
            warn("[BF Control] Reload failed: " .. tostring(ErrorMessage))
        end

        if type(OnFinished) == "function" then
            pcall(OnFinished, Success, ErrorMessage)
        end
    end)

    return true
end

Env.BloxFruitReload = ReloadScript

-- Earlier builds installed persistent Soru namecall wrappers. Disable their
-- custom dispatchers before the retired PvP module is no longer loaded.
local function DisableLegacySoruDispatchers()
    local LegacyHookState = Env.__BF_PVP_SORU_HOOK
    if type(LegacyHookState) == "table" then
        LegacyHookState.enabled = false
        LegacyHookState.handler = nil
    end

    local PreviousHookState = Env.__BF_PVP_SORU_HOOK_V2
    if type(PreviousHookState) == "table" then
        PreviousHookState.enabled = false
        PreviousHookState.bypassDepth = 0
        PreviousHookState.remote = nil
    end
end

DisableLegacySoruDispatchers()

local function LoadModule(Name)
    local Success, Result = pcall(function()
        local Source = game:HttpGet(MODULE_BASE .. Name .. ".lua?build=" .. MODULE_BUILD)
        local Chunk, CompileError = loadstring(Source)
        assert(Chunk, CompileError or "compile failed")

        local Factory = Chunk()
        assert(type(Factory) == "function", "module must return an initializer")
        return Factory
    end)

    if not Success then
        error("[BF Control] Failed to load " .. Name .. ": " .. tostring(Result), 0)
    end

    return Result
end

local ConfigFactory = LoadModule("Config")
local UIFactory = LoadModule("UI")
local FastAttackFactory = LoadModule("FastAttack")
local AutoStatFactory = LoadModule("AutoStat")
local EnemyUtilsFactory = LoadModule("EnemyUtils")
local QuestDataFactory = LoadModule("QuestData")
local MovementFactory = LoadModule("Movement")
local WeaponUtilsFactory = LoadModule("WeaponUtils")
local BringFactory = LoadModule("Bring")
local SettingsFactory = LoadModule("Settings")
local ShopFactory = LoadModule("Shop")
local FruitFactory = LoadModule("Fruit")
local SeaUnlockFactory = LoadModule("SeaUnlock")
local AutoFarmFactory = LoadModule("AutoFarm")
local RaidFactory = LoadModule("Raid")
local AutoHakiFactory = LoadModule("AutoHaki")
local MiscFactory = LoadModule("Misc")
local TeleportFactory = LoadModule("Teleport")

-- Ignore an older loader invocation if another execution began while modules were downloading.
if Env.BloxFruitLoaderToken ~= LoaderToken then
    warn("[BF Control] Loader superseded by a newer execution; skipping initialization.")
    return
end

local Shared = ConfigFactory(Env)
if Env.BloxFruitResumeAutoFarmAfterSea2 == true then
    Shared.State.ResumeAutoFarmAfterSea2 = true
    Env.BloxFruitResumeAutoFarmAfterSea2 = nil
end

local Context = {
    Config = Shared.Config,
    State = Shared.State,
    Env = Env,
    Generation = Shared.Generation,
    StatOptions = Shared.StatOptions,
    StatLabels = Shared.StatLabels,
    KeepUIConnection = Shared.KeepUIConnection,
    SaveSettings = Shared.SaveSettings,
    ReloadScript = ReloadScript,

    LocalPlayer = LocalPlayer,
    CoreGui = CoreGui,
    UserInputService = UserInputService,
    TweenService = TweenService,
    ReplicatedStorage = ReplicatedStorage,
    Workspace = workspace,
    Enemies = Enemies,
    RegisterAttack = RegisterAttack,
    RegisterHit = RegisterHit,
    CommF = CommF,
}

Context.EnemyUtils = EnemyUtilsFactory(Context)
Context.UI = UIFactory(Context)
Context.WeaponUtils = WeaponUtilsFactory(Context)
Context.Movement = MovementFactory(Context)
Context.QuestData = QuestDataFactory(Context)
Context.Bring = BringFactory(Context)
Context.SeaUnlock = SeaUnlockFactory(Context)

FastAttackFactory(Context)
AutoStatFactory(Context)
MiscFactory(Context)
SettingsFactory(Context)
ShopFactory(Context)
TeleportFactory(Context)
FruitFactory(Context)
AutoFarmFactory(Context)

-- Keep a visible diagnostic on the Raid page if its initializer errors.
-- A failed Raid module must not abort the remaining feature modules.
local RaidInitOk, RaidInitError = xpcall(function()
    RaidFactory(Context)
end, function(Error)
    if debug and type(debug.traceback) == "function" then
        return debug.traceback(tostring(Error), 2)
    end
    return tostring(Error)
end)

if not RaidInitOk then
    warn("[BF Control] Raid initialization failed: " .. tostring(RaidInitError))

    pcall(function()
        local UI = Context.UI
        local Create = UI.Create
        local Colors = UI.Colors
        local Page = UI.RaidPage

        local ErrorCard = Create("Frame", {
            Name = "RaidInitializationError",
            Position = UDim2.fromOffset(12, 12),
            Size = UDim2.new(1, -24, 0, 190),
            BackgroundColor3 = Colors.Panel,
            BorderSizePixel = 0,
        }, Page)
        UI.AddCorner(ErrorCard, 6)
        UI.AddStroke(ErrorCard, Color3.fromRGB(190, 100, 100), 0.1)

        Create("TextLabel", {
            Position = UDim2.fromOffset(12, 10),
            Size = UDim2.new(1, -24, 0, 22),
            BackgroundTransparency = 1,
            Text = "RAID INITIALIZATION ERROR",
            TextColor3 = Color3.fromRGB(235, 135, 135),
            TextSize = 12,
            Font = Enum.Font.GothamSemibold,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, ErrorCard)

        Create("TextLabel", {
            Position = UDim2.fromOffset(12, 40),
            Size = UDim2.new(1, -24, 1, -50),
            BackgroundTransparency = 1,
            Text = tostring(RaidInitError),
            TextColor3 = Colors.Text,
            TextSize = 9,
            Font = Enum.Font.Code,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
        }, ErrorCard)
    end)
end

AutoHakiFactory(Context)

Env.BloxFruitActiveBuild = MODULE_BUILD
warn("[BF Control] Loaded build " .. MODULE_BUILD .. ". Use getgenv().BloxFruitReload() or Misc > Reload Script to update in the same server.")
