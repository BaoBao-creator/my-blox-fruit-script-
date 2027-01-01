-- Button executes its callback when activated by the user.

return function(Context)
    assert(type(Context) == "table", "Button requires a shared Context.")
    assert(Context.UITheme, "UITheme must be initialized before UIButton.")

    local Button = {}
    Button.__index = Button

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

    function Button:_Connect(signal, callback)
        local connection = signal:Connect(callback)
        self._Connections[#self._Connections + 1] = connection
        return connection
    end

    function Button:_SetInteractionState(state)
        if self._Destroyed or not self._Button then
            return
        end

        self._InteractionState = state
        if state == "Pressed" then
            self._Button.BackgroundColor3 = self._Colors.ControlPressed or self._Colors.Control
        elseif state == "Hover" then
            self._Button.BackgroundColor3 = self._Colors.ControlHover or self._Colors.Control
        else
            self._Button.BackgroundColor3 = self._Colors.Control
        end
    end

    function Button:_InvokeCallback()
        if self._Destroyed then
            return false
        end
        if not self._Callback then
            return true
        end

        local success, errorMessage = pcall(self._Callback)
        if not success then
            warn("[UI] Button '" .. self.Name .. "' callback failed: " .. tostring(errorMessage))
            return false
        end
        return true
    end

    function Button:IsDestroyed()
        return self._Destroyed
    end

    function Button:Destroy()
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

        if self._Button then
            pcall(function()
                self._Button:Destroy()
            end)
            self._Button = nil
        end

        local section = self._Section
        if section and not section:IsDestroyed() then
            section:_UnregisterChild(self)
        end
        self._Section = nil
        self._Callback = nil
        self._Colors = nil
        return true
    end

    function Button.new(section, options)
        assert(type(section) == "table", "Button.new expects a component host (Tab or Section).")
        assert(type(options) == "table", "Button.new expects an options table.")
        assert(type(section.IsDestroyed) == "function" and not section:IsDestroyed(), "Cannot create a Button for a destroyed component host.")
        assert(typeof(section._Content) == "Instance", "Component host container is unavailable.")

        local name = options.Name
        assert(type(name) == "string" and name:match("%S"), "Button Name must be a non-empty string.")
        assert(options.Callback == nil or type(options.Callback) == "function", "Button Callback must be a function.")

        local theme = section._Theme
        local colors = theme.Colors
        local fonts = theme.Fonts
        local dimensions = theme.Dimensions
        local height = dimensions.ControlHeight or 30
        local textSize = dimensions.ControlTextSize or 13
        local cornerRadius = dimensions.ControlCornerRadius or 5
        assert(type(height) == "number" and height > 0, "Theme ControlHeight must be positive.")
        assert(type(textSize) == "number" and textSize > 0, "Theme ControlTextSize must be positive.")

        local order = section:_NextComponentOrder()
        local self = setmetatable({
            Name = name,
            _Section = section,
            _Callback = options.Callback,
            _Connections = {},
            _Colors = colors,
            _InteractionState = "Idle",
            _Hovering = false,
            _Destroyed = false,
        }, Button)

        local success, errorMessage = pcall(function()
            self._Button = Create("TextButton", {
                Name = "Button" .. tostring(order),
                LayoutOrder = order,
                Size = UDim2.new(1, 0, 0, height),
                BackgroundColor3 = colors.Control,
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = name,
                TextColor3 = colors.Text,
                TextSize = textSize,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Font = fonts.Regular or Enum.Font.Gotham,
            }, section._Content)

            Create("UICorner", {
                CornerRadius = UDim.new(0, cornerRadius),
            }, self._Button)

            self:_Connect(self._Button.MouseEnter, function()
                self._Hovering = true
                self:_SetInteractionState("Hover")
            end)
            self:_Connect(self._Button.MouseLeave, function()
                self._Hovering = false
                self:_SetInteractionState("Idle")
            end)
            self:_Connect(self._Button.InputBegan, function(input)
                local inputType = input.UserInputType
                if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
                    self:_SetInteractionState("Pressed")
                end
            end)
            self:_Connect(self._Button.InputEnded, function(input)
                local inputType = input.UserInputType
                if inputType == Enum.UserInputType.Touch then
                    self:_SetInteractionState("Idle")
                elseif inputType == Enum.UserInputType.MouseButton1 then
                    self:_SetInteractionState(self._Hovering and "Hover" or "Idle")
                end
            end)
            self:_Connect(self._Button.Activated, function()
                if self._InteractionState == "Pressed" then
                    self:_SetInteractionState(self._Hovering and "Hover" or "Idle")
                end
                self:_InvokeCallback()
            end)
        end)
        if not success then
            self:Destroy()
            error("Button creation failed: " .. tostring(errorMessage), 0)
        end
        return self
    end

    return Button
end