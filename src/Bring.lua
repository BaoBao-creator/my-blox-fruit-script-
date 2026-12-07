-- Blox Fruits | Controlled Client-side Enemy Grouping

return function(Context)
    local Enemies = Context.Enemies

    -- Keep client movement gradual. The server may still correct NPC transforms.
    local FIRST_SEEN_DELAY = 0.60
    local BRING_INTERVAL = 0.50
    local VERIFY_DELAY = 0.45
    local RETRY_COOLDOWN = 4
    local MAX_STEP_DISTANCE = 70
    local MAX_MOVES_PER_PASS = 4
    local ARRIVAL_RADIUS = 24
    local DESTINATION_TOLERANCE = 8
    local VERIFY_TOLERANCE = 18

    local Offsets = {
        Vector3.new(-10, 0, -10),
        Vector3.new(0, 0, -14),
        Vector3.new(10, 0, -10),
        Vector3.new(14, 0, 0),
        Vector3.new(10, 0, 10),
        Vector3.new(0, 0, 14),
        Vector3.new(-10, 0, 10),
        Vector3.new(-14, 0, 0),
        Vector3.new(-19, 0, -7),
        Vector3.new(0, 0, -21),
        Vector3.new(19, 0, -7),
        Vector3.new(0, 0, 21),
    }

    local LastBringAt = 0

    -- Per-model state uses weak keys so removed NPCs do not accumulate here.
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

    local function ReleaseSlot(Model)
        local Slot = SlotsByModel[Model]
        if Slot then
            if SlotOwners[Slot] == Model then
                SlotOwners[Slot] = nil
            end
            SlotsByModel[Model] = nil
        end
    end

    local function GetSlot(Model)
        local Existing = SlotsByModel[Model]
        if Existing then
            return Existing
        end

        for Index = 1, #Offsets do
            if not SlotOwners[Index] then
                SlotsByModel[Model] = Index
                SlotOwners[Index] = Model
                return Index
            end
        end

        return nil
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

        local ReachedDestination =
            (Root.Position - Pending.Destination).Magnitude <= VERIFY_TOLERANCE

        local CurrentDistance =
            (Root.Position - Pending.AnchorPosition).Magnitude

        local Progress = Pending.StartDistance - CurrentDistance
        local MinimumProgress = math.min(24, Pending.StepDistance * 0.30)

        -- A client-side pcall is not proof that the server accepted the move.
        -- If the NPC was corrected back, stop retrying it every farm cycle.
        if not ReachedDestination and Progress < MinimumProgress then
            FailedUntil[Model] = Now + RETRY_COOLDOWN
            ReleaseSlot(Model)
            return false
        end

        return false
    end

    local function CleanupSlots(Name, AnchorPosition, DistanceLimit)
        for Model in pairs(SlotsByModel) do
            local Humanoid = GetHumanoid(Model)
            local Root = GetRoot(Model)

            if Model.Parent ~= Enemies
                or Model.Name ~= Name
                or not Humanoid
                or Humanoid.Health <= 0
                or not Root then
                ReleaseSlot(Model)
            elseif (Root.Position - AnchorPosition).Magnitude > DistanceLimit then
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
        if not AnchorRoot or not AnchorRoot.Parent then
            return 0
        end

        LastBringAt = Now

        local DistanceLimit = math.clamp(tonumber(MaxDistance) or 300, 30, 1000)
        local TargetLimit = math.clamp(
            math.floor(tonumber(MaxTargets) or #Offsets),
            1,
            #Offsets
        )

        local AnchorPosition = AnchorRoot.Position
        CleanupSlots(Name, AnchorPosition, DistanceLimit)

        local Candidates = {}

        for _, Model in ipairs(Enemies:GetChildren()) do
            if IsAlive(Model, Name) then
                local Humanoid = GetHumanoid(Model)
                local Root = GetRoot(Model)

                if Humanoid and Root then
                    local FirstSeen = FirstSeenAt[Model]
                    if not FirstSeen then
                        FirstSeenAt[Model] = Now
                    elseif Now - FirstSeen >= FIRST_SEEN_DELAY then
                        local IsWaitingForVerification =
                            VerifyPreviousMove(Model, Root, Now)

                        if not IsWaitingForVerification
                            and (FailedUntil[Model] or 0) <= Now then
                            local Distance = (Root.Position - AnchorPosition).Magnitude

                            if Distance <= DistanceLimit and Distance > ARRIVAL_RADIUS then
                                Candidates[#Candidates + 1] = {
                                    Model = Model,
                                    Root = Root,
                                    Distance = Distance,
                                    Slot = SlotsByModel[Model],
                                    LastMoved = LastMovedAt[Model] or -math.huge,
                                }
                            end
                        end
                    end
                end
            end
        end

        -- Allocate slots to new NPCs first, then rotate through previously moved ones.
        table.sort(Candidates, function(A, B)
            if (A.Slot == nil) ~= (B.Slot == nil) then
                return A.Slot == nil
            end

            if A.LastMoved ~= B.LastMoved then
                return A.LastMoved < B.LastMoved
            end

            return A.Distance < B.Distance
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
                local Slot = GetSlot(Model)

                if Slot then
                    local Destination = AnchorPosition + Offsets[Slot]
                    local Delta = Destination - Root.Position
                    local Distance = Delta.Magnitude

                    if Distance > DESTINATION_TOLERANCE then
                        local StepDistance = math.min(Distance, MAX_STEP_DISTANCE)
                        local MoveDelta = Delta.Unit * StepDistance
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
                            PendingMoves[Model] = {
                                At = Now,
                                AnchorPosition = AnchorPosition,
                                StartDistance = (StartPosition - AnchorPosition).Magnitude,
                                Destination = StartPosition + MoveDelta,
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

        return Moved
    end

    return {
        Bring = Bring,
    }
end
