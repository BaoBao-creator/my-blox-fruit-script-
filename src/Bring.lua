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
    local SPAWN_ORIGIN_TOLERANCE = 8
    local REJECTED_MOVE_COOLDOWN = 8
    local MAX_GROUP_TARGETS = 9

    local function BuildFormationOffsets(AttackRange)
        local Offsets = {}
        local OuterRadius = AttackRange * 0.90
        local InnerRadius = AttackRange * 0.50

        -- Sixteen outer samples maximize useful pull distance while eight inner
        -- samples provide alternatives when terrain/height rejects an outer slot.
        for Index = 1, 16 do
            local Angle = (Index - 1) * (2 * math.pi / 16)
            Offsets[#Offsets + 1] = Vector3.new(
                math.cos(Angle) * OuterRadius,
                0,
                math.sin(Angle) * OuterRadius
            )
        end

        for Index = 1, 8 do
            local Angle = math.pi / 16 + (Index - 1) * (2 * math.pi / 8)
            Offsets[#Offsets + 1] = Vector3.new(
                math.cos(Angle) * InnerRadius,
                0,
                math.sin(Angle) * InnerRadius
            )
        end

        return Offsets
    end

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

    local function GetSafeDestination(
        AttackOrigin,
        AttackRange,
        AttackGroundY,
        SlotInfo,
        Model,
        Root,
        Humanoid,
        SpawnOrigin,
        SpawnSphereRadius,
        SourceGround
    )
        if typeof(SpawnOrigin) ~= "Vector3" or not SourceGround or not SlotInfo then
            return nil
        end

        if SpawnOrigin.Y < SourceGround.Y + 0.5
            or math.abs(SourceGround.Y - AttackGroundY) > MAX_GROUND_HEIGHT_DIFFERENCE then
            return nil
        end

        local Ground = SlotInfo.Ground
        local SlotXZ = SlotInfo.Position
        if not Ground or not SlotXZ
            or math.abs(Ground.Y - AttackGroundY) > MAX_GROUND_HEIGHT_DIFFERENCE then
            return nil
        end

        local RootClearance = GetRootClearance(Model, Root, Humanoid)
        local Destination = Vector3.new(
            SlotXZ.X,
            Ground.Y + RootClearance + 0.5,
            SlotXZ.Z
        )

        -- A valid destination must be inside both spheres:
        -- the NPC's own spawn leash and the player's actual Fast Attack range.
        if (Destination - SpawnOrigin).Magnitude > SpawnSphereRadius then
            return nil
        end

        if (Destination - AttackOrigin).Magnitude > AttackRange then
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

    local function GetSlot(
        Model,
        Root,
        Humanoid,
        SpawnOrigin,
        SourceGround,
        AttackOrigin,
        AttackRange,
        AttackGroundY,
        FormationSlots,
        SpawnSphereRadius
    )
        local function GetDestination(Index)
            return GetSafeDestination(
                AttackOrigin,
                AttackRange,
                AttackGroundY,
                FormationSlots[Index],
                Model,
                Root,
                Humanoid,
                SpawnOrigin,
                SpawnSphereRadius,
                SourceGround
            )
        end

        local Existing = SlotsByModel[Model]
        if Existing and SlotOwners[Existing] == Model then
            local Destination = GetDestination(Existing)
            if Destination then
                return Existing, Destination
            end

            ReleaseSlot(Model)
        end

        local BestSlot = nil
        local BestDestination = nil
        local BestTravelDistance = math.huge

        for Index = 1, #FormationSlots do
            if not SlotOwners[Index] or SlotOwners[Index] == Model then
                local Destination = GetDestination(Index)
                if Destination then
                    local TravelDistance = (Destination - Root.Position).Magnitude
                    if TravelDistance < BestTravelDistance then
                        BestSlot = Index
                        BestDestination = Destination
                        BestTravelDistance = TravelDistance
                    end
                end
            end
        end

        if BestSlot then
            SlotsByModel[Model] = BestSlot
            SlotOwners[BestSlot] = Model
        end

        return BestSlot, BestDestination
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

    local function CleanupSlots(Name)
        for Model in pairs(SlotsByModel) do
            local Humanoid = GetHumanoid(Model)
            local Root = GetRoot(Model)
            local SpawnOrigin = EnemyUtils.GetSpawnOrigin(Model)

            if Model.Parent ~= Enemies
                or Model.Name ~= Name
                or not Humanoid
                or Humanoid.Health <= 0
                or not Root
                or not SpawnOrigin then
                PendingMoves[Model] = nil
                ReleaseSlot(Model)
            end
        end
    end

    local function Bring(Name, Anchor, ConfiguredSphereRadius, MaxTargets, ConfiguredAttackRange)
        local Now = os.clock()
        if Now - LastBringAt < BRING_INTERVAL then
            return 0
        end

        if type(Name) ~= "string" or Name == "" then
            return 0
        end

        local AnchorRoot = GetRoot(Anchor)
        local Character = LocalPlayer and LocalPlayer.Character
        local AttackRoot = Character and Character:FindFirstChild("HumanoidRootPart")
        if not AnchorRoot or not AnchorRoot.Parent or not IsAlive(Anchor, Name)
            or not AttackRoot or not AttackRoot.Parent then
            return 0
        end

        LastBringAt = Now

        local SpawnSphereRadius = math.clamp(tonumber(ConfiguredSphereRadius) or 200, 30, 1000)
        local AttackRange = math.clamp(tonumber(ConfiguredAttackRange) or 60, 55, 65)
        local TargetLimit = math.clamp(
            math.floor(tonumber(MaxTargets) or MAX_GROUP_TARGETS),
            1,
            MAX_GROUP_TARGETS
        )

        -- Match FastAttack:GetTargets exactly: its range is measured from the
        -- player's current HumanoidRootPart, not from the anchor's spawn point.
        local AttackOrigin = AttackRoot.Position
        UpdateGroundFilter()

        local AttackGround = GetGroundAt(AttackOrigin, AttackOrigin.Y)
        if not AttackGround then
            return 0
        end

        local Offsets = BuildFormationOffsets(AttackRange)
        local FormationSlots = {}
        for Index, Offset in ipairs(Offsets) do
            local SlotXZ = AttackOrigin + Vector3.new(Offset.X, 0, Offset.Z)
            local Ground = GetGroundAt(SlotXZ, AttackOrigin.Y)
            FormationSlots[Index] = {
                Position = SlotXZ,
                Ground = Ground,
            }
        end

        -- The anchor remains the first attack target. Other NPCs are spread
        -- around the player inside the actual attack sphere.
        PendingMoves[Anchor] = nil
        ReleaseSlot(Anchor)
        CleanupSlots(Name)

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
                            -- Prioritize candidates nearest the player's attack area.
                            -- Eligibility is decided by the intersection of the NPC's
                            -- spawn sphere and the player's attack sphere.
                            local CurrentAttackDistance = (Root.Position - AttackOrigin).Magnitude
                            local OriginDistance = (SpawnOrigin - AttackOrigin).Magnitude

                            -- Already-valid attack targets need no movement. The sphere
                            -- intersection test also avoids work for unreachable spawns:
                            -- distance between centers cannot exceed both radii combined.
                            if CurrentAttackDistance > AttackRange
                                and OriginDistance <= SpawnSphereRadius + AttackRange then
                                Candidates[#Candidates + 1] = {
                                    Model = Model,
                                    SpawnOrigin = SpawnOrigin,
                                    OriginDistance = OriginDistance,
                                    Slot = SlotsByModel[Model],
                                    LastMoved = LastMovedAt[Model] or -math.huge,
                                }
                            else
                                ReleaseSlot(Model)
                            end
                        end
                    end
                end
            end
        end

        -- Preserve existing slots first, then prefer candidates whose spawn origins are
        -- closest to the player attack origin. Eligibility is decided by both spheres.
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
                local SourceGround = GetGroundAt(SpawnOrigin, SpawnOrigin.Y)

                if not SourceGround
                    or SpawnOrigin.Y < SourceGround.Y + 0.5
                    or math.abs(SourceGround.Y - AttackGround.Y) > MAX_GROUND_HEIGHT_DIFFERENCE then
                    FailedUntil[Model] = Now + UNSAFE_SLOT_COOLDOWN
                    ReleaseSlot(Model)
                else
                    local Slot, Destination = GetSlot(
                        Model,
                        Root,
                        Humanoid,
                        SpawnOrigin,
                        SourceGround,
                        AttackOrigin,
                        AttackRange,
                        AttackGround.Y,
                        FormationSlots,
                        SpawnSphereRadius
                    )

                    if Slot and Destination then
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

                        -- Keep the intermediate step inside the NPC's own spawn sphere.
                        -- If the capped step exits it, use the already-validated final destination instead.
                        if (StepDestination - SpawnOrigin).Magnitude > SpawnSphereRadius then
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

        return Moved
    end

    return {
        Bring = Bring,
    }
end
