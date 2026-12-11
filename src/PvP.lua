-- Blox Fruits | PvP Soru Player
-- Blocks native Soru Remote calls while enabled; R sends one custom request through a guarded bypass.

return function(Context)
    local Players = game:GetService("Players")
    local GuiService = game:GetService("GuiService")
    local RunService = game:GetService("RunService")

    local LocalPlayer = Context.LocalPlayer or Players.LocalPlayer
    local UserInputService = Context.UserInputService or game:GetService("UserInputService")
    local ReplicatedStorage = Context.ReplicatedStorage or game:GetService("ReplicatedStorage")
    local Workspace = Context.Workspace or workspace
    local State = Context.State
    local Generation = Context.Generation
    local Env = Context.Env or _G

    local UI = Context.UI
    local Create = UI.Create
    local AddCorner = UI.AddCorner
    local AddStroke = UI.AddStroke
    local Colors = UI.Colors
    local Page = UI.PvPPage

    local MAX_SORU_DISTANCE = 200
    local DEFAULT_FOV_RADIUS = 120
    local MIN_FOV_RADIUS = 30
    local MAX_FOV_RADIUS = 300

    local Remotes = ReplicatedStorage:WaitForChild("Remotes")
    local CommE = Remotes:WaitForChild("CommE")

    local Enabled = false
    local FovRadius = DEFAULT_FOV_RADIUS
    local RenderConnection = nil
    local Stopped = false

    local ToggleCard = Create("Frame", {
        Name = "SoruPlayerCard",
        Position = UDim2.fromOffset(12, 12),
        Size = UDim2.new(1, -24, 0, 72),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    AddCorner(ToggleCard, 6)
    AddStroke(ToggleCard, Colors.Border, 0.35)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 8),
        Size = UDim2.new(1, -104, 0, 20),
        BackgroundTransparency = 1,
        Text = "Soru Player",
        TextColor3 = Colors.Text,
        TextSize = 12,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, ToggleCard)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 33),
        Size = UDim2.new(1, -104, 0, 25),
        BackgroundTransparency = 1,
        Text = "R selects a visible player; otherwise targets a Part within 200 studs",
        TextColor3 = Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, ToggleCard)

    local ToggleButton = Create("TextButton", {
        Name = "SoruPlayerToggle",
        Position = UDim2.new(1, -72, 0.5, -14),
        Size = UDim2.fromOffset(60, 28),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "OFF",
        TextColor3 = Colors.Muted,
        TextSize = 11,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, ToggleCard)
    AddCorner(ToggleButton, 5)

    local FovCard = Create("Frame", {
        Name = "SoruFovCard",
        Position = UDim2.fromOffset(12, 96),
        Size = UDim2.new(1, -24, 0, 64),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    AddCorner(FovCard, 6)
    AddStroke(FovCard, Colors.Border, 0.35)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 8),
        Size = UDim2.new(1, -100, 0, 20),
        BackgroundTransparency = 1,
        Text = "Target FOV",
        TextColor3 = Colors.Text,
        TextSize = 12,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, FovCard)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 33),
        Size = UDim2.new(1, -100, 0, 17),
        BackgroundTransparency = 1,
        Text = "Cursor radius in pixels (30–300)",
        TextColor3 = Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, FovCard)

    local FovInput = Create("TextBox", {
        Name = "SoruFovRadius",
        Position = UDim2.new(1, -78, 0.5, -15),
        Size = UDim2.fromOffset(64, 30),
        BackgroundColor3 = Colors.Background,
        BorderSizePixel = 0,
        Text = tostring(FovRadius),
        PlaceholderText = tostring(DEFAULT_FOV_RADIUS),
        ClearTextOnFocus = false,
        TextColor3 = Colors.Text,
        PlaceholderColor3 = Colors.Muted,
        TextSize = 11,
        Font = Enum.Font.GothamSemibold,
    }, FovCard)
    AddCorner(FovInput, 5)
    AddStroke(FovInput, Colors.Border, 0.2)

    local StatusCard = Create("Frame", {
        Name = "SoruStatusCard",
        Position = UDim2.fromOffset(12, 176),
        Size = UDim2.new(1, -24, 0, 76),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    AddCorner(StatusCard, 6)
    AddStroke(StatusCard, Colors.Border, 0.35)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 8),
        Size = UDim2.new(1, -24, 0, 18),
        BackgroundTransparency = 1,
        Text = "Soru status",
        TextColor3 = Colors.Text,
        TextSize = 11,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, StatusCard)

    local StatusLabel = Create("TextLabel", {
        Name = "SoruStatus",
        Position = UDim2.fromOffset(12, 29),
        Size = UDim2.new(1, -24, 0, 38),
        BackgroundTransparency = 1,
        Text = "OFF — native Soru and the game's original validation remain active.",
        TextColor3 = Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, StatusCard)

    local InfoCard = Create("Frame", {
        Name = "SoruInfoCard",
        Position = UDim2.fromOffset(12, 264),
        Size = UDim2.new(1, -24, 0, 66),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    AddCorner(InfoCard, 6)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 8),
        Size = UDim2.new(1, -24, 1, -16),
        BackgroundTransparency = 1,
        Text = "When ON, native Soru Remote calls are blocked. Press R to select the closest visible player in the cursor FOV (within 200 studs); if none is found, the cursor ray targets a Part / surface within 200 studs.",
        TextColor3 = Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, InfoCard)

    -- The circle is a visual guide only; target selection uses the same cursor-centered radius.
    local FovCircle = Create("Frame", {
        Name = "BFPvPSoruFov",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.fromOffset(FovRadius * 2, FovRadius * 2),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Active = false,
        Visible = false,
        ZIndex = 1000,
    }, UI.ScreenGui)
    Create("UICorner", {
        CornerRadius = UDim.new(1, 0),
    }, FovCircle)
    Create("UIStroke", {
        Color = Colors.Muted,
        Transparency = 0.2,
        Thickness = 1,
    }, FovCircle)

    local function SetStatus(Message)
        if StatusLabel and StatusLabel.Parent then
            StatusLabel.Text = tostring(Message)
        end
    end

    local function RefreshToggle()
        ToggleButton.Text = Enabled and "ON" or "OFF"
        ToggleButton.TextColor3 = Enabled and Colors.Text or Colors.Muted
        ToggleButton.BackgroundColor3 = Enabled
            and Color3.fromRGB(70, 73, 80)
            or Colors.PanelHover
        FovCircle.Visible = Enabled
    end

    local RandomGenerator = Random.new()
    local LastRInputAt = 0
    local InputConnection = nil

    local function HasLineOfSight(Camera, TargetPart, TargetCharacter)
        local LocalCharacter = LocalPlayer.Character
        local Params = RaycastParams.new()
        Params.FilterType = Enum.RaycastFilterType.Exclude
        Params.FilterDescendantsInstances = LocalCharacter and { LocalCharacter } or {}
        Params.IgnoreWater = true

        local Origin = Camera.CFrame.Position
        local Direction = TargetPart.Position - Origin
        local Result = Workspace:Raycast(Origin, Direction, Params)
        return Result == nil or Result.Instance:IsDescendantOf(TargetCharacter)
    end

    local function FindPlayerTarget(SourcePosition)
        local Camera = Workspace.CurrentCamera
        local LocalCharacter = LocalPlayer.Character
        if not Camera or not LocalCharacter or not SourcePosition then
            return nil
        end

        local MouseLocation = UserInputService:GetMouseLocation()
        local TopLeftInset = GuiService:GetGuiInset()
        local MouseViewport = MouseLocation - TopLeftInset

        local BestPlayer = nil
        local BestRoot = nil
        local BestPart = nil
        local BestScreenDistance = FovRadius

        for _, Player in ipairs(Players:GetPlayers()) do
            if Player ~= LocalPlayer then
                local Character = Player.Character
                local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
                local Root = Character and Character:FindFirstChild("HumanoidRootPart")

                if Character and Humanoid and Humanoid.Health > 0 and Root then
                    local WorldDistance = (Root.Position - SourcePosition).Magnitude
                    if WorldDistance <= MAX_SORU_DISTANCE then
                        local CandidateParts = {}
                        for _, PartName in ipairs({ "Head", "UpperTorso", "Torso" }) do
                            local Part = Character:FindFirstChild(PartName)
                            if Part and Part:IsA("BasePart") then
                                table.insert(CandidateParts, Part)
                            end
                        end
                        table.insert(CandidateParts, Root)

                        local PlayerBestPart = nil
                        local PlayerBestScreenDistance = FovRadius + 0.001

                        for _, Part in ipairs(CandidateParts) do
                            local ScreenPosition, OnScreen = Camera:WorldToViewportPoint(Part.Position)
                            if OnScreen and ScreenPosition.Z > 0 then
                                local Delta = Vector2.new(ScreenPosition.X, ScreenPosition.Y) - MouseViewport
                                local ScreenDistance = Delta.Magnitude

                                if ScreenDistance <= PlayerBestScreenDistance then
                                    PlayerBestPart = Part
                                    PlayerBestScreenDistance = ScreenDistance
                                end
                            end
                        end

                        if PlayerBestPart
                            and PlayerBestScreenDistance < BestScreenDistance
                            and HasLineOfSight(Camera, PlayerBestPart, Character) then
                            BestPlayer = Player
                            BestRoot = Root
                            BestPart = PlayerBestPart
                            BestScreenDistance = PlayerBestScreenDistance
                        end
                    end
                end
            end
        end

        if BestPlayer and BestRoot and BestPart then
            local WorldDistance = (BestRoot.Position - SourcePosition).Magnitude
            return BestRoot.Position, BestPlayer.Name, WorldDistance, BestScreenDistance
        end

        return nil
    end

    local function FindMousePartTarget(Root)
        local Camera = Workspace.CurrentCamera
        if not Camera or not Root then
            return nil
        end

        -- GetMouseLocation includes the top-left inset; ScreenPointToRay expects screen coordinates.
        local MouseLocation = UserInputService:GetMouseLocation()
        local MouseRay = Camera:ScreenPointToRay(MouseLocation.X, MouseLocation.Y)

        local Params = RaycastParams.new()
        Params.FilterType = Enum.RaycastFilterType.Exclude
        Params.FilterDescendantsInstances = LocalPlayer.Character and { LocalPlayer.Character } or {}
        Params.IgnoreWater = false

        local Result = Workspace:Raycast(
            MouseRay.Origin,
            MouseRay.Direction * 1500,
            Params
        )

        if not Result then
            return nil
        end

        local Distance = (Result.Position - Root.Position).Magnitude
        if Distance > MAX_SORU_DISTANCE then
            return nil
        end

        return Result.Position, Result.Instance.Name, Distance
    end

    local function GetSoruDestination(Root)
        if not Root then
            return nil, "Your character has no HumanoidRootPart."
        end

        local Position, TargetName, Distance, ScreenDistance =
            FindPlayerTarget(Root.Position)

        if Position then
            return Position, string.format(
                "Player: %s | %.1f studs | %.0f px from cursor",
                TargetName,
                Distance,
                ScreenDistance
            )
        end

        Position, TargetName, Distance = FindMousePartTarget(Root)
        if Position then
            return Position, string.format(
                "Part/surface: %s | %.1f studs",
                TargetName,
                Distance
            )
        end

        return nil, "No player in FOV and no Part/surface hit within 200 studs."
    end

    -- Retire the previous rewrite-only dispatcher. Its already-installed hook now passes through.
    local LegacyHookState = Env.__BF_PVP_SORU_HOOK
    if type(LegacyHookState) == "table" then
        LegacyHookState.enabled = false
        LegacyHookState.handler = nil
    end

    -- Keep one mutable dispatcher in the executor environment across reloads.
    local HookState = Env.__BF_PVP_SORU_HOOK_V2
    if type(HookState) ~= "table" then
        HookState = {
            installed = false,
            enabled = false,
            remote = nil,
            bypassDepth = 0,
            blockedCount = 0,
            error = nil,
        }
        Env.__BF_PVP_SORU_HOOK_V2 = HookState
    end

    HookState.remote = CommE
    HookState.enabled = false
    HookState.bypassDepth = 0

    local function InstallHook()
        if HookState.installed then
            return true
        end

        if type(hookmetamethod) ~= "function"
            or type(getnamecallmethod) ~= "function"
            or type(newcclosure) ~= "function" then
            HookState.error = "Executor support missing: hookmetamethod / getnamecallmethod / newcclosure."
            return false
        end

        local OldNamecall
        local Success, ErrorMessage = pcall(function()
            OldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(Self, ...)
                local Method = getnamecallmethod()

                if HookState.enabled
                    and Method == "FireServer"
                    and Self == HookState.remote
                    and (HookState.bypassDepth or 0) <= 0 then
                    local Arguments = table.pack(...)
                    if Arguments[1] == "Soru" then
                        HookState.blockedCount = (HookState.blockedCount or 0) + 1
                        return nil
                    end
                end

                return OldNamecall(Self, ...)
            end))
        end)

        if Success then
            HookState.installed = true
            HookState.error = nil
            return true
        end

        HookState.error = tostring(ErrorMessage)
        return false
    end

    local function SendSoru(DestinationPosition)
        local Character = LocalPlayer.Character
        local Root = Character and Character:FindFirstChild("HumanoidRootPart")
        if not Root then
            return false, "Your character has no HumanoidRootPart."
        end

        local SourceCFrame = Root.CFrame
        local DestinationCFrame =
            CFrame.new(DestinationPosition) * SourceCFrame.Rotation

        -- The observed fifth argument is a changing nine-digit value; generate a fresh request token.
        local RequestToken = RandomGenerator:NextInteger(1, 1000000000)
        local RequestTimestamp = tick()

        -- The hook suppresses all other Soru calls while enabled. This scoped bypass permits only this send.
        HookState.bypassDepth = (HookState.bypassDepth or 0) + 1
        local Success, ErrorMessage = pcall(function()
            CommE:FireServer(
                "Soru",
                SourceCFrame,
                DestinationCFrame,
                RequestTimestamp,
                RequestToken
            )
        end)
        HookState.bypassDepth = math.max(0, (HookState.bypassDepth or 1) - 1)

        if not Success then
            return false, tostring(ErrorMessage)
        end

        return true
    end

    local function StopPvp()
        if Stopped then
            return
        end

        Stopped = true
        Enabled = false
        HookState.enabled = false
        HookState.bypassDepth = 0

        if InputConnection then
            InputConnection:Disconnect()
            InputConnection = nil
        end
        if RenderConnection then
            RenderConnection:Disconnect()
            RenderConnection = nil
        end

        if FovCircle then
            FovCircle.Visible = false
            FovCircle:Destroy()
        end
    end

    State.StopPvp = StopPvp

    local function SetEnabled(Value)
        if Stopped then
            return
        end

        if Value then
            if not InstallHook() then
                Enabled = false
                HookState.enabled = false
                RefreshToggle()
                SetStatus(HookState.error or "Could not install Soru interception.")
                return
            end

            HookState.remote = CommE
            Enabled = true
            HookState.enabled = true
            SetStatus("ON — native Soru calls are blocked. Press R to select a target and send one Soru request.")
        else
            Enabled = false
            HookState.enabled = false
            SetStatus("OFF — native game Soru is restored.")
        end

        RefreshToggle()
    end

    InputConnection = UserInputService.InputBegan:Connect(function(Input)
        if not Enabled or Stopped or State.Generation ~= Generation then
            return
        end

        if Input.UserInputType ~= Enum.UserInputType.Keyboard
            or Input.KeyCode ~= Enum.KeyCode.R
            or UserInputService:GetFocusedTextBox() then
            return
        end

        local Now = os.clock()
        if Now - LastRInputAt < 0.18 then
            return
        end
        LastRInputAt = Now

        local Character = LocalPlayer.Character
        local Root = Character and Character:FindFirstChild("HumanoidRootPart")
        local DestinationPosition, Description = GetSoruDestination(Root)

        if not DestinationPosition then
            SetStatus(Description)
            return
        end

        local Success, ErrorMessage = SendSoru(DestinationPosition)
        if Success then
            SetStatus("Soru sent | " .. Description)
        else
            SetStatus("Soru request failed: " .. tostring(ErrorMessage))
        end
    end)

    InstallHook()

    local function StopPvp()
        if Stopped then
            return
        end

        Stopped = true
        Enabled = false
        HookState.enabled = false
        HookState.bypassDepth = 0

        if RenderConnection then
            RenderConnection:Disconnect()
            RenderConnection = nil
        end

        if FovCircle then
            FovCircle.Visible = false
            FovCircle:Destroy()
        end
    end

    State.StopPvp = StopPvp

    local function SetEnabled(Value)
        if Stopped then
            return
        end

        if Value then
            if not InstallHook() then
                Enabled = false
                HookState.enabled = false
                RefreshToggle()
                SetStatus(HookState.error or "Could not install Soru interception.")
                return
            end

            HookState.remote = CommE
            Enabled = true
            HookState.enabled = true
            SetStatus("ON — native Soru calls are blocked. Press R to send one custom Soru request.")
        else
            Enabled = false
            HookState.enabled = false
            SetStatus("OFF — native game Soru is restored.")
        end

        RefreshToggle()
    end

    local ToggleConnection = ToggleButton.MouseButton1Click:Connect(function()
        SetEnabled(not Enabled)
    end)

    local FovConnection = FovInput.FocusLost:Connect(function()
        local Value = tonumber(FovInput.Text)
        if not Value then
            FovInput.Text = tostring(FovRadius)
            return
        end

        FovRadius = math.clamp(math.floor(Value + 0.5), MIN_FOV_RADIUS, MAX_FOV_RADIUS)
        FovInput.Text = tostring(FovRadius)
        FovCircle.Size = UDim2.fromOffset(FovRadius * 2, FovRadius * 2)

        if Enabled then
            SetStatus("FOV updated to " .. tostring(FovRadius) .. " px. Press R to use Soru Player.")
        end
    end)

    RenderConnection = RunService.RenderStepped:Connect(function()
        if State.Generation ~= Generation or not UI.ScreenGui.Parent then
            StopPvp()
            return
        end

        if Enabled and FovCircle and FovCircle.Parent then
            local MouseLocation = UserInputService:GetMouseLocation()
            FovCircle.Position = UDim2.fromOffset(MouseLocation.X, MouseLocation.Y)
        end
    end)

    if type(Context.KeepUIConnection) == "function" then
        Context.KeepUIConnection(ToggleConnection)
        Context.KeepUIConnection(FovConnection)
        Context.KeepUIConnection(RenderConnection)
        Context.KeepUIConnection(InputConnection)
    end

    RefreshToggle()

    if not HookState.installed then
        SetStatus(HookState.error or "Soru hook unavailable. Native Soru blocking is disabled.")
    end
end
