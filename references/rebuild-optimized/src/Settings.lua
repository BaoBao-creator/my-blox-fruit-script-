-- Per-player user preferences stored by Roblox UserId.
-- Script-owned target-name lists remain runtime data and are never persisted as user preferences.

local SETTINGS_VERSION = 9
local VALID_STATS = {
    Melee = true,
    Defense = true,
    Sword = true,
    Gun = true,
    ["Demon Fruit"] = true,
    None = true,
}
local DEFAULT_STAT_PRIORITY = { "Melee", "Defense", "Sword" }

local function NormalizeStatPriority(values)
    local result = {}
    local used = {}
    for index = 1, 3 do
        local value = type(values) == "table" and values[index] or nil
        if not VALID_STATS[value] or (value ~= "None" and used[value]) then
            value = DEFAULT_STAT_PRIORITY[index]
            if used[value] then
                value = "None"
            end
        end
        result[index] = value
        if value ~= "None" then
            used[value] = true
        end
    end
    return result
end
local FARM_WEAPON_OPTIONS = {
    Melee = true,
    Sword = true,
    Gun = true,
    ["Blox Fruit"] = true,
}
local SETTINGS_FOLDER = "BF Script"

return function(Context)
    assert(type(Context) == "table", "Settings requires a shared Context.")
    local LocalPlayer = assert(Context.LocalPlayer, "Settings requires LocalPlayer.")
    local UserId = tonumber(LocalPlayer.UserId)
    assert(UserId and UserId > 0 and UserId % 1 == 0, "LocalPlayer.UserId must be a positive integer.")

    local Environment = type(Context.Env) == "table" and Context.Env or _G
    local HttpService = Context.HttpService or game:GetService("HttpService")
    local FileApi = type(Context.FileApi) == "table" and Context.FileApi or {}

    local function GetFileFunction(name)
        local callback = FileApi[name]
        if type(callback) == "function" then return callback end
        callback = Environment[name]
        if type(callback) == "function" then return callback end
        if Environment ~= _G and type(_G[name]) == "function" then return _G[name] end
        return nil
    end

    local readfile = GetFileFunction("readfile")
    local writefile = GetFileFunction("writefile")
    local makefolder = GetFileFunction("makefolder")
    local isfolder = GetFileFunction("isfolder")
    local FilePath = SETTINGS_FOLDER .. "/" .. tostring(math.floor(UserId)) .. ".json"

    local Values = {
        FarmWeapon = "Melee",
        AutoHakiEnabled = true,
        WalkOnWaterEnabled = false,
        NoclipEnabled = false,
        AutoStatAmount = 1,
        AutoStatPriority = { "Melee", "Defense", "Sword" },
        FastAttackEnabled = true,
        BringEnabled = true,
        BringOnlySelectedMobs = true,
        LockMobEnabled = true,
        AllowPaidSubmarineTravel = false,
        AutoLoadAfterTeleport = true,
        AutoSelectTeamEnabled = true,
        AutoSelectTeam = "Marines",
    }

    local function EnsureFolder()
        if type(isfolder) == "function" then
            local success, exists = pcall(isfolder, SETTINGS_FOLDER)
            if success and exists then return true end
        end
        if type(makefolder) == "function" then
            return pcall(makefolder, SETTINGS_FOLDER)
        end
        return false
    end

    local function Load()
        if type(readfile) ~= "function" then return end
        EnsureFolder()

        local readSuccess, raw = pcall(readfile, FilePath)
        if not readSuccess or type(raw) ~= "string" or raw == "" then return end

        local decodeSuccess, data = pcall(function()
            return HttpService:JSONDecode(raw)
        end)
        local version = type(data) == "table" and tonumber(data.Version) or nil
        if not decodeSuccess or type(data) ~= "table"
            or not version or version < 1 or version > SETTINGS_VERSION or version % 1 ~= 0
            or tonumber(data.UserId) ~= math.floor(UserId) then
            warn("[BF Settings] Saved settings are invalid or use an unsupported version; defaults will be used.")
            return
        end

        for _, key in ipairs({
            "AutoHakiEnabled",
            "WalkOnWaterEnabled",
            "NoclipEnabled",
            "FastAttackEnabled",
            "BringEnabled",
            "BringOnlySelectedMobs",
            "LockMobEnabled",
            "AllowPaidSubmarineTravel",
            "AutoLoadAfterTeleport",
            "AutoSelectTeamEnabled",
        }) do
            if type(data[key]) == "boolean" then Values[key] = data[key] end
        end

        if type(data.FarmWeapon) == "string" and FARM_WEAPON_OPTIONS[data.FarmWeapon] then
            Values.FarmWeapon = data.FarmWeapon
        end
        if type(data.AutoStatAmount) == "number" then
            Values.AutoStatAmount = math.clamp(math.floor(data.AutoStatAmount), 1, 1000)
        end
        if type(data.AutoStatPriority) == "table" then
            Values.AutoStatPriority = NormalizeStatPriority(data.AutoStatPriority)
        end

        if data.AutoSelectTeam == "Marines" or data.AutoSelectTeam == "Pirates" then
            Values.AutoSelectTeam = data.AutoSelectTeam
        end
    end

    local Settings = {}

    function Settings:Save()
        if type(writefile) ~= "function" then return false end
        EnsureFolder()

        local data = {
            Version = SETTINGS_VERSION,
            UserId = math.floor(UserId),
            FarmWeapon = Values.FarmWeapon,
            AutoHakiEnabled = Values.AutoHakiEnabled == true,
            WalkOnWaterEnabled = Values.WalkOnWaterEnabled == true,
            NoclipEnabled = Values.NoclipEnabled == true,
            AutoStatAmount = Values.AutoStatAmount,
            AutoStatPriority = {
                Values.AutoStatPriority[1],
                Values.AutoStatPriority[2],
                Values.AutoStatPriority[3],
            },
            FastAttackEnabled = Values.FastAttackEnabled == true,
            BringEnabled = Values.BringEnabled == true,
            BringOnlySelectedMobs = Values.BringOnlySelectedMobs == true,
            LockMobEnabled = Values.LockMobEnabled == true,
            AllowPaidSubmarineTravel = Values.AllowPaidSubmarineTravel == true,
            AutoLoadAfterTeleport = Values.AutoLoadAfterTeleport == true,
            AutoSelectTeamEnabled = Values.AutoSelectTeamEnabled == true,
            AutoSelectTeam = Values.AutoSelectTeam,
        }

        local encodeSuccess, encoded = pcall(function()
            return HttpService:JSONEncode(data)
        end)
        if not encodeSuccess then
            warn("[BF Settings] Could not encode settings: " .. tostring(encoded))
            return false
        end

        local writeSuccess, writeError = pcall(writefile, FilePath, encoded)
        if not writeSuccess then
            warn("[BF Settings] Could not save settings: " .. tostring(writeError))
            return false
        end
        return true
    end

    local function SetValue(key, enabled)
        assert(type(enabled) == "boolean", key .. " must be a boolean.")
        if Values[key] == enabled then return false end
        Values[key] = enabled
        Settings:Save()
        return true
    end

    function Settings:SetFarmWeapon(category)
        assert(type(category) == "string" and FARM_WEAPON_OPTIONS[category] == true,
            "Farm Weapon must be Melee, Sword, Gun, or Blox Fruit.")
        if Values.FarmWeapon == category then return false end
        Values.FarmWeapon = category
        Settings:Save()
        return true
    end

    function Settings:SetAutoHakiEnabled(enabled)
        return SetValue("AutoHakiEnabled", enabled)
    end

    function Settings:SetWalkOnWaterEnabled(enabled)
        return SetValue("WalkOnWaterEnabled", enabled)
    end

    function Settings:SetNoclipEnabled(enabled)
        return SetValue("NoclipEnabled", enabled)
    end

    function Settings:SetAutoStatAmount(amount)
        local value = tonumber(amount)
        assert(value and value == value, "Auto Stat amount must be a number.")
        value = math.clamp(math.floor(value), 1, 1000)
        if Values.AutoStatAmount == value then return false end
        Values.AutoStatAmount = value
        Settings:Save()
        return true
    end

    function Settings:SetAutoStatPriority(priority)
        assert(type(priority) == "table", "Auto Stat priority must be a table.")
        local normalized = NormalizeStatPriority(priority)
        for index = 1, 3 do
            if priority[index] ~= nil then
                assert(VALID_STATS[priority[index]], "Auto Stat priority contains an unsupported stat.")
            end
        end
        if Values.AutoStatPriority[1] == normalized[1]
            and Values.AutoStatPriority[2] == normalized[2]
            and Values.AutoStatPriority[3] == normalized[3] then
            return false
        end
        Values.AutoStatPriority = normalized
        Settings:Save()
        return true
    end

    function Settings:SetFastAttackEnabled(enabled)
        return SetValue("FastAttackEnabled", enabled)
    end

    function Settings:SetBringEnabled(enabled)
        return SetValue("BringEnabled", enabled)
    end

    function Settings:SetBringOnlySelectedMobs(enabled)
        return SetValue("BringOnlySelectedMobs", enabled)
    end

    function Settings:SetLockMobEnabled(enabled)
        return SetValue("LockMobEnabled", enabled)
    end

    function Settings:SetAllowPaidSubmarineTravel(enabled)
        return SetValue("AllowPaidSubmarineTravel", enabled)
    end

    function Settings:SetAutoLoadAfterTeleport(enabled)
        return SetValue("AutoLoadAfterTeleport", enabled)
    end

    function Settings:SetAutoSelectTeamEnabled(enabled)
        return SetValue("AutoSelectTeamEnabled", enabled)
    end

    function Settings:SetAutoSelectTeam(team)
        assert(team == "Marines" or team == "Pirates", "Auto Select Team must be Marines or Pirates.")
        if Values.AutoSelectTeam == team then return false end
        Values.AutoSelectTeam = team
        Settings:Save()
        return true
    end

    function Settings:GetFilePath()
        return FilePath
    end

    function Settings:IsPersistenceAvailable()
        return type(readfile) == "function" and type(writefile) == "function"
    end

    Load()
    if not Settings:IsPersistenceAvailable() then
        warn("[BF Settings] File persistence is unavailable; settings will remain in memory for this session.")
    end
    Settings.Values = Values
    return Settings
end
