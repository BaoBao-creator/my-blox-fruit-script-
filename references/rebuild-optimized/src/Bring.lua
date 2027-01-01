-- Autonomous physics-driven Bring with an internal Lock Mob subsystem.
local BRING_DISTANCE = 200
local BRING_DISTANCE_SQUARED = BRING_DISTANCE * BRING_DISTANCE
local ARRIVAL_DISTANCE_SQUARED = 2.5 * 2.5
local BRING_SPEED = 600
local BODY_POSITION_P = 60000
local BODY_POSITION_D = 1000
local MAX_FORCE = Vector3.new(1000000000, 1000000000, 1000000000)
local SIMULATION_RADIUS = 112412400000
local OWNERSHIP_REFRESH_INTERVAL = 2
local TARGET_SCAN_INTERVAL = 0.2

return function(Context)
    local Enemies = assert(Context.Enemies, "Bring requires Workspace.Enemies.")
    local Settings = assert(Context.Settings, "Bring requires Settings.")
    local LocalPlayer = assert(Context.LocalPlayer, "Bring requires LocalPlayer.")
    local RunService = assert(Context.RunService, "Bring requires RunService.")
    local Environment = type(Context.Env) == "table" and Context.Env or _G
    local State = Context.State or {}

    local function GetExecutorFunction(name)
        local callback = Environment[name]
        if type(callback) == "function" then return callback end
        callback = _G[name]
        return type(callback) == "function" and callback or nil
    end

    local SetHiddenProperty = GetExecutorFunction("sethiddenproperty")
        or GetExecutorFunction("set_hidden_property")
    local Records = setmetatable({}, { __mode = "k" })
    local MobNames = {}
    local RequestedPosition = nil
    local NextScanAt = 0
    local NextOwnershipRefreshAt = 0
    local OwnershipReady = false
    local WarnedOwnershipUnavailable = false
    local Destroyed = false
    local HeartbeatConnection
    local ChildRemovedConnection

    local function EnsureSimulationRadius()
        local now = os.clock()
        if now < NextOwnershipRefreshAt then return OwnershipReady end
        NextOwnershipRefreshAt = now + OWNERSHIP_REFRESH_INTERVAL
        if not SetHiddenProperty then
            OwnershipReady = false
            if not WarnedOwnershipUnavailable then
                warn("[BF Bring] Executor does not expose sethiddenproperty; server-visible NPC Bring is unavailable.")
                WarnedOwnershipUnavailable = true
            end
            return false
        end
        local simulationOK = pcall(SetHiddenProperty, LocalPlayer, "SimulationRadius", SIMULATION_RADIUS)
        pcall(SetHiddenProperty, LocalPlayer, "MaxSimulationRadius", SIMULATION_RADIUS)
        OwnershipReady = simulationOK
        if not OwnershipReady and not WarnedOwnershipUnavailable then
            warn("[BF Bring] Could not request SimulationRadius through the executor.")
            WarnedOwnershipUnavailable = true
        end
        return OwnershipReady
    end

    local function GetRoot(model)
        local root = model and (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart)
        return root and root:IsA("BasePart") and root or nil
    end

    local function GetHumanoid(model)
        return model and model:FindFirstChildOfClass("Humanoid") or nil
    end

    local function IsAlive(model)
        if not model or not model:IsA("Model") or model.Parent ~= Enemies then return false end
        local humanoid, root = GetHumanoid(model), GetRoot(model)
        return humanoid ~= nil and humanoid.Health > 0 and root ~= nil and not root.Anchored
    end

    local function IsNameAllowed(model)
        return Settings.Values.BringOnlySelectedMobs ~= true or MobNames[model.Name] == true
    end

    local function NormalizeName(name)
        if type(name) ~= "string" then return nil end
        local normalized = name:match("^%s*(.-)%s*$")
        return normalized ~= "" and normalized or nil
    end

    local function SetNoCollision(model, record, enabled)
        if enabled then
            if record.CollisionEnabled then return end
            local states = record.CollisionStates
            if not states then
                states = setmetatable({}, { __mode = "k" })
                record.CollisionStates = states
            end
            local function DisablePartCollision(instance)
                if not instance:IsA("BasePart") then return end
                if states[instance] == nil then states[instance] = instance.CanCollide end
                pcall(function() instance.CanCollide = false end)
            end
            for _, descendant in ipairs(model:GetDescendants()) do
                DisablePartCollision(descendant)
            end
            if not record.DescendantAddedConnection then
                record.DescendantAddedConnection = model.DescendantAdded:Connect(DisablePartCollision)
            end
            record.CollisionEnabled = true
            return
        end

        if record.DescendantAddedConnection then
            record.DescendantAddedConnection:Disconnect()
            record.DescendantAddedConnection = nil
        end
        if record.CollisionStates then
            for part, originalCanCollide in pairs(record.CollisionStates) do
                if part and part.Parent then
                    pcall(function() part.CanCollide = originalCanCollide end)
                end
            end
            record.CollisionStates = nil
        end
        record.CollisionEnabled = false
    end

    local function DestroyMover(record)
        if record.Mover then
            pcall(function() record.Mover:Destroy() end)
            record.Mover = nil
        end
        record.MoverPosition = nil
    end

    local function EnsureMover(root, record)
        if record.Mover and record.Mover.Parent == root then return record.Mover end
        DestroyMover(record)
        local mover = Instance.new("BodyPosition")
        mover.Name = "BFSimpleBringForce"
        mover.P = BODY_POSITION_P
        mover.D = BODY_POSITION_D
        mover.MaxForce = MAX_FORCE
        mover.Position = root.Position
        mover.Parent = root
        record.Mover = mover
        record.MoverPosition = root.Position
        return mover
    end

    -- Lock Mob owns only NPC freeze/restore behavior; Bring owns target
    -- discovery, movement, and each NPC lifecycle record.
    local LockMob = {}

    function LockMob:Lock(record)
        if record.Locked then return true end
        local root, humanoid = record.Root, record.Humanoid
        if not root or not root.Parent or root.Anchored
            or not humanoid or not humanoid.Parent then return false end
        local success, mover = pcall(EnsureMover, root, record)
        if not success or not mover then return false end

        record.WalkSpeed = humanoid.WalkSpeed
        record.JumpPower = humanoid.JumpPower
        record.JumpHeight = humanoid.JumpHeight
        record.AutoRotate = humanoid.AutoRotate
        record.MoverPosition = root.Position
        mover.Position = root.Position
        pcall(function()
            humanoid.WalkSpeed = 0
            humanoid.JumpPower = 0
            humanoid.JumpHeight = 0
            humanoid.AutoRotate = false
        end)
        record.Locked = true
        return true
    end

    function LockMob:Unlock(record)
        if not record.Locked then return false end
        local humanoid = record.Humanoid
        if humanoid and humanoid.Parent then
            pcall(function()
                if record.WalkSpeed ~= nil then humanoid.WalkSpeed = record.WalkSpeed end
                if record.JumpPower ~= nil then humanoid.JumpPower = record.JumpPower end
                if record.JumpHeight ~= nil then humanoid.JumpHeight = record.JumpHeight end
                if record.AutoRotate ~= nil then humanoid.AutoRotate = record.AutoRotate end
            end)
        end
        record.WalkSpeed = nil
        record.JumpPower = nil
        record.JumpHeight = nil
        record.AutoRotate = nil
        record.Locked = false
        return true
    end

    local function ReleaseModel(model, record)
        DestroyMover(record)
        LockMob:Unlock(record)
        SetNoCollision(model, record, false)
        Records[model] = nil
    end

    local function ReleaseAllRecords()
        for model, record in pairs(Records) do
            ReleaseModel(model, record)
        end
    end

    local function GetEligibleCandidates()
        local candidates = {}
        for _, model in ipairs(Enemies:GetChildren()) do
            if IsAlive(model) and IsNameAllowed(model) then
                local root, humanoid = GetRoot(model), GetHumanoid(model)
                if root and humanoid then
                    candidates[#candidates + 1] = { Model = model, Root = root, Humanoid = humanoid }
                end
            end
        end
        return candidates
    end

    local function PrepareRecord(candidate, targetPosition)
        local model, root, humanoid = candidate.Model, candidate.Root, candidate.Humanoid
        local record = Records[model]
        if record and (record.Root ~= root or record.Humanoid ~= humanoid) then
            ReleaseModel(model, record)
            record = nil
        end
        if not record then
            local offset = root.Position - targetPosition
            record = {
                Root = root,
                Humanoid = humanoid,
                Reached = offset:Dot(offset) <= ARRIVAL_DISTANCE_SQUARED,
            }
            Records[model] = record
        end
        record.Root, record.Humanoid = root, humanoid
        SetNoCollision(model, record, true)
        if record.Reached and Settings.Values.LockMobEnabled == true then
            LockMob:Lock(record)
        end
    end

    local function RefreshTargets()
        local targetPosition = RequestedPosition
        if typeof(targetPosition) ~= "Vector3" then
            ReleaseAllRecords()
            return
        end

        local desired = {}
        for _, candidate in ipairs(GetEligibleCandidates()) do
            local offset = candidate.Root.Position - targetPosition
            if offset:Dot(offset) <= BRING_DISTANCE_SQUARED then
                desired[candidate.Model] = candidate
            end
        end

        for model, record in pairs(Records) do
            if not desired[model] then
                ReleaseModel(model, record)
            end
        end

        for _, candidate in pairs(desired) do
            PrepareRecord(candidate, targetPosition)
        end
    end

    local function AdvanceMover(record, targetPosition, deltaTime)
        local root = record.Root
        if not root or not root.Parent or root.Anchored then return end
        local mover = EnsureMover(root, record)
        local current = record.MoverPosition or root.Position
        local offset = targetPosition - current
        local distance = offset.Magnitude
        local step = BRING_SPEED * math.clamp(deltaTime, 0, 0.1)
        if distance <= step or distance <= 0.001 then
            record.MoverPosition = targetPosition
        else
            record.MoverPosition = current + offset.Unit * step
        end
        mover.Position = record.MoverPosition
    end

    local Bring = {}

    function Bring:IsEnabled()
        return not Destroyed and Settings.Values.BringEnabled == true
    end

    function Bring:IsOwnershipRequestAvailable()
        return SetHiddenProperty ~= nil
    end

    function Bring:SetEnabled(enabled)
        if Destroyed then return false end
        Settings:SetBringEnabled(enabled == true)
        if not enabled then
            ReleaseAllRecords()
        else
            NextScanAt = 0
        end
        return true
    end

    function Bring:SetOnlySelectedMobs(enabled)
        if Destroyed then return false end
        Settings:SetBringOnlySelectedMobs(enabled == true)
        ReleaseAllRecords()
        NextScanAt = 0
        return true
    end

    function Bring:SetLockEnabled(enabled)
        if Destroyed then return false end
        Settings:SetLockMobEnabled(enabled == true)
        if not enabled then
            for _, record in pairs(Records) do
                if record.Locked then
                    LockMob:Unlock(record)
                    if record.Reached then DestroyMover(record) end
                end
            end
        else
            NextScanAt = 0
        end
        return true
    end

    function Bring:AddMobName(name)
        if Destroyed then return false end
        local normalized = NormalizeName(name)
        if not normalized or MobNames[normalized] then return false end
        MobNames[normalized] = true
        NextScanAt = 0
        return true
    end

    function Bring:RemoveMobName(name)
        if Destroyed then return false end
        local normalized = NormalizeName(name)
        if not normalized or not MobNames[normalized] then return false end
        MobNames[normalized] = nil
        NextScanAt = 0
        return true
    end

    function Bring:ClearMobNames()
        if Destroyed then return false end
        table.clear(MobNames)
        NextScanAt = 0
        return true
    end

    -- A destination is mandatory. Nil clears it and releases managed NPCs.
    function Bring:SetBringPosition(position)
        if Destroyed then return false end
        if position ~= nil and typeof(position) ~= "Vector3" then return false end
        if RequestedPosition == position then return false end

        RequestedPosition = position
        if position == nil then
            ReleaseAllRecords()
            NextScanAt = 0
            return true
        end

        -- Redirect records without restoring collision in the transition.
        for _, record in pairs(Records) do
            LockMob:Unlock(record)
            record.Reached = false
            if record.Root and record.Root.Parent then
                record.MoverPosition = record.Root.Position
                if record.Mover and record.Mover.Parent == record.Root then
                    record.Mover.Position = record.Root.Position
                end
            end
        end

        NextScanAt = 0
        return true
    end

    function Bring:GetBringPosition()
        return RequestedPosition
    end

    HeartbeatConnection = RunService.Heartbeat:Connect(function(deltaTime)
        if Destroyed or not Bring:IsEnabled() then return end
        if typeof(RequestedPosition) ~= "Vector3" then
            if next(Records) ~= nil then ReleaseAllRecords() end
            return
        end
        if not EnsureSimulationRadius() then return end

        local now = os.clock()
        if now >= NextScanAt then
            NextScanAt = now + TARGET_SCAN_INTERVAL
            RefreshTargets()
        end

        local targetPosition = RequestedPosition

        for model, record in pairs(Records) do
            if not IsAlive(model) or not IsNameAllowed(model) then
                ReleaseModel(model, record)
            else
                record.Root, record.Humanoid = GetRoot(model), GetHumanoid(model)

                if record.Locked and Settings.Values.LockMobEnabled ~= true then
                    LockMob:Unlock(record)
                    if record.Reached then DestroyMover(record) end
                end

                local offset = record.Root.Position - targetPosition
                local distanceSquared = offset:Dot(offset)
                if record.Reached and Settings.Values.LockMobEnabled ~= true
                    and distanceSquared > ARRIVAL_DISTANCE_SQUARED then
                    record.Reached = false
                end

                if not record.Reached then
                    AdvanceMover(record, targetPosition, deltaTime)
                    local arrivalOffset = record.Root.Position - targetPosition
                    if arrivalOffset:Dot(arrivalOffset) <= ARRIVAL_DISTANCE_SQUARED then
                        record.Reached = true
                        if Settings.Values.LockMobEnabled == true then
                            LockMob:Lock(record)
                        else
                            DestroyMover(record)
                        end
                    end
                elseif Settings.Values.LockMobEnabled == true and not record.Locked then
                    LockMob:Lock(record)
                end
            end
        end
    end)

    ChildRemovedConnection = Enemies.ChildRemoved:Connect(function(model)
        local record = Records[model]
        if record then ReleaseModel(model, record) end
        NextScanAt = 0
    end)

    function Bring:Destroy()
        if Destroyed then return false end
        Destroyed = true
        ReleaseAllRecords()
        if HeartbeatConnection then HeartbeatConnection:Disconnect(); HeartbeatConnection = nil end
        if ChildRemovedConnection then ChildRemovedConnection:Disconnect(); ChildRemovedConnection = nil end
        table.clear(MobNames)
        RequestedPosition = nil
        return true
    end

    State.StopBring = function() Bring:Destroy() end
    return Bring
end
