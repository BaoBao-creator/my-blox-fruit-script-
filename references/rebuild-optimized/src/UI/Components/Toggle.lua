-- Toggle owns its boolean state and synchronizes the row and switch visuals.

return function(Context)
    assert(type(Context) == "table", "Toggle requires a shared Context.")
    assert(Context.UITheme, "UITheme must be initialized before UIToggle.")

    local Toggle = {}
    Toggle.__index = Toggle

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

    function Toggle:_Connect(signal, callback)
        local connection = signal:Connect(callback)
        self._Connections[#self._Connections + 1] = connection
        return connection
    end

    function Toggle:_UpdateVisual()
        self._Track.BackgroundColor3 = self._Value and self._Colors.Accent or self._Colors.Control
        self._Knob.Position = self._Value
            and UDim2.new(1, -self._KnobSize - 2, 0, 2)
            or UDim2.fromOffset(2, 2)
    end

    function Toggle:_SetInteractionState(state)
        if self._Destroyed or not self._Row then
            return
        end

        self._InteractionState = state
        if state == "Pressed" then
            self._Row.BackgroundColor3 = self._Colors.ControlPressed or self._Colors.Control
            self._Row.BackgroundTransparency = 0.45
        elseif state == "Hover" then
            self._Row.BackgroundColor3 = self._Colors.ControlHover or self._Colors.Control
            self._Row.BackgroundTransparency = 0.72
        else
            self._Row.BackgroundColor3 = self._Colors.Control
            self._Row.BackgroundTransparency = 1
        end
    end

    function Toggle:_InvokeCallback()
        if self._Destroyed or not self._Callback then
            return not self._Destroyed
        end
        local success, errorMessage = pcall(self._Callback, self._Value)
        if not success then
            warn("[UI] Toggle '" .. self.Name .. "' callback failed: " .. tostring(errorMessage))
            return false
        end
        return true
    end

    function Toggle:_SetValue(value, fireCallback)
        assert(type(value) == "boolean", "Toggle value must be a boolean.")
        assert(fireCallback == nil or type(fireCallback) == "boolean", "Toggle fireCallback must be a boolean.")
        if self._Destroyed then
            return false
        end
        if self._Value == value then
            return false
        end

        self._Value = value
        self:_UpdateVisual()
        if fireCallback then
            self:_InvokeCallback()
        end
        return true
    end

    function Toggle:SetValue(value, fireCallback)
        return self:_SetValue(value, fireCallback)
    end

    function Toggle:GetValue()
        return self._Value
    end

    function Toggle:IsDestroyed()
        return self._Destroyed
    end

    function Toggle:Destroy()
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

        if self._Row then
            pcall(function()
                self._Row:Destroy()
            end)
            self._Row = nil
        end

        local section = self._Section
        if section and not section:IsDestroyed() then
            section:_UnregisterChild(self)
        end
        self._Section = nil
        self._Callback = nil
        self._Track = nil
        self._Knob = nil
        self._Colors = nil
        return true
    end

    function Toggle.new(section, options)
        assert(type(section) == "table", "Toggle.new expects a component host (Tab or Section).")
        assert(type(options) == "table", "Toggle.new expects an options table.")
        assert(type(section.IsDestroyed) == "function" and not section:IsDestroyed(), "Cannot create a Toggle for a destroyed component host.")
        assert(typeof(section._Content) == "Instance", "Component host container is unavailable.")

        local name = options.Name
        assert(type(name) == "string" and name:match("%S"), "Toggle Name must be a non-empty string.")
        assert(options.Callback == nil or type(options.Callback) == "function", "Toggle Callback must be a function.")

        local default = options.Default
        if default == nil then
            default = false
        end
        assert(type(default) == "boolean", "Toggle Default must be a boolean.")

        local theme = section._Theme
        local colors = theme.Colors
        local fonts = theme.Fonts
        local dimensions = theme.Dimensions
        local height = dimensions.ControlHeight or 30
        local textSize = dimensions.ControlTextSize or 13
        local trackWidth = dimensions.ToggleWidth or 36
        local trackHeight = dimensions.ToggleHeight or 18
        local knobSize = dimensions.ToggleKnobSize or 14
        local cornerRadius = dimensions.ControlCornerRadius or 5

        assert(type(height) == "number" and height > 0, "Theme ControlHeight must be positive.")
        assert(type(textSize) == "number" and textSize > 0, "Theme ControlTextSize must be positive.")
        assert(type(knobSize) == "number" and knobSize > 0, "Theme ToggleKnobSize must be positive.")
        assert(type(trackWidth) == "number" and trackWidth >= knobSize + 4, "Theme ToggleWidth is too small.")
        assert(type(trackHeight) == "number" and trackHeight >= knobSize + 4 and trackHeight <= height, "Theme ToggleHeight is invalid.")
        assert(colors.Accent and colors.Control and colors.Text, "Theme Toggle colors are incomplete.")

        local order = section:_NextComponentOrder()
        local self = setmetatable({
            Name = name,
            _Section = section,
            _Callback = options.Callback,
            _Colors = colors,
            _KnobSize = knobSize,
            _Value = default,
            _Connections = {},
            _InteractionState = "Idle",
            _Hovering = false,
            _Destroyed = false,
        }, Toggle)

        local success, errorMessage = pcall(function()
            self._Row = Create("TextButton", {
                Name = "Toggle" .. tostring(order),
                LayoutOrder = order,
                Size = UDim2.new(1, 0, 0, height),
                BackgroundColor3 = colors.ControlHover or colors.Control,
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = name,
                TextColor3 = colors.Text,
                TextSize = textSize,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                Font = fonts.Regular or Enum.Font.Gotham,
            }, section._Content)

            Create("UIPadding", {
                PaddingRight = UDim.new(0, trackWidth + 12),
            }, self._Row)

            self._Track = Create("Frame", {
                Name = "SwitchTrack",
                Position = UDim2.new(1, -trackWidth, 0, (height - trackHeight) / 2),
                Size = UDim2.fromOffset(trackWidth, trackHeight),
                BackgroundColor3 = colors.Control,
                BorderSizePixel = 0,
            }, self._Row)

            Create("UICorner", {
                CornerRadius = UDim.new(0, trackHeight / 2),
            }, self._Track)

            self._Knob = Create("Frame", {
                Name = "SwitchKnob",
                Position = UDim2.fromOffset(2, 2),
                Size = UDim2.fromOffset(knobSize, knobSize),
                BackgroundColor3 = colors.Text,
                BorderSizePixel = 0,
            }, self._Track)

            Create("UICorner", {
                CornerRadius = UDim.new(1, 0),
            }, self._Knob)

            Create("UICorner", {
                CornerRadius = UDim.new(0, cornerRadius),
            }, self._Row)

            self:_UpdateVisual()
            self:_Connect(self._Row.MouseEnter, function()
                self._Hovering = true
                self:_SetInteractionState("Hover")
            end)
            self:_Connect(self._Row.MouseLeave, function()
                self._Hovering = false
                self:_SetInteractionState("Idle")
            end)
            self:_Connect(self._Row.InputBegan, function(input)
                local inputType = input.UserInputType
                if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
                    self:_SetInteractionState("Pressed")
                end
            end)
            self:_Connect(self._Row.InputEnded, function(input)
                local inputType = input.UserInputType
                if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
                    if inputType == Enum.UserInputType.Touch then
                        self:_SetInteractionState("Idle")
                    else
                        self:_SetInteractionState(self._Hovering and "Hover" or "Idle")
                    end
                end
            end)
            self:_Connect(self._Row.Activated, function()
                if self._InteractionState == "Pressed" then
                    self:_SetInteractionState(self._Hovering and "Hover" or "Idle")
                end
                self:_SetValue(not self._Value, true)
            end)
        end)
        if not success then
            self:Destroy()
            error("Toggle creation failed: " .. tostring(errorMessage), 0)
        end
        return self
    end

    return Toggle
end