-- My Blox Fruit Script - rebuilt runtime entry point.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
assert(LocalPlayer, "[BF Script] LocalPlayer is unavailable.")

local Environment = (type(getgenv) == "function" and getgenv()) or _G
local REPOSITORY_OWNER = "BaoBao-creator"
local REPOSITORY_NAME = "my-blox-fruit-script-"
local BRANCH_NAME = "feature/full-script-optimization"
local RAW_REPOSITORY_BASE = "https://raw.githubusercontent.com/" .. REPOSITORY_OWNER .. "/" .. REPOSITORY_NAME .. "/"
local GITHUB_API_BASE = "https://api.github.com/repos/" .. REPOSITORY_OWNER .. "/" .. REPOSITORY_NAME

-- A reload resolves the branch to one immutable commit SHA. Every source
-- module in that runtime is then fetched from the same commit.
local RequestedSourceRef = Environment.BloxFruitSourceRef
Environment.BloxFruitSourceRef = nil
if type(RequestedSourceRef) ~= "string"
    or not RequestedSourceRef:match("^%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x$") then
    RequestedSourceRef = BRANCH_NAME
end

local REPOSITORY_BASE = RAW_REPOSITORY_BASE .. BRANCH_NAME .. "/"
local SOURCE_BASE = RAW_REPOSITORY_BASE .. RequestedSourceRef .. "/src/"

-- Fetch and compile every required module before touching the active runtime.
-- This makes module download/compile failures non-destructive during reload.
local MODULE_PATHS = {
    "Settings",
    "TeamSelection",
    "AutoHaki",
    "MiscMovement",
    "Features/TargetSelector",
    "UI/Theme",
    "UI/Components/Label",
    "UI/Components/Button",
    "UI/Components/Toggle",
    "UI/Components/Slider",
    "UI/Components/Dropdown",
    "UI/Components/Input",
    "UI/Section",
    "UI/Tab",
    "UI/Window",
    "UI/init",
    "WeaponUtils",
    "EnemyUtils",
    "Movement",
    "QuestData",
    "Bring",
    "SeaUnlock",
    "AutoFarm",
    "FastAttack",
    "Features/SettingsUI",
    "Features/MiscUI",
    "AutoStat",
}

local PreloadedFactories = {}
local PreviousState = Environment.BloxFruitRuntimeState

local function PreflightModules()
    local cacheKey = HttpService:GenerateGUID(false)

    for _, path in ipairs(MODULE_PATHS) do
        local url = SOURCE_BASE .. path .. ".lua?preflight=" .. cacheKey
        local source = game:HttpGet(url)
        assert(type(source) == "string" and source ~= "",
            "GitHub returned an empty source for " .. path .. ".")

        local chunk, compileError = loadstring(source)
        assert(chunk, compileError or ("Could not compile " .. path .. "."))

        local factorySuccess, factory = pcall(chunk)
        assert(factorySuccess,
            path .. " module evaluation failed: " .. tostring(factory))
        assert(type(factory) == "function",
            path .. " must return an initializer function.")

        PreloadedFactories[path] = factory
    end
end

Environment.BloxFruitReloadStatus = "preflighting"
Environment.BloxFruitReloadError = nil

local preflightSuccess, preflightError = pcall(PreflightModules)
if not preflightSuccess then
    local message = "Source preflight failed: " .. tostring(preflightError)
    Environment.BloxFruitReloadStatus = "preflight-failed"
    Environment.BloxFruitReloadError = message

    local hasActiveRuntime = type(PreviousState) == "table"
        and PreviousState.IsShuttingDown ~= true
    warn("[BF Runtime] " .. message
        .. (hasActiveRuntime and "; the active runtime was preserved."
            or "; no existing runtime was replaced."))
    return
end

Environment.BloxFruitLoadedBuild = RequestedSourceRef
Environment.BloxFruitReloadStatus = "replacing"

local UI
local Window

if type(PreviousState) == "table" and type(PreviousState.Shutdown) == "function" then
    pcall(PreviousState.Shutdown, PreviousState, "reload")
else
    if type(PreviousState) == "table" then
        for _, key in ipairs({ "StopAutoFarm", "StopBring", "StopMovement", "StopFastAttack" }) do
            local callback = PreviousState[key]
            if type(callback) == "function" then
                pcall(callback)
            end
        end

        for _, connection in ipairs(PreviousState.UIConnections or {}) do
            if connection and connection.Connected then
                pcall(function() connection:Disconnect() end)
            end
        end

        for thread in pairs(PreviousState.Threads or {}) do
            pcall(task.cancel, thread)
        end
    end

    local previousFeature = Environment.BloxFruitFastAttack
    if type(previousFeature) == "table" and type(previousFeature.Destroy) == "function" then
        pcall(previousFeature.Destroy, previousFeature)
    end

    local previousBring = Environment.BloxFruitBring
    if type(previousBring) == "table" and type(previousBring.Destroy) == "function" then
        pcall(previousBring.Destroy, previousBring)
    end

    local previousWindow = Environment.MyBloxFruitScriptUIWindow
    if type(previousWindow) == "table" and type(previousWindow.Destroy) == "function" then
        pcall(previousWindow.Destroy, previousWindow)
    end
end

local LoaderToken = (tonumber(Environment.BloxFruitLoaderToken) or 0) + 1
Environment.BloxFruitLoaderToken = LoaderToken

local State = {}
Environment.BloxFruitRuntimeState = State
if Environment.BloxFruitResumeAutoFarmAfterSea2 == true then
    State.ResumeAutoFarmAfterSea2 = true
    Environment.BloxFruitResumeAutoFarmAfterSea2 = nil
end
State.Generation = (tonumber(type(PreviousState) == "table" and PreviousState.Generation) or 0) + 1
local Generation = State.Generation
State.IsShuttingDown = false
State.IsInitialized = false
State.UIConnections = {}
State.Threads = {}
State.CleanupCallbacks = {}
State.StopAutoFarm = nil
State.StopBring = nil
State.StopMovement = nil
State.StopFastAttack = nil

function State:SpawnTracked(callback)
    assert(type(callback) == "function", "SpawnTracked expects a function.")
    if self.IsShuttingDown then
        return nil
    end

    local thread
    thread = coroutine.create(function()
        local success, result = xpcall(callback, function(message)
            if debug and type(debug.traceback) == "function" then
                return debug.traceback(tostring(message), 2)
            end
            return tostring(message)
        end)
        self.Threads[thread] = nil
        if not success then
            error(result, 0)
        end
    end)

    self.Threads[thread] = true
    task.spawn(thread)
    return thread
end

function State:RegisterCleanup(callback)
    assert(type(callback) == "function", "RegisterCleanup expects a function.")
    if self.IsShuttingDown then
        pcall(callback)
        return false
    end
    self.CleanupCallbacks[#self.CleanupCallbacks + 1] = callback
    return true
end

function State:Shutdown(reason)
    if self.IsShuttingDown then
        return false
    end

    self.IsShuttingDown = true
    self.ShutdownReason = reason or "unspecified"
    self.Generation = (tonumber(self.Generation) or 0) + 1
    if type(self.Config) == "table" then
        self.Config.AutoFarmEnabled = false
    end

    local function RunStopCallback(callback)
        if type(callback) ~= "function" then return end
        local success, errorMessage = pcall(callback)
        if not success then
            warn("[BF Runtime] Feature shutdown failed: " .. tostring(errorMessage))
        end
    end

    -- Call each slot explicitly so a missing optional feature cannot stop
    -- cleanup of later features through ipairs' nil-hole behavior.
    RunStopCallback(self.StopAutoFarm)
    RunStopCallback(self.StopBring)
    RunStopCallback(self.StopMovement)
    RunStopCallback(self.StopFastAttack)

    for index = #self.CleanupCallbacks, 1, -1 do
        local callback = self.CleanupCallbacks[index]
        self.CleanupCallbacks[index] = nil
        local success, errorMessage = pcall(callback)
        if not success then
            warn("[BF Runtime] Cleanup callback failed: " .. tostring(errorMessage))
        end
    end

    for index = #self.UIConnections, 1, -1 do
        local connection = self.UIConnections[index]
        self.UIConnections[index] = nil
        if connection and connection.Connected then
            pcall(function() connection:Disconnect() end)
        end
    end

    for thread in pairs(self.Threads) do
        pcall(task.cancel, thread)
        self.Threads[thread] = nil
    end

    if UI and type(UI.Destroy) == "function" then
        pcall(UI.Destroy, UI)
    elseif Window and type(Window.Destroy) == "function" then
        pcall(Window.Destroy, Window)
    end

    if Environment.BloxFruitFastAttack == self.FastAttack then
        Environment.BloxFruitFastAttack = nil
    end
    if Environment.BloxFruitBring == self.Bring then
        Environment.BloxFruitBring = nil
    end
    if Environment.BloxFruitPriorityTargets == self.PriorityTargets then
        Environment.BloxFruitPriorityTargets = nil
    end
    if Environment.BloxFruitSettings == self.Settings then
        Environment.BloxFruitSettings = nil
    end
    if Environment.BloxFruitRuntimeState == self then
        Environment.BloxFruitRuntimeState = nil
    end

    self.FastAttack = nil
    self.Bring = nil
    self.Settings = nil
    self.Config = nil
    self.Window = nil
    self.UI = nil
    self.SetAutoFarmEnabled = nil
    self.RefreshFarmFastAttack = nil
    self.StopAutoFarm = nil
    self.StopBring = nil
    self.StopMovement = nil
    self.StopFastAttack = nil
    self.CleanupCallbacks = {}
    return true
end

local function KeepUIConnection(connection)
    if connection then
        State.UIConnections[#State.UIConnections + 1] = connection
    end
    return connection
end

-- This list belongs to the script. Other feature modules can append NPC names
-- through Context.PriorityTargets; it is never copied into the player settings file.
local PriorityTargets = {
    -- "Example Boss",
}
State.PriorityTargets = PriorityTargets
Environment.BloxFruitPriorityTargets = PriorityTargets

local function LoadFactory(path)
    local factory = PreloadedFactories[path]
    assert(type(factory) == "function",
        "Module was not included in the source preflight: " .. tostring(path))
    return factory
end

local Enemies = workspace:WaitForChild("Enemies")
local Net = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Net")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local Context = {
    Env = Environment,
    HttpService = HttpService,
    LocalPlayer = LocalPlayer,
    Workspace = workspace,
    Enemies = Enemies,
    ReplicatedStorage = ReplicatedStorage,
    TweenService = TweenService,
    RunService = RunService,
    RegisterAttack = Net:WaitForChild("RE/RegisterAttack"),
    RegisterHit = Net:WaitForChild("RE/RegisterHit"),
    CommF = Remotes:WaitForChild("CommF_"),
    State = State,
    Generation = Generation,
    PriorityTargets = PriorityTargets,
    KeepUIConnection = KeepUIConnection,
    RegisterCleanup = function(callback) return State:RegisterCleanup(callback) end,
    SpawnTracked = function(callback) return State:SpawnTracked(callback) end,
}

local function Initialize(path, contextKey)
    local factory = LoadFactory(path)
    local success, result = pcall(factory, Context)
    assert(success, path .. " initialization failed: " .. tostring(result))

    if contextKey then
        Context[contextKey] = result
    end

    return result
end

local function GetLatestSourceRef()
    local nonce = HttpService:GenerateGUID(false)
    local metadataUrl = GITHUB_API_BASE .. "/branches?per_page=100&cache=" .. nonce
    local metadataSource = game:HttpGet(metadataUrl)
    local branches = HttpService:JSONDecode(metadataSource)
    local sha = nil

    assert(type(branches) == "table", "GitHub did not return a branch list.")
    for _, branch in ipairs(branches) do
        if type(branch) == "table" and branch.name == BRANCH_NAME
            and type(branch.commit) == "table" then
            sha = branch.commit.sha
            break
        end
    end

    assert(
        type(sha) == "string"
            and sha:match("^%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x$"),
        "GitHub did not return a valid commit SHA for the Rebuild branch."
    )

    return sha, nonce
end

local IsReloading = false

local function ReloadScript(OnFinished)
    local function NotifyFinished(success, errorMessage)
        if type(OnFinished) == "function" then
            pcall(OnFinished, success, errorMessage)
        end
    end

    if State.IsShuttingDown or IsReloading then
        NotifyFinished(false, "A reload is already running or the runtime is shutting down.")
        return false
    end

    IsReloading = true
    task.spawn(function()
        local success, errorMessage = pcall(function()
            -- Resolve the immutable commit first. If the GitHub API is
            -- unavailable or rate-limited, use the branch URL as a fallback.
            local nonce = HttpService:GenerateGUID(false)
            local sourceRef = BRANCH_NAME
            local resolved, latestRef, latestNonce = pcall(GetLatestSourceRef)
            if resolved then
                sourceRef = latestRef
                nonce = latestNonce
            else
                warn("[BF Runtime] Could not resolve the latest commit; falling back to the branch URL: "
                    .. tostring(latestRef))
            end

            local function FetchMain(ref)
                local url = RAW_REPOSITORY_BASE .. ref .. "/main.lua?reload=" .. nonce
                return game:HttpGet(url)
            end

            -- Fetch and compile the entry point before replacing the active runtime.
            local fetched, source = pcall(FetchMain, sourceRef)
            if not fetched and sourceRef ~= BRANCH_NAME then
                warn("[BF Runtime] Commit download failed; trying the branch URL: " .. tostring(source))
                sourceRef = BRANCH_NAME
                fetched, source = pcall(FetchMain, sourceRef)
            end
            assert(fetched, "Could not download main.lua: " .. tostring(source))

            local chunk, compileError = loadstring(source)
            assert(chunk, compileError or "Latest main.lua could not be compiled.")

            -- The new entry point preflights every required module before it
            -- shuts down this runtime. Do not report success until it is ready.
            Environment.BloxFruitSourceRef = sourceRef
            print("[BF Runtime] Reloading script from " .. sourceRef .. ".")
            chunk()

            local nextState = Environment.BloxFruitRuntimeState
            assert(type(nextState) == "table"
                and nextState ~= State
                and nextState.IsInitialized == true,
                Environment.BloxFruitReloadError
                    or "The new runtime returned before initialization completed.")
        end)

        if not success then
            Environment.BloxFruitSourceRef = nil
            Environment.BloxFruitReloadStatus = "failed"
            Environment.BloxFruitReloadError = tostring(errorMessage)
            warn("[BF Runtime] Reload failed: " .. tostring(errorMessage))
        end

        IsReloading = false
        NotifyFinished(success, errorMessage)
    end)

    return true
end

Context.ReloadScript = ReloadScript

local success, errorMessage = pcall(function()
    Context.Settings = Initialize("Settings")
    State.Settings = Context.Settings
    Environment.BloxFruitSettings = Context.Settings

    Context.TeamSelection = Initialize("TeamSelection")
    Context.TeamSelection:Start()

    local function QueueAutoLoadAfterTeleport()
        local Queue = Environment.queue_on_teleport or Environment.queueonteleport
        if type(Queue) ~= "function" then
            return false
        end

        local UserId = math.floor(tonumber(LocalPlayer.UserId) or 0)
        local Loader = 'local E=(type(getgenv)=="function" and getgenv()) or _G; local resume=E.BloxFruitResumeAutoFarmAfterSea2==true; local enabled=true; if type(readfile)=="function" then local ok,data=pcall(function() return game:GetService("HttpService"):JSONDecode(readfile("BF Script/' .. UserId .. '.json")) end); if ok and type(data)=="table" and tonumber(data.UserId)==' .. UserId .. ' and type(data.AutoLoadAfterTeleport)=="boolean" then enabled=data.AutoLoadAfterTeleport end end; if enabled then E.BloxFruitResumeAutoFarmAfterSea2=resume or nil; loadstring(game:HttpGet("' .. REPOSITORY_BASE .. 'main.lua?teleport=" .. tostring(os.clock())))() end'
        local Success = pcall(Queue, Loader)
        if not Success then
            warn("[BF Runtime] Could not queue automatic script loading for the next teleport.")
        end
        return Success
    end

    function Context.SetAutoLoadAfterTeleport(enabled)
        if enabled == true then
            return QueueAutoLoadAfterTeleport()
        end
        return true
    end

    if Context.Settings.Values.AutoLoadAfterTeleport == true then
        QueueAutoLoadAfterTeleport()
    end

    local SavedSettings = Context.Settings.Values
    Context.Config = {
        FarmWeapon = SavedSettings.FarmWeapon,
        AutoHakiEnabled = SavedSettings.AutoHakiEnabled == true,
        WalkOnWaterEnabled = SavedSettings.WalkOnWaterEnabled == true,
        NoclipEnabled = SavedSettings.NoclipEnabled == true,
        AutoStatEnabled = false,
        AutoStatAmount = SavedSettings.AutoStatAmount,
        AutoStatPriority = {
            SavedSettings.AutoStatPriority[1],
            SavedSettings.AutoStatPriority[2],
            SavedSettings.AutoStatPriority[3],
        },
        AllowPaidSubmarineTravel = SavedSettings.AllowPaidSubmarineTravel == true,
        AutoFarmEnabled = false,
    }
    State.Config = Context.Config

    Context.AutoHaki = Initialize("AutoHaki")
    Context.MiscMovement = Initialize("MiscMovement")

    Context.TargetSelector = Initialize("Features/TargetSelector")

    -- UI framework dependency order.
    Context.UITheme = Initialize("UI/Theme")
    Context.UILabel = Initialize("UI/Components/Label")
    Context.UIButton = Initialize("UI/Components/Button")
    Context.UIToggle = Initialize("UI/Components/Toggle")
    Context.UISlider = Initialize("UI/Components/Slider")
    Context.UIDropdown = Initialize("UI/Components/Dropdown")
    Context.UIInput = Initialize("UI/Components/Input")
    Context.UISection = Initialize("UI/Section")
    Context.UITab = Initialize("UI/Tab")
    Context.UIWindow = Initialize("UI/Window")
    UI = Initialize("UI/init")
    Context.UI = UI

    assert(Environment.BloxFruitLoaderToken == LoaderToken,
        "This loader was superseded by a newer execution.")

    Window = UI:CreateWindow({
        Title = "My Blox Fruit Script",
    })
    Context.Window = Window

    -- Gameplay dependencies are initialized before their feature tabs.
    Context.WeaponUtils = Initialize("WeaponUtils")
    Context.EnemyUtils = Initialize("EnemyUtils")
    Context.Movement = Initialize("Movement")
    Context.QuestData = Initialize("QuestData")
    Context.Bring = Initialize("Bring")
    State.Bring = Context.Bring
    Environment.BloxFruitBring = Context.Bring
    Context.SeaUnlock = Initialize("SeaUnlock")

    -- Tabs are created in this order: Farm -> Settings -> Misc.
    Initialize("AutoFarm")
    Context.SettingsTab = Window:CreateTab({ Name = "Settings" })

    Context.FastAttack = Initialize("FastAttack")
    State.FastAttack = Context.FastAttack
    Environment.BloxFruitFastAttack = Context.FastAttack
    Context.SettingsUI = Initialize("Features/SettingsUI")
    Context.MiscUI = Initialize("Features/MiscUI")
    Context.AutoStat = Initialize("AutoStat")

    State.FastAttack = Context.FastAttack
    State.Bring = Context.Bring
    State.PriorityTargets = PriorityTargets
    State.Window = Window
    State.UI = UI
end)

if not success then
    Environment.BloxFruitReloadStatus = "initialization-failed"
    Environment.BloxFruitReloadError = tostring(errorMessage)
    State:Shutdown("initialization-failed")
    warn("[BF Script] Initialization failed: " .. tostring(errorMessage))
    return
end

State.IsInitialized = true
Environment.BloxFruitReloadStatus = "ready"
Environment.BloxFruitReloadError = nil

print("[BF Script] Loaded build " .. string.sub(RequestedSourceRef, 1, 8) .. ". Farm, Settings and Misc tabs are ready.")
