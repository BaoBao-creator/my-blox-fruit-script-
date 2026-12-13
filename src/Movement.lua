-- Blox Fruits | Character Movement and Stable Hover

return function(Context)
    local TweenService = Context.TweenService
    local LocalPlayer = Context.LocalPlayer
    local State = Context.State
    local Generation = Context.Generation
    local CommF = Context.CommF
    local WeaponUtils = Context.WeaponUtils
    local Workspace = Context.Workspace or workspace
    local ReplicatedStorage = Context.ReplicatedStorage or game:GetService("ReplicatedStorage")
    local RunService = Context.RunService or game:GetService("RunService")

    -- Preserve the exact requested altitude, including targets below sea level.
    local function NormalizeMovementTarget(Target)
        if typeof(Target) == "Vector3" or typeof(Target) == "CFrame" then
            return Target
        end

        return nil
    end

    -- Entrance shortcuts are enabled only for recognized Sea places.
    -- Sea 1 includes measured Sky 1/Sky 2 portal routes, Whirlpool, and Underwater City.
    -- Sky 2 -> Sky 1 uses the physical portal trigger; it does not assume a reverse Remote.
    local SeaByPlaceId = {
        [2753915549] = 1,
        [85211729168715] = 1,
        [113741252407134] = 1,
        [114279672983750] = 1,
        [4442272183] = 2,
        [79091703265657] = 2,
        [7449423635] = 3,
        [100117331123089] = 3,
    }
    local SeaId = SeaByPlaceId[game.PlaceId]

    -- Route modes are explicit:
    -- Remote: direct requestEntrance teleport, cost is Arrival -> target.
    -- Touch: physical portal, cost is current -> Source + Arrival -> target.
    -- MeleePortal: action gate, same source-aware cost, clear with normal Melee M1.
    -- Underwater City and Whirlpool landings are measured from the user's logger.
    local EntranceRoutes = {
        [1] = {
            {
                Name = "Whirlpool",
                Mode = "Remote",
                Remote = Vector3.new(3864.6879882812, 6.7369995117188, -1926.2139892578),
                Arrival = Vector3.new(3864.688, 8.319, -1926.212),
                ArrivalTolerance = 500,
            },
            {
                Name = "Skylands -> Upper Skylands",
                Mode = "MeleePortal",
                -- Measured lower Skylands portal/cloud clearing point.
                Source = Vector3.new(-4207.001, 1092.881, -372.310),
                SourceCFrame = CFrame.new(
                    -4207.001, 1092.881, -372.310,
                    0.747, 0, -0.665,
                    0, 1, 0,
                    0.665, 0, 0.747
                ),
                SourceTolerance = 25,
                -- Measured position after the cloud barrier is cleared and the game transitions.
                Arrival = Vector3.new(-6023.577, 5469.574, 2203.308),
                ArrivalTolerance = 120,
                MinimumDisplacement = 1000,
                ActivationTimeout = 25,
                AttackInterval = 0.18,
            },
            {
                Name = "Upper Skylands -> Skylands",
                Mode = "Touch",
                -- Captured immediately before the game teleported the character.
                Source = Vector3.new(-6023.423, 5469.574, 2214.820),
                SourceCFrame = CFrame.new(
                    -6023.423, 5469.574, 2214.820,
                    -0.990, 0, 0.141,
                    0, 1, 0,
                    -0.141, 0, -0.990
                ),
                SourceTolerance = 20,
                -- Captured stable position after the portal transition.
                Arrival = Vector3.new(-4166.610, 1092.881, -347.162),
                ArrivalTolerance = 80,
                MinimumDisplacement = 2500,
                ActivationTimeout = 8,
            },
            {
                Name = "Underwater City",
                Mode = "Remote",
                Remote = Vector3.new(61163.8515625, 11.6800079, 1819.7840576),
                Arrival = Vector3.new(61163.883, 5.372, 1819.778),
                ArrivalTolerance = 500,
            },
        },
        [2] = {
            {
                Name = "Outside Cursed Ship -> Inside Cursed Ship",
                Mode = "Touch",
                Source = Vector3.new(-6505.018, 83.469, -121.978),
                SourceTolerance = 35,
                Arrival = Vector3.new(919.730, 125.339, 32839.566),
                ArrivalTolerance = 240,
                MinimumDisplacement = 500,
                ActivationTimeout = 12,
            },
            {
                Name = "Inside Cursed Ship -> Outside Cursed Ship",
                Mode = "Touch",
                Source = Vector3.new(919.730, 125.339, 32839.566),
                SourceTolerance = 35,
                Arrival = Vector3.new(-6505.018, 83.469, -121.978),
                ArrivalTolerance = 240,
                MinimumDisplacement = 500,
                ActivationTimeout = 12,
            },
            {
                Name = "Mansion -> Swan Room",
                Mode = "Touch",
                Source = Vector3.new(-288.183, 306.143, 591.541),
                SourceTolerance = 35,
                Arrival = Vector3.new(2285.114, 15.434, 911.555),
                ArrivalTolerance = 240,
                MinimumDisplacement = 500,
                ActivationTimeout = 12,
            },
            {
                Name = "Swan Room -> Mansion",
                Mode = "Touch",
                Source = Vector3.new(2285.114, 15.434, 911.555),
                SourceTolerance = 35,
                Arrival = Vector3.new(-288.183, 306.143, 591.541),
                ArrivalTolerance = 240,
                MinimumDisplacement = 500,
                ActivationTimeout = 12,
            },
        },
        [3] = {
            {
                Name = "Mansion -> Castle on the Sea",
                Mode = "Touch",
                Source = Vector3.new(-12462.983, 376.588, -7566.239),
                SourceTolerance = 35,
                Arrival = Vector3.new(-5060.412, 316.763, -3193.225),
                ArrivalTolerance = 240,
                MinimumDisplacement = 500,
                ActivationTimeout = 12,
            },
            {
                Name = "Castle on the Sea -> Mansion",
                Mode = "Touch",
                Source = Vector3.new(-5060.412, 316.763, -3193.225),
                SourceTolerance = 35,
                Arrival = Vector3.new(-12462.983, 376.588, -7566.239),
                ArrivalTolerance = 240,
                MinimumDisplacement = 500,
                ActivationTimeout = 12,
            },
            {
                Name = "Castle on the Sea -> Hydra Island",
                Mode = "Touch",
                Source = Vector3.new(-5027.030, 316.763, -3206.704),
                SourceTolerance = 35,
                Arrival = Vector3.new(5650.948, 1015.535, -350.379),
                ArrivalTolerance = 240,
                MinimumDisplacement = 500,
                ActivationTimeout = 12,
            },
            {
                Name = "Hydra Island -> Castle on the Sea",
                Mode = "Touch",
                Source = Vector3.new(5650.948, 1015.535, -350.379),
                SourceTolerance = 35,
                Arrival = Vector3.new(-5027.030, 316.763, -3206.704),
                ArrivalTolerance = 240,
                MinimumDisplacement = 500,
                ActivationTimeout = 12,
            },
            {
                Name = "Castle on the Sea -> Tiki Outpost",
                Mode = "Touch",
                Source = Vector3.new(-5095.885, 316.763, -3175.191),
                SourceTolerance = 35,
                Arrival = Vector3.new(-16800.787, 60.235, 292.491),
                ArrivalTolerance = 240,
                MinimumDisplacement = 500,
                ActivationTimeout = 12,
            },
            {
                Name = "Tiki Outpost -> Castle on the Sea",
                Mode = "Touch",
                Source = Vector3.new(-16800.787, 60.235, 292.491),
                SourceTolerance = 35,
                Arrival = Vector3.new(-5095.885, 316.763, -3175.191),
                ArrivalTolerance = 240,
                MinimumDisplacement = 500,
                ActivationTimeout = 12,
            },
            {
                Name = "Tiki Outpost -> Submerged Island",
                Mode = "Submarine",
                Source = Vector3.new(-16268.519, 25.473, 1374.306),
                SourceTolerance = 35,
                Arrival = Vector3.new(11520.801, -2154.739, 9829.513),
                ArrivalTolerance = 220,
                MinimumDisplacement = 1000,
                ActivationTimeout = 20,
                TargetOnly = true,
            },
        },
    }

    local ActiveTween = nil
    local MovementToken = 0
    -- Remember a lower speed only after an observed rollback; recover gradually after success.
    local AdaptiveTravelSpeed = nil
    local HoverRoot = nil
    local HoverAttachment = nil
    local HoverAlignPosition = nil
    local HoverTarget = nil
    local AutoFarmFlightEnabled = false
    local AntiGravityRoot = nil
    local AntiGravityAttachment = nil
    local AntiGravityForce = nil

    local function GetRoot()
        local Character = LocalPlayer.Character
        return Character and Character:FindFirstChild("HumanoidRootPart") or nil
    end

    local function ReleaseAntiGravity()
        if AntiGravityForce then
            pcall(function()
                AntiGravityForce:Destroy()
            end)
        end
        if AntiGravityAttachment then
            pcall(function()
                AntiGravityAttachment:Destroy()
            end)
        end

        AntiGravityRoot = nil
        AntiGravityAttachment = nil
        AntiGravityForce = nil
    end

    local function EnsureAntiGravity()
        local Root = GetRoot()
        if not Root or not Root.Parent then
            ReleaseAntiGravity()
            return false
        end

        if AntiGravityRoot ~= Root
            or not AntiGravityAttachment
            or not AntiGravityAttachment.Parent
            or not AntiGravityForce
            or not AntiGravityForce.Parent then
            ReleaseAntiGravity()

            AntiGravityAttachment = Instance.new("Attachment")
            AntiGravityAttachment.Name = "BFAutoFarmAntiGravityAttachment"
            AntiGravityAttachment.Parent = Root

            AntiGravityForce = Instance.new("VectorForce")
            AntiGravityForce.Name = "BFAutoFarmAntiGravity"
            AntiGravityForce.Attachment0 = AntiGravityAttachment
            AntiGravityForce.ApplyAtCenterOfMass = true
            AntiGravityForce.RelativeTo = Enum.ActuatorRelativeTo.World
            AntiGravityForce.Parent = Root

            AntiGravityRoot = Root
        end

        -- Counteract only this character assembly's weight; Workspace.Gravity is untouched.
        AntiGravityForce.Force = Vector3.new(
            0,
            Root.AssemblyMass * Workspace.Gravity,
            0
        )
        return true
    end

    local function SetAutoFarmFlight(Enabled)
        AutoFarmFlightEnabled = Enabled == true
        if AutoFarmFlightEnabled then
            return EnsureAntiGravity()
        end

        ReleaseAntiGravity()
        return true
    end

    local function ReleaseHover()
        if HoverAlignPosition then
            pcall(function()
                HoverAlignPosition:Destroy()
            end)
        end
        if HoverAttachment then
            pcall(function()
                HoverAttachment:Destroy()
            end)
        end

        HoverRoot = nil
        HoverAttachment = nil
        HoverAlignPosition = nil
    end

    local function CancelTween()
        MovementToken = MovementToken + 1

        if ActiveTween then
            pcall(function()
                ActiveTween:Cancel()
            end)
        end

        ActiveTween = nil
    end

    local function Stop()
        CancelTween()
        HoverTarget = nil
        ReleaseHover()
    end

    local function EnsureHover(Root, Position)
        if HoverRoot ~= Root
            or not HoverAlignPosition
            or not HoverAlignPosition.Parent
            or not HoverAttachment
            or not HoverAttachment.Parent then
            ReleaseHover()

            HoverAttachment = Instance.new("Attachment")
            HoverAttachment.Name = "BFAutoFarmHoverAttachment"
            HoverAttachment.Parent = Root

            HoverAlignPosition = Instance.new("AlignPosition")
            HoverAlignPosition.Name = "BFAutoFarmHover"
            HoverAlignPosition.Mode = Enum.PositionAlignmentMode.OneAttachment
            HoverAlignPosition.Attachment0 = HoverAttachment
            HoverAlignPosition.ApplyAtCenterOfMass = true
            HoverAlignPosition.MaxForce = 1000000000
            HoverAlignPosition.MaxVelocity = 200
            HoverAlignPosition.Responsiveness = 200
            HoverAlignPosition.RigidityEnabled = true
            HoverAlignPosition.Position = Position
            HoverAlignPosition.Parent = Root

            HoverRoot = Root
        else
            if (HoverAlignPosition.Position - Position).Magnitude > 0.01 then
                HoverAlignPosition.Position = Position
            end
        end
    end

    local function HoldPosition(Target)
        local ClampedTarget = NormalizeMovementTarget(Target)
        local Position = ClampedTarget and (
            typeof(ClampedTarget) == "CFrame" and ClampedTarget.Position
            or ClampedTarget
        )

        local Root = GetRoot()
        if not Position or not Root or State.Generation ~= Generation then
            return false
        end

        HoverTarget = Position
        EnsureHover(Root, Position)

        return true
    end

    local function HoldAltitude(Height)
        local Root = GetRoot()
        if not Root or type(Height) ~= "number" then
            return false
        end

        return HoldPosition(Vector3.new(Root.Position.X, Height, Root.Position.Z))
    end

    local function IsMoving()
        return ActiveTween ~= nil
    end

    local function IsAtRouteArrival(Route, OriginPosition)
        local CurrentRoot = GetRoot()
        if not CurrentRoot or not CurrentRoot.Parent then
            return nil
        end

        local LandingDistance = (CurrentRoot.Position - Route.Arrival).Magnitude
        local TravelledDistance = (CurrentRoot.Position - OriginPosition).Magnitude
        local MinimumDisplacement = Route.MinimumDisplacement or math.min(
            150,
            math.max(5, (OriginPosition - Route.Arrival).Magnitude * 0.1)
        )

        if LandingDistance <= (Route.ArrivalTolerance or 1800)
            and TravelledDistance >= MinimumDisplacement then
            return CurrentRoot
        end

        return nil
    end

    -- Shared cancellable Tween primitive used for both portal approach and final travel.
    -- ArrivalCheck lets a physical portal interrupt the approach tween if teleport occurs
    -- before the tween reaches its exact endpoint.
    local function TweenTo(Root, Target, Speed, Token, ArrivalCheck)
        Target = NormalizeMovementTarget(Target)
        local PositionOnly = typeof(Target) == "Vector3"
        local TargetPosition = PositionOnly
            and Target
            or (typeof(Target) == "CFrame" and Target.Position or nil)

        if not TargetPosition or not Root or not Root.Parent then
            return false, GetRoot() or Root, false
        end

        local RequestedMoveSpeed = math.clamp(tonumber(Speed) or 180, 40, 350)
        local MoveSpeed = AdaptiveTravelSpeed
            and math.min(RequestedMoveSpeed, AdaptiveTravelSpeed)
            or RequestedMoveSpeed
        local CorrectionRetries = 0
        local MAX_CORRECTION_RETRIES = 3
        local MIN_CORRECTED_SPEED = 150
        local CORRECTION_TOLERANCE = 12

        while Token == MovementToken and State.Generation == Generation do
            Root = GetRoot() or Root
            if not Root or not Root.Parent then
                return false, GetRoot() or Root, false
            end

            local StartPosition = Root.Position
            local Delta = TargetPosition - StartPosition
            local Distance = Delta.Magnitude
            if Distance <= 0.05 then
                if not PositionOnly then
                    Root.CFrame = Target
                end
                return true, Root, false
            end

            local Direction = Delta.Unit
            -- A plain Vector3 target must not reset the character's camera-facing yaw.
            -- Keep the start rotation while tweening the replicated CFrame property.
            local TargetCFrame = PositionOnly
                and (CFrame.new(TargetPosition) * (Root.CFrame - Root.Position))
                or Target

            local Duration = math.clamp(Distance / MoveSpeed, 0.08, 45)
            local Tween = TweenService:Create(
                Root,
                TweenInfo.new(Duration, Enum.EasingStyle.Linear),
                { CFrame = TargetCFrame }
            )

            ActiveTween = Tween
            local PlaybackState
            local EarlyArrival = false
            local ServerCorrection = false
            local TimedOut = false
            local BestProgress = 0
            local CompletedConnection = Tween.Completed:Connect(function(Result)
                PlaybackState = Result
            end)

            local StartedAt = os.clock()
            Tween:Play()

            while Token == MovementToken
                and State.Generation == Generation
                and Root.Parent
                and PlaybackState == nil do

                task.wait(0.05)

                local CurrentRoot = GetRoot() or Root
                if ArrivalCheck and ArrivalCheck(CurrentRoot) then
                    EarlyArrival = true
                    pcall(function()
                        Tween:Cancel()
                    end)
                    break
                end

                -- Detect the characteristic rollback: the root had made progress toward
                -- the destination, then its replicated position moved materially backward.
                local Progress = (CurrentRoot.Position - StartPosition):Dot(Direction)
                if Progress > BestProgress then
                    BestProgress = Progress
                elseif BestProgress > 20
                    and BestProgress - Progress > math.max(CORRECTION_TOLERANCE, MoveSpeed * 0.05) then
                    ServerCorrection = true
                    pcall(function()
                        Tween:Cancel()
                    end)
                    break
                end

                if os.clock() - StartedAt > Duration + 3 then
                    TimedOut = true
                    pcall(function()
                        Tween:Cancel()
                    end)
                    break
                end
            end

            CompletedConnection:Disconnect()

            if ActiveTween == Tween then
                ActiveTween = nil
            end

            if Token ~= MovementToken or State.Generation ~= Generation then
                return false, GetRoot() or Root, false
            end

            if EarlyArrival then
                return true, GetRoot() or Root, true
            end

            if PlaybackState == Enum.PlaybackState.Completed then
                -- Allow one network/physics update before accepting completion. A server
                -- correction can arrive just after the local tween reaches its endpoint.
                task.wait(0.12)
                Root = GetRoot() or Root
                if not Root or not Root.Parent then
                    return false, GetRoot() or Root, false
                end

                local RemainingDistance = (Root.Position - TargetPosition).Magnitude
                if RemainingDistance <= CORRECTION_TOLERANCE then
                    if AdaptiveTravelSpeed then
                        AdaptiveTravelSpeed = AdaptiveTravelSpeed + 12
                        if AdaptiveTravelSpeed >= RequestedMoveSpeed then
                            AdaptiveTravelSpeed = nil
                        end
                    end
                    return true, Root, false
                end

                ServerCorrection = true
            end

            if ServerCorrection and not TimedOut and CorrectionRetries < MAX_CORRECTION_RETRIES then
                CorrectionRetries = CorrectionRetries + 1
                MoveSpeed = math.max(MIN_CORRECTED_SPEED, MoveSpeed * 0.8)
                AdaptiveTravelSpeed = MoveSpeed
                task.wait(0.08)
                Root = GetRoot() or Root
                -- Rebuild the next tween from the latest server-reconciled root position.
            else
                return false, GetRoot() or Root, false
            end
        end

        return false, GetRoot() or Root, false
    end

    local function SelectEntranceRoute(SourcePosition, TargetPosition, ExcludedRoutes)
        local DirectDistance = (SourcePosition - TargetPosition).Magnitude
        local BestCost = DirectDistance
        local BestRoute = nil

        -- Compare direct travel with approach-to-gate + exit-to-destination.
        -- Exclude directed edges already traversed in this multi-gate trip.
        for _, Route in ipairs(EntranceRoutes[SeaId] or {}) do
            local TargetMatches = not Route.TargetOnly
                or (Route.Arrival - TargetPosition).Magnitude <= (Route.TargetTolerance or 5)
            if TargetMatches and not (ExcludedRoutes and ExcludedRoutes[Route]) then
                local ApproachDistance = Route.Source
                    and (SourcePosition - Route.Source).Magnitude
                    or 0
                local RemainingDistance = (Route.Arrival - TargetPosition).Magnitude
                local RouteCost = ApproachDistance + RemainingDistance

                if RouteCost < BestCost then
                    BestCost = RouteCost
                    BestRoute = Route
                end
            end
        end

        return BestRoute, DirectDistance, BestCost
    end

    local function WaitForRouteArrival(Route, OriginPosition, Root, Token, Timeout)
        local Deadline = os.clock() + (Timeout or 2.5)

        repeat
            local ArrivedRoot = IsAtRouteArrival(Route, OriginPosition)
            if ArrivedRoot then
                return ArrivedRoot, true, false
            end

            if Token ~= MovementToken or State.Generation ~= Generation then
                return GetRoot() or Root, false, true
            end

            if os.clock() >= Deadline then
                break
            end

            task.wait(0.1)
        until false

        return GetRoot() or Root, false, false
    end

    local function TryEntranceShortcut(Root, TargetPosition, Token, Speed)
        if not SeaId then
            return Root, false, false
        end

        local Routes = EntranceRoutes[SeaId] or {}
        if #Routes == 0 then
            return Root, false, false
        end

        local ExcludedRoutes = {}
        local TraversedAny = false

        -- Re-evaluate after each confirmed gate. Sea 3 can require multiple legs.
        for _ = 1, #Routes do
            if Token ~= MovementToken or State.Generation ~= Generation then
                return GetRoot() or Root, TraversedAny, true
            end

            Root = GetRoot() or Root
            if not Root or not Root.Parent then
                return Root, TraversedAny, false
            end

            local Route, DirectDistance, RouteCost =
                SelectEntranceRoute(Root.Position, TargetPosition, ExcludedRoutes)
            if not Route then
                break
            end
            ExcludedRoutes[Route] = true

            warn(string.format(
                "[BF Control] Selected entrance route %s (direct %.0f, via %.0f)",
                Route.Name,
                DirectDistance,
                RouteCost
            ))

            local RouteOrigin = Route.Source or Root.Position
            local AlreadyTraversed = false

            if Route.Source then
                local SourceDistance = (Root.Position - Route.Source).Magnitude
                if SourceDistance > 0.05 then
                    local ArrivalCheck
                    if Route.Mode == "Touch" or Route.Mode == "MeleePortal" then
                        ArrivalCheck = function()
                            return IsAtRouteArrival(Route, RouteOrigin) ~= nil
                        end
                    end

                    local ReachedSource, NewRoot, ArrivedDuringApproach =
                        TweenTo(Root, Route.SourceCFrame or CFrame.new(Route.Source), Speed, Token, ArrivalCheck)
                    Root = NewRoot or GetRoot() or Root

                    if ArrivedDuringApproach then
                        AlreadyTraversed = true
                    elseif not ReachedSource then
                        return Root, TraversedAny,
                            Token ~= MovementToken or State.Generation ~= Generation
                    end
                end

                if not AlreadyTraversed then
                    Root = GetRoot() or Root
                    if not Root or not Root.Parent then
                        return Root, TraversedAny, false
                    end

                    if Route.Mode == "Touch" or Route.Mode == "MeleePortal" then
                        local ArrivedRoot = IsAtRouteArrival(Route, RouteOrigin)
                        if ArrivedRoot then
                            Root = ArrivedRoot
                            AlreadyTraversed = true
                        end
                    end
                end

                if not AlreadyTraversed then
                    local RemainingToSource = (Root.Position - Route.Source).Magnitude
                    if RemainingToSource > (Route.SourceTolerance or 20) then
                        warn(string.format(
                            "[BF Control] %s source approach rejected (%.1f studs); using direct Tween",
                            Route.Name,
                            RemainingToSource
                        ))
                        return Root, TraversedAny, false
                    end
                end
            end

            if AlreadyTraversed then
                TraversedAny = true
            elseif Route.Mode == "MeleePortal" then
                if not WeaponUtils then
                    warn("[BF Control] Melee portal unavailable: WeaponUtils not initialized")
                    return Root, TraversedAny, false
                end

                local Tool = WeaponUtils.Equip("Melee")
                if not Tool then
                    warn("[BF Control] Melee portal unavailable: no Melee tool could be equipped")
                    return Root, TraversedAny, false
                end

                local Deadline = os.clock() + (Route.ActivationTimeout or 25)
                local AttackInterval = math.clamp(tonumber(Route.AttackInterval) or 0.18, 0.12, 0.5)
                local NextAttack = 0
                local NextEquipAttempt = 0
                local ReportedInputBackend = false
                local LastClickError = nil

                warn("[BF Control] Sky portal: clearing clouds with simulated left mouse clicks")
                repeat
                    local ArrivedRoot = IsAtRouteArrival(Route, RouteOrigin)
                    if ArrivedRoot then
                        return ArrivedRoot, true, false
                    end
                    if Token ~= MovementToken or State.Generation ~= Generation then
                        return GetRoot() or Root, TraversedAny, true
                    end

                    local Character = LocalPlayer.Character
                    if (not Tool or Tool.Parent ~= Character) and os.clock() >= NextEquipAttempt then
                        Tool = WeaponUtils.Equip("Melee")
                        NextEquipAttempt = os.clock() + 0.5
                    end

                    if Tool and Tool.Parent == Character and os.clock() >= NextAttack then
                        local Clicked, ClickResult = WeaponUtils.ClickMouse1(Tool)
                        if Clicked then
                            if not ReportedInputBackend then
                                warn("[BF Control] Sky M1 input backend: " .. tostring(ClickResult))
                                ReportedInputBackend = true
                            end
                            LastClickError = nil
                            NextAttack = os.clock() + AttackInterval
                        else
                            if LastClickError ~= ClickResult then
                                warn("[BF Control] Melee portal click failed: " .. tostring(ClickResult))
                                LastClickError = ClickResult
                            end
                            if ClickResult == "Melee tool is not equipped" then
                                Tool = nil
                            end
                            NextAttack = os.clock() + 0.5
                        end
                    end
                    task.wait(0.04)
                until os.clock() >= Deadline

                local ArrivedRoot = IsAtRouteArrival(Route, RouteOrigin)
                if ArrivedRoot then
                    return ArrivedRoot, true, false
                end
                warn(string.format(
                    "[BF Control] %s activation timed out after %.1fs; using direct Tween (direct %.1f, route %.1f)",
                    Route.Name,
                    Route.ActivationTimeout or 25,
                    DirectDistance,
                    RouteCost
                ))
                return GetRoot() or Root, TraversedAny, false
            elseif Route.Mode == "Touch" then
                local ArrivedRoot, Arrived, WasCancelled = WaitForRouteArrival(
                    Route,
                    RouteOrigin,
                    Root,
                    Token,
                    Route.ActivationTimeout or 8
                )
                if not Arrived then
                    if not WasCancelled then
                        warn(string.format(
                            "[BF Control] %s did not activate within %.1fs; using direct Tween",
                            Route.Name,
                            Route.ActivationTimeout or 8
                        ))
                    end
                    return ArrivedRoot, TraversedAny, WasCancelled
                end
                Root = ArrivedRoot
                TraversedAny = true
            elseif Route.Mode == "Remote" then
                if not CommF or not CommF:IsA("RemoteFunction") then
                    return Root, TraversedAny, false
                end

                local Success, Result = pcall(function()
                    return CommF:InvokeServer("requestEntrance", Route.Remote)
                end)
                if not Success then
                    warn("[BF Control] requestEntrance " .. Route.Name .. " failed: " .. tostring(Result))
                    return GetRoot() or Root, TraversedAny, false
                end

                local ArrivedRoot, Arrived, WasCancelled = WaitForRouteArrival(
                    Route,
                    RouteOrigin,
                    Root,
                    Token,
                    Route.ActivationTimeout or 2.5
                )
                if not Arrived then
                    if not WasCancelled then
                        warn(string.format(
                            "[BF Control] requestEntrance %s failed landing validation (direct %.1f, route %.1f); using direct Tween",
                            Route.Name,
                            DirectDistance,
                            RouteCost
                        ))
                    end
                    return ArrivedRoot, TraversedAny, WasCancelled
                end
                Root = ArrivedRoot
                TraversedAny = true
            elseif Route.Mode == "Submarine" then
                if Token ~= MovementToken or State.Generation ~= Generation then
                    return GetRoot() or Root, TraversedAny, true
                end

                local NPCFolder = Workspace:FindFirstChild("NPCs")
                local Worker = NPCFolder and NPCFolder:FindFirstChild("Submarine Worker")
                if not Worker or not Worker:IsA("Model") then
                    local Message = "Submarine Worker was not found at Tiki Outpost."
                    warn("[BF Control] " .. Message)
                    return GetRoot() or Root, TraversedAny, false, Message
                end

                local WorkerRoot = Worker:FindFirstChild("HumanoidRootPart")
                    or Worker.PrimaryPart
                    or Worker:FindFirstChildWhichIsA("BasePart", true)
                if not WorkerRoot or (WorkerRoot.Position - Route.Source).Magnitude > 80 then
                    local Message = "Submarine Worker is not at the measured Tiki Outpost position."
                    warn("[BF Control] " .. Message)
                    return GetRoot() or Root, TraversedAny, false, Message
                end

                local Remotes = ReplicatedStorage and ReplicatedStorage:FindFirstChild("Remotes")
                local OnTalkToNPC = Remotes and Remotes:FindFirstChild("OnTalkToNPC")
                local Modules = ReplicatedStorage and ReplicatedStorage:FindFirstChild("Modules")
                local Net = Modules and Modules:FindFirstChild("Net")
                local SubmarineWorkerSpeak = Net and Net:FindFirstChild("RF/SubmarineWorkerSpeak")

                if not OnTalkToNPC or not OnTalkToNPC:IsA("RemoteEvent") then
                    local Message = "OnTalkToNPC RemoteEvent is unavailable."
                    warn("[BF Control] " .. Message)
                    return GetRoot() or Root, TraversedAny, false, Message
                end
                if not SubmarineWorkerSpeak or not SubmarineWorkerSpeak:IsA("RemoteFunction") then
                    local Message = "RF/SubmarineWorkerSpeak RemoteFunction is unavailable."
                    warn("[BF Control] " .. Message)
                    return GetRoot() or Root, TraversedAny, false, Message
                end

                local TalkSuccess, TalkError = pcall(function()
                    OnTalkToNPC:FireServer(Worker)
                end)
                if not TalkSuccess then
                    local Message = "Submarine Worker interaction failed: " .. tostring(TalkError)
                    warn("[BF Control] " .. Message)
                    return GetRoot() or Root, TraversedAny, false, Message
                end

                task.wait(0.2)
                if Token ~= MovementToken or State.Generation ~= Generation then
                    return GetRoot() or Root, TraversedAny, true
                end

                local CallSuccess, CallResult = pcall(function()
                    return SubmarineWorkerSpeak:InvokeServer("TravelToSubmergedIsland")
                end)
                if not CallSuccess then
                    local Message = "TravelToSubmergedIsland failed: " .. tostring(CallResult)
                    warn("[BF Control] " .. Message)
                    return GetRoot() or Root, TraversedAny, false, Message
                end

                local ArrivedRoot, Arrived, WasCancelled = WaitForRouteArrival(
                    Route,
                    RouteOrigin,
                    Root,
                    Token,
                    Route.ActivationTimeout or 20
                )
                if not Arrived then
                    local Message = WasCancelled
                        and "Submerged Island travel was cancelled."
                        or "Submarine remote returned, but the measured Submerged Island landing was not confirmed."
                    if not WasCancelled then
                        warn("[BF Control] " .. Message)
                    end
                    return ArrivedRoot, TraversedAny, WasCancelled, Message
                end

                Root = ArrivedRoot
                TraversedAny = true
                warn("[BF Control] Submarine route arrival confirmed at Submerged Island.")
            else
                warn("[BF Control] Unsupported entrance route mode: " .. tostring(Route.Mode))
                return Root, TraversedAny, false
            end
        end

        return GetRoot() or Root, TraversedAny, false
    end
    local function MoveTo(Target, Speed, HoldAfter)
        Target = NormalizeMovementTarget(Target)
        local TargetPosition = typeof(Target) == "Vector3"
            and Target
            or (typeof(Target) == "CFrame" and Target.Position or nil)

        if not TargetPosition then
            return false, "Invalid destination"
        end

        if State.Generation ~= Generation then
            return false, "Stale generation"
        end

        local Root = GetRoot()
        if not Root then
            return false, "Character unavailable"
        end

        CancelTween()
        local Token = MovementToken

        -- Disable hover while either the portal approach or destination tween controls the root.
        HoverTarget = nil
        ReleaseHover()

        -- Try a source-aware entrance first; failed or rejected routes fall back to direct Tween.
        local RoutedRoot, _, WasCancelled, RouteError =
            TryEntranceShortcut(Root, TargetPosition, Token, Speed)

        if WasCancelled or Token ~= MovementToken or State.Generation ~= Generation then
            return false, RouteError or "Cancelled"
        end
        if RouteError then
            return false, RouteError
        end

        Root = RoutedRoot or GetRoot() or Root
        if not Root or not Root.Parent then
            return false, "Character unavailable"
        end

        local Distance = (Root.Position - TargetPosition).Magnitude
        if Distance <= 0.05 then
            if HoldAfter == true then
                HoldPosition(Target)
            end
            return true
        end

        local Completed, FinalRoot = TweenTo(Root, Target, Speed, Token)
        Root = FinalRoot or GetRoot() or Root

        if Token ~= MovementToken or State.Generation ~= Generation then
            return false, "Cancelled"
        end

        if HoldAfter == true and Root and Root.Parent then
            -- A rejected/rolled-back tween must pin the character where it stopped,
            -- not leave it falling until the next Auto Farm iteration.
            HoldPosition(Completed and Target or Root.Position)
        end

        return Completed
    end

    local HoverConnection = RunService.Heartbeat:Connect(function()
        if State.Generation ~= Generation then
            return
        end

        if AutoFarmFlightEnabled then
            EnsureAntiGravity()
        end

        if not HoverTarget then
            return
        end

        local Root = GetRoot()
        if not Root then
            return
        end

        -- Recreate the constraint if the character root changed or the instance was removed.
        EnsureHover(Root, HoverTarget)

        -- EnsureHover changes the constraint target only when it actually moved.
        -- AlignPosition itself holds the player between Auto Farm updates.
    end)

    local CharacterConnection = LocalPlayer.CharacterAdded:Connect(Stop)
    if type(Context.KeepUIConnection) == "function" then
        Context.KeepUIConnection(CharacterConnection)
        Context.KeepUIConnection(HoverConnection)
    else
        HoverConnection:Disconnect()
    end

    State.StopMovement = function()
        Stop()
        SetAutoFarmFlight(false)
    end

    return {
        MoveTo = MoveTo,
        Stop = Stop,
        SetAutoFarmFlight = SetAutoFarmFlight,
        HoldPosition = HoldPosition,
        HoldAltitude = HoldAltitude,
        ReleaseHover = ReleaseHover,
        GetRoot = GetRoot,
        GetSeaId = function() return SeaByPlaceId[game.PlaceId] end,
        IsMoving = IsMoving,
    }
end
