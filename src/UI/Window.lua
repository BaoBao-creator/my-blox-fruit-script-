-- Main UI window.
-- The factory receives shared runtime context and returns a reusable constructor.

return function(Context)
    assert(type(Context) == "table", "Window requires a shared Context.")

    local Players = game:GetService("Players")
    local UserInputService = Context.UserInputService or game:GetService("UserInputService")
    local Workspace = Context.Workspace or workspace
    local Theme = assert(Context.UITheme, "UITheme must be initialized before UIWindow.")
    local TabModule = assert(Context.UITab, "UITab must be initialized before UIWindow.")

    local WINDOW_GUI_NAME = "MyBloxFruitScriptUI"
    local MIN_WINDOW_WIDTH = 240
    local MIN_WINDOW_HEIGHT = 180
    local WINDOW_EDGE_PADDING = 12

    local Window = {}
    Window.__index = Window

    local function Create(className, properties, parent)
        local object = Instance.new(className)

        for property, value in pairs(properties or {}) do
            object[property] = value
        end

        object.Parent = parent
        return object
    end

    local function ResolveParent(options)
        if options.Parent ~= nil then
            assert(typeof(options.Parent) == "Instance", "Window Parent must be a Roblox Instance.")
            return options.Parent
        end

        local player = Context.LocalPlayer or Players.LocalPlayer
        assert(player, "Cannot create UI before LocalPlayer is available.")

        local playerGui = player:FindFirstChildOfClass("PlayerGui")
        if not playerGui then
            local success, result = pcall(function()
                return player:WaitForChild("PlayerGui", 10)
            end)

            if success then
                playerGui = result
            end
        end

        assert(playerGui, "PlayerGui was not available; the UI window could not be created.")
        return playerGui
    end

    local function GetViewportSize()
        local camera = Workspace.CurrentCamera
        if camera then
            return camera.ViewportSize
        end

        return Vector2.new(800, 600)
    end

    local function DisconnectAll(connections)
        for index = #connections, 1, -1 do
            local connection = connections[index]
            connections[index] = nil

            if connection and connection.Connected then
                pcall(function()
                    connection:Disconnect()
                end)
            end
        end
    end

    function Window:_Connect(signal, callback)
        local connection = signal:Connect(callback)
        self._Connections[#self._Connections + 1] = connection
        return connection
    end

    function Window:_RegisterChild(child)
        assert(not self._Destroyed, "Cannot add a child to a destroyed Window.")
        assert(type(child) == "table" and type(child.Destroy) == "function", "Window child must expose Destroy().")

        self._Children[#self._Children + 1] = child
        return child
    end

    function Window:_UnregisterChild(child)
        local wasSelected = self._SelectedTab == child
        local removed = false

        for index = #self._Children, 1, -1 do
            if self._Children[index] == child then
                table.remove(self._Children, index)
                removed = true
                break
            end
        end

        if removed and wasSelected then
            self._SelectedTab = nil

            for _, candidate in ipairs(self._Children) do
                if type(candidate.SetSelected) == "function" then
                    self:_SelectTab(candidate)
                    break
                end
            end
        end

        return removed
    end

    function Window:_SelectTab(selectedTab)
        if self._Destroyed then
            return false
        end

        local isChild = false
        for _, child in ipairs(self._Children) do
            if child == selectedTab and type(child.SetSelected) == "function" then
                isChild = true
                break
            end
        end

        if not isChild then
            return false
        end

        self._SelectedTab = selectedTab
        for _, child in ipairs(self._Children) do
            if type(child.SetSelected) == "function" then
                child:SetSelected(child == selectedTab)
            end
        end

        return true
    end

    function Window:CreateTab(options)
        assert(not self._Destroyed, "Cannot create a Tab for a destroyed Window.")

        local tab = TabModule.new(self, options)
        self:_RegisterChild(tab)

        if not self._SelectedTab then
            self:_SelectTab(tab)
        end

        return tab
    end

    function Window:_BeginDrag(input)
        if self._Destroyed or not self._Visible or self._Resizing then
            return
        end

        local inputType = input.UserInputType
        if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
            return
        end

        self._Dragging = true
        self._DragInput = inputType == Enum.UserInputType.Touch and input or nil
        self._DragStart = input.Position
        self._DragStartPosition = self._Frame.Position
    end

    function Window:_UpdateDrag(position)
        if not self._Dragging or self._Destroyed or not self._Visible then
            return
        end

        local delta = position - self._DragStart
        local viewport = GetViewportSize()

        local x = self._DragStartPosition.X.Offset + delta.X
        local y = self._DragStartPosition.Y.Offset + delta.Y

        x = math.max(0, math.min(x, math.max(0, viewport.X - self._Width)))
        y = math.max(0, math.min(y, math.max(0, viewport.Y - self._Height)))

        self._Frame.Position = UDim2.fromOffset(x, y)
    end

    function Window:_EndDrag()
        self._Dragging = false
        self._DragInput = nil
        self._DragStart = nil
        self._DragStartPosition = nil
    end

    function Window:_IsToggleButtonHit(position)
        if self._Destroyed or not self._ToggleButton.Visible then
            return false
        end

        local buttonPosition = self._ToggleButton.AbsolutePosition
        local buttonSize = self._ToggleButton.AbsoluteSize

        return position.X >= buttonPosition.X
            and position.X <= buttonPosition.X + buttonSize.X
            and position.Y >= buttonPosition.Y
            and position.Y <= buttonPosition.Y + buttonSize.Y
    end

    function Window:_BeginToggleButtonDrag(input)
        if self._Destroyed then
            return
        end

        local inputType = input.UserInputType
        if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
            return
        end

        self._ToggleButtonDragging = true
        self._ToggleButtonDragInput = inputType == Enum.UserInputType.Touch and input or nil
        self._ToggleButtonDragStart = input.Position

        local buttonPosition = self._ToggleButton.AbsolutePosition
        local buttonSize = self._ToggleButton.AbsoluteSize
        self._ToggleButtonDragStartPosition = Vector2.new(
            buttonPosition.X,
            buttonPosition.Y + buttonSize.Y / 2
        )
        self._ToggleButtonMoved = false
    end

    function Window:_UpdateToggleButtonDrag(position)
        if not self._ToggleButtonDragging or self._Destroyed then
            return
        end

        local delta = position - self._ToggleButtonDragStart
        if not self._ToggleButtonMoved and delta.Magnitude < 4 then
            return
        end

        self._ToggleButtonMoved = true

        local viewport = GetViewportSize()
        local buttonSize = self._ToggleButton.AbsoluteSize
        local halfHeight = buttonSize.Y / 2
        local maxX = math.max(0, viewport.X - buttonSize.X)
        local maxY = math.max(halfHeight, viewport.Y - halfHeight)
        local x = self._ToggleButtonDragStartPosition.X + delta.X
        local y = self._ToggleButtonDragStartPosition.Y + delta.Y

        x = math.max(0, math.min(x, maxX))
        y = math.max(halfHeight, math.min(y, maxY))

        self._ToggleButton.Position = UDim2.fromOffset(x, y)
    end

    function Window:_EndToggleButtonDrag(toggleOnClick)
        if not self._ToggleButtonDragging then
            return
        end

        local shouldToggle = toggleOnClick and not self._ToggleButtonMoved

        self._ToggleButtonDragging = false
        self._ToggleButtonDragInput = nil
        self._ToggleButtonDragStart = nil
        self._ToggleButtonDragStartPosition = nil
        self._ToggleButtonMoved = false

        if shouldToggle then
            self:ToggleVisible()
        end
    end

    function Window:_BeginResize(input)
        if self._Destroyed or not self._Visible or self._Dragging then
            return
        end

        local inputType = input.UserInputType
        if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
            return
        end

        self._Resizing = true
        self._ResizeInput = inputType == Enum.UserInputType.Touch and input or nil
        self._ResizeStart = input.Position
        self._ResizeStartWidth = self._Width
        self._ResizeStartHeight = self._Height
    end

    function Window:_UpdateResize(position)
        if not self._Resizing or self._Destroyed or not self._Visible then
            return
        end

        local delta = position - self._ResizeStart
        local viewport = GetViewportSize()
        local windowPosition = self._Frame.AbsolutePosition
        local maxWidth = math.max(
            self._MinWidth,
            math.floor(viewport.X - windowPosition.X - WINDOW_EDGE_PADDING)
        )
        local maxHeight = math.max(
            self._MinHeight,
            math.floor(viewport.Y - windowPosition.Y - WINDOW_EDGE_PADDING)
        )

        self._Width = math.max(
            self._MinWidth,
            math.min(math.floor(self._ResizeStartWidth + delta.X), maxWidth)
        )
        self._Height = math.max(
            self._MinHeight,
            math.min(math.floor(self._ResizeStartHeight + delta.Y), maxHeight)
        )

        self._Frame.Size = UDim2.fromOffset(self._Width, self._Height)
    end

    function Window:_EndResize()
        self._Resizing = false
        self._ResizeInput = nil
        self._ResizeStart = nil
        self._ResizeStartWidth = nil
        self._ResizeStartHeight = nil
    end

    function Window:SetVisible(visible)
        assert(type(visible) == "boolean", "SetVisible expects a boolean.")

        if self._Destroyed or self._Visible == visible then
            return false
        end

        self._Visible = visible
        self._Frame.Visible = visible

        if not visible then
            self:_EndDrag()
            self:_EndResize()
        end

        return true
    end

    function Window:ToggleVisible()
        return self:SetVisible(not self._Visible)
    end

    function Window:IsVisible()
        return not self._Destroyed and self._Visible
    end

    -- Backward-compatible aliases: minimized means the main Window is hidden.
    function Window:SetMinimized(minimized)
        assert(type(minimized) == "boolean", "SetMinimized expects a boolean.")
        return self:SetVisible(not minimized)
    end

    function Window:ToggleMinimized()
        return self:ToggleVisible()
    end

    function Window:IsMinimized()
        return not self._Visible
    end

    function Window:IsDestroyed()
        return self._Destroyed
    end

    function Window:Destroy()
        if self._Destroyed then
            return false
        end

        self._Destroyed = true
        self:_EndDrag()
        self:_EndResize()
        self:_EndToggleButtonDrag(false)

        local children = self._Children
        self._Children = {}
        self._SelectedTab = nil

        for index = #children, 1, -1 do
            local child = children[index]
            children[index] = nil

            if child and type(child.Destroy) == "function" then
                local success, errorMessage = pcall(child.Destroy, child)
                if not success then
                    warn("[UI] Window child cleanup failed: " .. tostring(errorMessage))
                end
            end
        end

        DisconnectAll(self._Connections)

        if self._ScreenGui then
            pcall(function()
                self._ScreenGui:Destroy()
            end)
        end

        self._ScreenGui = nil
        self._Frame = nil
        self._Body = nil
        self._MinimizeButton = nil
        self._ToggleButton = nil
        self._ResizeHandle = nil
        self._Theme = nil
        self.TabContainer = nil
        self.ContentContainer = nil

        return true
    end

    local function BuildWindow(self, options)
        local theme = options.Theme or Theme
        assert(
            type(theme) == "table"
                and type(theme.Colors) == "table"
                and type(theme.Fonts) == "table"
                and type(theme.Dimensions) == "table",
            "Window Theme must define Colors, Fonts, and Dimensions."
        )

        local dimensions = theme.Dimensions
        local colors = theme.Colors
        local fonts = theme.Fonts
        self._Theme = theme

        local requestedWidth = options.Width or dimensions.WindowWidth
        local requestedHeight = options.Height or dimensions.WindowHeight

        assert(
            type(requestedWidth) == "number"
                and requestedWidth == requestedWidth
                and requestedWidth > 0
                and requestedWidth < math.huge,
            "Window Width must be a finite positive number."
        )
        assert(
            type(requestedHeight) == "number"
                and requestedHeight == requestedHeight
                and requestedHeight > 0
                and requestedHeight < math.huge,
            "Window Height must be a finite positive number."
        )

        local title = options.Title or "My Blox Fruit Script"
        assert(type(title) == "string", "Window Title must be a string.")

        local parent = ResolveParent(options)

        -- Clean up a leftover copy from an earlier loader execution.
        for _, child in ipairs(parent:GetChildren()) do
            if child:IsA("ScreenGui") and child.Name == WINDOW_GUI_NAME then
                child:Destroy()
            end
        end

        local viewport = GetViewportSize()
        self._Width = math.min(math.floor(requestedWidth), math.max(200, viewport.X - 24))
        self._Height = math.min(math.floor(requestedHeight), math.max(140, viewport.Y - 24))
        self._MinWidth = math.min(MIN_WINDOW_WIDTH, self._Width)
        self._MinHeight = math.min(MIN_WINDOW_HEIGHT, self._Height)
        self._TitleBarHeight = dimensions.TitleBarHeight
        self._TabBarHeight = dimensions.TabBarHeight

        local screenGui = Instance.new("ScreenGui")
        screenGui.Name = WINDOW_GUI_NAME
        screenGui.ResetOnSpawn = false
        screenGui.IgnoreGuiInset = true

        local displayOrder = tonumber(options.DisplayOrder) or 10
        if displayOrder ~= displayOrder or displayOrder == math.huge or displayOrder == -math.huge then
            displayOrder = 10
        end
        screenGui.DisplayOrder = math.floor(math.max(0, math.min(1000, displayOrder)))
        screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

        self._ScreenGui = screenGui

        local parentSuccess, parentError = pcall(function()
            screenGui.Parent = parent
        end)

        if not parentSuccess then
            screenGui:Destroy()
            self._ScreenGui = nil
            error("Could not parent the UI ScreenGui: " .. tostring(parentError), 0)
        end

        self._Frame = Create("Frame", {
            Name = "Window",
            AnchorPoint = Vector2.new(0, 0),
            Position = UDim2.fromOffset(
                math.max(0, (viewport.X - self._Width) / 2),
                math.max(0, (viewport.Y - self._Height) / 2)
            ),
            Size = UDim2.fromOffset(self._Width, self._Height),
            BackgroundColor3 = colors.Window,
            BorderSizePixel = 0,
            ClipsDescendants = true,
        }, screenGui)

        self._ToggleButton = Create("TextButton", {
            Name = "ToggleButton",
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.fromOffset(46, 32),
            BackgroundColor3 = colors.Control,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = "UI",
            TextColor3 = colors.Text,
            TextSize = 12,
            Font = fonts.Semibold,
            Active = true,
            Visible = true,
            ZIndex = 20,
        }, screenGui)

        Create("UICorner", {
            CornerRadius = UDim.new(0, 6),
        }, self._ToggleButton)

        Create("UICorner", {
            CornerRadius = UDim.new(0, dimensions.WindowCornerRadius),
        }, self._Frame)

        Create("UIStroke", {
            Color = colors.Border,
            Transparency = 0.3,
            Thickness = 1,
        }, self._Frame)

        local titleBar = Create("Frame", {
            Name = "TitleBar",
            Size = UDim2.new(1, 0, 0, self._TitleBarHeight),
            BackgroundColor3 = colors.TitleBar,
            BorderSizePixel = 0,
        }, self._Frame)

        local dragHandle = Create("Frame", {
            Name = "DragHandle",
            Size = UDim2.new(1, -40, 1, 0),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Active = true,
        }, titleBar)

        Create("TextLabel", {
            Name = "Title",
            Position = UDim2.fromOffset(12, 0),
            Size = UDim2.new(1, -12, 1, 0),
            BackgroundTransparency = 1,
            Text = title,
            TextColor3 = colors.Text,
            TextSize = dimensions.TitleTextSize,
            Font = fonts.Semibold,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Center,
        }, dragHandle)

        self._MinimizeButton = Create("TextButton", {
            Name = "MinimizeButton",
            Position = UDim2.new(1, -38, 0, 6),
            Size = UDim2.fromOffset(28, 26),
            BackgroundColor3 = colors.Control,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = "",
            Active = true,
            ZIndex = 3,
        }, titleBar)

        Create("UICorner", {
            CornerRadius = UDim.new(0, 5),
        }, self._MinimizeButton)

        Create("UIStroke", {
            Color = colors.MutedText,
            Transparency = 0.15,
            Thickness = 1,
        }, self._MinimizeButton)

        local minimizeIcon = Create("Frame", {
            Name = "MinimizeIcon",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(12, 2),
            BackgroundColor3 = colors.Text,
            BorderSizePixel = 0,
            ZIndex = 4,
        }, self._MinimizeButton)

        Create("UICorner", {
            CornerRadius = UDim.new(1, 0),
        }, minimizeIcon)

        self._Body = Create("Frame", {
            Name = "Body",
            Position = UDim2.fromOffset(0, self._TitleBarHeight),
            Size = UDim2.new(1, 0, 1, -self._TitleBarHeight),
            BackgroundColor3 = colors.Content,
            BorderSizePixel = 0,
        }, self._Frame)

        self.TabContainer = Create("ScrollingFrame", {
            Name = "TabContainer",
            Size = UDim2.new(1, 0, 0, self._TabBarHeight),
            BackgroundColor3 = colors.TabBar,
            BorderSizePixel = 0,
            Active = true,
            AutomaticCanvasSize = Enum.AutomaticSize.X,
            CanvasPosition = Vector2.zero,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            ScrollingDirection = Enum.ScrollingDirection.X,
            ScrollBarThickness = 0,
            ElasticBehavior = Enum.ElasticBehavior.Never,
            ClipsDescendants = true,
        }, self._Body)

        Create("UIPadding", {
            PaddingLeft = UDim.new(0, dimensions.TabSpacing),
            PaddingRight = UDim.new(0, dimensions.TabSpacing),
        }, self.TabContainer)

        Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Left,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, dimensions.TabSpacing),
        }, self.TabContainer)

        self.ContentContainer = Create("Frame", {
            Name = "ContentContainer",
            Position = UDim2.fromOffset(0, self._TabBarHeight),
            Size = UDim2.new(1, 0, 1, -self._TabBarHeight),
            BackgroundColor3 = colors.Content,
            BorderSizePixel = 0,
            ClipsDescendants = true,
        }, self._Body)

        self._ResizeHandle = Create("TextButton", {
            Name = "ResizeHandle",
            Position = UDim2.new(1, -18, 1, -18),
            Size = UDim2.fromOffset(18, 18),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = "",
            Active = true,
            ZIndex = 5,
        }, self._Frame)

        for index = 1, 3 do
            Create("Frame", {
                Name = "GripLine" .. index,
                Position = UDim2.fromOffset(5 + (index - 1) * 3, 12 - (index - 1) * 3),
                Size = UDim2.fromOffset(7, 1),
                Rotation = -45,
                BackgroundColor3 = colors.MutedText,
                BorderSizePixel = 0,
                ZIndex = 6,
            }, self._ResizeHandle)
        end

        self:_Connect(dragHandle.InputBegan, function(input)
            self:_BeginDrag(input)
        end)

        self:_Connect(UserInputService.InputBegan, function(input)
            if self._Destroyed or self._ToggleButtonDragging then
                return
            end

            if input.UserInputType ~= Enum.UserInputType.MouseButton1
                and input.UserInputType ~= Enum.UserInputType.Touch then
                return
            end

            if self:_IsToggleButtonHit(input.Position) then
                self:_BeginToggleButtonDrag(input)
            end
        end)

        self:_Connect(UserInputService.InputChanged, function(input)
            if self._ToggleButtonDragging then
                if input.UserInputType == Enum.UserInputType.MouseMovement then
                    self:_UpdateToggleButtonDrag(input.Position)
                elseif self._ToggleButtonDragInput and input == self._ToggleButtonDragInput then
                    self:_UpdateToggleButtonDrag(input.Position)
                end
                return
            end

            if self._Resizing then
                if input.UserInputType == Enum.UserInputType.MouseMovement then
                    self:_UpdateResize(input.Position)
                elseif self._ResizeInput and input == self._ResizeInput then
                    self:_UpdateResize(input.Position)
                end
                return
            end

            if not self._Dragging then
                return
            end

            if input.UserInputType == Enum.UserInputType.MouseMovement then
                self:_UpdateDrag(input.Position)
            elseif self._DragInput and input == self._DragInput then
                self:_UpdateDrag(input.Position)
            end
        end)

        self:_Connect(UserInputService.InputEnded, function(input)
            if self._ToggleButtonDragging then
                if input.UserInputType == Enum.UserInputType.MouseButton1
                    or (self._ToggleButtonDragInput and input == self._ToggleButtonDragInput) then
                    self:_EndToggleButtonDrag(true)
                end
            end

            if input.UserInputType == Enum.UserInputType.MouseButton1 then
                self:_EndDrag()
                self:_EndResize()
                return
            end

            if self._DragInput and input == self._DragInput then
                self:_EndDrag()
            end
            if self._ResizeInput and input == self._ResizeInput then
                self:_EndResize()
            end
        end)

        self:_Connect(UserInputService.WindowFocusReleased, function()
            self:_EndDrag()
            self:_EndResize()
            self:_EndToggleButtonDrag(false)
        end)

        self:_Connect(self._MinimizeButton.Activated, function()
            self:SetVisible(false)
        end)

        self:_Connect(self._ResizeHandle.InputBegan, function(input)
            self:_BeginResize(input)
        end)
    end

    function Window.new(options)
        if options == nil then
            options = {}
        end

        assert(type(options) == "table", "Window.new expects an options table.")

        local self = setmetatable({
            _Connections = {},
            _Children = {},
            _Destroyed = false,
            _Visible = true,
            _Dragging = false,
            _Resizing = false,
            _ToggleButtonDragging = false,
        }, Window)

        local success, errorMessage = pcall(function()
            BuildWindow(self, options)
        end)

        if not success then
            self:Destroy()
            error("Window creation failed: " .. tostring(errorMessage), 0)
        end

        return self
    end

    return Window
end
