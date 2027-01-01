-- My Blox Fruit Script - minimal root runtime.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
assert(LocalPlayer, "[BF Script] LocalPlayer is unavailable.")

local Environment = (type(getgenv) == "function" and getgenv()) or _G
local REPOSITORY_OWNER = "BaoBao-creator"
local REPOSITORY_NAME = "my-blox-fruit-script-"
local BRANCH_NAME = "main"
local RAW_REPOSITORY_BASE = "https://raw.githubusercontent.com/" .. REPOSITORY_OWNER .. "/" .. REPOSITORY_NAME .. "/"
local GITHUB_API_BASE = "https://api.github.com/repos/" .. REPOSITORY_OWNER .. "/" .. REPOSITORY_NAME

local function GenerateNonce()
    return HttpService:GenerateGUID(false)
end

local function IsCommitSha(value)
    return type(value) == "string"
        and value:match("^%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil
end

local function ResolveLatestSourceRef()
    local url = GITHUB_API_BASE .. "/git/ref/heads/" .. BRANCH_NAME .. "?cache=" .. GenerateNonce()
    local response = HttpService:JSONDecode(game:HttpGet(url))
    local sha = type(response) == "table"
        and type(response.object) == "table"
        and response.object.sha

    assert(IsCommitSha(sha), "GitHub did not return a valid main-branch commit SHA.")
    return sha
end

local RequestedSourceRef = Environment.BloxFruitSourceRef
Environment.BloxFruitSourceRef = nil

if not IsCommitSha(RequestedSourceRef) and RequestedSourceRef ~= BRANCH_NAME then
    local resolved, latestRef = pcall(ResolveLatestSourceRef)
    if resolved then
        RequestedSourceRef = latestRef
    else
        RequestedSourceRef = BRANCH_NAME
        warn("[BF Runtime] Could not resolve an immutable source SHA; using the main branch URL: "
            .. tostring(latestRef))
    end
end

local SourceBase = RAW_REPOSITORY_BASE .. RequestedSourceRef .. "/src/"
local PreflightNonce = GenerateNonce()
local MODULE_PATHS = {
    "FastAttack",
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
    "Features/SettingsUI",
    "Features/MiscUI",
}

local PreviousState = Environment.BloxFruitRuntimeState
local PreviousGeneration = tonumber(type(PreviousState) == "table" and PreviousState.Generation) or 0
local LoaderToken = (tonumber(Environment.BloxFruitLoaderToken) or 0) + 1
Environment.BloxFruitLoaderToken = LoaderToken
Environment.BloxFruitReloadStatus = "preflighting"
Environment.BloxFruitReloadError = nil

local PreloadedFactories = {}

local function PreflightModules()
    for _, path in ipairs(MODULE_PATHS) do
        local url = SourceBase .. path .. ".lua?preflight=" .. PreflightNonce
        local source = game:HttpGet(url)
        assert(type(source) == "string" and source ~= "",
            "GitHub returned an empty source for " .. path .. ".")

        local chunk, compileError = loadstring(source)
        assert(chunk, compileError or ("Could not compile " .. path .. "."))

        local success, factory = pcall(chunk)
        assert(success, path .. " module evaluation failed: " .. tostring(factory))
        assert(type(factory) == "function",
            path .. " must return an initializer function.")

        PreloadedFactories[path] = factory
    end
end

local preflightSuccess, preflightError = pcall(PreflightModules)
if not preflightSuccess then
    local message = "Source preflight failed: " .. tostring(preflightError)
    Environment.BloxFruitReloadError = message

    if type(PreviousState) == "table"
        and PreviousState.IsInitialized == true
        and PreviousState.IsShuttingDown ~= true then
        Environment.BloxFruitReloadStatus = "ready"
    else
        Environment.BloxFruitReloadStatus = "preflight-failed"
    end

    warn("[BF Runtime] " .. message .. "; the previous runtime was preserved.")
    return
end

if Environment.BloxFruitLoaderToken ~= LoaderToken then
    return
end

if type(PreviousState) == "table" and type(PreviousState.Shutdown) == "function" then
    pcall(PreviousState.Shutdown, PreviousState, "reload")
elseif type(PreviousState) == "table" then
    for _, key in ipairs({ "StopFastAttack", "StopAutoFarm", "StopBring", "StopMovement" }) do
        local callback = PreviousState[key]
        if type(callback) == "function" then
            pcall(callback)
        end
    end

    for thread in pairs(PreviousState.Threads or {}) do
        pcall(task.cancel, thread)
    end

    local previousWindow = Environment.MyBloxFruitScriptUIWindow
    if type(previousWindow) == "table" and type(previousWindow.Destroy) == "function" then
        pcall(previousWindow.Destroy, previousWindow)
    end
end

if Environment.BloxFruitLoaderToken ~= LoaderToken then
    return
end

Environment.BloxFruitReloadStatus = "replacing"

local UI
local Window

local State = {
    Generation = PreviousGeneration + 1,
    IsShuttingDown = false,
    IsInitialized = false,
    UIConnections = {},
    Threads = {},
    CleanupCallbacks = {},
    StopFastAttack = nil,
    FastAttack = nil,
}

Environment.BloxFruitRuntimeState = State

local function Traceback(message)
    if debug and type(debug.traceback) == "function" then
        return debug.traceback(tostring(message), 2)
    end
    return tostring(message)
end

function State:SpawnTracked(callback)
    assert(type(callback) == "function", "SpawnTracked expects a function.")
    if self.IsShuttingDown then
        return nil
    end

    local thread
    thread = coroutine.create(function()
        local success, result = xpcall(callback, Traceback)
        self.Threads[thread] = nil
        if not success then
            warn("[BF Runtime] Tracked worker failed: " .. tostring(result))
        end
    end)

    self.Threads[thread] = true
    local spawned, spawnResult = pcall(task.spawn, thread)
    if not spawned then
        self.Threads[thread] = nil
        warn("[BF Runtime] Could not start a tracked worker: " .. tostring(spawnResult))
        return nil
    end

    return thread
end

function State:CancelTracked(thread)
    if not thread or self.Threads[thread] ~= true then
        return false
    end

    self.Threads[thread] = nil
    local success, errorMessage = pcall(task.cancel, thread)
    if not success then
        warn("[BF Runtime] Could not cancel a tracked worker: " .. tostring(errorMessage))
    end
    return success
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
    self.IsInitialized = false
    self.ShutdownReason = reason or "unspecified"
    self.Generation = (tonumber(self.Generation) or 0) + 1

    if reason == "close" then
        Environment.BloxFruitLoaderToken = (tonumber(Environment.BloxFruitLoaderToken) or 0) + 1
    end

    local function RunSafely(callback, label)
        if type(callback) ~= "function" then
            return
        end
        local success, errorMessage = pcall(callback)
        if not success then
            warn("[BF Runtime] " .. label .. " cleanup failed: " .. tostring(errorMessage))
        end
    end

    RunSafely(self.StopFastAttack, "FastAttack")

    for index = #self.CleanupCallbacks, 1, -1 do
        local callback = self.CleanupCallbacks[index]
        self.CleanupCallbacks[index] = nil
        RunSafely(callback, "Registered")
    end

    for index = #self.UIConnections, 1, -1 do
        local connection = self.UIConnections[index]
        self.UIConnections[index] = nil
        if connection and connection.Connected then
            pcall(function()
                connection:Disconnect()
            end)
        end
    end

    for thread in pairs(self.Threads) do
        self:CancelTracked(thread)
    end

    if UI and type(UI.Destroy) == "function" then
        RunSafely(function() UI:Destroy() end, "UI")
    elseif Window and type(Window.Destroy) == "function" then
        RunSafely(function() Window:Destroy() end, "Window")
    end

    if Environment.BloxFruitFastAttack == self.FastAttack then
        Environment.BloxFruitFastAttack = nil
    end
    if Environment.BloxFruitPriorityTargets == self.PriorityTargets then
        Environment.BloxFruitPriorityTargets = nil
    end
    if Environment.BloxFruitRuntimeState == self then
        Environment.BloxFruitRuntimeState = nil
    end

    self.FastAttack = nil
    self.PriorityTargets = nil
    self.StopFastAttack = nil
    self.UI = nil
    self.Window = nil
    self.CleanupCallbacks = {}

    Environment.BloxFruitReloadStatus = "closed"
    return true
end

local function Initialize(path, context)
    local factory = PreloadedFactories[path]
    assert(type(factory) == "function",
        "Module was not included in source preflight: " .. tostring(path))

    local success, result = pcall(factory, context)
    assert(success, path .. " initialization failed: " .. tostring(result))
    return result
end

local PriorityTargets = {}
State.PriorityTargets = PriorityTargets
Environment.BloxFruitPriorityTargets = PriorityTargets

local Enemies = workspace:WaitForChild("Enemies")
local Net = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Net")

local Context = {
    Env = Environment,
    LocalPlayer = LocalPlayer,
    Workspace = workspace,
    UserInputService = UserInputService,
    Enemies = Enemies,
    State = State,
    Generation = State.Generation,
    PriorityTargets = PriorityTargets,
    RegisterAttack = Net:WaitForChild("RE/RegisterAttack"),
    RegisterHit = Net:WaitForChild("RE/RegisterHit"),
    SpawnTracked = function(callback)
        return State:SpawnTracked(callback)
    end,
    CancelTracked = function(thread)
        return State:CancelTracked(thread)
    end,
    RegisterCleanup = function(callback)
        return State:RegisterCleanup(callback)
    end,
}

local IsReloading = false
local ReloadGeneration = 0

local function ReloadScript()
    local currentStatus = Environment.BloxFruitReloadStatus
    if IsReloading or currentStatus == "reloading"
        or currentStatus == "preflighting"
        or currentStatus == "replacing" then
        return false
    end

    IsReloading = true
    ReloadGeneration = ReloadGeneration + 1
    local requestGeneration = ReloadGeneration
    local startingLoaderToken = tonumber(Environment.BloxFruitLoaderToken) or 0
    local previousRuntime = Environment.BloxFruitRuntimeState
    Environment.BloxFruitReloadStatus = "reloading"
    Environment.BloxFruitReloadError = nil

    task.spawn(function()
        local success, errorMessage = pcall(function()
            local sourceRef
            local resolved, latestRef = pcall(ResolveLatestSourceRef)
            if resolved then
                sourceRef = latestRef
            else
                sourceRef = BRANCH_NAME
                warn("[BF Runtime] Could not resolve the latest commit; reloading from main: "
                    .. tostring(latestRef))
            end

            local nonce = GenerateNonce()
            local sourceUrl = RAW_REPOSITORY_BASE .. sourceRef .. "/main.lua?reload=" .. nonce
            local source = game:HttpGet(sourceUrl)
            local chunk, compileError = loadstring(source)
            assert(chunk, compileError or "The latest main.lua could not be compiled.")

            if requestGeneration ~= ReloadGeneration
                or (tonumber(Environment.BloxFruitLoaderToken) or 0) ~= startingLoaderToken then
                return
            end

            Environment.BloxFruitSourceRef = sourceRef
            chunk()

            local nextState = Environment.BloxFruitRuntimeState
            assert(type(nextState) == "table"
                and nextState ~= previousRuntime
                and nextState.IsInitialized == true,
                Environment.BloxFruitReloadError
                    or "The new runtime did not finish initialization.")
        end)

        if requestGeneration == ReloadGeneration then
            IsReloading = false
            if not success then
                Environment.BloxFruitReloadError = tostring(errorMessage)
                local activeState = Environment.BloxFruitRuntimeState

                if type(activeState) == "table"
                    and activeState.IsInitialized == true
                    and activeState.IsShuttingDown ~= true then
                    Environment.BloxFruitReloadStatus = "ready"
                else
                    Environment.BloxFruitReloadStatus = "reload-failed"
                end

                warn("[BF Runtime] Reload failed: " .. tostring(errorMessage))
            end
        end
    end)

    return true
end

local function CloseScript()
    local activeState = Environment.BloxFruitRuntimeState
    if type(activeState) ~= "table" or type(activeState.Shutdown) ~= "function" then
        return false
    end
    return activeState:Shutdown("close")
end

local function GetStatus()
    local status = Environment.BloxFruitReloadStatus
    if status == "reloading" or status == "preflighting" or status == "replacing" then
        return "Reloading"
    end

    local activeState = Environment.BloxFruitRuntimeState
    if type(activeState) == "table"
        and activeState.IsInitialized == true
        and activeState.IsShuttingDown ~= true then
        return "Running"
    end

    return "Closed"
end

local Lifecycle = type(Environment.BloxFruitScriptAPI) == "table"
    and Environment.BloxFruitScriptAPI
    or {}

Lifecycle.Version = "1.0.0"
Lifecycle.Reload = ReloadScript
Lifecycle.Close = CloseScript
Lifecycle.GetStatus = GetStatus
Context.Lifecycle = Lifecycle

local initializationSuccess, initializationError = pcall(function()
    Context.UITheme = Initialize("UI/Theme", Context)
    Context.UILabel = Initialize("UI/Components/Label", Context)
    Context.UIButton = Initialize("UI/Components/Button", Context)
    Context.UIToggle = Initialize("UI/Components/Toggle", Context)
    Context.UISlider = Initialize("UI/Components/Slider", Context)
    Context.UIDropdown = Initialize("UI/Components/Dropdown", Context)
    Context.UIInput = Initialize("UI/Components/Input", Context)
    Context.UISection = Initialize("UI/Section", Context)
    Context.UITab = Initialize("UI/Tab", Context)
    Context.UIWindow = Initialize("UI/Window", Context)
    UI = Initialize("UI/init", Context)
    State.UI = UI

    assert(Environment.BloxFruitLoaderToken == LoaderToken,
        "This loader was superseded by a newer execution.")

    Window = UI:CreateWindow({
        Title = "My Blox Fruit Script",
    })
    State.Window = Window
    Context.Window = Window

    Context.TargetSelector = Initialize("Features/TargetSelector", Context)
    Context.FastAttack = Initialize("FastAttack", Context)
    State.FastAttack = Context.FastAttack
    State.StopFastAttack = function()
        Context.FastAttack:Destroy()
    end
    Environment.BloxFruitFastAttack = Context.FastAttack

    Context.SettingsUI = Initialize("Features/SettingsUI", Context)
    Context.MiscUI = Initialize("Features/MiscUI", Context)
end)

if not initializationSuccess then
    Environment.BloxFruitReloadError = tostring(initializationError)
    State:Shutdown("initialization-failed")
    Environment.BloxFruitReloadStatus = "initialization-failed"
    warn("[BF Script] Initialization failed: " .. tostring(initializationError))
    return
end

State.IsInitialized = true
Environment.BloxFruitScriptAPI = Lifecycle
Environment.BloxFruitReloadStatus = "ready"
Environment.BloxFruitReloadError = nil

print("[BF Script] Loaded " .. string.sub(RequestedSourceRef, 1, 8)
    .. ". Setting and Misc tabs are ready.")
