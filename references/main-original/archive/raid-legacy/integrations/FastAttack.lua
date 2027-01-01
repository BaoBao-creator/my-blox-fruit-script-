return function(Context)
    local Config = Context.Config
    local State = Context.State
    local Generation = Context.Generation
    local LocalPlayer = Context.LocalPlayer
    local EnemyUtils = Context.EnemyUtils
    local RegisterAttack = Context.RegisterAttack
    local RegisterHit = Context.RegisterHit
    local UserInputService = Context.UserInputService
    local SaveSettings = Context.SaveSettings

    local UI = Context.UI
    local Create = UI.Create
    local AddCorner = UI.AddCorner
    local Colors = UI.Colors
    local Page = UI.FastAttackPage

    local MAX_TARGETS_PER_HIT = 10
    local function HasAutoFarmTarget()
        return type(State.AutoFarmTargetName) == "string"
            and State.AutoFarmTargetName ~= ""
    end

    local function HasRaidAttack()
        return State.RaidAttackEnabled == true
    end

    local function IsAttackActive()
        return Config.Enabled == true or HasAutoFarmTarget() or HasRaidAttack()
    end

    State.AutoFarmAttackEnabled = false
    State.AutoFarmTargetName = nil
    State.ManualFastAttackEnabled = false
    Config.Enabled = false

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
        if State.ManualFastAttackEnabled then
            ToggleButton.Text = "ON"
            ToggleButton.TextColor3 = Colors.Text
            ToggleButton.BackgroundColor3 = Color3.fromRGB(70, 73, 80)
        elseif HasRaidAttack() then
            ToggleButton.Text = "RAID"
            ToggleButton.TextColor3 = Colors.Text
            ToggleButton.BackgroundColor3 = Color3.fromRGB(70, 73, 80)
        elseif HasAutoFarmTarget() then
            ToggleButton.Text = "AUTO"
            ToggleButton.TextColor3 = Colors.Text
            ToggleButton.BackgroundColor3 = Color3.fromRGB(70, 73, 80)
        else
            ToggleButton.Text = "OFF"
            ToggleButton.TextColor3 = Colors.Muted
            ToggleButton.BackgroundColor3 = Colors.PanelHover
        end
    end

    State.SetAutoFarmTargetName = function(MobName)
        State.AutoFarmTargetName = type(MobName) == "string" and MobName ~= "" and MobName or nil
        RefreshToggle()
    end

    local function ApplyFastAttackState()
        -- Manual toggle controls only manual, unfiltered attack.
        -- Auto Farm attacks independently whenever it supplies a target name.
        Config.Enabled = State.ManualFastAttackEnabled == true

        RefreshToggle()
    end

    State.SetFastAttackEnabled = function(Enabled)
        State.ManualFastAttackEnabled = Enabled == true
        ApplyFastAttackState()
    end

    State.SetAutoFarmAttack = function(Enabled, MobName)
        State.AutoFarmAttackEnabled = Enabled == true
        if type(MobName) == "string" and MobName ~= "" then
            State.SetAutoFarmTargetName(MobName)
        end
        ApplyFastAttackState()
    end

    State.SetRaidAttackEnabled = function(Enabled, TargetFilter)
        State.RaidAttackEnabled = Enabled == true
        State.RaidTargetFilter = State.RaidAttackEnabled
            and type(TargetFilter) == "function"
            and TargetFilter
            or nil
        RefreshToggle()
    end

    ToggleButton.MouseButton1Click:Connect(function()
        State.SetFastAttackEnabled(not State.ManualFastAttackEnabled)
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

    MakeSlider(82, "Attack interval", "AttackSpeed", 0.12, 0.14, 0.01, function(Value)
        return string.format("%.2f s", Value)
    end)

    MakeSlider(158, "Attack range", "AttackRange", 55, 60, 1, function(Value)
        return string.format("%d studs", Value)
    end)

    RefreshToggle()

    local function GetTargets()
        local Character = LocalPlayer.Character
        local Root = Character and Character:FindFirstChild("HumanoidRootPart")
        if not Root then
            return {}
        end

        -- Keep the Auto Farm quest mob filter active while Auto Farm is enabled,
        -- even during travel / quest waits when the attack toggle is temporarily off.
        local UseRaidFilter = HasRaidAttack()
        local NameFilter = State.AutoFarmTargetName
        if UseRaidFilter then
            NameFilter = nil
        end

        -- Bring movement/reconciliation state never filters hit submission.
        local Targets = EnemyUtils.GetTargets(
            Root.Position,
            Config.AttackRange,
            nil,
            NameFilter
        )

        if UseRaidFilter then
            local RaidFilter = State.RaidTargetFilter
            for Index = #Targets, 1, -1 do
                local Allowed = false
                if type(RaidFilter) == "function" then
                    local FilterOk, FilterResult = pcall(RaidFilter, Targets[Index].Model)
                    Allowed = FilterOk and FilterResult == true
                end
                if not Allowed then
                    table.remove(Targets, Index)
                end
            end
        end

        for Index = #Targets, MAX_TARGETS_PER_HIT + 1, -1 do
            table.remove(Targets, Index)
        end

        return Targets
    end

    local function RunAttackCycle()
        if not IsAttackActive() then
            State.TargetCount = 0
            return
        end

        local Targets = GetTargets()
        local HitTargets = {}
        for _, Target in ipairs(Targets) do
            if Target.Model.Parent
                and Target.Humanoid.Parent
                and Target.Humanoid.Health > 0
                and Target.HitPart.Parent then
                HitTargets[#HitTargets + 1] = { Target.Model, Target.HitPart }
            end
        end

        State.TargetCount = #HitTargets
        if #HitTargets == 0 then
            return
        end

        RegisterAttack:FireServer(0.1)
        RegisterHit:FireServer(HitTargets[1][2], HitTargets)
    end

    local LastAttackAt = -math.huge
    local function RequestAttackCycle()
        if State.Generation ~= Generation or not IsAttackActive() then
            return
        end

        local MinimumDelay = math.max(tonumber(Config.AttackSpeed) or 0.12, 0.08)
        local Now = os.clock()
        if Now - LastAttackAt < MinimumDelay then
            return
        end

        LastAttackAt = Now
        local Success, ErrorMessage = pcall(RunAttackCycle)
        if Success then
            State.LastError = nil
        else
            State.LastError = tostring(ErrorMessage)
        end
    end

    -- Raid EnemyAdded events can request an early cycle; the normal attack interval
    -- remains a shared throttle with the regular FastAttack worker.
    State.RequestFastAttackCycle = RequestAttackCycle

    task.spawn(function()
        while State.Generation == Generation do
            if not IsAttackActive() then
                State.TargetCount = 0
                task.wait(0.05)
                continue
            end

            RequestAttackCycle()
            task.wait(math.max(tonumber(Config.AttackSpeed) or 0.12, 0.08))
        end
    end)
end
