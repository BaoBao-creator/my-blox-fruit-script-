-- Blox Fruits | Shared Enemy Utilities

return function(Context)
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

    local function NormalizeSpawnName(Name)
        return string.lower(
            tostring(Name):gsub("%s*%b[]", ""):gsub("%s+", " "):match("^%s*(.-)%s*$")
        )
    end

    local function GetSpawnCFrame(Name)
        local WorldOrigin = workspace:FindFirstChild("_WorldOrigin")
        local SpawnFolder = WorldOrigin and WorldOrigin:FindFirstChild("EnemySpawns")
        if not SpawnFolder then
            return nil
        end

        local Spawn = SpawnFolder:FindFirstChild(Name)
        if not Spawn then
            local WantedName = NormalizeSpawnName(Name)
            for _, Descendant in ipairs(SpawnFolder:GetDescendants()) do
                if Descendant.Name == Name
                    or NormalizeSpawnName(Descendant.Name) == WantedName then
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
        elseif Spawn:IsA("Attachment") then
            return Spawn.WorldCFrame
        elseif Spawn:IsA("Model") then
            local Success, Result = pcall(function()
                return Spawn:GetPivot()
            end)
            return Success and Result or nil
        end

        local Part = Spawn:FindFirstChildWhichIsA("BasePart", true)
        if Part then
            return Part.CFrame
        end

        local Attachment = Spawn:FindFirstChildWhichIsA("Attachment", true)
        return Attachment and Attachment.WorldCFrame or nil
    end

    return {
        GetHumanoid = GetHumanoid,
        GetRoot = GetRoot,
        GetAlive = GetAlive,
        FindNearest = FindNearest,
        GetTargetParts = GetTargetParts,
        GetSpawnCFrame = GetSpawnCFrame,
    }
end
