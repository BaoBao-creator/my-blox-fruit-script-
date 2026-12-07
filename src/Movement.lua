-- Blox Fruits | Character Movement and Stable Hover

return function(Context)
    local TweenService = Context.TweenService
    local LocalPlayer = Context.LocalPlayer
    local State = Context.State
    local Generation = Context.Generation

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

        local Distance = (Root.Position - Target.Position).Magnitude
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

        local Token = MovementToken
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
