-- Blox Fruits | Shared Character Movement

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

    local function Stop()
        MovementToken = MovementToken + 1

        if ActiveTween then
            pcall(function()
                ActiveTween:Cancel()
            end)
        end

        ActiveTween = nil
        ReleaseHover()
    end

    local function HoldPosition(Target)
        local Position = nil
        if typeof(Target) == "CFrame" then
            Position = Target.Position
        elseif typeof(Target) == "Vector3" then
            Position = Target
        end

        local Root = GetRoot()
        if not Position or not Root or State.Generation ~= Generation then
            return false
        end

        if HoverRoot ~= Root or not HoverAlignPosition or not HoverAttachment then
            ReleaseHover()
            HoverAttachment = Instance.new("Attachment")
            HoverAttachment.Name = "BFAutoFarmHoverAttachment"
            HoverAttachment.Parent = Root

            HoverAlignPosition = Instance.new("AlignPosition")
            HoverAlignPosition.Name = "BFAutoFarmHover"
            HoverAlignPosition.Mode = Enum.PositionAlignmentMode.OneAttachment
            HoverAlignPosition.Attachment0 = HoverAttachment
            HoverAlignPosition.ApplyAtCenterOfMass = true
            HoverAlignPosition.MaxForce = 1000000
            HoverAlignPosition.MaxVelocity = 150
            HoverAlignPosition.Responsiveness = 35
            HoverAlignPosition.RigidityEnabled = false
            HoverAlignPosition.Position = Position
            HoverAlignPosition.Parent = Root

            HoverRoot = Root
            Root.AssemblyLinearVelocity = Vector3.zero
        else
            HoverAlignPosition.Position = Position
        end

        return true
    end

    local function IsMoving()
        return ActiveTween ~= nil
    end

    local function MoveTo(Target, Speed)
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

        Stop()
        local Token = MovementToken
        local Distance = (Root.Position - Target.Position).Magnitude
        if Distance <= 4 then
            return true
        end

        local MoveSpeed = math.clamp(tonumber(Speed) or 250, 40, 350)
        local Duration = math.clamp(Distance / MoveSpeed, 0.08, 45)
        local Tween = TweenService:Create(
            Root,
            TweenInfo.new(Duration, Enum.EasingStyle.Linear),
            { CFrame = Target }
        )

        ActiveTween = Tween
        local PlaybackState = nil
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

        return PlaybackState == Enum.PlaybackState.Completed
    end

    local CharacterConnection = LocalPlayer.CharacterAdded:Connect(Stop)
    if type(Context.KeepUIConnection) == "function" then
        Context.KeepUIConnection(CharacterConnection)
    end

    State.StopMovement = Stop

    return {
        MoveTo = MoveTo,
        Stop = Stop,
        HoldPosition = HoldPosition,
        ReleaseHover = ReleaseHover,
        GetRoot = GetRoot,
        IsMoving = IsMoving,
    }
end
