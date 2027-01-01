-- Standalone single-target Fast Attack system.

local ATTACK_RANGE = 40
local ATTACK_INTERVAL = 0.3
local REGISTER_ATTACK_VALUE = 0.1
local ATTACK_RANGE_SQUARED = ATTACK_RANGE * ATTACK_RANGE

return function(Context)
    assert(type(Context) == "table", "FastAttack requires a shared Context.")

    local LocalPlayer = assert(Context.LocalPlayer, "FastAttack requires LocalPlayer.")
    local Enemies = assert(Context.Enemies, "FastAttack requires the Workspace.Enemies folder.")
    local RegisterAttack = assert(Context.RegisterAttack, "FastAttack requires RE/RegisterAttack.")
    local RegisterHit = assert(Context.RegisterHit, "FastAttack requires RE/RegisterHit.")
    local Settings = assert(Context.Settings, "FastAttack requires the Settings service.")
    local TargetSelector = assert(Context.TargetSelector, "FastAttack requires TargetSelector.")
    local SpawnTracked = assert(Context.SpawnTracked, "FastAttack requires tracked task spawning.")
    local State = assert(Context.State, "FastAttack requires the runtime State.")

    assert(type(Settings.SetFastAttackEnabled) == "function",
        "Settings is missing SetFastAttackEnabled().")
    assert(type(Context.PriorityTargets) == "table", "PriorityTargets must be a table.")
    assert(type(TargetSelector.Select) == "function", "TargetSelector.Select must be a function.")
    assert(type(RegisterAttack.FireServer) == "function" and type(RegisterHit.FireServer) == "function",
        "Fast Attack remotes must expose FireServer().")

    local Generation = Context.Generation
    local DefaultPriorityTargets = Context.PriorityTargets
    local ActivePriorityTargets = DefaultPriorityTargets
    local ExternallyEnabled = false
    local Destroyed = false
    local LastTargetName = nil
    local LastError = nil
    local LastReportedError = nil

    local function CopyPriorityTargets(targets)
        local copy = {}
        local seen = {}

        for _, name in ipairs(targets) do
            if type(name) == "string" and name ~= "" and not seen[name] then
                seen[name] = true
                copy[#copy + 1] = name
            end
        end

        for name, enabled in pairs(targets) do
            if type(name) == "string" and enabled == true and not seen[name] then
                seen[name] = true
                copy[#copy + 1] = name
            end
        end

        return copy
    end

    local function IsCurrent()
        if Destroyed then
            return false
        end

        if State.IsShuttingDown == true
            or (type(Generation) == "number"
                and type(State.Generation) == "number"
                and State.Generation ~= Generation) then
            return false
        end

        return true
    end

    local function GetPlayerRoot()
        local Character = LocalPlayer.Character
        if not Character then
            return nil
        end

        local Humanoid = Character:FindFirstChildOfClass("Humanoid")
        if Humanoid and Humanoid.Health <= 0 then
            return nil
        end

        local Root = Character:FindFirstChild("HumanoidRootPart")
        if Root and Root:IsA("BasePart") then
            return Root
        end

        return nil
    end

    local function GetTargets(Origin)
        local Candidates = {}

        for _, Model in ipairs(Enemies:GetChildren()) do
            if Model:IsA("Model") then
                local Humanoid = Model:FindFirstChildOfClass("Humanoid")
                local Root = Model:FindFirstChild("HumanoidRootPart") or Model.PrimaryPart
                local HitPart = Model:FindFirstChild("Head")

                if not HitPart or not HitPart:IsA("BasePart") then
                    HitPart = Root
                end

                if Humanoid and Humanoid.Health > 0
                    and Root and Root:IsA("BasePart")
                    and HitPart and HitPart:IsA("BasePart") then

                    local Offset = Root.Position - Origin
                    local DistanceSquared = Offset:Dot(Offset)

                    if DistanceSquared <= ATTACK_RANGE_SQUARED then
                        Candidates[#Candidates + 1] = {
                            Name = Model.Name,
                            Model = Model,
                            Humanoid = Humanoid,
                            RootPart = Root,
                            HitPart = HitPart,
                            DistanceSquared = DistanceSquared,
                        }
                    end
                end
            end
        end

        return Candidates
    end

    local function IsTargetValid(Target)
        return Target ~= nil
            and Target.Model ~= nil
            and Target.Model.Parent == Enemies
            and Target.Humanoid ~= nil
            and Target.Humanoid.Parent == Target.Model
            and Target.Humanoid.Health > 0
            and Target.HitPart ~= nil
            and Target.HitPart.Parent == Target.Model
    end

    local function RunAttackCycle()
        local PlayerRoot = GetPlayerRoot()
        if not PlayerRoot then
            LastTargetName = nil
            return
        end

        local Candidates = GetTargets(PlayerRoot.Position)
        local Target = TargetSelector.Select(Candidates, ActivePriorityTargets)
        if not IsTargetValid(Target) then
            LastTargetName = nil
            return
        end

        -- One target is submitted per cycle. The game server remains authoritative.
        local HitTargets = {
            { Target.Model, Target.HitPart },
        }

        RegisterAttack:FireServer(REGISTER_ATTACK_VALUE)
        RegisterHit:FireServer(Target.HitPart, HitTargets)
        LastTargetName = Target.Name
    end

    local FastAttack = {}

    -- External systems may request runtime activation without changing the
    -- player's saved manual preference.
    function FastAttack:SetEnabled(Enabled)
        if Destroyed then
            return false
        end

        ExternallyEnabled = Enabled == true
        return true
    end

    -- Accepts an array of names or a name-keyed set. nil restores the
    -- script-owned default list; caller-owned tables are copied.
    function FastAttack:SetPriorityTargets(Targets)
        if Destroyed then
            return false
        end

        if Targets == nil or Targets == DefaultPriorityTargets then
            ActivePriorityTargets = DefaultPriorityTargets
            return true
        end

        if type(Targets) ~= "table" then
            return false
        end

        ActivePriorityTargets = CopyPriorityTargets(Targets)
        return true
    end

    function FastAttack:Destroy()
        if Destroyed then
            return false
        end

        Destroyed = true
        ExternallyEnabled = false
        LastTargetName = nil
        return true
    end

    State.StopFastAttack = function()
        FastAttack:Destroy()
    end

    SpawnTracked(function()
        while IsCurrent() do
            -- Manual preference and external activation are independent sources.
            if Settings.Values.FastAttackEnabled == true or ExternallyEnabled then
                local Success, ErrorMessage = pcall(RunAttackCycle)
                if Success then
                    LastError = nil
                else
                    LastError = tostring(ErrorMessage)
                    if LastError ~= LastReportedError then
                        warn("[BF FastAttack] Attack cycle failed: " .. LastError)
                        LastReportedError = LastError
                    end
                end
            else
                LastTargetName = nil
                LastError = nil
            end

            task.wait(ATTACK_INTERVAL)
        end
    end)

    return FastAttack
end
