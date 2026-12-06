-- Blox Fruits | Simple Fast Attack
-- Hosted for loadstring execution.
-- Requires an executor that supports the hook APIs used to capture the game's M1 hitId.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Enemies = workspace:WaitForChild("Enemies")
local Net = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Net")

local RegisterAttack = Net:WaitForChild("RE/RegisterAttack")
local RegisterHit = Net:WaitForChild("RE/RegisterHit")
local CommF = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CommF_")

local Env = (type(getgenv) == "function" and getgenv()) or _G

local Config = Env.BloxFruitAutoAttack
if type(Config) ~= "table" then
    Config = {
        Enabled = false,
        AttackSpeed = 0.12,
        AttackRange = 60,
    }
    Env.BloxFruitAutoAttack = Config
end

Config.Enabled = false
Config.AutoMeleeEnabled = false
Config.AttackSpeed = math.clamp(tonumber(Config.AttackSpeed) or 0.12, 0.08, 0.50)
Config.AttackRange = math.clamp(tonumber(Config.AttackRange) or 60, 10, 150)

-- Shared state prevents duplicate loops and duplicate hooks when re-executed.
local State = Env.BloxFruitCoreState
if type(State) ~= "table" then
    State = {
        Generation = 0,
        HitId = nil,
        HookInstalled = false,
        TargetCount = 0,
        HookError = nil,
    }
    Env.BloxFruitCoreState = State
end

if type(State.UIConnections) == "table" then
    for _, Connection in ipairs(State.UIConnections) do
        pcall(function()
            Connection:Disconnect()
        end)
    end
end
State.UIConnections = {}

State.Generation = (State.Generation or 0) + 1
local Generation = State.Generation
State.Config = Config
State.RegisterHit = RegisterHit
State.TargetCount = 0

local function KeepUIConnection(Connection)
    State.UIConnections[#State.UIConnections + 1] = Connection
    return Connection
end

-- Capture the same hitId sent by the game's own normal M1.
if not State.HookInstalled then
    if hookmetamethod and getnamecallmethod and checkcaller and newcclosure then
        local OldNamecall
        local Success, ErrorMessage = pcall(function()
            OldNamecall = hookmetamethod(
                game,
                "__namecall",
                newcclosure(function(Self, ...)
                    if Self == State.RegisterHit
                        and getnamecallmethod() == "FireServer"
                        and not checkcaller() then

                        local Args = table.pack(...)
                        if Args[4] ~= nil then
                            State.HitId = Args[4]
                        elseif Args.n == 1 and type(Args[1]) == "string" then
                            State.HitId = Args[1]
                        end
                    end

                    return OldNamecall(Self, ...)
                end)
            )
        end)

        if Success then
            State.HookInstalled = true
            State.HookError = nil
        else
            State.HookError = tostring(ErrorMessage)
        end
    else
        State.HookError = "Required hook APIs are unavailable"
    end
end

-- Small UI helpers.
local function Create(ClassName, Properties, Parent)
    local Object = Instance.new(ClassName)
    for Property, Value in pairs(Properties) do
        Object[Property] = Value
    end
    Object.Parent = Parent
    return Object
end

local function AddCorner(Object, Radius)
    Create("UICorner", {
        CornerRadius = UDim.new(0, Radius),
    }, Object)
end

local function AddStroke(Object, Color, Transparency)
    Create("UIStroke", {
        Color = Color,
        Transparency = Transparency or 0,
        Thickness = 1,
    }, Object)
end

local function GetGuiParent()
    if type(gethui) == "function" then
        local Success, Result = pcall(gethui)
        if Success and Result then
            return Result
        end
    end
    return CoreGui
end

local GuiParent = GetGuiParent()
pcall(function()
    local Existing = GuiParent:FindFirstChild("BFCoreUI")
    if Existing then
        Existing:Destroy()
    end
end)

local ScreenGui = Create("ScreenGui", {
    Name = "BFCoreUI",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 900,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, nil)

local ParentSuccess = pcall(function()
    ScreenGui.Parent = GuiParent
end)

if not ParentSuccess then
    ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

local Colors = {
    Background = Color3.fromRGB(22, 23, 26),
    Panel = Color3.fromRGB(30, 31, 35),
    PanelHover = Color3.fromRGB(43, 44, 49),
    Track = Color3.fromRGB(62, 64, 70),
    Fill = Color3.fromRGB(195, 198, 205),
    Text = Color3.fromRGB(238, 239, 242),
    Muted = Color3.fromRGB(148, 151, 159),
    Border = Color3.fromRGB(57, 59, 65),
}

local Main = Create("Frame", {
    Name = "Main",
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 90),
    Size = UDim2.fromOffset(340, 376),
    BackgroundColor3 = Colors.Background,
    BorderSizePixel = 0,
}, ScreenGui)
AddCorner(Main, 8)
AddStroke(Main, Colors.Border, 0.15)

local Topbar = Create("Frame", {
    Name = "Topbar",
    Size = UDim2.new(1, 0, 0, 40),
    BackgroundColor3 = Colors.Background,
    BorderSizePixel = 0,
    Active = true,
}, Main)

Create("TextLabel", {
    Position = UDim2.fromOffset(14, 0),
    Size = UDim2.new(1, -70, 1, 0),
    BackgroundTransparency = 1,
    Text = "BF  /  CONTROL",
    TextColor3 = Colors.Text,
    TextSize = 13,
    Font = Enum.Font.GothamSemibold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Topbar)

local MinimizeButton = Create("TextButton", {
    Position = UDim2.new(1, -38, 0, 5),
    Size = UDim2.fromOffset(28, 28),
    BackgroundColor3 = Colors.Panel,
    BorderSizePixel = 0,
    Text = "—",
    TextColor3 = Colors.Muted,
    TextSize = 14,
    Font = Enum.Font.GothamMedium,
    AutoButtonColor = true,
}, Topbar)
AddCorner(MinimizeButton, 5)

Create("Frame", {
    Position = UDim2.new(0, 12, 0, 39),
    Size = UDim2.new(1, -24, 0, 1),
    BackgroundColor3 = Colors.Border,
    BorderSizePixel = 0,
}, Main)

local Body = Create("Frame", {
    Position = UDim2.fromOffset(0, 40),
    Size = UDim2.new(1, 0, 1, -40),
    BackgroundTransparency = 1,
}, Main)

local ToggleCard = Create("Frame", {
    Position = UDim2.fromOffset(12, 12),
    Size = UDim2.new(1, -24, 0, 58),
    BackgroundColor3 = Colors.Panel,
    BorderSizePixel = 0,
}, Body)
AddCorner(ToggleCard, 6)

Create("TextLabel", {
    Position = UDim2.fromOffset(12, 7),
    Size = UDim2.new(1, -100, 0, 22),
    BackgroundTransparency = 1,
    Text = "Fast Attack",
    TextColor3 = Colors.Text,
    TextSize = 13,
    Font = Enum.Font.GothamSemibold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, ToggleCard)

Create("TextLabel", {
    Position = UDim2.fromOffset(12, 29),
    Size = UDim2.new(1, -100, 0, 18),
    BackgroundTransparency = 1,
    Text = "Automatic M1 against nearby enemies",
    TextColor3 = Colors.Muted,
    TextSize = 10,
    Font = Enum.Font.Gotham,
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

local ActiveSlider = nil

local function MakeSlider(Parent, Y, Title, ConfigKey, Minimum, Maximum, Step, Formatter)
    local Card = Create("Frame", {
        Position = UDim2.fromOffset(12, Y),
        Size = UDim2.new(1, -24, 0, 68),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, Parent)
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

        Config[ConfigKey] = math.clamp(Rounded, Minimum, Maximum)
        Refresh()
    end

    InputArea.InputBegan:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.MouseButton1
            or Input.UserInputType == Enum.UserInputType.Touch then
            ActiveSlider = Slider
            Slider.SetFromX(Input.Position.X)
        end
    end)

    Refresh()
    return Slider
end

MakeSlider(Body, 82, "Attack interval", "AttackSpeed", 0.08, 0.50, 0.01, function(Value)
    return string.format("%.2f s", Value)
end)

MakeSlider(Body, 158, "Attack range", "AttackRange", 10, 150, 5, function(Value)
    return string.format("%d studs", Value)
end)

local MeleeCard = Create("Frame", {
    Position = UDim2.fromOffset(12, 238),
    Size = UDim2.new(1, -24, 0, 58),
    BackgroundColor3 = Colors.Panel,
    BorderSizePixel = 0,
}, Body)
AddCorner(MeleeCard, 6)

Create("TextLabel", {
    Position = UDim2.fromOffset(12, 7),
    Size = UDim2.new(1, -100, 0, 22),
    BackgroundTransparency = 1,
    Text = "Auto Melee",
    TextColor3 = Colors.Text,
    TextSize = 13,
    Font = Enum.Font.GothamSemibold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, MeleeCard)

local MeleeInfoLabel = Create("TextLabel", {
    Position = UDim2.fromOffset(12, 29),
    Size = UDim2.new(1, -100, 0, 18),
    BackgroundTransparency = 1,
    Text = "Checking available stat points...",
    TextColor3 = Colors.Muted,
    TextSize = 10,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, MeleeCard)

local MeleeToggleButton = Create("TextButton", {
    Position = UDim2.new(1, -72, 0.5, -14),
    Size = UDim2.fromOffset(60, 28),
    BackgroundColor3 = Colors.PanelHover,
    BorderSizePixel = 0,
    Text = "OFF",
    TextColor3 = Colors.Muted,
    TextSize = 11,
    Font = Enum.Font.GothamSemibold,
    AutoButtonColor = true,
}, MeleeCard)
AddCorner(MeleeToggleButton, 5)

local StatusLabel = Create("TextLabel", {
    Position = UDim2.fromOffset(14, 308),
    Size = UDim2.new(1, -28, 0, 18),
    BackgroundTransparency = 1,
    Text = "M1 ONCE TO CAPTURE HIT ID",
    TextColor3 = Colors.Muted,
    TextSize = 10,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Body)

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
    if not State.HookInstalled then
        warn("Fast Attack unavailable: " .. tostring(State.HookError))
        return
    end

    if not Config.Enabled and not State.HitId then
        StatusLabel.Text = "CLICK NORMAL M1 ONCE FIRST"
        warn("Perform one normal M1 attack to capture hitId.")
        return
    end

    Config.Enabled = not Config.Enabled
    RefreshToggle()
end)

local Minimized = false
MinimizeButton.MouseButton1Click:Connect(function()
    Minimized = not Minimized
    Body.Visible = not Minimized
    Main.Size = Minimized and UDim2.fromOffset(340, 40) or UDim2.fromOffset(340, 376)
    MinimizeButton.Text = Minimized and "+" or "—"
end)

-- Drag the compact window by its top bar.
local Dragging = false
local DragStart = nil
local StartPosition = nil

Topbar.InputBegan:Connect(function(Input)
    if Input.UserInputType == Enum.UserInputType.MouseButton1
        or Input.UserInputType == Enum.UserInputType.Touch then
        Dragging = true
        DragStart = Input.Position
        StartPosition = Main.Position

        if Input.UserInputType == Enum.UserInputType.Touch then
            Input.Changed:Connect(function()
                if Input.UserInputState == Enum.UserInputState.End then
                    Dragging = false
                end
            end)
        end
    end
end)

KeepUIConnection(UserInputService.InputChanged:Connect(function(Input)
    if ActiveSlider
        and (Input.UserInputType == Enum.UserInputType.MouseMovement
            or Input.UserInputType == Enum.UserInputType.Touch) then
        ActiveSlider.SetFromX(Input.Position.X)
    end

    if Dragging
        and (Input.UserInputType == Enum.UserInputType.MouseMovement
            or Input.UserInputType == Enum.UserInputType.Touch) then
        local Delta = Input.Position - DragStart
        Main.Position = UDim2.new(
            StartPosition.X.Scale,
            StartPosition.X.Offset + Delta.X,
            StartPosition.Y.Scale,
            StartPosition.Y.Offset + Delta.Y
        )
    end
end))

KeepUIConnection(UserInputService.InputEnded:Connect(function(Input)
    if Input.UserInputType == Enum.UserInputType.MouseButton1
        or Input.UserInputType == Enum.UserInputType.Touch then
        ActiveSlider = nil
        Dragging = false
    end
end))

local function GetAvailableStatPoints()
    local Data = LocalPlayer:FindFirstChild("Data")
    local Points = Data and Data:FindFirstChild("Points")
    if not Points or not (Points:IsA("IntValue") or Points:IsA("NumberValue")) then
        return nil
    end

    local Value = tonumber(Points.Value)
    if not Value then
        return nil
    end

    return math.max(0, math.floor(Value))
end

local function RefreshMeleeToggle()
    if Config.AutoMeleeEnabled then
        MeleeToggleButton.Text = "ON"
        MeleeToggleButton.TextColor3 = Colors.Text
        MeleeToggleButton.BackgroundColor3 = Color3.fromRGB(70, 73, 80)
    else
        MeleeToggleButton.Text = "OFF"
        MeleeToggleButton.TextColor3 = Colors.Muted
        MeleeToggleButton.BackgroundColor3 = Colors.PanelHover
    end
end

MeleeToggleButton.MouseButton1Click:Connect(function()
    if not Config.AutoMeleeEnabled then
        local Available = GetAvailableStatPoints()
        if Available == nil then
            MeleeInfoLabel.Text = "PLAYER DATA NOT READY"
            return
        end
        if Available <= 0 then
            MeleeInfoLabel.Text = "NO UNSPENT STAT POINTS"
            return
        end
    end

    Config.AutoMeleeEnabled = not Config.AutoMeleeEnabled
    RefreshMeleeToggle()
end)

RefreshToggle()
RefreshMeleeToggle()

local function GetTargets()
    local Character = LocalPlayer.Character
    local Root = Character and Character:FindFirstChild("HumanoidRootPart")
    if not Root then
        return {}
    end

    local Targets = {}
    for _, Enemy in ipairs(Enemies:GetChildren()) do
        local Humanoid = Enemy:FindFirstChildOfClass("Humanoid")
        local Part = Enemy:FindFirstChild("HumanoidRootPart") or Enemy.PrimaryPart

        if Humanoid and Humanoid.Health > 0 and Part and Part:IsA("BasePart") then
            local Distance = (Part.Position - Root.Position).Magnitude
            if Distance <= Config.AttackRange then
                Targets[#Targets + 1] = {
                    Part = Part,
                }
            end
        end
    end

    return Targets
end

local Combo = 0

task.spawn(function()
    while State.Generation == Generation do
        if not Config.Enabled or not State.HitId then
            State.TargetCount = 0
            task.wait(0.15)
        else
            task.wait(math.max(Config.AttackSpeed, 0.08))

            if State.Generation ~= Generation or not Config.Enabled or not State.HitId then
                continue
            end

            local Success, ErrorMessage = pcall(function()
                local Targets = GetTargets()
                State.TargetCount = #Targets

                if #Targets > 0 then
                    Combo = (Combo % 4) + 1
                    RegisterAttack:FireServer(0.4, Combo)

                    for _, Target in ipairs(Targets) do
                        if Target.Part and Target.Part.Parent then
                            RegisterHit:FireServer(
                                Target.Part,
                                {},
                                nil,
                                State.HitId
                            )
                        end
                    end
                end
            end)

            if not Success then
                State.LastError = tostring(ErrorMessage)
            else
                State.LastError = nil
            end
        end
    end
end)

task.spawn(function()
    local NoProgressCount = 0

    while State.Generation == Generation and ScreenGui.Parent do
        if not Config.AutoMeleeEnabled then
            local Available = GetAvailableStatPoints()
            MeleeInfoLabel.Text = Available == nil
                and "WAITING FOR PLAYER DATA"
                or string.format("%d POINTS AVAILABLE", Available)
            NoProgressCount = 0
            task.wait(0.4)
            continue
        end

        local Available = GetAvailableStatPoints()
        if Available == nil then
            MeleeInfoLabel.Text = "WAITING FOR PLAYER DATA"
            task.wait(0.5)
            continue
        end

        if Available <= 0 then
            Config.AutoMeleeEnabled = false
            RefreshMeleeToggle()
            MeleeInfoLabel.Text = "ALL AVAILABLE POINTS SPENT"
            NoProgressCount = 0
            task.wait(0.4)
            continue
        end

        -- Match the observed AddPoint call: one point per request.
        local Success, ErrorMessage = pcall(function()
            CommF:InvokeServer("AddPoint", "Melee", 1)
        end)

        if not Success then
            Config.AutoMeleeEnabled = false
            RefreshMeleeToggle()
            MeleeInfoLabel.Text = "REQUEST FAILED - AUTO PAUSED"
            warn("[BF Control] AddPoint failed: " .. tostring(ErrorMessage))
            task.wait(0.5)
            continue
        end

        task.wait(0.5)

        local Remaining = GetAvailableStatPoints()
        if Remaining ~= nil and Remaining >= Available then
            NoProgressCount = NoProgressCount + 1
        else
            NoProgressCount = 0
        end

        if Remaining == nil then
            MeleeInfoLabel.Text = "WAITING FOR POINT UPDATE"
        else
            MeleeInfoLabel.Text = string.format("ADDING MELEE  /  %d POINTS LEFT", Remaining)
        end

        if NoProgressCount >= 3 then
            Config.AutoMeleeEnabled = false
            RefreshMeleeToggle()
            MeleeInfoLabel.Text = "NO POINT CHANGE - AUTO PAUSED"
            NoProgressCount = 0
        end
    end
end)

task.spawn(function()
    while State.Generation == Generation and ScreenGui.Parent do
        task.wait(0.4)

        if not State.HookInstalled then
            StatusLabel.Text = "HOOK API UNAVAILABLE"
        elseif not State.HitId then
            StatusLabel.Text = "M1 ONCE TO CAPTURE HIT ID"
        elseif Config.Enabled then
            StatusLabel.Text = string.format("ACTIVE  /  %d TARGETS IN RANGE", State.TargetCount or 0)
        else
            StatusLabel.Text = "READY  /  FAST ATTACK OFF"
        end

        if State.LastError then
            StatusLabel.Text = "ERROR  /  CHECK EXECUTOR"
        end
    end
end)

warn("[BF Control] Loaded. Perform one normal M1 attack, then enable Fast Attack.");
