-- Blox Fruits | Ground-aware Cluster Bring

return function(Context)
    local Enemies = Context.Enemies
    local Workspace = Context.Workspace or workspace
    local LocalPlayer = Context.LocalPlayer
    local EnemyUtils = Context.EnemyUtils

    -- One anchor plus nine gathered NPCs matches the 10-target attack batch.
    local FIRST_SEEN_DELAY = 0.40
    local BRING_INTERVAL = 0.40
    local VERIFY_DELAY = 0.40
    local RETRY_COOLDOWN = 2.5
    local UNSAFE_SLOT_COOLDOWN = 1.5
    local MAX_STEP_DISTANCE = 55
    local MAX_VERTICAL_STEP = 8
    local MAX_MOVES_PER_PASS = 4
    local MAX_GROUND_HEIGHT_DIFFERENCE = 12
    local DESTINATION_TOLERANCE = 7
    local VERIFY_TOLERANCE = 7
    local SPAWN_LEASH_RADIUS = 40
    local SPAWN_LEASH_MARGIN = 8
    local SPAWN_ORIGIN_TOLERANCE = 8
    local MAX_ALLOWED_LEASH_RADIUS = SPAWN_LEASH_RADIUS - SPAWN_LEASH_MARGIN
    local REJECTED_MOVE_COOLDOWN = 8
    local MAX_GROUP_TARGETS = 9

    local Offsets = {
        Vector3.new(-10, 0, -6),
        Vector3.new(0, 0, -12),
        Vector3.new(10, 0, -6),
        Vector3.new(12, 0, 6),
        Vector3.new(0, 0, 12),
        Vector3.new(-12, 0, 6),
        Vector3.new(-7, 0, 0),
        Vector3.new(7, 0, 0),
        Vector3.new(0, 0, -18),
    }

    local GroundParams = RaycastParams.new()
    GroundParams.FilterType = Enum.RaycastFilterType.Exclude
    GroundParams.IgnoreWater = false
    pcall(function()
        GroundParams.RespectCanCollide = true
    end)

    local LastBringAt = 0

    -- Weak model keys avoid retaining NPC instances after they are removed.
    local FirstSeenAt = setmetatable({}, { __mode = "k" })
    local LastMovedAt = setmetatable({}, { __mode = "k" })
    local PendingMoves = setmetatable({}, { __mode = "k" })
    local FailedUntil = setmetatable({}, { __mode = "k" })
    local SlotsByModel = setmetatable({}, { __mode = "k" })
    local SlotOwners = {}

    local function GetHumanoid(Model)
        return Model and Model:FindFirstChildOfClass("Humanoid") or nil
    end

    local function GetRoot(Model)
        if not Model then
            return nil
        end

        local Root = Model:FindFirstChild("HumanoidRootPart") or Model.PrimaryPart
        return Root and Root:IsA("BasePart") and Root or nil
    end

    local function IsAlive(Model, Name)
        if not Model or not Model:IsA("Model") or Model.Name ~= Name then
            return false
        end

        local Humanoid = GetHumanoid(Model)
        return Humanoid ~= nil and Humanoid.Health > 0 and GetRoot(Model) ~= nil
    end

    local function UpdateGroundFilter()
        local Excluded = { Enemies }
        local Character = LocalPlayer and LocalPlayer.Character
        if Character then
            Excluded[#Excluded + 1] = Character
        end
        GroundParams.FilterDescendantsInstances = Excluded
    end

    local function GetGroundAt(Position, ReferenceY)
        local Origin = Vector3.new(
            Position.X,
            ReferenceY + 18,
            Position.Z
        )
        local Result = Workspace:Raycast(
            Origin,
            Vector3.new(0, -80, 0),
            GroundParams
        )

        if not Result or Result.Material == Enum.Material.Water then
            return nil
        end

        return Result.Position
    end

    local function GetRootClearance(Model, Root, Humanoid)
        local Success, BoxCFrame, BoxSize = pcall(function()
            return Model:GetBoundingBox()
        end)

        if Success and typeof(BoxCFrame) == "CFrame" and typeof(BoxSize) == "Vector3" then
            local ModelBottomY = BoxCFrame.Position.Y - BoxSize.Y * 0.5
            local Clearance = Root.Position.Y - ModelBottomY
            if Clearance > 0 then
                return math.clamp(Clearance, 1.5, 8)
            end
        end

        return math.clamp(
            (tonumber(Humanoid.HipHeight) or 0) + Root.Size.Y * 0.5 + 0.5,
            2,
            8
        )
    end

    local function GetSafeDestination(AnchorOrigin, AnchorGroundY, Offset, Model, Root, Humanoid, SpawnOrigin)
        if typeof(SpawnOrigin) ~= "Vector3" then
            return nil
        end

        -- The origin floor is stable even if the server has corrected the NPC's
        -- current transform. Do not infer the leash center from its roaming position.
        local SourceGround = GetGroundAt(SpawnOrigin, SpawnOrigin.Y)
        if not SourceGround
            or SpawnOrigin.Y < SourceGround.Y + 0.5
            or math.abs(SourceGround.Y - AnchorGroundY) > MAX_GROUND_HEIGHT_DIFFERENCE then
            return nil
        end

        local SlotXZ = AnchorOrigin + Vector3.new(Offset.X, 0, Offset.Z)
        local Ground = GetGroundAt(SlotXZ, AnchorOrigin.Y)
        if not Ground then
            return nil
        end

        if math.abs(Ground.Y - AnchorGroundY) > MAX_GROUND_HEIGHT_DIFFERENCE then
            return nil
        end

        local RootClearance = GetRootClearance(Model, Root, Humanoid)
        local Destination = Vector3.new(
            SlotXZ.X,
            Ground.Y + RootClearance + 0.5,
            SlotXZ.Z
        )

        -- Never request a destination outside the conservative spawn-leash budget.
        if (Destination - SpawnOrigin).Magnitude > MAX_ALLOWED_LEASH_RADIUS then
            return nil
        end

        return Destination
    end

    local function ReleaseSlot(Model)
        local Slot = SlotsByModel[Model]
        if Slot then
            if SlotOwners[Slot] == Model then
                SlotOwners[Slot] = nil
            end
            SlotsByModel[Model] = nil
        end
    end

    local function GetSlot(Model, SpawnOrigin, AnchorOrigin)
        local Existing = SlotsByModel[Model]
        if Existing then
            return Existing
        end

        if typeof(SpawnOrigin) ~= "Vector3" then
            return nil
        end

        -- Choose the free formation slot nearest this NPC's immutable spawn point.
        local BestSlot = nil
        local BestDistance = math.huge

        for Index = 1, MAX_GROUP_TARGETS do
            if not SlotOwners[Index] then
                local Offset = Offsets[Index]
                local SlotPosition = AnchorOrigin + Vector3.new(Offset.X, 0, Offset.Z)
                local Delta = SlotPosition - SpawnOrigin
                local HorizontalDistance = Vector3.new(Delta.X, 0, Delta.Z).Magnitude

                if HorizontalDistance <= MAX_ALLOWED_LEASH_RADIUS
                    and HorizontalDistance < BestDistance then
                    BestSlot = Index
                    BestDistance = HorizontalDistance
                end
            end
        end

        if BestSlot then
            SlotsByModel[Model] = BestSlot
            SlotOwners[BestSlot] = Model
        end

        return BestSlot
    end

    local function VerifyPreviousMove(Model, Root, Now)
        local Pending = PendingMoves[Model]
        if not Pending then
            return false
        end

        if Now - Pending.At < VERIFY_DELAY then
            return true
        end

        PendingMoves[Model] = nil

        local RemainingDistance = (Root.Position - Pending.Destination).Magnitude
        local ReachedStep = RemainingDistance <= VERIFY_TOLERANCE
        local CurrentTargetDistance = RemainingDistance
        local Progress = Pending.StartTargetDistance - CurrentTargetDistance
        local MinimumProgress = math.min(8, Pending.StepDistance * 0.25)
        local ReturnedToSpawn = (Root.Position - Pending.SpawnOrigin).Magnitude
            <= SPAWN_ORIGIN_TOLERANCE

        -- If the server pulled the NPC back to its spawn point, stop pushing it
        -- repeatedly. Cool down longer than an ordinary failed client move.
        if not ReachedStep and (ReturnedToSpawn or Progress < MinimumProgress) then
            FailedUntil[Model] = Now + (ReturnedToSpawn
                and REJECTED_MOVE_COOLDOWN
                or RETRY_COOLDOWN)
            ReleaseSlot(Model)
            return false
        end

        return false
    end

    local function CleanupSlots(Name, AnchorOrigin, DistanceLimit)
        for Model in pairs(SlotsByModel) do
            local Humanoid = GetHumanoid(Model)
            local Root = GetRoot(Model)
            local SpawnOrigin = EnemyUtils.GetSpawnOrigin(Model)

            if Model.Parent ~= Enemies
                or Model.Name ~= Name
                or not Humanoid
                or Humanoid.Health <= 0
                or not Root
                or not SpawnOrigin
                or (SpawnOrigin - AnchorOrigin).Magnitude > DistanceLimit then
                PendingMoves[Model] = nil
                ReleaseSlot(Model)
            end
        end
    end

    local function Bring(Name, Anchor, MaxDistance, MaxTargets)
        local Now = os.clock()
        if Now - LastBringAt < BRING_INTERVAL then
            return 0
        end

        if type(Name) ~= "string" or Name == "" then
            return 0
        end

        local AnchorRoot = GetRoot(Anchor)
        if not AnchorRoot or not AnchorRoot.Parent or not IsAlive(Anchor, Name) then
            return 0
        end

        LastBringAt = Now

        local DistanceLimit = math.clamp(tonumber(MaxDistance) or 200, 30, 1000)
        local TargetLimit = math.clamp(
            math.floor(tonumber(MaxTargets) or MAX_GROUP_TARGETS),
            1,
            MAX_GROUP_TARGETS
        )
        local AnchorOrigin = EnemyUtils.GetSpawnOrigin(Anchor)
        if typeof(AnchorOrigin) ~= "Vector3" then
            return 0
        end

        UpdateGroundFilter()
        local AnchorGround = GetGroundAt(AnchorOrigin, AnchorOrigin.Y)
        if not AnchorGround then
            -- Do not move NPCs from an origin over water or without a confirmed floor.
            return 0
        end

        -- The anchor's spawn point, not its current roaming/corrected transform,
        -- is the fixed center of the formation.
        PendingMoves[Anchor] = nil
        ReleaseSlot(Anchor)
        CleanupSlots(Name, AnchorOrigin, DistanceLimit)

        local Candidates = {}

        for _, Model in ipairs(EnemyUtils.GetAlive(Name)) do
            if Model ~= Anchor then
                local Humanoid = GetHumanoid(Model)
                local Root = GetRoot(Model)
                local SpawnOrigin = EnemyUtils.GetSpawnOrigin(Model)

                if Humanoid and Root and typeof(SpawnOrigin) == "Vector3" then
                    local FirstSeen = FirstSeenAt[Model]
                    if not FirstSeen then
                        FirstSeenAt[Model] = Now
                    elseif Now - FirstSeen >= FIRST_SEEN_DELAY then
                        local WaitingForVerification = VerifyPreviousMove(Model, Root, Now)

                        if not WaitingForVerification
                            and (FailedUntil[Model] or 0) <= Now then
                            -- Candidate selection is based on fixed spawn origins.
                            -- Current position is used only later to calculate the move delta.
                            local OriginDistance = (SpawnOrigin - AnchorOrigin).Magnitude

                            if OriginDistance <= DistanceLimit then
                                Candidates[#Candidates + 1] = {
                                    Model = Model,
                                    SpawnOrigin = SpawnOrigin,
                                    OriginDistance = OriginDistance,
                                    Slot = SlotsByModel[Model],
                                    LastMoved = LastMovedAt[Model] or -math.huge,
                                }
                            end
                        end
                    end
                end
            end
        end

        -- Preserve existing slots first, then prefer NPCs with nearby spawn origins.
        table.sort(Candidates, function(A, B)
            if (A.Slot ~= nil) ~= (B.Slot ~= nil) then
                return A.Slot ~= nil
            end

            if A.OriginDistance ~= B.OriginDistance then
                return A.OriginDistance < B.OriginDistance
            end

            return A.LastMoved < B.LastMoved
        end)

        local MoveLimit = math.min(TargetLimit, MAX_MOVES_PER_PASS)
        local Moved = 0

        for _, Candidate in ipairs(Candidates) do
            if Moved >= MoveLimit then
                break
            end

            local Model = Candidate.Model
            local Root = GetRoot(Model)
            local Humanoid = GetHumanoid(Model)

            if Model.Parent == Enemies and Root and Humanoid and Humanoid.Health > 0 then
                local SpawnOrigin = Candidate.SpawnOrigin
                local CurrentSpawnDistance = (Root.Position - SpawnOrigin).Magnitude

                -- If the server has already pushed the NPC outside our conservative
                -- leash estimate, let it settle instead of chasing the rejected transform.
                if CurrentSpawnDistance > SPAWN_LEASH_RADIUS then
                    FailedUntil[Model] = Now + REJECTED_MOVE_COOLDOWN
                    ReleaseSlot(Model)
                else
                    local Slot = GetSlot(Model, SpawnOrigin, AnchorOrigin)

                    if Slot then
                        local Destination = GetSafeDestination(
                        AnchorOrigin,
                        AnchorGround.Y,
                        Offsets[Slot],
                        Model,
                        Root,
                        Humanoid,
                        SpawnOrigin
                    )

                    if not Destination then
                        FailedUntil[Model] = Now + UNSAFE_SLOT_COOLDOWN
                        ReleaseSlot(Model)
                    else
                        local Delta = Destination - Root.Position
                        local HorizontalDelta = Vector3.new(Delta.X, 0, Delta.Z)
                        local HorizontalDistance = HorizontalDelta.Magnitude
                        local HorizontalMove = Vector3.zero

                        if HorizontalDistance > 0.01 then
                            local HorizontalStep = math.min(HorizontalDistance, MAX_STEP_DISTANCE)
                            HorizontalMove = HorizontalDelta.Unit * HorizontalStep
                        end

                        -- Handle height separately so a bring step cannot pull a mob sharply through terrain.
                        local VerticalMove = math.clamp(
                            Delta.Y,
                            -MAX_VERTICAL_STEP,
                            MAX_VERTICAL_STEP
                        )
                        local MoveDelta = HorizontalMove + Vector3.new(0, VerticalMove, 0)
                        local StepDestination = Root.Position + MoveDelta
                        if (StepDestination - SpawnOrigin).Magnitude > SPAWN_LEASH_RADIUS then
                            MoveDelta = Delta
                            StepDestination = Destination
                        end
                        local StepDistance = MoveDelta.Magnitude

                        if Delta.Magnitude > DESTINATION_TOLERANCE and StepDistance > 0.01 then
                            local StartPosition = Root.Position

                            local Success = pcall(function()
                                Model:PivotTo(Model:GetPivot() + MoveDelta)
                            end)

                            if not Success then
                                Success = pcall(function()
                                    Root.CFrame = Root.CFrame + MoveDelta
                                end)
                            end

                            if Success then
                                StepDestination = StartPosition + MoveDelta
                                PendingMoves[Model] = {
                                    At = Now,
                                    SpawnOrigin = SpawnOrigin,
                                    StartTargetDistance = (StartPosition - StepDestination).Magnitude,
                                    Destination = StepDestination,
                                    StepDistance = StepDistance,
                                }
                                LastMovedAt[Model] = Now
                                Moved = Moved + 1
                            else
                                FailedUntil[Model] = Now + RETRY_COOLDOWN
                                ReleaseSlot(Model)
                            end
                        end
                    end
                    end
                end
            end
        end

        return Moved
    end

    return {
        Bring = Bring,
    }
end
