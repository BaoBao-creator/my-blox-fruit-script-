return function(Context)
    local Config = Context.Config
    local State = Context.State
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

    local FastAttackTabButton = Create("TextButton", {
        Position = UDim2.fromOffset(12, 4),
        Size = UDim2.fromOffset(101, 28),
        BackgroundColor3 = Colors.PanelHover,
        BorderSizePixel = 0,
        Text = "Fast Attack",
        TextColor3 = Colors.Text,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, TabBar)
    AddCorner(FastAttackTabButton, 5)

    local AutoStatTabButton = Create("TextButton", {
        Position = UDim2.fromOffset(119, 4),
        Size = UDim2.fromOffset(101, 28),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
        Text = "Auto Stat",
        TextColor3 = Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, TabBar)
    AddCorner(AutoStatTabButton, 5)

    local AutoFarmTabButton = Create("TextButton", {
        Position = UDim2.fromOffset(226, 4),
        Size = UDim2.fromOffset(102, 28),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
        Text = "Auto Farm",
        TextColor3 = Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        AutoButtonColor = true,
    }, TabBar)
    AddCorner(AutoFarmTabButton, 5)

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

    local FastAttackPage = Create("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
    }, Body)

    local AutoStatPage = Create("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Visible = false,
    }, Body)

    local AutoFarmPage = Create("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Visible = false,
    }, Body)

    local ActiveTab = "FastAttack"
    local Minimized = false
    local ActiveSlider = nil

    local function RefreshTabs()
        local IsFastAttack = ActiveTab == "FastAttack"
        local IsAutoStat = ActiveTab == "AutoStat"
        local IsAutoFarm = ActiveTab == "AutoFarm"

        FastAttackPage.Visible = IsFastAttack
        AutoStatPage.Visible = IsAutoStat
        AutoFarmPage.Visible = IsAutoFarm

        FastAttackTabButton.BackgroundColor3 = IsFastAttack and Colors.PanelHover or Colors.Panel
        FastAttackTabButton.TextColor3 = IsFastAttack and Colors.Text or Colors.Muted
        AutoStatTabButton.BackgroundColor3 = IsAutoStat and Colors.PanelHover or Colors.Panel
        AutoStatTabButton.TextColor3 = IsAutoStat and Colors.Text or Colors.Muted
        AutoFarmTabButton.BackgroundColor3 = IsAutoFarm and Colors.PanelHover or Colors.Panel
        AutoFarmTabButton.TextColor3 = IsAutoFarm and Colors.Text or Colors.Muted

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

    AutoFarmTabButton.MouseButton1Click:Connect(function()
        ActiveTab = "AutoFarm"
        RefreshTabs()
    end)

    MinimizeButton.MouseButton1Click:Connect(function()
        Minimized = not Minimized
        Body.Visible = not Minimized
        TabBar.Visible = not Minimized

        -- Hide both separators so the collapsed window has a clean edge.
        TopbarDivider.Visible = not Minimized
        TabDivider.Visible = not Minimized
        MainStroke.Transparency = Minimized and 1 or 0.15

        Main.Size = Minimized
            and UDim2.fromOffset(340, 40)
            or (ActiveTab == "FastAttack"
                and UDim2.fromOffset(340, 316)
                or UDim2.fromOffset(340, 388))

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
        FastAttackPage = FastAttackPage,
        AutoStatPage = AutoStatPage,
        AutoFarmPage = AutoFarmPage,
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
