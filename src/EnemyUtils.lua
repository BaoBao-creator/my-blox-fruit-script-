-- Shared living enemy lookup and spawn marker helpers.

return function(Context)
    local Enemies = Context.Enemies
    local Workspace = Context.Workspace or workspace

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
        if typeof(Origin) ~= "Vector3" then
            return nil
        end

        local BestModel
        local BestHumanoid
        local BestRoot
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

    local function GetTargets(Origin, Range, Limit, NameFilter)
        local Targets = {}
        local RangeSquared = Range * Range

        for _, Model in ipairs(Enemies:GetChildren()) do
            if IsAliveEnemy(Model, NameFilter) then
                local Humanoid = GetHumanoid(Model)
                local RootPart = GetRoot(Model)
                local HitPart = Model:FindFirstChild("Head") or RootPart
                local Offset = RootPart.Position - Origin
                local DistanceSquared = Offset:Dot(Offset)

                if HitPart
                    and HitPart:IsA("BasePart")
                    and DistanceSquared <= RangeSquared then
                    Targets[#Targets + 1] = {
                        Model = Model,
                        Humanoid = Humanoid,
                        RootPart = RootPart,
                        HitPart = HitPart,
                        DistanceSquared = DistanceSquared,
                    }
                end
            end
        end

        table.sort(Targets, function(A, B)
            return A.DistanceSquared < B.DistanceSquared
        end)

        if Limit then
            Limit = math.max(1, math.floor(Limit))
            for Index = #Targets, Limit + 1, -1 do
                Targets[Index] = nil
            end
        end

        return Targets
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

    local function NormalizeSpawnName(Name)
        return string.lower(
            tostring(Name):gsub("%s*%b[]", ""):gsub("%s+", " "):match("^%s*(.-)%s*$")
        )
    end

    local function GetInstanceCFrame(InstanceValue)
        if not InstanceValue then
            return nil
        end

        if InstanceValue:IsA("BasePart") then
            return InstanceValue.CFrame
        elseif InstanceValue:IsA("Attachment") then
            return InstanceValue.WorldCFrame
        elseif InstanceValue:IsA("Model") then
            local Success, Result = pcall(function()
                return InstanceValue:GetPivot()
            end)
            if Success then
                return Result
            end
        end

        local Part = InstanceValue:FindFirstChildWhichIsA("BasePart", true)
        if Part then
            return Part.CFrame
        end

        local Attachment = InstanceValue:FindFirstChildWhichIsA("Attachment", true)
        return Attachment and Attachment.WorldCFrame or nil
    end

    local function GetSpawnCFrames(Name)
        local WorldOrigin = Workspace:FindFirstChild("_WorldOrigin")
        local SpawnFolder = WorldOrigin and WorldOrigin:FindFirstChild("EnemySpawns")
        if not SpawnFolder then
            return {}
        end

        local WantedName = NormalizeSpawnName(Name)
        local Results = {}
        local SeenPositions = {}

        for _, InstanceValue in ipairs(SpawnFolder:GetDescendants()) do
            local InstanceName = InstanceValue.Name
            if InstanceName == Name or NormalizeSpawnName(InstanceName) == WantedName then
                local SpawnCFrame = GetInstanceCFrame(InstanceValue)
                if SpawnCFrame then
                    local Position = SpawnCFrame.Position
                    local Key = string.format(
                        "%.1f:%.1f:%.1f",
                        Position.X,
                        Position.Y,
                        Position.Z
                    )

                    if not SeenPositions[Key] then
                        SeenPositions[Key] = true
                        Results[#Results + 1] = SpawnCFrame
                    end
                end
            end
        end

        return Results
    end

    local function GetSpawnCFrame(Name, Origin)
        local Spawns = GetSpawnCFrames(Name)
        local Best
        local BestDistance = math.huge

        for _, SpawnCFrame in ipairs(Spawns) do
            local Distance = typeof(Origin) == "Vector3"
                and (SpawnCFrame.Position - Origin).Magnitude
                or 0

            if not Best or Distance < BestDistance then
                Best = SpawnCFrame
                BestDistance = Distance
            end
        end

        return Best
    end

    return {
        GetHumanoid = GetHumanoid,
        GetRoot = GetRoot,
        IsAliveEnemy = IsAliveEnemy,
        GetAlive = GetAlive,
        FindNearest = FindNearest,
        GetTargets = GetTargets,
        GetTargetParts = GetTargetParts,
        GetSpawnCFrames = GetSpawnCFrames,
        GetSpawnCFrame = GetSpawnCFrame,
    }
end
