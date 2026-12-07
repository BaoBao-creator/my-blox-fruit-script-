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

    -- User-verified Sea 1 routes use measured arrival positions.
    -- Other entries are community-referenced candidates and are accepted only
    -- when the character visibly arrives near the expected region.
    local EntranceRoutes = {
        [1] = {
            {
                Name = "Underwater City",
                Remote = Vector3.new(61163.8515625, 11.6800079, 1819.7840576),
                Expected = Vector3.new(61163.883, 5.372, 1819.778),
                TargetRadius = 2600,
                ArrivalRadius = 500,
            },
            {
                Name = "Skylands 2",
                Remote = Vector3.new(-4607.82275, 872.54248, -1667.55688),
                Expected = Vector3.new(-4607.82275, 872.54248, -1667.55688),
                TargetRadius = 2400,
                ArrivalRadius = 1800,
            },
            {
                Name = "Skylands 3",
                Remote = Vector3.new(-7894.6176757813, 5547.1416015625, -380.29119873047),
                Expected = Vector3.new(-7894.6176757813, 5547.1416015625, -380.29119873047),
                TargetRadius = 2400,
                ArrivalRadius = 1800,
            },
        },
        [2] = {
            {
                Name = "Cursed Ship",
                Remote = Vector3.new(923.40197753906, 125.05712890625, 32885.875),
                Expected = Vector3.new(923.40197753906, 125.05712890625, 32885.875),
                TargetRadius = 3000,
                ArrivalRadius = 1800,
            },
        },
        [3] = {
            {
                Name = "Castle on the Sea",
                Remote = Vector3.new(-5075.50927734375, 314.5155029296875, -3150.0224609375),
                Expected = Vector3.new(-5075.50927734375, 314.5155029296875, -3150.0224609375),
                TargetRadius = 3500,
                ArrivalRadius = 1800,
            },
            {
                Name = "Hydra Island",
                Remote = Vector3.new(5753.5478515625, 610.7880859375, -282.33172607421875),
                Expected = Vector3.new(5753.5478515625, 610.7880859375, -282.33172607421875),
                TargetRadius = 3500,
                ArrivalRadius = 1800,
            },
            {
                Name = "Mansion",
                Remote = Vector3.new(-12468.5380859375, 375.0094299316406, -7554.62548828125),
                Expected = Vector3.new(-12468.5380859375, 375.0094299316406, -7554.62548828125),
                TargetRadius = 3000,
                ArrivalRadius = 1800,
            },
        },
    }

    local WhirlpoolRemote = Vector3.new(3864.6879883, 6.7369995, -1926.2139893)
    local WhirlpoolLanding = Vector3.new(3864.688, 8.319, -1926.212)
    local UnderwaterCityLanding = Vector3.new(61163.883, 5.372, 1819.778)

    local UnderwaterRegionRadius = 2600
    local MainlandReachRadius = 20000
    local EntranceCooldown = 3
    local LastEntranceAt = -math.huge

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

    local function TryEntranceShortcut(Root, TargetPosition, Token)
        if not SeaId or not CommF or not CommF:IsA("RemoteFunction") then
            return Root, false, false
        end

        local SourcePosition = Root.Position
        local RouteName
        local RemotePosition
        local ExpectedLanding
        local ArrivalRadius = 1800

        -- Special reverse route: leave the Sea 1 Underwater City through Whirlpool.
        if SeaId == 1
            and (SourcePosition - UnderwaterCityLanding).Magnitude <= UnderwaterRegionRadius
            and (TargetPosition - UnderwaterCityLanding).Magnitude > UnderwaterRegionRadius
            and (TargetPosition - WhirlpoolLanding).Magnitude <= MainlandReachRadius then
            RouteName = "Whirlpool"
            RemotePosition = WhirlpoolRemote
            ExpectedLanding = WhirlpoolLanding
            ArrivalRadius = 500
        else
            -- A route is considered only when the requested destination is inside
            -- its known area and the character is still far enough away to benefit.
            local BestDistance = math.huge
            for _, Route in ipairs(EntranceRoutes[SeaId] or {}) do
                local TargetDistance = (TargetPosition - Route.Expected).Magnitude
                local SourceDistance = (SourcePosition - Route.Expected).Magnitude
                if TargetDistance <= Route.TargetRadius
                    and SourceDistance >= 5000
                    and TargetDistance < BestDistance then
                    RouteName = Route.Name
                    RemotePosition = Route.Remote
                    ExpectedLanding = Route.Expected
                    ArrivalRadius = Route.ArrivalRadius or ArrivalRadius
                    BestDistance = TargetDistance
                end
            end
        end

        if not RouteName or os.clock() - LastEntranceAt < EntranceCooldown then
            return Root, false, false
        end

        LastEntranceAt = os.clock()
        local Success, Result = pcall(function()
            return CommF:InvokeServer("requestEntrance", RemotePosition)
        end)

        if not Success then
            warn("[BF Control] requestEntrance " .. RouteName .. " failed: " .. tostring(Result))
            return GetRoot() or Root, false, false
        end

        -- The InvokeServer return is not proof of a successful teleport.
        -- Verify the root position before trusting the shortcut.
        local Deadline = os.clock() + 2.5
        repeat
            local CurrentRoot = GetRoot()
            if CurrentRoot and CurrentRoot.Parent then
                local LandingDistance = (CurrentRoot.Position - ExpectedLanding).Magnitude
                local TravelledDistance = (CurrentRoot.Position - SourcePosition).Magnitude
                if LandingDistance <= ArrivalRadius and TravelledDistance >= 2500 then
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

        warn("[BF Control] requestEntrance " .. RouteName .. " did not reach its expected landing; using direct Tween")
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
        if Distance <= 4 then
            if HoldAfter == true then
                HoldPosition(Target)
            end
            return true
        end

        -- Use a verified Sea 1 entrance only when it clearly shortens this route.
        -- If the remote does not move the player to the expected area, continue normally.
        local RoutedRoot, _, WasCancelled = TryEntranceShortcut(Root, Target.Position, Token)
        if WasCancelled or Token ~= MovementToken or State.Generation ~= Generation then
            return false, "Cancelled"
        end

        Root = RoutedRoot or GetRoot() or Root
        if not Root or not Root.Parent then
            return false, "Character unavailable"
        end

        Distance = (Root.Position - Target.Position).Magnitude
        if Distance <= 4 then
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
