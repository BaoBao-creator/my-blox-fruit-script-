-- Auto Stat UI/configuration smoke test.
-- Uses mock controls and does not issue any AddPoint request.

local SOURCE = "https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/feature/full-script-optimization/src/AutoStat.lua"
local chunk, compileError = loadstring(game:HttpGet(SOURCE .. "?test=" .. tostring(os.clock())))
assert(chunk, compileError)
local autoStatFactory = chunk()

local controls = {}
local section = {}
function section:Label(options)
    local control = {
        Name = options.Text,
        Text = options.Text,
        SetText = function(self, value) self.Text = value end,
        IsDestroyed = function() return false end,
    }
    controls.Status = control
    return control
end
function section:Toggle(options)
    local control = {
        Name = options.Name,
        Value = options.Default,
        Options = options,
        SetValue = function(self, value) self.Value = value end,
        IsDestroyed = function() return false end,
    }
    controls[options.Name] = control
    return control
end
function section:Input(options)
    local control = {
        Name = options.Name,
        Value = options.Default,
        Options = options,
        SetValue = function(self, value) self.Value = value end,
    }
    controls[options.Name] = control
    return control
end
function section:Dropdown(options)
    local control = {
        Name = options.Name,
        Value = options.Default,
        Options = options,
        SetValue = function(self, value) self.Value = value end,
        GetValue = function(self) return self.Value end,
    }
    controls[options.Name] = control
    return control
end

local config = {
    AutoStatEnabled = false,
    AutoStatAmount = 1,
    AutoStatPriority = { "Melee", "Defense", "Sword" },
}
local settings = {
    Values = {
        AutoStatAmount = 1,
        AutoStatPriority = { "Melee", "Defense", "Sword" },
    },
    SetAutoStatAmount = function(self, value)
        self.Values.AutoStatAmount = value
    end,
    SetAutoStatPriority = function(self, values)
        self.Values.AutoStatPriority = { values[1], values[2], values[3] }
    end,
}
local worker
local cleanup
local state = { Generation = 3, IsShuttingDown = false }
local context = {
    Config = config,
    Settings = settings,
    State = state,
    LocalPlayer = { FindFirstChild = function() return nil end },
    CommF = { InvokeServer = function() error("AutoStat test must not invoke the server.") end },
    Generation = 3,
    MiscUI = { StatSection = section },
    SpawnTracked = function(callback) worker = callback end,
    RegisterCleanup = function(callback) cleanup = callback end,
}

local controller = autoStatFactory(context)
assert(type(worker) == "function", "Auto Stat should register its worker.")
assert(type(cleanup) == "function", "Auto Stat should register cleanup with the runtime.")
assert(controls["Auto Stat"].Value == false, "Auto Stat should start OFF.")
assert(controls["Points / Batch"].Value == "1", "Auto Stat batch size should default to 1.")
assert(controls["Priority 1"].Value == "Melee", "Priority 1 should default to Melee.")
assert(controls["Priority 2"].Value == "Defense", "Priority 2 should default to Defense.")
assert(controls["Priority 3"].Value == "Sword", "Priority 3 should default to Sword.")

controls["Auto Stat"].Options.Callback(true)
assert(config.AutoStatEnabled == true and controls.Status.Text == "WAITING...",
    "Auto Stat toggle should update session state and status.")

controls["Points / Batch"].Options.Callback("37")
assert(config.AutoStatAmount == 37 and settings.Values.AutoStatAmount == 37,
    "Batch size should update Config and persisted settings.")
assert(controls["Points / Batch"].Value == "37", "Batch size input should normalize its displayed value.")

controls["Priority 2"].Options.Callback("Blox Fruit")
assert(config.AutoStatPriority[2] == "Demon Fruit"
    and settings.Values.AutoStatPriority[2] == "Demon Fruit",
    "Blox Fruit should map to the server's Demon Fruit stat name.")

controls["Priority 1"].Options.Callback("Blox Fruit")
assert(config.AutoStatPriority[1] == "Melee" and controls["Priority 1"].Value == "Melee",
    "A duplicate priority should be rejected and the previous selection restored.")

controller:Destroy()
assert(config.AutoStatEnabled == false and controls.Status.Text == "OFF",
    "Destroying Auto Stat should leave the session toggle OFF.")
cleanup()
assert(config.AutoStatEnabled == false, "Runtime cleanup should be safe after explicit destruction.")

print("[BF Auto Stat Test] UI, priority validation and persistence callbacks passed.")
