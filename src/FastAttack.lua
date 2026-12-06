return function(Context)
    local Config = Context.Config
    local State = Context.State
    local Generation = Context.Generation
    local LocalPlayer = Context.LocalPlayer
    local Enemies = Context.Enemies
    local RegisterAttack = Context.RegisterAttack
    local RegisterHit = Context.RegisterHit
    local UserInputService = Context.UserInputService
    local SaveSettings = Context.SaveSettings

    local UI = Context.UI
    local Create = UI.Create
    local AddCorner = UI.AddCorner
    local Colors = UI.Colors
    local Page = UI.FastAttackPage

    local ToggleCard = Create("Frame", {
        Position = UDim2.fromOffset(12, 12),
        Size = UDim2.new(1, -24, 0, 58),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Page)
    AddCorner(ToggleCard, 6)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 18),
        Size = UDim2.new(1, -100, 0, 22),
        BackgroundTransparency = 1,
        Text = "Fast Attack",
        TextColor3 = Colors.Text,
        TextSize = 13,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, ToggleCard)

    local ToggleButton = Create("TextButton", {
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

    local function RefreshToggle()
        if Config.Enabled then
            ToggleButton.Text = "ON"
            ToggleButton.TextColor3 = Colors.Text
            ToggleButton.BackgroundColor3 = Color3.fromRGB(70, 73, 80)
        else
            ToggleButton.Text = "OFF"
            ToggleButton.TextColor3 = Colors.Muted
            ToggleButton.BackgroundColor3 = Colors.PanelHover
        end
    end

    ToggleButton.MouseButton1Click:Connect(function()
        Config.Enabled = not Config.Enabled
        RefreshToggle()
    end)

    local function MakeSlider(Y, Title, ConfigKey, Minimum, Maximum, Step, Formatter)
        local Card = Create("Frame", {
            Position = UDim2.fromOffset(12, Y),
            Size = UDim2.new(1, -24, 0, 68),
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
            TextSize = 11,
            Font = Enum.Font.GothamMedium,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, Card)

        local ValueLabel = Create("TextLabel", {
            Position = UDim2.new(1, -102, 0, 7),
            Size = UDim2.fromOffset(90, 20),
            BackgroundTransparency = 1,
            TextColor3 = Colors.Muted,
            TextSize = 11,
            Font = Enum.Font.Gotham,
            TextXAlignment = Enum.TextXAlignment.Right,
        }, Card)

        local InputArea = Create("TextButton", {
            Position = UDim2.fromOffset(12, 34),
            Size = UDim2.new(1, -24, 0, 22),
            BackgroundTransparency = 1,
            Text = "",
            AutoButtonColor = false,
        }, Card)

        local Track = Create("Frame", {
            Position = UDim2.new(0, 0, 0.5, -2),
            Size = UDim2.new(1, 0, 0, 4),
            BackgroundColor3 = Colors.Track,
            BorderSizePixel = 0,
        }, InputArea)
        AddCorner(Track, 2)

        local Fill = Create("Frame", {
            Size = UDim2.new(0, 0, 1, 0),
            BackgroundColor3 = Colors.Fill,
            BorderSizePixel = 0,
        }, Track)
        AddCorner(Fill, 2)

        local Knob = Create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.fromOffset(12, 12),
            BackgroundColor3 = Colors.Text,
            BorderSizePixel = 0,
        }, Track)
        AddCorner(Knob, 6)

        local Slider = {}

        local function Refresh()
            local Current = Config[ConfigKey]
            local Percent = math.clamp((Current - Minimum) / (Maximum - Minimum), 0, 1)
            Fill.Size = UDim2.new(Percent, 0, 1, 0)
            Knob.Position = UDim2.new(Percent, 0, 0.5, 0)
            ValueLabel.Text = Formatter(Current)
        end

        function Slider.SetFromX(ScreenX)
            local Width = InputArea.AbsoluteSize.X
            if Width <= 0 then
                return
            end

            local Percent = math.clamp(
                (ScreenX - InputArea.AbsolutePosition.X) / Width,
                0,
                1
            )
            local RawValue = Minimum + Percent * (Maximum - Minimum)
            local Rounded = Minimum + math.floor((RawValue - Minimum) / Step + 0.5) * Step

            if Step < 1 then
                Rounded = tonumber(string.format("%.2f", Rounded))
            end

            local PreviousValue = Config[ConfigKey]
            Config[ConfigKey] = math.clamp(Rounded, Minimum, Maximum)
            Refresh()

            if Config[ConfigKey] ~= PreviousValue and type(SaveSettings) == "function" then
                SaveSettings()
            end
        end

        InputArea.InputBegan:Connect(function(Input)
            if Input.UserInputType == Enum.UserInputType.MouseButton1
                or Input.UserInputType == Enum.UserInputType.Touch then
                UI.SetActiveSlider(Slider)
                Slider.SetFromX(Input.Position.X)
            end
        end)

        Refresh()
    end

    MakeSlider(82, "Attack interval", "AttackSpeed", 0.08, 0.50, 0.01, function(Value)
        return string.format("%.2f s", Value)
    end)

    MakeSlider(158, "Attack range", "AttackRange", 10, 150, 5, function(Value)
        return string.format("%d studs", Value)
    end)

    RefreshToggle()

    local function GetTargets()
        local Character = LocalPlayer.Character
        local Root = Character and Character:FindFirstChild("HumanoidRootPart")
        if not Root then
            return {}
        end

        local RootPosition = Root.Position
        local Range = Config.AttackRange
        local RangeSquared = Range * Range
        local Targets = {}

        for _, Enemy in ipairs(Enemies:GetChildren()) do
            local Humanoid = Enemy:FindFirstChildOfClass("Humanoid")
            if Humanoid and Humanoid.Health > 0 then
                local Part = Enemy:FindFirstChild("HumanoidRootPart") or Enemy.PrimaryPart

                if Part and Part:IsA("BasePart") then
                    local Offset = Part.Position - RootPosition
                    if Offset:Dot(Offset) <= RangeSquared then
                        Targets[#Targets + 1] = Part
                    end
                end
            end
        end

        return Targets
    end

    local function RunFastAttack()
        local Targets = GetTargets()
        State.TargetCount = #Targets

        if #Targets == 0 then
            return
        end

        RegisterAttack:FireServer(0.1)

        for _, TargetPart in ipairs(Targets) do
            if TargetPart.Parent then
                RegisterHit:FireServer(TargetPart, {})
            end
        end
    end

    task.spawn(function()
        while State.Generation == Generation do
            if not Config.Enabled then
                State.TargetCount = 0
                task.wait(0.15)
                continue
            end

            task.wait(math.max(Config.AttackSpeed, 0.08))

            if State.Generation ~= Generation or not Config.Enabled then
                continue
            end

            local Success, ErrorMessage = pcall(RunFastAttack)
            if Success then
                State.LastError = nil
            else
                State.LastError = tostring(ErrorMessage)
            end
        end
    end)
end
