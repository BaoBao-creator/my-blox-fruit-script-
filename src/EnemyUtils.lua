-- Blox Fruits | Shared Enemy Utilities

return function(Context)
    local LocalPlayer = Context.LocalPlayer
    local Enemies = Context.Enemies

    local function GetHumanoid(Model)
        return Model and Model:FindFirstChildOfClass("Humanoid") or nil
    end

    local function GetRoot(Model)
        if not Model then
            return nil
        end

        local Root = Model:FindFirstChild("HumanoidRootPart") or Model.PrimaryPart
        if Root and Root:IsA("BasePart") then
            return Root
        end

        return nil
    end

    local function IsAliveEnemy(Model, Name)
        if not Model or not Model:IsA("Model") then
            return false
        end

        if Name and Model.Name ~= Name then
            return false
        end

        local Humanoid = GetHumanoid(Model)
        return Humanoid ~= nil and Humanoid.Health > 0 and GetRoot(Model) ~= nil
    end

    local function GetAlive(Name)
        local Result = {}

        for _, Model in ipairs(Enemies:GetChildren()) do
            if IsAliveEnemy(Model, Name) then
                Result[#Result + 1] = Model
            end
        end

        return Result
    end

    local function FindNearest(Name, Origin)
        local BestModel = nil
        local BestHumanoid = nil
        local BestRoot = nil
        local BestDistance = math.huge

        for _, Model in ipairs(Enemies:GetChildren()) do
            if IsAliveEnemy(Model, Name) then
                local Root = GetRoot(Model)
                local Distance = (Root.Position - Origin).Magnitude

                if Distance < BestDistance then
                    BestModel = Model
                    BestHumanoid = GetHumanoid(Model)
                    BestRoot = Root
                    BestDistance = Distance
                end
            end
        end

        return BestModel, BestHumanoid, BestRoot, BestDistance
    end

    local function GetTargetParts(Origin, Range, NameFilter)
        local Targets = {}
        local RangeSquared = Range * Range

        for _, Model in ipairs(Enemies:GetChildren()) do
            if IsAliveEnemy(Model, NameFilter) then
                local Root = GetRoot(Model)
                local Offset = Root.Position - Origin

                if Offset:Dot(Offset) <= RangeSquared then
                    Targets[#Targets + 1] = Root
                end
            end
        end

        return Targets
    end

    local function GetSpawnCFrame(Name)
        local WorldOrigin = workspace:FindFirstChild("_WorldOrigin")
        local SpawnFolder = WorldOrigin and WorldOrigin:FindFirstChild("EnemySpawns")
        if not SpawnFolder then
            return nil
        end

        local Spawn = SpawnFolder:FindFirstChild(Name)
        if not Spawn then
            for _, Descendant in ipairs(SpawnFolder:GetDescendants()) do
                if Descendant.Name == Name then
                    Spawn = Descendant
                    break
                end
            end
        end

        if not Spawn then
            return nil
        end

        if Spawn:IsA("BasePart") then
            return Spawn.CFrame
        elseif Spawn:IsA("Model") then
            local Success, Result = pcall(function()
                return Spawn:GetPivot()
            end)
            return Success and Result or nil
        end

        return nil
    end

    local SimulationRadiusAttempted = false

    local function PrepareBring()
        if SimulationRadiusAttempted then
            return
        end
        SimulationRadiusAttempted = true

        -- Optional executor support. Bring is best-effort when these APIs are absent.
        if type(sethiddenproperty) == "function" then
            pcall(sethiddenproperty, LocalPlayer, "SimulationRadius", 1000)
        elseif type(setsimulationradius) == "function" then
            pcall(setsimulationradius, 1000, 1000)
        end
    end

    local function Bring(Name, PlayerRoot, MaxDistance, MaxTargets)
        if not PlayerRoot or not PlayerRoot.Parent then
            return 0
        end

        PrepareBring()

        local Limit = math.clamp(math.floor(tonumber(MaxTargets) or 12), 1, 30)
        local DistanceLimit = math.clamp(tonumber(MaxDistance) or 350, 30, 1000)
        local Moved = 0

        for _, Model in ipairs(Enemies:GetChildren()) do
            if Moved >= Limit then
                break
            end

            if IsAliveEnemy(Model, Name) then
                local Root = GetRoot(Model)
                if (Root.Position - PlayerRoot.Position).Magnitude <= DistanceLimit then
                    local Column = Moved % 4
                    local Row = math.floor(Moved / 4)
                    local Offset = CFrame.new((Column - 1.5) * 5, 0, -8 - Row * 5)
                    local Destination = PlayerRoot.CFrame * Offset

                    local Success = pcall(function()
                        Model:PivotTo(Destination)
                    end)

                    if not Success then
                        pcall(function()
                            Root.CFrame = Destination
                        end)
                    end

                    Moved = Moved + 1
                end
            end
        end

        return Moved
    end

    return {
        GetHumanoid = GetHumanoid,
        GetRoot = GetRoot,
        GetAlive = GetAlive,
        FindNearest = FindNearest,
        GetTargetParts = GetTargetParts,
        GetSpawnCFrame = GetSpawnCFrame,
        Bring = Bring,
    }
end
