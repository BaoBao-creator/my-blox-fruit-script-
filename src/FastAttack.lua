-- Fast Attack controller. OFF means no worker exists.

local ATTACK_RANGE = 40
local ATTACK_INTERVAL = 0.3
local REGISTER_ATTACK_VALUE = 0.1
local ATTACK_RANGE_SQUARED = ATTACK_RANGE * ATTACK_RANGE

return function(Context)
    assert(type(Context) == "table", "FastAttack requires a shared Context.")

    local LocalPlayer = assert(Context.LocalPlayer, "FastAttack requires LocalPlayer.")
    local Enemies = assert(Context.Enemies, "FastAttack requires Workspace.Enemies.")
    local RegisterAttack = assert(Context.RegisterAttack, "FastAttack requires RE/RegisterAttack.")
    local RegisterHit = assert(Context.RegisterHit, "FastAttack requires RE/RegisterHit.")
    local TargetSelector = assert(Context.TargetSelector, "FastAttack requires TargetSelector.")
    local State = assert(Context.State, "FastAttack requires the runtime State.")
    local SpawnTracked = assert(Context.SpawnTracked, "FastAttack requires tracked task spawning.")
    local CancelTracked = assert(Context.CancelTracked, "FastAttack requires tracked task cancellation.")
    local Wait = Context.Wait or task.wait

    assert(type(Context.PriorityTargets) == "table", "PriorityTargets must be a table.")
    assert(type(TargetSelector.Select) == "function", "TargetSelector.Select must be a function.")
    assert(type(RegisterAttack.FireServer) == "function"
        and type(RegisterHit.FireServer) == "function",
        "Fast Attack remotes must expose FireServer().")

    local RuntimeGeneration = Context.Generation
    local DefaultPriorityTargets = Context.PriorityTargets
    local ActivePriorityTargets = DefaultPriorityTargets

    local Enabled = false
    local Destroyed = false
    local Worker = nil
    local WorkerGeneration = 0
    local LastTargetName = nil
    local LastError = nil
    local LastReportedError = nil

    local function IsCurrent()
        return not Destroyed
            and State.IsShuttingDown ~= true
            and type(State.Generation) == "number"
            and State.Generation == RuntimeGeneration
    end

    local function IsWorkerCurrent(worker)
        return IsCurrent()
            and Enabled
            and Worker == worker
            and worker.Generation == WorkerGeneration
    end

    local function CopyPriorityTargets(targets)
        local copy = {}
        local seen = {}

        for _, name in ipairs(targets) do
            if type(name) == "string" and name ~= "" and not seen[name] then
                seen[name] = true
                copy[#copy + 1] = name
            end
        end

        for name, active in pairs(targets) do
            if type(name) == "string" and active == true and not seen[name] then
                seen[name] = true
                copy[#copy + 1] = name
            end
        end

        return copy
    end

    local function GetPlayerRoot()
        local character = LocalPlayer.Character
        if not character then
            return nil
        end

        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if humanoid and humanoid.Health <= 0 then
            return nil
        end

        local root = character:FindFirstChild("HumanoidRootPart")
        if root and root:IsA("BasePart") then
            return root
        end

        return nil
    end

    local function GetTargets(origin)
        local candidates = {}

        for _, model in ipairs(Enemies:GetChildren()) do
            if model:IsA("Model") then
                local humanoid = model:FindFirstChildOfClass("Humanoid")
                local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
                local hitPart = model:FindFirstChild("Head")

                if not hitPart or not hitPart:IsA("BasePart") then
                    hitPart = root
                end

                if humanoid and humanoid.Health > 0
                    and root and root:IsA("BasePart")
                    and hitPart and hitPart:IsA("BasePart") then

                    local offset = root.Position - origin
                    local distanceSquared = offset:Dot(offset)

                    if distanceSquared <= ATTACK_RANGE_SQUARED then
                        candidates[#candidates + 1] = {
                            Name = model.Name,
                            Model = model,
                            Humanoid = humanoid,
                            RootPart = root,
                            HitPart = hitPart,
                            DistanceSquared = distanceSquared,
                        }
                    end
                end
            end
        end

        return candidates
    end

    local function IsTargetValid(target)
        return target ~= nil
            and target.Model ~= nil
            and target.Model.Parent == Enemies
            and target.Humanoid ~= nil
            and target.Humanoid.Parent == target.Model
            and target.Humanoid.Health > 0
            and target.RootPart ~= nil
            and target.RootPart.Parent == target.Model
            and target.HitPart ~= nil
            and target.HitPart.Parent == target.Model
    end

    local function RunAttackCycle(worker)
        if not IsWorkerCurrent(worker) then
            return
        end

        local playerRoot = GetPlayerRoot()
        if not playerRoot then
            LastTargetName = nil
            return
        end

        local candidates = GetTargets(playerRoot.Position)
        local target = TargetSelector.Select(candidates, ActivePriorityTargets)
        if not IsTargetValid(target) or not IsWorkerCurrent(worker) then
            LastTargetName = nil
            return
        end

        local hitTargets = {
            { target.Model, target.HitPart },
        }

        RegisterAttack:FireServer(REGISTER_ATTACK_VALUE)
        if not IsWorkerCurrent(worker) or not IsTargetValid(target) then
            return
        end

        RegisterHit:FireServer(target.HitPart, hitTargets)
        LastTargetName = target.Name
    end

    local function StopWorker()
        local worker = Worker
        Worker = nil
        WorkerGeneration = WorkerGeneration + 1
        LastTargetName = nil

        if worker and worker.Thread then
            pcall(CancelTracked, worker.Thread)
        end
    end

    local function RunWorker(worker)
        while IsWorkerCurrent(worker) do
            local success, errorMessage = pcall(RunAttackCycle, worker)
            if success then
                LastError = nil
                LastReportedError = nil
            else
                LastError = tostring(errorMessage)
                if LastError ~= LastReportedError then
                    warn("[BF FastAttack] Attack cycle failed: " .. LastError)
                    LastReportedError = LastError
                end
            end

            if not IsWorkerCurrent(worker) then
                break
            end

            local waitSuccess, waitError = pcall(Wait, ATTACK_INTERVAL)
            if not waitSuccess then
                LastError = "Worker wait failed: " .. tostring(waitError)
                warn("[BF FastAttack] " .. LastError)
                if Worker == worker then
                    Enabled = false
                    Worker = nil
                end
                break
            end
        end

        if Worker == worker then
            Worker = nil
        end
    end

    local function StartWorker()
        if not IsCurrent() or not Enabled then
            return false
        end
        if Worker then
            return true
        end

        WorkerGeneration = WorkerGeneration + 1
        local worker = {
            Generation = WorkerGeneration,
            Thread = nil,
        }
        Worker = worker

        local success, thread = pcall(SpawnTracked, function()
            RunWorker(worker)
        end)

        if not success or not thread then
            if Worker == worker then
                Worker = nil
                Enabled = false
            end
            LastError = "Could not start Fast Attack worker: " .. tostring(thread)
            warn("[BF FastAttack] " .. LastError)
            return false
        end

        worker.Thread = thread
        return true
    end

    local FastAttack = {}

    function FastAttack:SetEnabled(enabled)
        if not IsCurrent() then
            return false
        end

        local requested = enabled == true
        if Enabled == requested then
            if requested and not Worker then
                return StartWorker()
            end
            if not requested and Worker then
                StopWorker()
            end
            return true
        end

        Enabled = requested
        if Enabled then
            return StartWorker()
        end

        StopWorker()
        LastError = nil
        LastReportedError = nil
        return true
    end

    function FastAttack:IsEnabled()
        return Enabled
    end

    function FastAttack:SetPriorityTargets(targets)
        if Destroyed then
            return false
        end

        if targets == nil or targets == DefaultPriorityTargets then
            ActivePriorityTargets = DefaultPriorityTargets
            return true
        end
        if type(targets) ~= "table" then
            return false
        end

        ActivePriorityTargets = CopyPriorityTargets(targets)
        return true
    end

    function FastAttack:GetStatus()
        return {
            Enabled = Enabled,
            WorkerActive = Worker ~= nil,
            LastTargetName = LastTargetName,
            LastError = LastError,
        }
    end

    function FastAttack:Destroy()
        if Destroyed then
            return false
        end

        Destroyed = true
        Enabled = false
        StopWorker()
        LastError = nil
        return true
    end

    State.StopFastAttack = function()
        FastAttack:Destroy()
    end

    return FastAttack
end
