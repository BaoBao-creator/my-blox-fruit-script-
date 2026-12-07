-- Blox Fruits | Character Movement and Stable Hover

return function(Context)
    local TweenService = Context.TweenService
    local LocalPlayer = Context.LocalPlayer
    local State = Context.State
    local Generation = Context.Generation
    local CommF = Context.CommF

    -- requestEntrance shortcuts are enabled only in a recognized Sea 1 place.
    -- These two endpoints were captured from the current user's Remote Inspector.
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

    -- Entrance argument and expected landing are separate so measured arrivals
    -- can replace provisional community coordinates without changing route selection.
    -- Underwater City and Whirlpool landings are measured from the user's logger.
    local EntranceRoutes = {
        [1] = {
            {
                Name = "Whirlpool",
                Remote = Vector3.new(3864.6879882812, 6.7369995117188, -1926.2139892578),
                Arrival = Vector3.new(3864.688, 8.319, -1926.212),
                ArrivalTolerance = 500,
            },
            {
                Name = "Sky 1",
                Remote = Vector3.new(-4700.8232421875, 874.39099121094, -1700.5570068359),
                Arrival = Vector3.new(-4700.8232421875, 874.39099121094, -1700.5570068359),
                ArrivalTolerance = 1800,
            },
            {
                Name = "Sky 2",
                Remote = Vector3.new(-7894.6181640625, 5547.1420898438, -380.29098510742),
                Arrival = Vector3.new(-7894.6181640625, 5547.1420898438, -380.29098510742),
                ArrivalTolerance = 1800,
            },
            {
                Name = "Underwater City",
                Remote = Vector3.new(61163.8515625, 11.6800079, 1819.7840576),
                Arrival = Vector3.new(61163.883, 5.372, 1819.778),
                ArrivalTolerance = 500,
            },
        },
        [2] = {
            {
                Name = "Dock",
                Remote = Vector3.new(2284.9091796875, 15.537796020508, 905.46417236328),
                Arrival = Vector3.new(2284.9091796875, 15.537796020508, 905.46417236328),
                ArrivalTolerance = 1800,
            },
            {
                Name = "Cafe",
                Remote = Vector3.new(-286.98596191406, 306.13739013672, 597.89910888672),
                Arrival = Vector3.new(-286.98596191406, 306.13739013672, 597.89910888672),
                ArrivalTolerance = 1800,
            },
            {
                Name = "Ice Castle approach",
                Remote = Vector3.new(-6508.5581054688, 89.035003662109, -132.83999633789),
                Arrival = Vector3.new(-6508.5581054688, 89.035003662109, -132.83999633789),
                ArrivalTolerance = 1800,
            },
            {
                Name = "Cursed Ship",
                Remote = Vector3.new(923.21301269531, 126.9759979248, 32852.83203125),
                Arrival = Vector3.new(923.21301269531, 126.9759979248, 32852.83203125),
                ArrivalTolerance = 1800,
            },
        },
        [3] = {
            {
                Name = "Mansion",
                Remote = Vector3.new(-12463.602539062, 378.32705688477, -7533.0830078125),
                Arrival = Vector3.new(-12463.602539062, 378.32705688477, -7533.0830078125),
                ArrivalTolerance = 1800,
            },
            {
                Name = "Castle on the Sea",
                Remote = Vector3.new(-5060.4116210938, 318.50201416016, -3160.2248535156),
                Arrival = Vector3.new(-5060.4116210938, 318.50201416016, -3160.2248535156),
                ArrivalTolerance = 1800,
            },
            {
                Name = "Hydra Island",
                Remote = Vector3.new(5650.9477539062, 1017.2747802734, -300.3791809082),
                Arrival = Vector3.new(5650.9477539062, 1017.2747802734, -300.3791809082),
                ArrivalTolerance = 1800,
            },
        },
    }

    local ActiveTween = nil
    local MovementToken = 0
    local HoverRoot = nil
    local HoverAttachment = nil
    local HoverAlignPosition = nil
    local HoverTarget = nil

    local function GetRoot()
        local Character = LocalPlayer.Character
        return Character and Character:FindFirstChild("HumanoidRootPart") or nil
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
            HoverAlignPosition.Position = Position
        end
    end

    local function HoldPosition(Target)
        local Position
        if typeof(Target) == "CFrame" then
            Position = Target.Position
        elseif typeof(Target) == "Vector3" then
            Position = Target
        end

        local Root = GetRoot()
        if not Position or not Root or State.Generation ~= Generation then
            return false
        end

        HoverTarget = Position
        EnsureHover(Root, Position)

        -- Correct vertical drift immediately; Heartbeat repeats this while hover is active.
        local Velocity = Root.AssemblyLinearVelocity
        if math.abs(Velocity.Y) > 1 then
            Root.AssemblyLinearVelocity = Vector3.new(Velocity.X, 0, Velocity.Z)
        end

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

    local function SelectEntranceRoute(SourcePosition, TargetPosition)
        local DirectDistance = (SourcePosition - TargetPosition).Magnitude
        local BestDistance = DirectDistance
        local BestRoute = nil

        -- A remote is a zero-travel shortcut: compare the remaining distance
        -- from each expected landing to the destination against direct Tween.
        -- There are deliberately no "near enough" or minimum-distance gates.
        for _, Route in ipairs(EntranceRoutes[SeaId] or {}) do
            local RemainingDistance = (Route.Arrival - TargetPosition).Magnitude
            if RemainingDistance < BestDistance then
                BestDistance = RemainingDistance
                BestRoute = Route
            end
        end

        return BestRoute, DirectDistance, BestDistance
    end

    local function TryEntranceShortcut(Root, TargetPosition, Token)
        if not SeaId or not CommF or not CommF:IsA("RemoteFunction") then
            return Root, false, false
        end

        local SourcePosition = Root.Position
        local Route, DirectDistance, RemainingDistance = SelectEntranceRoute(SourcePosition, TargetPosition)
        if not Route then
            return Root, false, false
        end

        local Success, Result = pcall(function()
            return CommF:InvokeServer("requestEntrance", Route.Remote)
        end)

        if not Success then
            warn("[BF Control] requestEntrance " .. Route.Name .. " failed: " .. tostring(Result))
            return GetRoot() or Root, false, false
        end

        -- InvokeServer returning does not prove that the character moved.
        -- Validate the actual root against the expected landing before continuing.
        local ExpectedLanding = Route.Arrival
        local ArrivalTolerance = Route.ArrivalTolerance or 1800
        local MinimumDisplacement = math.min(
            150,
            math.max(5, (SourcePosition - ExpectedLanding).Magnitude * 0.1)
        )
        local Deadline = os.clock() + 2.5

        repeat
            local CurrentRoot = GetRoot()
            if CurrentRoot and CurrentRoot.Parent then
                local LandingDistance = (CurrentRoot.Position - ExpectedLanding).Magnitude
                local TravelledDistance = (CurrentRoot.Position - SourcePosition).Magnitude
                if LandingDistance <= ArrivalTolerance and TravelledDistance >= MinimumDisplacement then
                    return CurrentRoot, true, false
                end
            end

            if Token ~= MovementToken or State.Generation ~= Generation then
                return GetRoot() or Root, false, true
            end

            if os.clock() >= Deadline then
                break
            end
            task.wait(0.1)
        until false

        warn(string.format(
            "[BF Control] requestEntrance %s failed landing validation (direct %.1f, portal %.1f); using direct Tween",
            Route.Name,
            DirectDistance,
            RemainingDistance
        ))
        return GetRoot() or Root, false, false
    end

    local function MoveTo(Target, Speed, HoldAfter)
        if typeof(Target) == "Vector3" then
            Target = CFrame.new(Target)
        end

        if typeof(Target) ~= "CFrame" then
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
        local Distance = (Root.Position - Target.Position).Magnitude

        -- Compare direct travel with every entrance in this Sea, even when nearby.
        local RoutedRoot, _, WasCancelled = TryEntranceShortcut(Root, Target.Position, Token)
        if WasCancelled or Token ~= MovementToken or State.Generation ~= Generation then
            return false, "Cancelled"
        end

        Root = RoutedRoot or GetRoot() or Root
        if not Root or not Root.Parent then
            return false, "Character unavailable"
        end

        Distance = (Root.Position - Target.Position).Magnitude
        if Distance <= 0.05 then
            if HoldAfter == true then
                HoldPosition(Target)
            end
            return true
        end

        -- Disable hover while the scripted travel tween controls the root.
        -- The target is restored immediately when the tween completes.
        HoverTarget = nil
        ReleaseHover()

        Token = MovementToken
        local MoveSpeed = math.clamp(tonumber(Speed) or 180, 40, 350)
        local Duration = math.clamp(Distance / MoveSpeed, 0.08, 45)
        local Tween = TweenService:Create(
            Root,
            TweenInfo.new(Duration, Enum.EasingStyle.Linear),
            { CFrame = Target }
        )

        ActiveTween = Tween
        local PlaybackState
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

            if os.clock() - StartedAt > Duration + 3 then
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
            return false, "Cancelled"
        end

        local Completed = PlaybackState == Enum.PlaybackState.Completed
        if Completed and HoldAfter == true and Root.Parent then
            HoldPosition(Target)
        end

        return Completed
    end

    local RunService = Context.RunService or game:GetService("RunService")
    local HoverConnection = RunService.Heartbeat:Connect(function()
        if State.Generation ~= Generation or not HoverTarget then
            return
        end

        local Root = GetRoot()
        if not Root then
            return
        end

        -- Recreate the constraint if the character root changed or the instance was removed.
        EnsureHover(Root, HoverTarget)

        -- Keep the target enforced continuously instead of relying on the 0.2s farm loop.
        if HoverAlignPosition then
            HoverAlignPosition.Position = HoverTarget
        end

        local Velocity = Root.AssemblyLinearVelocity
        if math.abs(Velocity.Y) > 1 then
            Root.AssemblyLinearVelocity = Vector3.new(Velocity.X, 0, Velocity.Z)
        end
    end)

    local CharacterConnection = LocalPlayer.CharacterAdded:Connect(Stop)
    if type(Context.KeepUIConnection) == "function" then
        Context.KeepUIConnection(CharacterConnection)
        Context.KeepUIConnection(HoverConnection)
    else
        HoverConnection:Disconnect()
    end

    State.StopMovement = Stop

    return {
        MoveTo = MoveTo,
        Stop = Stop,
        HoldPosition = HoldPosition,
        HoldAltitude = HoldAltitude,
        ReleaseHover = ReleaseHover,
        GetRoot = GetRoot,
        IsMoving = IsMoving,
    }
end
