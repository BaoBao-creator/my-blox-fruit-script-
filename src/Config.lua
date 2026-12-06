return function(Env)
    local Config = Env.BloxFruitAutoAttack
    if type(Config) ~= "table" then
        Config = {}
        Env.BloxFruitAutoAttack = Config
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

    Config.Enabled = false
    Config.AutoStatEnabled = false
    Config.AttackSpeed = math.clamp(tonumber(Config.AttackSpeed) or 0.12, 0.08, 0.50)
    Config.AttackRange = math.clamp(tonumber(Config.AttackRange) or 60, 10, 150)
    Config.AutoStatAmount = math.clamp(math.floor(tonumber(Config.AutoStatAmount) or 1), 1, 1000)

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

    State.RegisterHit = nil
    State.HitId = nil
    State.HookInstalled = nil
    State.HookError = nil
    State.LastError = nil

    if type(State.UIConnections) == "table" then
        for _, Connection in ipairs(State.UIConnections) do
            pcall(function()
                Connection:Disconnect()
            end)
        end
    end
    State.UIConnections = {}

    State.Generation = (State.Generation or 0) + 1
    State.Config = Config
    State.TargetCount = 0

    local Generation = State.Generation

    local function KeepUIConnection(Connection)
        State.UIConnections[#State.UIConnections + 1] = Connection
        return Connection
    end

    return {
        Config = Config,
        State = State,
        Generation = Generation,
        StatOptions = StatOptions,
        StatLabels = StatLabels,
        KeepUIConnection = KeepUIConnection,
    }
end
