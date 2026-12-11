-- Blox Fruits | Miscellaneous features

return function(Context)
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")

    local LocalPlayer = Context.LocalPlayer or Players.LocalPlayer
    local Workspace = Context.Workspace or workspace
    local Config = Context.Config
    local State = Context.State
    local Generation = Context.Generation
    local SaveSettings = Context.SaveSettings
    local UI = Context.UI

    local Create = UI.Create
    local AddCorner = UI.AddCorner
    local Colors = UI.Colors
    local Page = UI.MiscPage

    local function CreateToggleCard(Y, Title, Description, InitialValue)
        local Card = Create("Frame", {
            Position = UDim2.fromOffset(12, Y),
            Size = UDim2.new(1, -24, 0, 62),
            BackgroundColor3 = Colors.Panel,
            BorderSizePixel = 0,
        }, Page)
        AddCorner(Card, 6)

        Create("TextLabel", {
            Position = UDim2.fromOffset(12, 7),
            Size = UDim2.new(1, -100, 0, 20),
            BackgroundTransparency = 1,
            Text = Title,
            TextColor3 = Colors.Text,
            TextSize = 12,
            Font = Enum.Font.GothamSemibold,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, Card)

        Create("TextLabel", {
            Position = UDim2.fromOffset(12, 31),
            Size = UDim2.new(1, -100, 0, 17),
            BackgroundTransparency = 1,
            Text = Description,
            TextColor3 = Colors.Muted,
            TextSize = 9,
            Font = Enum.Font.Gotham,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, Card)

        local ToggleButton = Create("TextButton", {
            Position = UDim2.new(1, -72, 0.5, -14),
            Size = UDim2.fromOffset(60, 28),
            BackgroundColor3 = Colors.PanelHover,
            BorderSizePixel = 0,
            Text = InitialValue and "ON" or "OFF",
            TextColor3 = InitialValue and Colors.Text or Colors.Muted,
            TextSize = 11,
            Font = Enum.Font.GothamSemibold,
            AutoButtonColor = true,
        }, Card)
        AddCorner(ToggleButton, 5)

        return ToggleButton
    end

    local function RefreshToggle(Button, Enabled)
        Button.Text = Enabled and "ON" or "OFF"
        Button.TextColor3 = Enabled and Colors.Text or Colors.Muted
        Button.BackgroundColor3 = Enabled
            and Color3.fromRGB(70, 73, 80)
            or Colors.PanelHover
    end

    local WaterPlatformActive = false

    local function RefreshNoclipToggle(Button)
        local ManualEnabled = Config.NoclipEnabled == true
        local FarmForced = Config.AutoFarmEnabled == true
        local IsActive = ManualEnabled or FarmForced
        local SuspendedForWater = WaterPlatformActive and IsActive

        Button.Text = SuspendedForWater and "PAUSED"
            or (ManualEnabled and "ON" or (FarmForced and "AUTO" or "OFF"))
        Button.TextColor3 = IsActive and Colors.Text or Colors.Muted
        Button.BackgroundColor3 = IsActive
            and Color3.fromRGB(70, 73, 80)
            or Colors.PanelHover
    end

    local HakiButton = CreateToggleCard(
        312,
        "Auto Armament Haki",
        "Keep Buso active automatically",
        Config.AutoHakiEnabled == true
    )

    local WaterButton = CreateToggleCard(
        384,
        "Walk on Water",
        "100x100 invisible platform follows at Y=5",
        Config.WalkOnWaterEnabled == true
    )

    local NoclipButton = CreateToggleCard(
        456,
        "Noclip",
        "Always ON while Auto Farm Level is running",
        Config.NoclipEnabled == true
    )
    RefreshNoclipToggle(NoclipButton)

    local PLATFORM_NAME = "BF_WaterWalkPlatform"
    local PLATFORM_Y = 5
    local PLATFORM_SIZE = Vector3.new(100, 1, 100)
    local PLATFORM_ROOT_OFFSET = 3

    local Platform = nil
    local PlatformCharacter = nil
    local HumanoidDiedConnection = nil
    local CharacterAddedConnection = nil
    local CharacterRemovingConnection = nil

    for _, ExistingPlatform in ipairs(Workspace:GetChildren()) do
        if ExistingPlatform.Name == PLATFORM_NAME then
            pcall(function()
                ExistingPlatform:Destroy()
            end)
        end
    end

    local function DestroyPlatform()
        if HumanoidDiedConnection then
            HumanoidDiedConnection:Disconnect()
            HumanoidDiedConnection = nil
        end

        if Platform then
            pcall(function()
                Platform:Destroy()
            end)
        end

        Platform = nil
        PlatformCharacter = nil
        WaterPlatformActive = false
        RefreshNoclipToggle(NoclipButton)
    end

    local function GetSurfaceBelow(Character, Root)
        local Params = RaycastParams.new()
        Params.FilterType = Enum.RaycastFilterType.Exclude
        Params.IgnoreWater = false

        local Exclusions = { Character }
        if Platform then
            Exclusions[#Exclusions + 1] = Platform
        end
        Params.FilterDescendantsInstances = Exclusions

        local Success, Result = pcall(function()
            return Workspace:Raycast(
                Root.Position + Vector3.new(0, 6, 0),
                Vector3.new(0, -48, 0),
                Params
            )
        end)

        return Success and Result or nil
    end

    local function CreatePlatform(Character, Root, Humanoid)
        DestroyPlatform()

        Platform = Instance.new("Part")
        Platform.Name = PLATFORM_NAME
        Platform.Size = PLATFORM_SIZE
        Platform.Anchored = true
        Platform.CanCollide = true
        Platform.CanTouch = false
        Platform.CanQuery = false
        Platform.CastShadow = false
        Platform.Transparency = 1
        Platform.Material = Enum.Material.SmoothPlastic
        Platform.Position = Vector3.new(Root.Position.X, PLATFORM_Y, Root.Position.Z)
        Platform.Parent = Workspace
        PlatformCharacter = Character
        WaterPlatformActive = true
        RefreshNoclipToggle(NoclipButton)

        HumanoidDiedConnection = Humanoid.Died:Connect(function()
            if PlatformCharacter == Character then
                DestroyPlatform()
            end
        end)

        -- Lift only once when creating the platform. Repeated CFrame corrections
        -- fight the Humanoid swimming controller and cause visible vertical jitter.
        local RootToFeet = Humanoid.HipHeight + (Root.Size.Y * 0.5)
        local StandingRootY = PLATFORM_Y + (PLATFORM_SIZE.Y * 0.5) + RootToFeet
        if Root.Position.Y < StandingRootY then
            Root.CFrame = Root.CFrame + Vector3.new(0, StandingRootY - Root.Position.Y, 0)

            local Velocity = Root.AssemblyLinearVelocity
            if Velocity.Y < 0 then
                Root.AssemblyLinearVelocity = Vector3.new(Velocity.X, 0, Velocity.Z)
            end
        end

        pcall(function()
            Humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
        end)
    end

    local NoclipParts = setmetatable({}, { __mode = "k" })
    local NoclipCharacter = nil
    local NoclipDescendantConnection = nil
    local NoclipActive = false
    local NoclipConnection = nil

    local function TrackNoclipPart(Part)
        if not Part:IsA("BasePart") then
            return
        end

        if NoclipParts[Part] == nil then
            NoclipParts[Part] = Part.CanCollide
        end

        if Part.CanCollide then
            Part.CanCollide = false
        end
    end

    local function RestoreNoclip()
        if NoclipDescendantConnection then
            NoclipDescendantConnection:Disconnect()
            NoclipDescendantConnection = nil
        end

        for Part, OriginalCanCollide in pairs(NoclipParts) do
            if Part and Part.Parent then
                pcall(function()
                    Part.CanCollide = OriginalCanCollide
                end)
            end
        end

        NoclipParts = setmetatable({}, { __mode = "k" })
        NoclipCharacter = nil
        NoclipActive = false
    end

    local function ActivateNoclip(Character)
        if NoclipActive and NoclipCharacter == Character then
            return
        end

        RestoreNoclip()
        NoclipCharacter = Character
        NoclipActive = true

        for _, Descendant in ipairs(Character:GetDescendants()) do
            TrackNoclipPart(Descendant)
        end

        NoclipDescendantConnection = Character.DescendantAdded:Connect(TrackNoclipPart)
    end

    local function StopNoclip()
        RestoreNoclip()
        if NoclipConnection then
            NoclipConnection:Disconnect()
            NoclipConnection = nil
        end
    end

    State.StopNoclip = StopNoclip

    WaterConnection = RunService.Heartbeat:Connect(function()
        if State.Generation ~= Generation or not UI.ScreenGui.Parent then
            DestroyPlatform()
            if WaterConnection then
                WaterConnection:Disconnect()
            end
            return
        end

        if not Config.WalkOnWaterEnabled or Config.AutoFarmEnabled then
            DestroyPlatform()
            return
        end

        local Character = LocalPlayer.Character
        local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
        local Root = Character and Character:FindFirstChild("HumanoidRootPart")

        if not Character or not Humanoid or not Root or Humanoid.Health <= 0 then
            DestroyPlatform()
            return
        end

        if PlatformCharacter ~= Character then
            DestroyPlatform()
        end

        local IsSwimming = Humanoid:GetState() == Enum.HumanoidStateType.Swimming
        local Surface = GetSurfaceBelow(Character, Root)
        local IsWaterBelow = Surface and Surface.Material == Enum.Material.Water

        -- Create immediately on the first swimming frame; the platform is above sea level.
        if not Platform and IsSwimming then
            CreatePlatform(Character, Root, Humanoid)
        end

        if Platform then
            if IsSwimming or IsWaterBelow or Surface == nil then
                -- Move only the platform. The character is no longer teleported every frame;
                -- normal collision physics keeps it standing on the platform.
                Platform.Position = Vector3.new(Root.Position.X, PLATFORM_Y, Root.Position.Z)
            else
                DestroyPlatform()
            end
        end
    end)

    CharacterAddedConnection = LocalPlayer.CharacterAdded:Connect(function()
        DestroyPlatform()
    end)

    CharacterRemovingConnection = LocalPlayer.CharacterRemoving:Connect(function(Character)
        if PlatformCharacter == Character then
            DestroyPlatform()
        end
    end)

    local function ToggleAutoHaki()
        Config.AutoHakiEnabled = not Config.AutoHakiEnabled
        RefreshToggle(HakiButton, Config.AutoHakiEnabled)
        if type(SaveSettings) == "function" then
            SaveSettings()
        end
    end

    local function ToggleWalkOnWater()
        Config.WalkOnWaterEnabled = not Config.WalkOnWaterEnabled
        RefreshToggle(WaterButton, Config.WalkOnWaterEnabled)
        if not Config.WalkOnWaterEnabled then
            DestroyPlatform()
        end
        if type(SaveSettings) == "function" then
            SaveSettings()
        end
    end

    local function ToggleNoclip()
        Config.NoclipEnabled = not Config.NoclipEnabled
        RefreshNoclipToggle(NoclipButton)
        if type(SaveSettings) == "function" then
            SaveSettings()
        end
    end

    local LastAutoFarmState = Config.AutoFarmEnabled == true
    NoclipConnection = RunService.Stepped:Connect(function()
        if State.Generation ~= Generation or not UI.ScreenGui.Parent then
            StopNoclip()
            return
        end

        local Character = LocalPlayer.Character
        local AutoFarmEnabled = Config.AutoFarmEnabled == true
        if AutoFarmEnabled ~= LastAutoFarmState then
            LastAutoFarmState = AutoFarmEnabled
            RefreshNoclipToggle(NoclipButton)
        end

        -- Walk on Water requires normal character collision against its local platform.
        -- Suspend manual/AutoFarm Noclip while the platform exists, then restore it after cleanup.
        local ShouldEnable = (Config.NoclipEnabled == true or AutoFarmEnabled)
            and not WaterPlatformActive
        if NoclipActive and (NoclipCharacter ~= Character or not ShouldEnable) then
            RestoreNoclip()
        end

        if ShouldEnable and Character then
            if not NoclipActive then
                ActivateNoclip(Character)
            end
        elseif NoclipActive then
            RestoreNoclip()
        end

        if NoclipActive then
            -- Reassert before physics; DescendantAdded covers new accessory/tool parts.
            for Part in pairs(NoclipParts) do
                if Part and Part.Parent and Part.CanCollide then
                    Part.CanCollide = false
                end
            end
        end
    end)

    local HakiConnection = HakiButton.MouseButton1Click:Connect(ToggleAutoHaki)
    local WaterToggleConnection = WaterButton.MouseButton1Click:Connect(ToggleWalkOnWater)
    local NoclipToggleConnection = NoclipButton.MouseButton1Click:Connect(ToggleNoclip)

    local ReloadCard = Create("Frame", {
        Position = UDim2.fromOffset(12, 528),
        Size = UDim2.new(1, -24, 0, 62),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    AddCorner(ReloadCard, 6)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 7),
        Size = UDim2.new(1, -100, 0, 20),
        BackgroundTransparency = 1,
        Text = "Reload Script",
        TextColor3 = Colors.Text,
        TextSize = 12,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, ReloadCard)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 31),
        Size = UDim2.new(1, -100, 0, 17),
        BackgroundTransparency = 1,
        Text = "Load latest GitHub build in this server",
        TextColor3 = Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, ReloadCard)

    local ReloadButton = Create("TextButton", {
        Position = UDim2.new(1, -82, 0.5, -14),
        Size = UDim2.fromOffset(70, 28),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "RELOAD",
        TextColor3 = Colors.Text,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, ReloadCard)
    AddCorner(ReloadButton, 5)

    local function StopMisc()
        DestroyPlatform()
        StopNoclip()
        if WaterConnection then
            WaterConnection:Disconnect()
            WaterConnection = nil
        end
        if CharacterAddedConnection then
            CharacterAddedConnection:Disconnect()
            CharacterAddedConnection = nil
        end
        if CharacterRemovingConnection then
            CharacterRemovingConnection:Disconnect()
            CharacterRemovingConnection = nil
        end
    end

    State.StopMisc = StopMisc

    local ReloadConnection = ReloadButton.MouseButton1Click:Connect(function()
        if type(Context.ReloadScript) ~= "function" then
            warn("[BF Control] Reload unavailable: loader callback is missing.")
            return
        end

        ReloadButton.Text = "LOADING"
        ReloadButton.Active = false

        local Started = Context.ReloadScript(function(Success)
            if not Success and ReloadButton.Parent then
                ReloadButton.Text = "RETRY"
                ReloadButton.Active = true
            end
        end)
        if not Started and ReloadButton.Parent then
            ReloadButton.Text = "BUSY"
            ReloadButton.Active = true
        end
    end)

    if type(Context.KeepUIConnection) == "function" then
        Context.KeepUIConnection(WaterConnection)
        Context.KeepUIConnection(CharacterAddedConnection)
        Context.KeepUIConnection(CharacterRemovingConnection)
        Context.KeepUIConnection(NoclipConnection)
        Context.KeepUIConnection(HakiConnection)
        Context.KeepUIConnection(WaterToggleConnection)
        Context.KeepUIConnection(NoclipToggleConnection)
        Context.KeepUIConnection(ReloadConnection)
    end
end
