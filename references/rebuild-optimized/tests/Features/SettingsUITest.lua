-- Settings UI structure and callback smoke test.
-- Uses fake Tab/Section hosts so it can run without a live Roblox UI.

local SOURCE = "https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/feature/full-script-optimization/src/Features/SettingsUI.lua"
local chunk, compileError = loadstring(game:HttpGet(SOURCE .. "?test=" .. tostring(os.clock())))
assert(chunk, compileError)
local settingsUIFactory = chunk()

local sections = {}
local controls = {}
local byName = {}

local function createHost(name)
    local host = { Name = name }
    function host:Dropdown(options)
        local control = { Host = self.Name, Kind = "Dropdown", Options = options }
        controls[#controls + 1] = control
        byName[options.Name] = control
        return control
    end
    function host:Toggle(options)
        local control = { Host = self.Name, Kind = "Toggle", Options = options }
        controls[#controls + 1] = control
        byName[options.Name] = control
        return control
    end
    return host
end

local SettingsTab = createHost("Settings Tab")
function SettingsTab:CreateSection(options)
    sections[#sections + 1] = options.Name
    return createHost(options.Name)
end

local values = {
    FarmWeapon = "Melee",
    FastAttackEnabled = true,
    BringEnabled = true,
    BringOnlySelectedMobs = true,
    LockMobEnabled = true,
    AutoHakiEnabled = true,
    AllowPaidSubmarineTravel = false,
    AutoLoadAfterTeleport = true,
}
local Settings = { Values = values }
local saveCalls = {}
local function save(name, value)
    saveCalls[#saveCalls + 1] = name
    values[name] = value
end
function Settings:SetFarmWeapon(value) save("FarmWeapon", value) end
function Settings:SetFastAttackEnabled(value) save("FastAttackEnabled", value) end
function Settings:SetAutoHakiEnabled(value) save("AutoHakiEnabled", value) end
function Settings:SetAutoLoadAfterTeleport(value) save("AutoLoadAfterTeleport", value) end
function Settings:SetAllowPaidSubmarineTravel(value) save("AllowPaidSubmarineTravel", value) end

local bringCalls = {}
local Bring = {
    SetEnabled = function(_, value) bringCalls.Bring = value end,
    SetOnlySelectedMobs = function(_, value) bringCalls.OnlySelected = value end,
    SetLockEnabled = function(_, value) bringCalls.Lock = value end,
}
local refreshCalls = 0
local State = {
    RefreshFarmFastAttack = function() refreshCalls = refreshCalls + 1 end,
}
local config = { FarmWeapon = "Melee", AutoHakiEnabled = true, AllowPaidSubmarineTravel = false }
local result = settingsUIFactory({
    SettingsTab = SettingsTab,
    Settings = Settings,
    Config = config,
    Bring = Bring,
    State = State,
})

assert(#sections == 2 and sections[1] == "Farm Setting" and sections[2] == "Tween",
    "Settings should create Farm Setting and Tween sections in order.")
assert(byName["Farm Weapon"].Host == "Farm Setting", "Farm Weapon must belong to Farm Setting.")
assert(byName["Fast Attack"].Host == "Farm Setting", "Fast Attack must belong to Farm Setting.")
assert(byName["Bring"].Host == "Farm Setting", "Bring must belong to Farm Setting.")
assert(byName["Bring Only Selected Mob"].Host == "Farm Setting", "Bring Only Selected Mob must belong to Farm Setting.")
assert(byName["Lock Mob"].Host == "Farm Setting", "Lock Mob must belong to Farm Setting.")
assert(byName["Auto Haki"].Host == "Farm Setting", "Auto Haki must belong to Farm Setting.")
assert(byName["Allow Paid Submarine Route"].Host == "Tween", "Paid submarine route must belong to Tween.")
assert(byName["Auto Load Script"] == nil, "Auto Load Script must be owned by the Misc tab, not Settings.")

byName["Farm Weapon"].Options.Callback("Sword")
assert(values.FarmWeapon == "Sword" and config.FarmWeapon == "Sword" and result.Tab == SettingsTab,
    "Farm Weapon selection should update runtime Config and persist through Settings.")
byName["Fast Attack"].Options.Callback(false)
assert(values.FastAttackEnabled == false and refreshCalls == 1, "Fast Attack should persist and refresh Auto Farm.")
byName["Bring"].Options.Callback(false)
byName["Bring Only Selected Mob"].Options.Callback(false)
byName["Lock Mob"].Options.Callback(false)
byName["Auto Haki"].Options.Callback(false)
assert(values.AutoHakiEnabled == false and config.AutoHakiEnabled == false,
    "Auto Haki should update runtime Config and persisted Settings.")
assert(bringCalls.Bring == false and bringCalls.OnlySelected == false and bringCalls.Lock == false,
    "Farm Bring settings should call the matching Bring APIs.")
byName["Allow Paid Submarine Route"].Options.Callback(true)
assert(config.AllowPaidSubmarineTravel == true and values.AllowPaidSubmarineTravel == true,
    "The paid-route toggle should update runtime Config and persisted Settings.")
assert(result.PaidRoutesToggle == byName["Allow Paid Submarine Route"],
    "The Tween section should expose its paid-route toggle.")
print("[BF Settings UI Test] Sections, control placement and callbacks passed.")
