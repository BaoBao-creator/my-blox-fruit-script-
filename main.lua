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
local MODULE_BUILD = "20261214-raid-chip-ui-fruit-priority-autostore-88"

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
local AutoHakiFactory = LoadModule("AutoHaki")
local MiscFactory = LoadModule("Misc")
local TeleportFactory = LoadModule("Teleport")
local RaidFactory = LoadModule("Raid")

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
    InitErrors = {},
    InitStatus = {},
}

-- A feature initializer must not prevent unrelated tabs from loading.
-- Preserve its exact error for the affected page and executor diagnostics.
local function InitializeModule(Name, Factory)
    if type(Factory) ~= "function" then
        local Message = "Module factory is unavailable."
        Context.InitErrors[Name] = Message
        Context.InitStatus[Name] = "FAILED"
        warn("[BF Control] " .. Name .. " initialization failed: " .. Message)
        return nil
    end

    local Success, Result = pcall(Factory, Context)
    if not Success then
        local Message = tostring(Result)
        Context.InitErrors[Name] = Message
        Context.InitStatus[Name] = "FAILED"
        warn("[BF Control] " .. Name .. " initialization failed: " .. Message)
        return nil
    end

    Context.InitStatus[Name] = "OK"
    return Result
end

local function AddDiagnosticsCard(Page, CardName, Title, ModuleNames, Y)
    if not Page or not Context.UI then
        return
    end

    local Lines = {}
    for _, ModuleName in ipairs(ModuleNames) do
        local Message = Context.InitErrors[ModuleName]
        if Message then
            Lines[#Lines + 1] = ModuleName .. ": " .. Message
        end
    end
    if #Lines == 0 then
        return
    end

    local UI = Context.UI
    local Success, ErrorMessage = pcall(function()
        local Card = UI.Create("Frame", {
            Name = CardName,
            Position = UDim2.fromOffset(12, Y or 12),
            Size = UDim2.new(1, -24, 0, 86),
            BackgroundColor3 = Color3.fromRGB(74, 39, 42),
            BorderSizePixel = 0,
        }, Page)
        UI.AddCorner(Card, 6)

        UI.Create("TextLabel", {
            Position = UDim2.fromOffset(10, 7),
            Size = UDim2.new(1, -20, 0, 17),
            BackgroundTransparency = 1,
            Text = Title,
            TextColor3 = Color3.fromRGB(255, 220, 220),
            TextSize = 10,
            Font = Enum.Font.GothamSemibold,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, Card)

        UI.Create("TextLabel", {
            Position = UDim2.fromOffset(10, 26),
            Size = UDim2.new(1, -20, 1, -32),
            BackgroundTransparency = 1,
            Text = table.concat(Lines, "\n"),
            TextColor3 = Color3.fromRGB(245, 225, 225),
            TextSize = 9,
            Font = Enum.Font.Gotham,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
        }, Card)
    end)

    if not Success then
        warn("[BF Control] Could not display " .. Title .. ": " .. tostring(ErrorMessage))
    end
end

Context.EnemyUtils = InitializeModule("EnemyUtils", EnemyUtilsFactory)
Context.UI = InitializeModule("UI", UIFactory)
Context.WeaponUtils = InitializeModule("WeaponUtils", WeaponUtilsFactory)
Context.Movement = InitializeModule("Movement", MovementFactory)
Context.QuestData = InitializeModule("QuestData", QuestDataFactory)
Context.Bring = InitializeModule("Bring", BringFactory)
Context.SeaUnlock = InitializeModule("SeaUnlock", SeaUnlockFactory)

InitializeModule("FastAttack", FastAttackFactory)
InitializeModule("AutoStat", AutoStatFactory)
InitializeModule("Misc", MiscFactory)
InitializeModule("Settings", SettingsFactory)
InitializeModule("Shop", ShopFactory)
InitializeModule("Teleport", TeleportFactory)

InitializeModule("Fruit", FruitFactory)
if type(Context.FruitStorage) ~= "table" then
    local StorageError = Context.InitErrors.Fruit or "Fruit Storage API was not created."
    Context.InitErrors.Fruit = StorageError
    Context.InitStatus.Fruit = "FAILED"
    local function StorageUnavailable()
        return nil, StorageError
    end
    Context.FruitStorage = {
        StorageReady = false,
        StorageError = StorageError,
        GetCarriedFruits = StorageUnavailable,
        GetStoredFruits = StorageUnavailable,
        GetStoredFruitCounts = StorageUnavailable,
        StoreFruitTool = function()
            return false, "unavailable", StorageError
        end,
        LoadStoredFruit = function()
            return false, StorageError
        end,
    }
end

InitializeModule("Raid", RaidFactory)
InitializeModule("AutoFarm", AutoFarmFactory)
InitializeModule("AutoHaki", AutoHakiFactory)

Env.BloxFruitInitErrors = Context.InitErrors
Env.BloxFruitInitStatus = Context.InitStatus

AddDiagnosticsCard(
    Context.UI and Context.UI.AutoFarmPage,
    "AutoFarmInitDiagnostics",
    "AUTO FARM INITIALIZATION ERROR",
    {"UI", "EnemyUtils", "Movement", "WeaponUtils", "QuestData", "Bring", "SeaUnlock", "AutoFarm"}
)
AddDiagnosticsCard(
    Context.UI and Context.UI.RaidPage,
    "RaidInitDiagnostics",
    "RAID INITIALIZATION ERROR",
    {"UI", "Movement", "Raid"}
)
AddDiagnosticsCard(
    Context.UI and Context.UI.FruitPage,
    "FruitInitDiagnostics",
    "FRUIT MODULE INITIALIZATION ERROR",
    {"Fruit"}
)
AddDiagnosticsCard(
    Context.UI and Context.UI.RaidPage,
    "RaidFruitStorageDiagnostics",
    "FRUIT STORAGE UNAVAILABLE",
    {"Fruit"},
    484
)

Env.BloxFruitActiveBuild = MODULE_BUILD
local FailedModules = {}
for Name, Message in pairs(Context.InitErrors) do
    FailedModules[#FailedModules + 1] = Name .. ": " .. Message
end
if #FailedModules > 0 then
    warn("[BF Control] Build " .. MODULE_BUILD .. " loaded with module errors: " .. table.concat(FailedModules, " | "))
else
    warn("[BF Control] Loaded build " .. MODULE_BUILD .. ". Use getgenv().BloxFruitReload() or Misc > Reload Script to update in the same server.")
end
