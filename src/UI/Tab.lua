-- Tab owns its tab button, content page, and future Section children.
-- The parent Window controls which Tab is selected.

return function(Context)
    assert(type(Context) == "table", "Tab requires a shared Context.")

    local Theme = assert(Context.UITheme, "UITheme must be initialized before UITab.")
    local SectionModule = assert(Context.UISection, "UISection must be initialized before UITab.")
    local ComponentModules = {
        Label = assert(Context.UILabel, "UILabel must be initialized before UITab."),
        Button = assert(Context.UIButton, "UIButton must be initialized before UITab."),
        Toggle = assert(Context.UIToggle, "UIToggle must be initialized before UITab."),
        Slider = assert(Context.UISlider, "UISlider must be initialized before UITab."),
        Dropdown = assert(Context.UIDropdown, "UIDropdown must be initialized before UITab."),
        Input = assert(Context.UIInput, "UIInput must be initialized before UITab."),
    }

    local Tab = {}
    Tab.__index = Tab

    local function Create(className, properties, parent)
        local object = Instance.new(className)

        for property, value in pairs(properties) do
            object[property] = value
        end

        object.Parent = parent
        return object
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

    function Tab:_Connect(signal, callback)
        local connection = signal:Connect(callback)
        self._Connections[#self._Connections + 1] = connection
        return connection
    end

    function Tab:_RegisterChild(child)
        assert(type(child) == "table" and type(child.Destroy) == "function", "Tab child must expose Destroy().")

        if self._Destroyed then
            child:Destroy()
            return false
        end

        self._Children[#self._Children + 1] = child
        return true
    end

    function Tab:_UnregisterChild(child)
        for index = #self._Children, 1, -1 do
            if self._Children[index] == child then
                table.remove(self._Children, index)
                return true
            end
        end

        return false
    end

    function Tab:_NextComponentOrder()
        self._NextContentOrder = self._NextContentOrder + 1
        return self._NextContentOrder
    end

    function Tab:_CreateComponent(kind, options)
        assert(not self._Destroyed, "Cannot create a Component for a destroyed Tab.")
        assert(type(options) == "table", "Component options must be a table.")
        local module = ComponentModules[kind]
        assert(module, "Unknown Tab component: " .. tostring(kind))

        if self._HasSection and not self._DirectComponentSeparator then
            local dimensions = self._Theme.Dimensions
            local order = self:_NextComponentOrder()
            local separator = Create("Frame", {
                Name = "TabComponentSeparator",
                LayoutOrder = order,
                Size = UDim2.new(1, 0, 0, dimensions.TabComponentSeparatorHeight or 16),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
            }, self._Page)

            Create("Frame", {
                Name = "Divider",
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.new(1, 0, 0, 1),
                BackgroundColor3 = self._Colors.Border,
                BorderSizePixel = 0,
            }, separator)

            self._DirectComponentSeparator = separator
        end

        local component = module.new(self, options)
        self:_RegisterChild(component)
        return component
    end

    function Tab:Label(options)
        return self:_CreateComponent("Label", options)
    end

    function Tab:Button(options)
        return self:_CreateComponent("Button", options)
    end

    function Tab:Toggle(options)
        return self:_CreateComponent("Toggle", options)
    end

    function Tab:Slider(options)
        return self:_CreateComponent("Slider", options)
    end

    function Tab:Dropdown(options)
        return self:_CreateComponent("Dropdown", options)
    end

    function Tab:Input(options)
        return self:_CreateComponent("Input", options)
    end

    function Tab:CreateSection(options)
        assert(not self._Destroyed, "Cannot create a Section for a destroyed Tab.")
        local section = SectionModule.new(self, options)
        self:_RegisterChild(section)
        self._HasSection = true
        return section
    end

    function Tab:SetSelected(selected)
        assert(type(selected) == "boolean", "SetSelected expects a boolean.")

        if self._Destroyed then
            return false
        end

        if self._Selected == selected then
            return true
        end

        self._Selected = selected
        self._Page.Visible = selected
        self._Button.BackgroundColor3 = selected and self._Colors.Control or self._Colors.TabBar
        self._Button.TextColor3 = selected and self._Colors.Text or self._Colors.MutedText

        return true
    end

    function Tab:Select()
        if self._Destroyed then
            return false
        end

        return self._Window:_SelectTab(self)
    end

    function Tab:IsSelected()
        return not self._Destroyed and self._Selected
    end

    function Tab:IsDestroyed()
        return self._Destroyed
    end

    function Tab:Destroy()
        if self._Destroyed then
            return false
        end

        self._Destroyed = true

        local children = self._Children
        self._Children = {}
        for index = #children, 1, -1 do
            local child = children[index]
            children[index] = nil

            if child and type(child.Destroy) == "function" then
                local success, errorMessage = pcall(child.Destroy, child)
                if not success then
                    warn("[UI] Tab child cleanup failed: " .. tostring(errorMessage))
                end
            end
        end

        DisconnectAll(self._Connections)

        if self._Button then
            self._Button:Destroy()
            self._Button = nil
        end

        if self._Page then
            self._Page:Destroy()
            self._Page = nil
        end

        local window = self._Window
        if window and not window:IsDestroyed() then
            window:_UnregisterChild(self)
        end

        self._Window = nil
        self._Theme = nil
        self._Colors = nil
        self._Content = nil
        self._DirectComponentSeparator = nil
        self._Selected = false

        return true
    end

    function Tab.new(window, options)
        assert(type(window) == "table", "Tab.new expects a Window handle.")
        assert(type(options) == "table", "Tab.new expects an options table.")
        assert(type(window.IsDestroyed) == "function" and not window:IsDestroyed(), "Cannot create a Tab for a destroyed Window.")
        assert(typeof(window.TabContainer) == "Instance", "Window.TabContainer is unavailable.")
        assert(typeof(window.ContentContainer) == "Instance", "Window.ContentContainer is unavailable.")

        local name = options.Name
        assert(type(name) == "string" and name:match("%S"), "Tab Name must be a non-empty string.")

        local theme = window._Theme or Theme
        local colors = theme.Colors
        local dimensions = theme.Dimensions
        local fonts = theme.Fonts
        assert(
            type(colors) == "table" and type(dimensions) == "table" and type(fonts) == "table",
            "Theme colors, fonts, and dimensions are required."
        )

        local buttonWidth = dimensions.TabButtonWidth or 88
        local buttonHeight = dimensions.TabButtonHeight or 26
        local textSize = dimensions.ControlTextSize or 13

        assert(type(buttonWidth) == "number" and buttonWidth > 0, "Theme TabButtonWidth must be positive.")
        assert(type(buttonHeight) == "number" and buttonHeight > 0, "Theme TabButtonHeight must be positive.")
        assert(type(textSize) == "number" and textSize > 0, "Theme ControlTextSize must be positive.")

        window._NextTabOrder = (window._NextTabOrder or 0) + 1
        local order = window._NextTabOrder
        local self = setmetatable({
            Name = name,
            _Window = window,
            _Theme = theme,
            _Colors = colors,
            _Connections = {},
            _Children = {},
            _NextContentOrder = 0,
            _HasSection = false,
            _DirectComponentSeparator = nil,
            _Selected = false,
            _Destroyed = false,
        }, Tab)

        local success, errorMessage = pcall(function()
            self._Button = Create("TextButton", {
                Name = "TabButton" .. tostring(order),
                LayoutOrder = order,
                Size = UDim2.fromOffset(buttonWidth, buttonHeight),
                BackgroundColor3 = colors.TabBar,
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = name,
                TextColor3 = colors.MutedText,
                TextSize = textSize,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Font = fonts.Regular or Enum.Font.Gotham,
            }, window.TabContainer)

            Create("UICorner", {
                CornerRadius = UDim.new(0, dimensions.ControlCornerRadius or 5),
            }, self._Button)

            self._Page = Create("ScrollingFrame", {
                Name = "TabPage" .. tostring(order),
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Active = true,
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                CanvasPosition = Vector2.zero,
                CanvasSize = UDim2.new(0, 0, 0, 0),
                ScrollingDirection = Enum.ScrollingDirection.Y,
                ScrollBarThickness = 4,
                ScrollBarImageColor3 = colors.Border,
                ScrollBarImageTransparency = 0.25,
                ElasticBehavior = Enum.ElasticBehavior.Never,
                ClipsDescendants = true,
                Visible = false,
            }, window.ContentContainer)
            self._Content = self._Page

            Create("UIPadding", {
                PaddingLeft = UDim.new(0, dimensions.TabContentPadding or 12),
                PaddingRight = UDim.new(0, dimensions.TabContentPadding or 12),
                PaddingTop = UDim.new(0, dimensions.TabContentPadding or 12),
                PaddingBottom = UDim.new(0, dimensions.TabContentPadding or 12),
            }, self._Page)

            Create("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                HorizontalAlignment = Enum.HorizontalAlignment.Left,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, dimensions.SectionSpacing or 10),
            }, self._Page)

            self:_Connect(self._Button.Activated, function()
                self:Select()
            end)
        end)

        if not success then
            self:Destroy()
            error("Tab creation failed: " .. tostring(errorMessage), 0)
        end

        return self
    end

    return Tab
end