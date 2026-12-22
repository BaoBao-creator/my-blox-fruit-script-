return function(Env)
    local HttpService = game:GetService("HttpService")
    local SETTINGS_FILE = "MyBloxFruitScript_Settings.json"
    local SETTINGS_VERSION = 10
    local HasFileStorage = type(readfile) == "function" and type(writefile) == "function"

    local ValidFarmWeapons = {
        Melee = true,
        Sword = true,
        Gun = true,
        ["Blox Fruit"] = true,
    }

    local function ReadSavedSettings()
        if not HasFileStorage then
            return nil
        end

        local ReadSuccess, Raw = pcall(readfile, SETTINGS_FILE)
        if not ReadSuccess or type(Raw) ~= "string" or Raw == "" then
            return nil
        end

        local DecodeSuccess, Data = pcall(function()
            return HttpService:JSONDecode(Raw)
        end)

        -- Versions 1 through 9 remain readable; version 10 updates the Bring default.
        if not DecodeSuccess or type(Data) ~= "table"
            or type(Data.Version) ~= "number"
            or Data.Version < 1 or Data.Version > SETTINGS_VERSION
            or Data.Version % 1 ~= 0 then
            warn("[BF Control] Saved settings file is invalid or uses an unsupported version.")
            return nil
        end

        return Data
    end

    local Config = Env.BloxFruitAutoAttack
    if type(Config) ~= "table" then
        Config = {}
        Env.BloxFruitAutoAttack = Config
    end

    -- Flush debounced changes from the currently running generation before loading disk values.
    local PreviousState = Env.BloxFruitCoreState
    if type(PreviousState) == "table" and type(PreviousState.FlushSettings) == "function" then
        pcall(PreviousState.FlushSettings)
    end

    local SavedSettings = ReadSavedSettings()
    if SavedSettings then
        if SavedSettings.AttackSpeed ~= nil then
            Config.AttackSpeed = SavedSettings.AttackSpeed
        end
        if SavedSettings.AttackRange ~= nil then
            Config.AttackRange = SavedSettings.AttackRange
        end
        if SavedSettings.AutoStatAmount ~= nil then
            Config.AutoStatAmount = SavedSettings.AutoStatAmount
        end
        if type(SavedSettings.AutoStatPriority) == "table" then
            Config.AutoStatPriority = SavedSettings.AutoStatPriority
        end
        if type(SavedSettings.FarmWeapon) == "string"
            and ValidFarmWeapons[SavedSettings.FarmWeapon] then
            Config.FarmWeapon = SavedSettings.FarmWeapon
        end
        if SavedSettings.FarmBringDistance ~= nil then
            local SavedDistance = tonumber(SavedSettings.FarmBringDistance)
            -- Earlier files used 300, then 200 as defaults; migrate those defaults to 125.
            if SavedSettings.Version < 4 and SavedDistance == 300 then
                SavedDistance = 200
            end
            if SavedSettings.Version < SETTINGS_VERSION and SavedDistance == 200 then
                SavedDistance = 125
            end
            Config.FarmBringDistance = SavedDistance
        end
        if type(SavedSettings.AutoHakiEnabled) == "boolean" then
            Config.AutoHakiEnabled = SavedSettings.AutoHakiEnabled
        end
        if type(SavedSettings.WalkOnWaterEnabled) == "boolean" then
            Config.WalkOnWaterEnabled = SavedSettings.WalkOnWaterEnabled
        end
        if type(SavedSettings.NoclipEnabled) == "boolean" then
            Config.NoclipEnabled = SavedSettings.NoclipEnabled
        end
        if type(SavedSettings.AllowPaidSubmarineTravel) == "boolean" then
            Config.AllowPaidSubmarineTravel = SavedSettings.AllowPaidSubmarineTravel
        end
        if type(SavedSettings.RaidSettings) == "table" then
            Config.RaidSettings = SavedSettings.RaidSettings
        end
        if type(SavedSettings.AutoStoreFruitEnabled) == "boolean" then
            Config.AutoStoreFruitEnabled = SavedSettings.AutoStoreFruitEnabled
        end
    end

    if type(Config.RaidSettings) ~= "table" then
        Config.RaidSettings = {}
    end

    local StatOptions = {
        { Label = "Melee", Value = "Melee" },
        { Label = "Defense", Value = "Defense" },
        { Label = "Sword", Value = "Sword" },
        { Label = "Gun", Value = "Gun" },
        { Label = "Blox Fruit", Value = "Demon Fruit" },
        { Label = "None", Value = "None" },
    }

    local ValidStatValues = {}
    local StatLabels = {}
    for _, Option in ipairs(StatOptions) do
        ValidStatValues[Option.Value] = true
        StatLabels[Option.Value] = Option.Label
    end

    local DefaultPriority = { "Melee", "Defense", "Sword" }

    -- Auto Farm/attack/stat toggles are session-only; Bring and Haki preferences persist.
    Config.Enabled = false
    Config.FreezeTargets = nil
    Config.AutoStatEnabled = false
    Config.AutoFarmEnabled = false
    if SavedSettings and type(SavedSettings.AutoFarmBringEnabled) == "boolean" then
        Config.AutoFarmBringEnabled = SavedSettings.AutoFarmBringEnabled
    else
        Config.AutoFarmBringEnabled = true
    end
    Config.AutoHakiEnabled = Config.AutoHakiEnabled ~= false
    Config.WalkOnWaterEnabled = Config.WalkOnWaterEnabled == true
    Config.NoclipEnabled = Config.NoclipEnabled == true
    Config.AllowPaidSubmarineTravel = Config.AllowPaidSubmarineTravel == true
    Config.AutoStoreFruitEnabled = Config.AutoStoreFruitEnabled == true
    Config.AttackSpeed = math.clamp(tonumber(Config.AttackSpeed) or 0.12, 0.12, 0.14)
    Config.AttackRange = math.clamp(tonumber(Config.AttackRange) or 60, 55, 60)
    Config.AutoStatAmount = math.clamp(math.floor(tonumber(Config.AutoStatAmount) or 1), 1, 1000)
    Config.FarmWeapon = ValidFarmWeapons[Config.FarmWeapon] and Config.FarmWeapon or "Melee"
    Config.FarmBringDistance = math.clamp(
        math.floor((tonumber(Config.FarmBringDistance) or 125) / 10 + 0.5) * 10,
        30,
        1000
    )

    if type(Config.AutoStatPriority) ~= "table" then
        Config.AutoStatPriority = {}
    end

    local UsedPriorities = {}
    for Index = 1, 3 do
        local Value = Config.AutoStatPriority[Index]
        if not ValidStatValues[Value] then
            Value = DefaultPriority[Index]
        end

        if Value ~= "None" and UsedPriorities[Value] then
            for _, DefaultValue in ipairs(DefaultPriority) do
                if not UsedPriorities[DefaultValue] then
                    Value = DefaultValue
                    break
                end
            end
        end

        Config.AutoStatPriority[Index] = Value
        if Value ~= "None" then
            UsedPriorities[Value] = true
        end
    end

    local State = Env.BloxFruitCoreState
    if type(State) ~= "table" then
        State = {
            Generation = 0,
            TargetCount = 0,
        }
        Env.BloxFruitCoreState = State
    end

    -- Invalidate old workers before cleanup so no new cycles start during reload.
    State.Generation = (State.Generation or 0) + 1

    -- Stop active Raid workers before shared modules disconnect and the UI is rebuilt.
    -- Then stop active movement/misc systems before disconnecting their shared events.
    if type(State.StopRaid) == "function" then
        pcall(State.StopRaid)
    end
    if type(State.StopMisc) == "function" then
        pcall(State.StopMisc)
    end
    if type(State.StopMovement) == "function" then
        pcall(State.StopMovement)
    end
    if type(State.StopNoclip) == "function" then
        pcall(State.StopNoclip)
    end
    if type(State.StopPvp) == "function" then
        pcall(State.StopPvp)
    end

    State.StopRaid = nil
    State.RaidFruitPreparationBusy = false
    State.AutoStoreFruitBusy = false
    State.SetAutoFarmEnabled = nil
    State.RaidAutomationEnabled = false
    State.RaidAttackEnabled = false
    State.RaidTargetFilter = nil
    State.StopMisc = nil
    State.StopMovement = nil
    State.StopNoclip = nil
    State.StopPvp = nil
    State.FlushSettings = nil

    -- One-time compatibility cleanup: restore properties saved by older freeze
    -- versions, then discard their obsolete NPC state.
    local LegacyFrozenNPCs = State.FrozenNPCs
    if type(LegacyFrozenNPCs) == "table" then
        for _, Saved in pairs(LegacyFrozenNPCs) do
            if type(Saved) == "table" then
                local Humanoid = Saved.Humanoid
                if Humanoid and Humanoid.Parent then
                    pcall(function()
                        if Saved.WalkSpeed ~= nil then Humanoid.WalkSpeed = Saved.WalkSpeed end
                        if Saved.JumpPower ~= nil then Humanoid.JumpPower = Saved.JumpPower end
                        if Saved.JumpHeight ~= nil then Humanoid.JumpHeight = Saved.JumpHeight end
                        if Saved.AutoRotate ~= nil then Humanoid.AutoRotate = Saved.AutoRotate end
                    end)
                end
                local RootPart = Saved.RootPart
                if RootPart and RootPart.Parent then
                    local LegacyForce = RootPart:FindFirstChild("BF_FastAttackFreeze")
                    if LegacyForce then
                        pcall(function() LegacyForce:Destroy() end)
                    end
                end
            end
        end
    end
    State.FrozenNPCs = nil
    State.BringPendingTargets = nil
    State.BringRejectedTargets = nil
    State.AutoFarmLockEnabled = nil
    State.RegisterHit = nil
    State.HitId = nil
    State.HookInstalled = nil
    State.HookError = nil
    State.LastError = nil
    State.ManualFastAttackEnabled = false
    State.AutoFarmAttackEnabled = false
    State.AutoFarmTargetName = nil

    if type(State.UIConnections) == "table" then
        for _, Connection in ipairs(State.UIConnections) do
            pcall(function()
                Connection:Disconnect()
            end)
        end
    end
    State.UIConnections = {}

    State.Config = Config
    State.TargetCount = 0

    local Generation = State.Generation

    local function KeepUIConnection(Connection)
        State.UIConnections[#State.UIConnections + 1] = Connection
        return Connection
    end

    local SaveQueued = false

    local function WriteSettingsNow()
        if not HasFileStorage or State.Generation ~= Generation then
            return false
        end

        local Data = {
            Version = SETTINGS_VERSION,
            AttackSpeed = Config.AttackSpeed,
            AttackRange = Config.AttackRange,
            AutoStatAmount = Config.AutoStatAmount,
            AutoStatPriority = {
                Config.AutoStatPriority[1],
                Config.AutoStatPriority[2],
                Config.AutoStatPriority[3],
            },
            FarmWeapon = Config.FarmWeapon,
            FarmBringDistance = Config.FarmBringDistance,
            AutoHakiEnabled = Config.AutoHakiEnabled == true,
            WalkOnWaterEnabled = Config.WalkOnWaterEnabled == true,
            NoclipEnabled = Config.NoclipEnabled == true,
            AutoFarmBringEnabled = Config.AutoFarmBringEnabled == true,
            AllowPaidSubmarineTravel = Config.AllowPaidSubmarineTravel == true,
            AutoStoreFruitEnabled = Config.AutoStoreFruitEnabled == true,
            RaidSettings = Config.RaidSettings,
        }

        local EncodeSuccess, Encoded = pcall(function()
            return HttpService:JSONEncode(Data)
        end)
        if not EncodeSuccess then
            warn("[BF Control] Could not encode settings: " .. tostring(Encoded))
            return false
        end

        local WriteSuccess, WriteError = pcall(writefile, SETTINGS_FILE, Encoded)
        if not WriteSuccess then
            warn("[BF Control] Could not save settings: " .. tostring(WriteError))
            return false
        end

        return true
    end

    local function FlushSettings()
        SaveQueued = false
        return WriteSettingsNow()
    end

    State.FlushSettings = FlushSettings

    local function SaveSettings()
        if not HasFileStorage then
            return false
        end

        if SaveQueued then
            return true
        end

        SaveQueued = true
        task.delay(0.7, function()
            SaveQueued = false
            WriteSettingsNow()
        end)

        return true
    end

    if not HasFileStorage then
        warn("[BF Control] Persistent settings unavailable: executor must support readfile and writefile.")
    end

    return {
        Config = Config,
        State = State,
        Generation = Generation,
        StatOptions = StatOptions,
        StatLabels = StatLabels,
        KeepUIConnection = KeepUIConnection,
        SaveSettings = SaveSettings,
    }
end
