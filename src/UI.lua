return function(Context)
    local LocalPlayer = Context.LocalPlayer
    local CoreGui = Context.CoreGui
    local UserInputService = Context.UserInputService
    local KeepUIConnection = Context.KeepUIConnection

    local MIN_WIDTH = 360
    local MIN_HEIGHT = 260
    local MAX_WIDTH = 1100
    local MAX_HEIGHT = 900
    local MINIMIZED_SIZE = 48

    local function Create(ClassName, Properties, Parent)
        local Object = Instance.new(ClassName)
        for Property, Value in pairs(Properties) do
            Object[Property] = Value
        end
        Object.Parent = Parent
        return Object
    end

    local function AddCorner(Object, Radius)
        return Create("UICorner", {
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

    -- Keep the shared UI under PlayerGui. Game-owned ModuleScripts required by
    -- feature modules can reduce the current thread's access to gethui(), which
    -- would make later UI.Create calls fail when parenting child controls.
    local GuiParent = LocalPlayer:WaitForChild("PlayerGui")

    -- Remove stale copies from both the current parent and older builds that
    -- preferred gethui() / CoreGui, preventing duplicate windows after reload.
    local LegacyParents = {GuiParent}
    if type(gethui) == "function" then
        local Success, Result = pcall(gethui)
        if Success and Result and Result ~= GuiParent then
            LegacyParents[#LegacyParents + 1] = Result
        end
    end
    if CoreGui and CoreGui ~= GuiParent then
        LegacyParents[#LegacyParents + 1] = CoreGui
    end

    local SeenParents = {}
    for _, Parent in ipairs(LegacyParents) do
        if Parent and not SeenParents[Parent] then
            SeenParents[Parent] = true
            pcall(function()
                local Existing = Parent:FindFirstChild("BFCoreUI")
                if Existing then
                    Existing:Destroy()
                end
            end)
        end
    end

    local ScreenGui = Create("ScreenGui", {
        Name = "BFCoreUI",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        DisplayOrder = 900,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, GuiParent)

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
        AnchorPoint = Vector2.new(0, 0),
        Position = UDim2.new(0.5, -230, 0, 90),
        Size = UDim2.fromOffset(460, 430),
        BackgroundColor3 = Colors.Background,
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, ScreenGui)
    local MainCorner = AddCorner(Main, 9)
    AddStroke(Main, Colors.Border, 0.15)

    local Topbar = Create("Frame", {
        Name = "Topbar",
        Size = UDim2.new(1, 0, 0, 42),
        BackgroundColor3 = Colors.Background,
        BorderSizePixel = 0,
    }, Main)

    local DragArea = Create("TextButton", {
        Name = "DragArea",
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, -48, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        Active = true,
    }, Topbar)

    local TitleLabel = Create("TextLabel", {
        Position = UDim2.fromOffset(14, 0),
        Size = UDim2.new(1, -70, 1, 0),
        BackgroundTransparency = 1,
        Text = "BF Control",
        TextColor3 = Colors.Text,
        TextSize = 13,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 2,
    }, Topbar)

    local MinimizeButton = Create("TextButton", {
        Name = "MinimizeButton",
        Position = UDim2.new(1, -38, 0, 7),
        Size = UDim2.fromOffset(28, 28),
        BackgroundColor3 = Colors.Panel,
        BorderSizePixel = 0,
        Text = "—",
        TextColor3 = Colors.Muted,
        TextSize = 14,
        Font = Enum.Font.GothamMedium,
        AutoButtonColor = true,
        ZIndex = 3,
    }, Topbar)
    local MinimizeCorner = AddCorner(MinimizeButton, 6)

    local TopbarDivider = Create("Frame", {
        Position = UDim2.new(0, 12, 0, 41),
        Size = UDim2.new(1, -24, 0, 1),
        BackgroundColor3 = Colors.Border,
        BorderSizePixel = 0,
    }, Main)

    local TabBar = Create("Frame", {
        Name = "TabBar",
        Position = UDim2.fromOffset(0, 42),
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
    }, Main)

    Create("UIPadding", {
        PaddingLeft = UDim.new(0, 8),
        PaddingRight = UDim.new(0, 8),
    }, TabBar)

    Create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        HorizontalAlignment = Enum.HorizontalAlignment.Center,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
    }, TabBar)

    local function CreateTabButton(Text, Order)
        local Button = Create("TextButton", {
            LayoutOrder = Order,
            Size = UDim2.new(1 / 8, -8, 0, 30),
            BackgroundColor3 = Colors.Panel,
            BorderSizePixel = 0,
            Text = Text,
            TextColor3 = Colors.Muted,
            TextSize = 10,
            Font = Enum.Font.GothamSemibold,
            AutoButtonColor = true,
        }, TabBar)
        AddCorner(Button, 5)
        return Button
    end

    local FarmTabButton = CreateTabButton("Farm", 1)
    local FastAttackTabButton = CreateTabButton("Attack", 2)
    local MiscTabButton = CreateTabButton("Misc", 3)
    local ShopTabButton = CreateTabButton("Shop", 4)
    local FruitTabButton = CreateTabButton("Fruit", 5)
    local RaidTabButton = CreateTabButton("Raid", 6)
    local SettingsTabButton = CreateTabButton("Settings", 7)
    local TeleportTabButton = CreateTabButton("Teleport", 8)

    local TabDivider = Create("Frame", {
        Position = UDim2.fromOffset(12, 80),
        Size = UDim2.new(1, -24, 0, 1),
        BackgroundColor3 = Colors.Border,
        BorderSizePixel = 0,
    }, Main)

    local Body = Create("Frame", {
        Name = "Body",
        Position = UDim2.fromOffset(0, 82),
        Size = UDim2.new(1, 0, 1, -82),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
    }, Main)

    local function CreatePage(Name, Visible)
        return Create("ScrollingFrame", {
            Name = Name,
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Visible = Visible == true,
            Active = true,
            ClipsDescendants = true,
            CanvasPosition = Vector2.zero,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollingDirection = Enum.ScrollingDirection.Y,
            ScrollBarThickness = 4,
            ScrollBarImageColor3 = Colors.Muted,
            ScrollBarImageTransparency = 0.35,
            ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
        }, Body)
    end

    local AutoFarmPage = CreatePage("AutoFarmPage", false)
    local FastAttackPage = CreatePage("FastAttackPage", true)
    local MiscPage = CreatePage("MiscPage", false)
    local ShopPage = CreatePage("ShopPage", false)
    local FruitPage = CreatePage("FruitPage", false)
    local RaidPage = CreatePage("RaidPage", false)
    local SettingsPage = CreatePage("SettingsPage", false)
    local TeleportPage = CreatePage("TeleportPage", false)

    local ResizeHandle = Create("TextButton", {
        Name = "ResizeHandle",
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -3, 1, -3),
        Size = UDim2.fromOffset(22, 22),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        Active = true,
        ZIndex = 10,
    }, Main)

    for Index = 1, 3 do
        Create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 2 + Index * 2, 0.5, 2 + Index * 2),
            Size = UDim2.fromOffset(9, 1),
            Rotation = -45,
            BackgroundColor3 = Colors.Muted,
            BorderSizePixel = 0,
            ZIndex = 11,
        }, ResizeHandle)
    end

    local ActiveTab = "FastAttack"
    local Minimized = false
    local ActiveSlider = nil
    local Dragging = false
    local Resizing = false
    local DragStart = nil
    local DragStartPosition = nil
    local ResizeStart = nil
    local ResizeStartSize = nil
    local ExpandedSize = Vector2.new(460, 430)

    local TabButtons = {
        AutoFarm = FarmTabButton,
        FastAttack = FastAttackTabButton,
        Misc = MiscTabButton,
        Shop = ShopTabButton,
        Fruit = FruitTabButton,
        Raid = RaidTabButton,
        Settings = SettingsTabButton,
        Teleport = TeleportTabButton,
    }

    local Pages = {
        AutoFarm = AutoFarmPage,
        FastAttack = FastAttackPage,
        Misc = MiscPage,
        Shop = ShopPage,
        Fruit = FruitPage,
        Raid = RaidPage,
        Settings = SettingsPage,
        Teleport = TeleportPage,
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
    end

    local function GetViewportSize()
        local Viewport = ScreenGui.AbsoluteSize
        if Viewport.X <= 0 or Viewport.Y <= 0 then
            local Camera = workspace.CurrentCamera
            if Camera then
                Viewport = Camera.ViewportSize
            end
        end
        return Viewport
    end

    local function SetMinimized(Value)
        local ShouldMinimize = Value == true
        if Minimized == ShouldMinimize then
            return
        end

        if ShouldMinimize then
            local CurrentSize = Main.AbsoluteSize
            if CurrentSize.X >= MIN_WIDTH and CurrentSize.Y >= MIN_HEIGHT then
                ExpandedSize = CurrentSize
            end

            Minimized = true
            Body.Visible = false
            TabBar.Visible = false
            TopbarDivider.Visible = false
            TabDivider.Visible = false
            ResizeHandle.Visible = false
            DragArea.Visible = false
            TitleLabel.Visible = false

            Topbar.Size = UDim2.fromOffset(MINIMIZED_SIZE, MINIMIZED_SIZE)
            Main.Size = UDim2.fromOffset(MINIMIZED_SIZE, MINIMIZED_SIZE)
            MainCorner.CornerRadius = UDim.new(0, 15)
            MinimizeButton.Position = UDim2.fromOffset(0, 0)
            MinimizeButton.Size = UDim2.fromOffset(MINIMIZED_SIZE, MINIMIZED_SIZE)
            MinimizeButton.BackgroundColor3 = Colors.Panel
            MinimizeButton.Text = "BF"
            MinimizeButton.TextColor3 = Colors.Text
            MinimizeButton.TextSize = 13
            MinimizeCorner.CornerRadius = UDim.new(0, 15)
        else
            Minimized = false
            Main.Size = UDim2.fromOffset(ExpandedSize.X, ExpandedSize.Y)
            Topbar.Size = UDim2.new(1, 0, 0, 42)
            MainCorner.CornerRadius = UDim.new(0, 9)
            MinimizeButton.Position = UDim2.new(1, -38, 0, 7)
            MinimizeButton.Size = UDim2.fromOffset(28, 28)
            MinimizeButton.BackgroundColor3 = Colors.Panel
            MinimizeButton.Text = "—"
            MinimizeButton.TextColor3 = Colors.Muted
            MinimizeButton.TextSize = 14
            MinimizeCorner.CornerRadius = UDim.new(0, 6)

            Body.Visible = true
            TabBar.Visible = true
            TopbarDivider.Visible = true
            TabDivider.Visible = true
            ResizeHandle.Visible = true
            DragArea.Visible = true
            TitleLabel.Visible = true

            local Viewport = GetViewportSize()
            local CurrentPosition = Main.AbsolutePosition
            local NewX = math.clamp(
                CurrentPosition.X,
                8,
                math.max(8, Viewport.X - ExpandedSize.X - 8)
            )
            local NewY = math.clamp(
                CurrentPosition.Y,
                8,
                math.max(8, Viewport.Y - ExpandedSize.Y - 8)
            )
            Main.Position = UDim2.fromOffset(NewX, NewY)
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

    MiscTabButton.MouseButton1Click:Connect(function()
        ActiveTab = "Misc"
        RefreshTabs()
    end)

    ShopTabButton.MouseButton1Click:Connect(function()
        ActiveTab = "Shop"
        RefreshTabs()
    end)

    FruitTabButton.MouseButton1Click:Connect(function()
        ActiveTab = "Fruit"
        RefreshTabs()
    end)

    RaidTabButton.MouseButton1Click:Connect(function()
        ActiveTab = "Raid"
        RefreshTabs()
    end)

    SettingsTabButton.MouseButton1Click:Connect(function()
        ActiveTab = "Settings"
        RefreshTabs()
    end)

    TeleportTabButton.MouseButton1Click:Connect(function()
        ActiveTab = "Teleport"
        RefreshTabs()
    end)

    local function IsPrimaryInput(Input)
        return Input.UserInputType == Enum.UserInputType.MouseButton1
            or Input.UserInputType == Enum.UserInputType.Touch
    end

    local function IsPointerMove(Input)
        return Input.UserInputType == Enum.UserInputType.MouseMovement
            or Input.UserInputType == Enum.UserInputType.Touch
    end

    local function GetPointer(Input)
        return Vector2.new(Input.Position.X, Input.Position.Y)
    end

    -- The restore button doubles as the drag handle while the window is minimized.
    -- A small movement threshold separates dragging from a normal click.
    local MinimizePressInput = nil
    local MinimizePressStart = nil
    local MinimizePressPosition = nil
    local MinimizeButtonMoved = false

    MinimizeButton.InputBegan:Connect(function(Input)
        if not IsPrimaryInput(Input) then
            return
        end

        MinimizePressInput = Input
        MinimizePressStart = GetPointer(Input)
        MinimizePressPosition = Main.AbsolutePosition
        MinimizeButtonMoved = false
    end)

    DragArea.InputBegan:Connect(function(Input)
        if IsPrimaryInput(Input) and not Minimized then
            Dragging = true
            DragStart = GetPointer(Input)
            DragStartPosition = Main.AbsolutePosition
        end
    end)

    ResizeHandle.InputBegan:Connect(function(Input)
        if IsPrimaryInput(Input) and not Minimized then
            Resizing = true
            ResizeStart = GetPointer(Input)
            ResizeStartSize = Main.AbsoluteSize
        end
    end)

    KeepUIConnection(UserInputService.InputChanged:Connect(function(Input)
        if ActiveSlider and IsPointerMove(Input) then
            ActiveSlider.SetFromX(Input.Position.X)
        end

        if MinimizePressInput and Minimized
            and MinimizePressStart and MinimizePressPosition
            and IsPointerMove(Input) then
            local Delta = GetPointer(Input) - MinimizePressStart
            if Delta.Magnitude >= 6 then
                MinimizeButtonMoved = true

                local Viewport = GetViewportSize()
                local NewX = math.clamp(
                    MinimizePressPosition.X + Delta.X,
                    8,
                    math.max(8, Viewport.X - MINIMIZED_SIZE - 8)
                )
                local NewY = math.clamp(
                    MinimizePressPosition.Y + Delta.Y,
                    8,
                    math.max(8, Viewport.Y - MINIMIZED_SIZE - 8)
                )
                Main.Position = UDim2.fromOffset(NewX, NewY)
            end
        end

        if Dragging and DragStart and IsPointerMove(Input) then
            local Delta = GetPointer(Input) - DragStart
            local Viewport = GetViewportSize()
            local NewX = math.clamp(
                DragStartPosition.X + Delta.X,
                8,
                math.max(8, Viewport.X - Main.AbsoluteSize.X - 8)
            )
            local NewY = math.clamp(
                DragStartPosition.Y + Delta.Y,
                8,
                math.max(8, Viewport.Y - Main.AbsoluteSize.Y - 8)
            )
            Main.Position = UDim2.fromOffset(NewX, NewY)
        end

        if Resizing and ResizeStart and ResizeStartSize and IsPointerMove(Input) then
            local Delta = GetPointer(Input) - ResizeStart
            local Viewport = GetViewportSize()
            local AvailableWidth = math.max(
                MIN_WIDTH,
                Viewport.X - Main.AbsolutePosition.X - 8
            )
            local AvailableHeight = math.max(
                MIN_HEIGHT,
                Viewport.Y - Main.AbsolutePosition.Y - 8
            )
            local MaximumWidth = math.min(MAX_WIDTH, AvailableWidth)
            local MaximumHeight = math.min(MAX_HEIGHT, AvailableHeight)

            local NewWidth = math.clamp(
                ResizeStartSize.X + Delta.X,
                MIN_WIDTH,
                MaximumWidth
            )
            local NewHeight = math.clamp(
                ResizeStartSize.Y + Delta.Y,
                MIN_HEIGHT,
                MaximumHeight
            )

            ExpandedSize = Vector2.new(NewWidth, NewHeight)
            Main.Size = UDim2.fromOffset(NewWidth, NewHeight)
        end
    end))

    KeepUIConnection(UserInputService.InputEnded:Connect(function(Input)
        local IsMinimizeRelease = MinimizePressInput ~= nil
            and (
                (MinimizePressInput.UserInputType == Enum.UserInputType.MouseButton1
                    and Input.UserInputType == Enum.UserInputType.MouseButton1)
                or (MinimizePressInput.UserInputType == Enum.UserInputType.Touch
                    and Input.UserInputType == Enum.UserInputType.Touch)
            )

        if IsMinimizeRelease then
            local WasMinimized = Minimized
            local WasDragged = MinimizeButtonMoved

            MinimizePressInput = nil
            MinimizePressStart = nil
            MinimizePressPosition = nil
            MinimizeButtonMoved = false

            if not WasDragged then
                SetMinimized(not WasMinimized)
            end
        end

        if IsPrimaryInput(Input) then
            ActiveSlider = nil
            Dragging = false
            Resizing = false
            DragStart = nil
            ResizeStart = nil
            ResizeStartSize = nil
        end
    end))

    RefreshTabs()

    return {
        ScreenGui = ScreenGui,
        Main = Main,
        AutoFarmPage = AutoFarmPage,
        FastAttackPage = FastAttackPage,
        MiscPage = MiscPage,
        ShopPage = ShopPage,
        FruitPage = FruitPage,
        RaidPage = RaidPage,
        SettingsPage = SettingsPage,
        TeleportPage = TeleportPage,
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
