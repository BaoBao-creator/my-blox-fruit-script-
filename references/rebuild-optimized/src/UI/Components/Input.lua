-- Input provides a single-line text value committed when focus is lost.

return function(Context)
    assert(type(Context) == "table", "Input requires a shared Context.")
    assert(Context.UITheme, "UITheme must be initialized before UIInput.")

    local Input = {}
    Input.__index = Input

    local function Create(className, properties, parent)
        local object = Instance.new(className)
        local success, errorMessage = pcall(function()
            for property, value in pairs(properties or {}) do
                object[property] = value
            end
            object.Parent = parent
        end)
        if not success then
            object:Destroy()
            error(errorMessage, 0)
        end
        return object
    end

    function Input:_Connect(signal, callback)
        local connection = signal:Connect(callback)
        self._Connections[#self._Connections + 1] = connection
        return connection
    end

    function Input:_InvokeCallback(value, enterPressed)
        if self._Destroyed or not self._Callback then
            return not self._Destroyed
        end

        local success, errorMessage = pcall(self._Callback, value, enterPressed)
        if not success then
            warn("[UI] Input '" .. self.Name .. "' callback failed: " .. tostring(errorMessage))
            return false
        end
        return true
    end

    function Input:_SetFocused(focused)
        if self._Destroyed or not self._Stroke then
            return
        end

        self._Focused = focused
        self._Stroke.Color = focused and self._Colors.Accent or self._Colors.Border
        self._Stroke.Transparency = focused and 0 or 0.15
    end

    function Input:_Commit(enterPressed)
        if self._Destroyed then
            return false
        end

        local value = self._TextBox.Text
        if value == self._LastCommittedValue then
            return false
        end

        self._Value = value
        self._LastCommittedValue = value
        self:_InvokeCallback(value, enterPressed == true)
        return true
    end

    function Input:GetValue()
        if not self._Destroyed and self._TextBox then
            return self._TextBox.Text
        end
        return self._Value
    end

    function Input:SetValue(value, fireCallback)
        assert(type(value) == "string", "Input:SetValue expects a string.")
        assert(fireCallback == nil or type(fireCallback) == "boolean",
            "Input fireCallback must be a boolean.")
        if self._Destroyed then
            return false
        end
        if self._TextBox.Text == value then
            self._Value = value
            self._LastCommittedValue = value
            return false
        end

        self._TextBox.Text = value
        self._Value = value
        self._LastCommittedValue = value
        if fireCallback then
            self:_InvokeCallback(value, false)
        end
        return true
    end

    function Input:IsDestroyed()
        return self._Destroyed
    end

    function Input:Destroy()
        if self._Destroyed then
            return false
        end
        self._Destroyed = true

        for index = #self._Connections, 1, -1 do
            local connection = self._Connections[index]
            self._Connections[index] = nil
            if connection and connection.Connected then
                pcall(function()
                    connection:Disconnect()
                end)
            end
        end

        if self._TextBox then
            self._Value = self._TextBox.Text
        end
        if self._Root then
            pcall(function()
                self._Root:Destroy()
            end)
            self._Root = nil
        end

        local section = self._Section
        if section and not section:IsDestroyed() then
            section:_UnregisterChild(self)
        end

        self._Section = nil
        self._Callback = nil
        self._TextBox = nil
        self._Stroke = nil
        self._Colors = nil
        return true
    end

    function Input.new(section, options)
        assert(type(section) == "table", "Input.new expects a component host (Tab or Section).")
        assert(type(options) == "table", "Input.new expects an options table.")
        assert(type(section.IsDestroyed) == "function" and not section:IsDestroyed(),
            "Cannot create an Input for a destroyed component host.")
        assert(typeof(section._Content) == "Instance", "Component host container is unavailable.")

        local name = options.Name
        assert(type(name) == "string" and name:match("%S"), "Input Name must be a non-empty string.")
        assert(options.Placeholder == nil or type(options.Placeholder) == "string",
            "Input Placeholder must be a string.")
        assert(options.Default == nil or type(options.Default) == "string",
            "Input Default must be a string.")
        assert(options.Callback == nil or type(options.Callback) == "function",
            "Input Callback must be a function.")

        local placeholder = options.Placeholder or ""
        local default = options.Default or ""

        local theme = section._Theme
        local colors = theme.Colors
        local fonts = theme.Fonts
        local dimensions = theme.Dimensions
        local height = dimensions.ControlHeight or 30
        local textSize = dimensions.ControlTextSize or 13
        local cornerRadius = dimensions.ControlCornerRadius or 5

        assert(type(height) == "number" and height > 0, "Theme ControlHeight must be positive.")
        assert(type(textSize) == "number" and textSize > 0, "Theme ControlTextSize must be positive.")
        assert(colors.Control and colors.Border and colors.Text and colors.MutedText and colors.Accent,
            "Theme Input colors are incomplete.")

        local order = section:_NextComponentOrder()
        local self = setmetatable({
            Name = name,
            _Section = section,
            _Callback = options.Callback,
            _Connections = {},
            _Value = default,
            _LastCommittedValue = default,
            _Colors = colors,
            _Focused = false,
            _Destroyed = false,
        }, Input)

        local success, errorMessage = pcall(function()
            self._Root = Create("Frame", {
                Name = "Input" .. tostring(order),
                LayoutOrder = order,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
            }, section._Content)

            Create("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                HorizontalAlignment = Enum.HorizontalAlignment.Left,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 4),
            }, self._Root)

            self._NameLabel = Create("TextLabel", {
                Name = "Name",
                LayoutOrder = 1,
                Size = UDim2.new(1, 0, 0, 18),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Text = name,
                TextColor3 = colors.Text,
                TextSize = textSize,
                Font = fonts.Regular or Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Center,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, self._Root)

            self._TextBox = Create("TextBox", {
                Name = "TextBox",
                LayoutOrder = 2,
                Size = UDim2.new(1, 0, 0, height),
                BackgroundColor3 = colors.Control,
                BorderSizePixel = 0,
                ClearTextOnFocus = false,
                MultiLine = false,
                TextEditable = true,
                Text = default,
                PlaceholderText = placeholder,
                PlaceholderColor3 = colors.MutedText,
                TextColor3 = colors.Text,
                TextSize = textSize,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Center,
                Font = fonts.Regular or Enum.Font.Gotham,
            }, self._Root)

            Create("UICorner", {
                CornerRadius = UDim.new(0, cornerRadius),
            }, self._TextBox)

            self._Stroke = Create("UIStroke", {
                Color = colors.Border,
                Transparency = 0.15,
                Thickness = 1,
            }, self._TextBox)

            Create("UIPadding", {
                PaddingLeft = UDim.new(0, 9),
                PaddingRight = UDim.new(0, 9),
            }, self._TextBox)

            self:_Connect(self._TextBox.Focused, function()
                self:_SetFocused(true)
            end)
            self:_Connect(self._TextBox.FocusLost, function(enterPressed)
                self:_SetFocused(false)
                self:_Commit(enterPressed)
            end)
        end)

        if not success then
            self:Destroy()
            error("Input creation failed: " .. tostring(errorMessage), 0)
        end
        return self
    end

    return Input
end
