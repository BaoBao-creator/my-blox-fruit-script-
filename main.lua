-- Blox Fruits | Simple Fast Attack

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

local StatOptions = {
    { Label = "Melee", Value = "Melee" },
    { Label = "Defense", Value = "Defense" },
    { Label = "Sword", Value = "Sword" },
    { Label = "Gun", Value = "Gun" },
    { Label = "Blox Fruit", Value = "Demon Fruit" },
    { Label = "None", Value = "None" },
}

local ValidStatValues = {}
local StatLabels = {}
for _, Option in ipairs(StatOptions) do
    ValidStatValues[Option.Value] = true
    StatLabels[Option.Value] = Option.Label
end

local DefaultPriority = { "Melee", "Defense", "Sword" }

Config.Enabled = false
Config.AutoStatEnabled = false
Config.AttackSpeed = math.clamp(tonumber(Config.AttackSpeed) or 0.12, 0.08, 0.50)
Config.AttackRange = math.clamp(tonumber(Config.AttackRange) or 60, 10, 150)
Config.AutoStatAmount = math.clamp(math.floor(tonumber(Config.AutoStatAmount) or 1), 1, 1000)

if type(Config.AutoStatPriority) ~= "table" then
    Config.AutoStatPriority = {}
end

local UsedPriorities = {}
for Index = 1, 3 do
    local Value = Config.AutoStatPriority[Index]
    if not ValidStatValues[Value] then
        Value = DefaultPriority[Index]
    end

    if Value ~= "None" and UsedPriorities[Value] then
        for _, DefaultValue in ipairs(DefaultPriority) do
            if not UsedPriorities[DefaultValue] then
                Value = DefaultValue
                break
            end
        end
    end

    Config.AutoStatPriority[Index] = Value
    if Value ~= "None" then
        UsedPriorities[Value] = true
    end
end

local State = Env.BloxFruitCoreState
if type(State) ~= "table" then
    State = {
        Generation = 0,
        TargetCount = 0,
    }
    Env.BloxFruitCoreState = State
end

State.RegisterHit = nil
State.HitId = nil
State.HookInstalled = nil
State.HookError = nil
State.LastError = nil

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
State.TargetCount = 0

local function KeepUIConnection(Connection)
    State.UIConnections[#State.UIConnections + 1] = Connection
    return Connection
end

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
    Size = UDim2.fromOffset(340, 316),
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
    Text = "BF",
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

local TabBar = Create("Frame", {
    Position = UDim2.fromOffset(0, 40),
    Size = UDim2.new(1, 0, 0, 36),
    BackgroundTransparency = 1,
}, Main)

local FastAttackTabButton = Create("TextButton", {
    Position = UDim2.fromOffset(12, 4),
    Size = UDim2.fromOffset(154, 28),
    BackgroundColor3 = Colors.PanelHover,
    BorderSizePixel = 0,
    Text = "Fast Attack",
    TextColor3 = Colors.Text,
    TextSize = 11,
    Font = Enum.Font.GothamSemibold,
    AutoButtonColor = true,
}, TabBar)
AddCorner(FastAttackTabButton, 5)

local AutoStatTabButton = Create("TextButton", {
    Position = UDim2.fromOffset(174, 4),
    Size = UDim2.fromOffset(154, 28),
    BackgroundColor3 = Colors.Panel,
    BorderSizePixel = 0,
    Text = "Auto Stat",
    TextColor3 = Colors.Muted,
    TextSize = 11,
    Font = Enum.Font.GothamSemibold,
    AutoButtonColor = true,
}, TabBar)
AddCorner(AutoStatTabButton, 5)

Create("Frame", {
    Position = UDim2.fromOffset(12, 75),
    Size = UDim2.new(1, -24, 0, 1),
    BackgroundColor3 = Colors.Border,
    BorderSizePixel = 0,
}, Main)

local Body = Create("Frame", {
    Position = UDim2.fromOffset(0, 76),
    Size = UDim2.new(1, 0, 1, -76),
    BackgroundTransparency = 1,
}, Main)

local FastAttackPage = Create("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
}, Body)

local AutoStatPage = Create("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Visible = false,
}, Body)

local ActiveTab = "FastAttack"
local Minimized = false

local function RefreshTabs()
    local IsFastAttack = ActiveTab == "FastAttack"
    FastAttackPage.Visible = IsFastAttack
    AutoStatPage.Visible = not IsFastAttack

    FastAttackTabButton.BackgroundColor3 = IsFastAttack and Colors.PanelHover or Colors.Panel
    FastAttackTabButton.TextColor3 = IsFastAttack and Colors.Text or Colors.Muted
    AutoStatTabButton.BackgroundColor3 = IsFastAttack and Colors.Panel or Colors.PanelHover
    AutoStatTabButton.TextColor3 = IsFastAttack and Colors.Muted or Colors.Text

    if not Minimized then
        Main.Size = IsFastAttack
            and UDim2.fromOffset(340, 316)
            or UDim2.fromOffset(340, 388)
    end
end

FastAttackTabButton.MouseButton1Click:Connect(function()
    ActiveTab = "FastAttack"
    RefreshTabs()
end)

AutoStatTabButton.MouseButton1Click:Connect(function()
    ActiveTab = "AutoStat"
    RefreshTabs()
end)

local ToggleCard = Create("Frame", {
    Position = UDim2.fromOffset(12, 12),
    Size = UDim2.new(1, -24, 0, 58),
    BackgroundColor3 = Colors.Panel,
    BorderSizePixel = 0,
}, FastAttackPage)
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

Create("TextLabel", {
    Position = UDim2.fromOffset(12, 29),
    Size = UDim2.new(1, -100, 0, 18),
    BackgroundTransparency = 1,
    Text = "",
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

MakeSlider(FastAttackPage, 82, "Attack interval", "AttackSpeed", 0.08, 0.50, 0.01, function(Value)
    return string.format("%.2f s", Value)
end)

MakeSlider(FastAttackPage, 158, "Attack range", "AttackRange", 10, 150, 5, function(Value)
    return string.format("%d studs", Value)
end)

local AutoStatCard = Create("Frame", {
    Position = UDim2.fromOffset(12, 12),
    Size = UDim2.new(1, -24, 0, 58),
    BackgroundColor3 = Colors.Panel,
    BorderSizePixel = 0,
}, AutoStatPage)
AddCorner(AutoStatCard, 6)

Create("TextLabel", {
    Position = UDim2.fromOffset(12, 7),
    Size = UDim2.new(1, -100, 0, 22),
    BackgroundTransparency = 1,
    Text = "Auto Stat",
    TextColor3 = Colors.Text,
    TextSize = 13,
    Font = Enum.Font.GothamSemibold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, AutoStatCard)

local AutoStatInfoLabel = Create("TextLabel", {
    Position = UDim2.fromOffset(12, 29),
    Size = UDim2.new(1, -100, 0, 18),
    BackgroundTransparency = 1,
    Text = "WAITING...",
    TextColor3 = Colors.Muted,
    TextSize = 10,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, AutoStatCard)

local AutoStatToggleButton = Create("TextButton", {
    Position = UDim2.new(1, -72, 0.5, -14),
    Size = UDim2.fromOffset(60, 28),
    BackgroundColor3 = Colors.PanelHover,
    BorderSizePixel = 0,
    Text = "OFF",
    TextColor3 = Colors.Muted,
    TextSize = 11,
    Font = Enum.Font.GothamSemibold,
    AutoButtonColor = true,
}, AutoStatCard)
AddCorner(AutoStatToggleButton, 5)

local AmountCard = Create("Frame", {
    Position = UDim2.fromOffset(12, 82),
    Size = UDim2.new(1, -24, 0, 58),
    BackgroundColor3 = Colors.Panel,
    BorderSizePixel = 0,
}, AutoStatPage)
AddCorner(AmountCard, 6)

Create("TextLabel", {
    Position = UDim2.fromOffset(12, 0),
    Size = UDim2.new(1, -100, 1, 0),
    BackgroundTransparency = 1,
    Text = "POINTS / BATCH",
    TextColor3 = Colors.Text,
    TextSize = 11,
    Font = Enum.Font.GothamMedium,
    TextXAlignment = Enum.TextXAlignment.Left,
}, AmountCard)

local AmountInput = Create("TextBox", {
    Position = UDim2.new(1, -78, 0.5, -16),
    Size = UDim2.fromOffset(64, 32),
    BackgroundColor3 = Colors.Background,
    BorderSizePixel = 0,
    Text = tostring(Config.AutoStatAmount),
    PlaceholderText = "1",
    ClearTextOnFocus = false,
    TextColor3 = Colors.Text,
    PlaceholderColor3 = Colors.Muted,
    TextSize = 12,
    Font = Enum.Font.GothamSemibold,
}, AmountCard)
AddCorner(AmountInput, 5)
AddStroke(AmountInput, Colors.Border, 0.2)

AmountInput.FocusLost:Connect(function()
    local Value = tonumber(AmountInput.Text)
    if not Value then
        AmountInput.Text = tostring(Config.AutoStatAmount)
        return
    end

    Config.AutoStatAmount = math.clamp(math.floor(Value), 1, 1000)
    AmountInput.Text = tostring(Config.AutoStatAmount)
end)

local PriorityButtons = {}
local DropdownPopup = nil
local OpenMenuIndex = nil
local OpenPriorityMenu

local function RefreshPriorityLabels()
    for Index, Button in ipairs(PriorityButtons) do
        local Value = Config.AutoStatPriority[Index]
        Button.Text = Value == "None" and "None" or StatLabels[Value] or "None"
    end
end

local function IsPriorityUsedElsewhere(Value, CurrentIndex)
    if Value == "None" then
        return false
    end

    for Index = 1, 3 do
        if Index ~= CurrentIndex and Config.AutoStatPriority[Index] == Value then
            return true
        end
    end

    return false
end

for Index = 1, 3 do
    local Row = Create("Frame", {
        Position = UDim2.fromOffset(12, 152 + (Index - 1) * 50),
        Size = UDim2.new(1, -24, 0, 42),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
    }, AutoStatPage)
    AddCorner(Row, 6)

    Create("TextLabel", {
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -170, 1, 0),
        BackgroundTransparency = 1,
        Text = "PRIORITY " .. tostring(Index),
        TextColor3 = Colors.Text,
        TextSize = 11,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Row)

    local PriorityButton = Create("TextButton", {
        Position = UDim2.new(1, -174, 0.5, -14),
        Size = UDim2.fromOffset(162, 28),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "",
        TextColor3 = Colors.Text,
        TextSize = 11,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, Row)
    AddCorner(PriorityButton, 5)

    PriorityButtons[Index] = PriorityButton
    PriorityButton.MouseButton1Click:Connect(function()
        if OpenPriorityMenu then
            OpenPriorityMenu(Index)
        end
    end)
end

RefreshPriorityLabels()

OpenPriorityMenu = function(Index)
    if DropdownPopup then
        DropdownPopup:Destroy()
        DropdownPopup = nil
        if OpenMenuIndex == Index then
            OpenMenuIndex = nil
            return
        end
    end

    OpenMenuIndex = Index

    local RowY = 152 + (Index - 1) * 50
    local PopupY = RowY + 46
    local PopupHeight = 100
    if PopupY + PopupHeight > 312 then
        PopupY = math.max(4, RowY - PopupHeight - 4)
    end

    DropdownPopup = Create("Frame", {
        Position = UDim2.fromOffset(120, PopupY),
        Size = UDim2.fromOffset(196, PopupHeight),
        BackgroundColor3 = Colors.Background,
        BorderSizePixel = 0,
        ZIndex = 20,
    }, AutoStatPage)
    AddCorner(DropdownPopup, 6)
    AddStroke(DropdownPopup, Colors.Border, 0)

    for OptionIndex, Option in ipairs(StatOptions) do
        local OptionValue = Option.Value
        local OptionLabel = Option.Label
        local Column = (OptionIndex - 1) % 2
        local RowIndex = math.floor((OptionIndex - 1) / 2)
        local IsUsed = IsPriorityUsedElsewhere(OptionValue, Index)

        local OptionButton = Create("TextButton", {
            Position = UDim2.fromOffset(5 + Column * 96, 5 + RowIndex * 30),
            Size = UDim2.fromOffset(91, 26),
            BackgroundColor3 = IsUsed and Colors.Panel or Colors.PanelHover,
            BorderSizePixel = 0,
            Text = OptionLabel,
            TextColor3 = IsUsed and Colors.Muted or Colors.Text,
            TextSize = 10,
            Font = Enum.Font.GothamMedium,
            AutoButtonColor = not IsUsed,
            Active = not IsUsed,
            Selectable = not IsUsed,
            ZIndex = 21,
        }, DropdownPopup)
        AddCorner(OptionButton, 4)

        OptionButton.MouseButton1Click:Connect(function()
            if IsUsed then
                return
            end

            Config.AutoStatPriority[Index] = OptionValue
            RefreshPriorityLabels()
            if DropdownPopup then
                DropdownPopup:Destroy()
                DropdownPopup = nil
            end
            OpenMenuIndex = nil
        end)
    end
end

RefreshTabs()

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

MinimizeButton.MouseButton1Click:Connect(function()
    Minimized = not Minimized
    Body.Visible = not Minimized
    TabBar.Visible = not Minimized
    Main.Size = Minimized
        and UDim2.fromOffset(340, 40)
        or (ActiveTab == "FastAttack" and UDim2.fromOffset(340, 316) or UDim2.fromOffset(340, 388))
    MinimizeButton.Text = Minimized and "+" or "—"
end)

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

local function RefreshAutoStatToggle()
    if Config.AutoStatEnabled then
        AutoStatToggleButton.Text = "ON"
        AutoStatToggleButton.TextColor3 = Colors.Text
        AutoStatToggleButton.BackgroundColor3 = Color3.fromRGB(70, 73, 80)
    else
        AutoStatToggleButton.Text = "OFF"
        AutoStatToggleButton.TextColor3 = Colors.Muted
        AutoStatToggleButton.BackgroundColor3 = Colors.PanelHover
    end
end

AutoStatToggleButton.MouseButton1Click:Connect(function()
    Config.AutoStatEnabled = not Config.AutoStatEnabled
    RefreshAutoStatToggle()

    if Config.AutoStatEnabled then
        AutoStatInfoLabel.Text = "WAITING..."
    else
        AutoStatInfoLabel.Text = "OFF"
    end
end)

RefreshToggle()
RefreshAutoStatToggle()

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

local function TryAddStat(Stat, BatchAmount)
    local function SendAmount(Amount)
        local Before = GetAvailableStatPoints()
        if Before == nil or Before <= 0 then
            return false, nil, 0
        end

        local RequestAmount = math.min(Amount, Before)
        local Success, ErrorMessage = pcall(function()
            CommF:InvokeServer("AddPoint", Stat, RequestAmount)
        end)

        if not Success then
            return false, ErrorMessage, 0
        end

        task.wait(0.35)

        local After = GetAvailableStatPoints()
        if After ~= nil and After < Before then
            return true, nil, Before - After
        end

        return false, nil, 0
    end

    local Available = GetAvailableStatPoints()
    if Available == nil or Available <= 0 then
        return false, nil, 0
    end

    local Progress, ErrorMessage, Added = SendAmount(math.min(BatchAmount, Available))
    if Progress or ErrorMessage or BatchAmount <= 1 then
        return Progress, ErrorMessage, Added
    end

    local Remaining = GetAvailableStatPoints()
    if Remaining == nil or Remaining <= 0 then
        return false, nil, 0
    end

    return SendAmount(1)
end

task.spawn(function()
    while State.Generation == Generation and ScreenGui.Parent do
        if not Config.AutoStatEnabled then
            local Available = GetAvailableStatPoints()
            if AutoStatInfoLabel and AutoStatInfoLabel.Parent then
                AutoStatInfoLabel.Text = Available == nil
                    and "WAITING..."
                    or string.format("%d POINTS", Available)
            end
            task.wait(0.5)
            continue
        end

        local Available = GetAvailableStatPoints()
        if Available == nil then
            AutoStatInfoLabel.Text = "WAITING..."
            task.wait(0.5)
            continue
        end

        if Available <= 0 then
            AutoStatInfoLabel.Text = "NO POINTS"
            task.wait(1)
            continue
        end

        local MadeProgress = false
        local HadError = nil
        local BatchAmount = math.clamp(math.floor(tonumber(Config.AutoStatAmount) or 1), 1, 1000)

        for Index = 1, 3 do
            if not Config.AutoStatEnabled then
                break
            end

            local Stat = Config.AutoStatPriority[Index]
            if Stat and Stat ~= "None" then
                local Progress, ErrorMessage, Added = TryAddStat(Stat, BatchAmount)
                if ErrorMessage then
                    HadError = ErrorMessage
                    break
                end

                if Progress then
                    MadeProgress = true
                    AutoStatInfoLabel.Text = string.format(
                        "%s +%d",
                        StatLabels[Stat] or Stat,
                        Added
                    )
                    break
                end
            end

            local Remaining = GetAvailableStatPoints()
            if Remaining == nil or Remaining <= 0 then
                break
            end
        end

        if HadError then
            AutoStatInfoLabel.Text = "FAILED"
            warn("[BF Control] AddPoint failed: " .. tostring(HadError))
            task.wait(1)
        elseif not MadeProgress then
            local Remaining = GetAvailableStatPoints()
            AutoStatInfoLabel.Text = Remaining == nil and "WAITING..." or "NO CHANGE"
            task.wait(1)
        else
            task.wait(0.05)
        end
    end
end)

warn("[BF Control] Loaded. Fast Attack is ready.");
