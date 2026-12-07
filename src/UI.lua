return function(Context)
    local LocalPlayer = Context.LocalPlayer
    local CoreGui = Context.CoreGui
    local UserInputService = Context.UserInputService
    local KeepUIConnection = Context.KeepUIConnection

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
        return Create("UIStroke", {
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
    local MainStroke = AddStroke(Main, Colors.Border, 0.15)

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

    local TopbarDivider = Create("Frame", {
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

    local function CreateTabButton(Text, X)
        local Button = Create("TextButton", {
            Position = UDim2.fromOffset(X, 4),
            Size = UDim2.fromOffset(60, 28),
            BackgroundColor3 = Colors.Panel,
            BorderSizePixel = 0,
            Text = Text,
            TextColor3 = Colors.Muted,
            TextSize = 8,
            Font = Enum.Font.GothamSemibold,
            AutoButtonColor = true,
        }, TabBar)
        AddCorner(Button, 5)
        return Button
    end

    local FarmTabButton = CreateTabButton("Farm", 8)
    local FastAttackTabButton = CreateTabButton("Attack", 74)
    local AutoStatTabButton = CreateTabButton("Stats", 140)
    local ShopTabButton = CreateTabButton("Shop", 206)
    local SettingsTabButton = CreateTabButton("Settings", 272)

    local TabDivider = Create("Frame", {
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

    local function CreatePage(Name, Visible)
        return Create("Frame", {
            Name = Name,
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Visible = Visible == true,
        }, Body)
    end

    local AutoFarmPage = CreatePage("AutoFarmPage", false)
    local FastAttackPage = CreatePage("FastAttackPage", true)
    local AutoStatPage = CreatePage("AutoStatPage", false)
    local ShopPage = CreatePage("ShopPage", false)
    local SettingsPage = CreatePage("SettingsPage", false)

    local ActiveTab = "FastAttack"
    local Minimized = false
    local ActiveSlider = nil

    local PageHeights = {
        AutoFarm = 346,
        FastAttack = 316,
        AutoStat = 388,
        Shop = 316,
        Settings = 280,
    }

    local TabButtons = {
        AutoFarm = FarmTabButton,
        FastAttack = FastAttackTabButton,
        AutoStat = AutoStatTabButton,
        Shop = ShopTabButton,
        Settings = SettingsTabButton,
    }

    local Pages = {
        AutoFarm = AutoFarmPage,
        FastAttack = FastAttackPage,
        AutoStat = AutoStatPage,
        Shop = ShopPage,
        Settings = SettingsPage,
    }

    local function RefreshTabs()
        for Name, Page in pairs(Pages) do
            Page.Visible = ActiveTab == Name
        end

        for Name, Button in pairs(TabButtons) do
            local IsActive = ActiveTab == Name
            Button.BackgroundColor3 = IsActive and Colors.PanelHover or Colors.Panel
            Button.TextColor3 = IsActive and Colors.Text or Colors.Muted
        end

        if not Minimized then
            Main.Size = UDim2.fromOffset(340, PageHeights[ActiveTab] or 316)
        end
    end

    FarmTabButton.MouseButton1Click:Connect(function()
        ActiveTab = "AutoFarm"
        RefreshTabs()
    end)

    FastAttackTabButton.MouseButton1Click:Connect(function()
        ActiveTab = "FastAttack"
        RefreshTabs()
    end)

    AutoStatTabButton.MouseButton1Click:Connect(function()
        ActiveTab = "AutoStat"
        RefreshTabs()
    end)

    ShopTabButton.MouseButton1Click:Connect(function()
        ActiveTab = "Shop"
        RefreshTabs()
    end)

    SettingsTabButton.MouseButton1Click:Connect(function()
        ActiveTab = "Settings"
        RefreshTabs()
    end)

    MinimizeButton.MouseButton1Click:Connect(function()
        Minimized = not Minimized
        Body.Visible = not Minimized
        TabBar.Visible = not Minimized
        TopbarDivider.Visible = not Minimized
        TabDivider.Visible = not Minimized
        MainStroke.Transparency = Minimized and 1 or 0.15

        Main.Size = Minimized
            and UDim2.fromOffset(340, 40)
            or UDim2.fromOffset(340, PageHeights[ActiveTab] or 316)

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

    return {
        ScreenGui = ScreenGui,
        Main = Main,
        AutoFarmPage = AutoFarmPage,
        FastAttackPage = FastAttackPage,
        AutoStatPage = AutoStatPage,
        ShopPage = ShopPage,
        SettingsPage = SettingsPage,
        Colors = Colors,
        Create = Create,
        AddCorner = AddCorner,
        AddStroke = AddStroke,
        KeepConnection = KeepUIConnection,
        SetActiveSlider = function(Slider)
            ActiveSlider = Slider
        end,
    }
end
