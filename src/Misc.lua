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

    local function RefreshNoclipToggle(Button)
        local ManualEnabled = Config.NoclipEnabled == true
        local FarmForced = Config.AutoFarmEnabled == true
        local IsActive = ManualEnabled or FarmForced

        Button.Text = ManualEnabled and "ON" or (FarmForced and "AUTO" or "OFF")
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
        "Invisible platform follows you over water",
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
    local Platform = nil
    local PlatformY = nil
    local PlatformCharacter = nil
    local LastUpdate = 0

    local ExistingPlatform = Workspace:FindFirstChild(PLATFORM_NAME)
    if ExistingPlatform then
        pcall(function()
            ExistingPlatform:Destroy()
        end)
    end

    local function DestroyPlatform()
        if Platform then
            pcall(function()
                Platform:Destroy()
            end)
        end
        Platform = nil
        PlatformY = nil
        PlatformCharacter = nil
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

    local function CreatePlatform(Character, Root, Surface)
        local BaseY = Surface and Surface.Material == Enum.Material.Water
            and Surface.Position.Y
            or Root.Position.Y - 3
        PlatformY = BaseY - 1.5

        Platform = Instance.new("Part")
        Platform.Name = PLATFORM_NAME
        Platform.Size = Vector3.new(30, 1, 30)
        Platform.Anchored = true
        Platform.CanCollide = true
        Platform.CanTouch = false
        Platform.CanQuery = false
        Platform.CastShadow = false
        Platform.Transparency = 1
        Platform.Material = Enum.Material.SmoothPlastic
        Platform.Position = Vector3.new(Root.Position.X, PlatformY, Root.Position.Z)
        Platform.Parent = Workspace
        PlatformCharacter = Character

        if Root.Position.Y < PlatformY + 2.3 then
            Root.CFrame = Root.CFrame + Vector3.new(0, PlatformY + 3 - Root.Position.Y, 0)
            local Velocity = Root.AssemblyLinearVelocity
            Root.AssemblyLinearVelocity = Vector3.new(Velocity.X, math.max(Velocity.Y, 0), Velocity.Z)
        end
    end

    local function HoldAbovePlatform(Root)
        if Root.Position.Y < PlatformY + 2.3 then
            Root.CFrame = Root.CFrame + Vector3.new(0, PlatformY + 3 - Root.Position.Y, 0)
            local Velocity = Root.AssemblyLinearVelocity
            Root.AssemblyLinearVelocity = Vector3.new(Velocity.X, math.max(Velocity.Y, 0), Velocity.Z)
        end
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

    local WaterConnection
    WaterConnection = RunService.Heartbeat:Connect(function(DeltaTime)
        if State.Generation ~= Generation or not UI.ScreenGui.Parent then
            DestroyPlatform()
            if WaterConnection then
                WaterConnection:Disconnect()
            end
            return
        end

        LastUpdate = LastUpdate + DeltaTime
        if LastUpdate < 0.15 then
            return
        end
        LastUpdate = 0

        if not Config.WalkOnWaterEnabled or Config.AutoFarmEnabled then
            DestroyPlatform()
            return
        end

        local Character = LocalPlayer.Character
        local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
        local Root = Character and Character:FindFirstChild("HumanoidRootPart")

        if not Character or not Humanoid or not Root then
            DestroyPlatform()
            return
        end

        if PlatformCharacter ~= Character then
            DestroyPlatform()
        end

        local IsSwimming = Humanoid:GetState() == Enum.HumanoidStateType.Swimming
        local Surface = GetSurfaceBelow(Character, Root)

        if not Platform and IsSwimming then
            CreatePlatform(Character, Root, Surface)
        end

        if Platform then
            local IsWaterBelow = Surface and Surface.Material == Enum.Material.Water
            if IsSwimming or IsWaterBelow or Surface == nil then
                Platform.Position = Vector3.new(Root.Position.X, PlatformY, Root.Position.Z)
                HoldAbovePlatform(Root)
            else
                DestroyPlatform()
            end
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

        local ShouldEnable = Config.NoclipEnabled == true or AutoFarmEnabled
        if NoclipActive and NoclipCharacter ~= Character then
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
        Context.KeepUIConnection(NoclipConnection)
        Context.KeepUIConnection(HakiConnection)
        Context.KeepUIConnection(WaterToggleConnection)
        Context.KeepUIConnection(NoclipToggleConnection)
        Context.KeepUIConnection(ReloadConnection)
    end
end
