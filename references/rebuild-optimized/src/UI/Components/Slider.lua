-- Slider provides a bounded numeric value with event-driven mouse/touch dragging.

return function(Context)
    assert(type(Context) == "table", "Slider requires a shared Context.")
    assert(Context.UITheme, "UITheme must be initialized before UISlider.")

    local UserInputService = Context.UserInputService or game:GetService("UserInputService")
    local Slider = {}
    Slider.__index = Slider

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

    local function IsFiniteNumber(value)
        return type(value) == "number"
            and value == value
            and value > -math.huge
            and value < math.huge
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

    local function FormatValue(value)
        return string.format("%.6f", value):gsub("0+$", ""):gsub("%.$", "")
    end

    function Slider:_Connect(signal, callback)
        local connection = signal:Connect(callback)
        self._Connections[#self._Connections + 1] = connection
        return connection
    end

    function Slider:_NormalizeValue(value)
        assert(IsFiniteNumber(value), "Slider value must be a finite number.")

        value = math.clamp(value, self.Min, self.Max)
        local steps = math.floor((value - self.Min) / self.Step + 0.5)
        local snapped = self.Min + steps * self.Step

        if math.abs(self.Max - value) < math.abs(snapped - value) then
            snapped = self.Max
        end

        return math.clamp(snapped, self.Min, self.Max)
    end

    function Slider:_UpdateVisual()
        local alpha = (self._Value - self.Min) / (self.Max - self.Min)
        self._Fill.Size = UDim2.new(alpha, 0, 1, 0)
        self._Knob.Position = UDim2.new(alpha, 0, 0.5, 0)
        self._ValueLabel.Text = FormatValue(self._Value)
    end

    function Slider:_InvokeCallback()
        if self._Destroyed or not self._Callback then
            return not self._Destroyed
        end

        local success, errorMessage = pcall(self._Callback, self._Value)
        if not success then
            warn("[UI] Slider '" .. self.Name .. "' callback failed: " .. tostring(errorMessage))
            return false
        end
        return true
    end

    function Slider:_SetValue(value, fireCallback)
        assert(fireCallback == nil or type(fireCallback) == "boolean", "Slider fireCallback must be a boolean.")
        if self._Destroyed then
            return false
        end

        local normalized = self:_NormalizeValue(value)
        if self._Value == normalized then
            return false
        end

        self._Value = normalized
        self:_UpdateVisual()
        if fireCallback then
            self:_InvokeCallback()
        end
        return true
    end

    function Slider:SetValue(value, fireCallback)
        return self:_SetValue(value, fireCallback)
    end

    function Slider:GetValue()
        return self._Value
    end

    function Slider:_UpdateFromPosition(x)
        if self._Destroyed or not self._Dragging then
            return false
        end

        local left = self._TrackLine.AbsolutePosition.X
        local width = self._TrackLine.AbsoluteSize.X
        if width <= 0 then
            return false
        end

        local alpha = math.clamp((x - left) / width, 0, 1)
        local value = self.Min + alpha * (self.Max - self.Min)
        return self:_SetValue(value, true)
    end

    function Slider:_EndDrag()
        self._Dragging = false
        self._DragInput = nil
    end

    function Slider:_OnInputChanged(input)
        if not self._Dragging then
            return
        end

        if input.UserInputType == Enum.UserInputType.MouseMovement then
            self:_UpdateFromPosition(input.Position.X)
        elseif self._DragInput and input == self._DragInput then
            self:_UpdateFromPosition(input.Position.X)
        end
    end

    function Slider:IsDestroyed()
        return self._Destroyed
    end

    function Slider:Destroy()
        if self._Destroyed then
            return false
        end
        self._Destroyed = true
        self:_EndDrag()
        DisconnectAll(self._Connections)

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
        self._TrackInput = nil
        self._TrackLine = nil
        self._Fill = nil
        self._Knob = nil
        self._ValueLabel = nil
        return true
    end

    function Slider.new(section, options)
        assert(type(section) == "table", "Slider.new expects a component host (Tab or Section).")
        assert(type(options) == "table", "Slider.new expects an options table.")
        assert(type(section.IsDestroyed) == "function" and not section:IsDestroyed(), "Cannot create a Slider for a destroyed component host.")
        assert(typeof(section._Content) == "Instance", "Component host container is unavailable.")

        local name = options.Name
        assert(type(name) == "string" and name:match("%S"), "Slider Name must be a non-empty string.")
        assert(options.Callback == nil or type(options.Callback) == "function", "Slider Callback must be a function.")

        local minimum = options.Min
        if minimum == nil then
            minimum = 0
        end
        local maximum = options.Max
        if maximum == nil then
            maximum = 100
        end
        local step = options.Step
        if step == nil then
            step = 1
        end
        local default = options.Default
        if default == nil then
            default = minimum
        end

        assert(IsFiniteNumber(minimum), "Slider Min must be a finite number.")
        assert(IsFiniteNumber(maximum) and maximum > minimum, "Slider Max must be finite and greater than Min.")
        assert(IsFiniteNumber(step) and step > 0, "Slider Step must be a finite positive number.")
        assert(IsFiniteNumber(default), "Slider Default must be a finite number.")

        local theme = section._Theme
        local colors = theme.Colors
        local fonts = theme.Fonts
        local dimensions = theme.Dimensions
        local height = dimensions.SliderHeight or 44
        local textSize = dimensions.ControlTextSize or 13
        local trackHeight = dimensions.SliderTrackHeight or 6
        local knobSize = dimensions.SliderKnobSize or 14

        assert(type(height) == "number" and height >= 30, "Theme SliderHeight must be at least 30.")
        assert(type(textSize) == "number" and textSize > 0, "Theme ControlTextSize must be positive.")
        assert(type(trackHeight) == "number" and trackHeight > 0, "Theme SliderTrackHeight must be positive.")
        assert(type(knobSize) == "number" and knobSize >= trackHeight, "Theme SliderKnobSize is invalid.")
        assert(colors.Accent and colors.Control and colors.Border and colors.Text and colors.MutedText, "Theme Slider colors are incomplete.")

        local order = section:_NextComponentOrder()
        local self = setmetatable({
            Name = name,
            Min = minimum,
            Max = maximum,
            Step = step,
            _Section = section,
            _Callback = options.Callback,
            _Connections = {},
            _KnobSize = knobSize,
            _Value = minimum,
            _Dragging = false,
            _Destroyed = false,
        }, Slider)

        local success, errorMessage = pcall(function()
            self._Root = Create("Frame", {
                Name = "Slider" .. tostring(order),
                LayoutOrder = order,
                Size = UDim2.new(1, 0, 0, height),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
            }, section._Content)

            self._NameLabel = Create("TextLabel", {
                Name = "Name",
                Size = UDim2.new(1, -64, 0, 18),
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

            self._ValueLabel = Create("TextLabel", {
                Name = "Value",
                Position = UDim2.new(1, -58, 0, 0),
                Size = UDim2.fromOffset(58, 18),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Text = "",
                TextColor3 = colors.MutedText,
                TextSize = textSize,
                Font = fonts.Regular or Enum.Font.Gotham,
                TextXAlignment = Enum.TextXAlignment.Right,
                TextYAlignment = Enum.TextYAlignment.Center,
            }, self._Root)

            self._TrackInput = Create("TextButton", {
                Name = "TrackInput",
                Position = UDim2.fromOffset(0, 19),
                Size = UDim2.new(1, 0, 0, height - 19),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = "",
                Active = true,
            }, self._Root)

            self._TrackLine = Create("Frame", {
                Name = "Track",
                Position = UDim2.new(0, knobSize / 2, 0.5, -trackHeight / 2),
                Size = UDim2.new(1, -knobSize, 0, trackHeight),
                BackgroundColor3 = colors.Control,
                BorderSizePixel = 0,
                ZIndex = 1,
            }, self._TrackInput)

            Create("UICorner", {
                CornerRadius = UDim.new(1, 0),
            }, self._TrackLine)

            self._Fill = Create("Frame", {
                Name = "Fill",
                Size = UDim2.new(0, 0, 1, 0),
                BackgroundColor3 = colors.Accent,
                BorderSizePixel = 0,
                ZIndex = 2,
            }, self._TrackLine)

            Create("UICorner", {
                CornerRadius = UDim.new(1, 0),
            }, self._Fill)

            self._Knob = Create("Frame", {
                Name = "Knob",
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.fromOffset(knobSize, knobSize),
                BackgroundColor3 = colors.Text,
                BorderSizePixel = 0,
                ZIndex = 3,
            }, self._TrackInput)

            Create("UICorner", {
                CornerRadius = UDim.new(1, 0),
            }, self._Knob)

            self._Value = self:_NormalizeValue(default)
            self:_UpdateVisual()

            self:_Connect(self._TrackInput.InputBegan, function(input)
                local inputType = input.UserInputType
                if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
                    return
                end

                self._Dragging = true
                self._DragInput = inputType == Enum.UserInputType.Touch and input or nil
                self:_UpdateFromPosition(input.Position.X)
            end)

            self:_Connect(UserInputService.InputChanged, function(input)
                self:_OnInputChanged(input)
            end)

            self:_Connect(UserInputService.InputEnded, function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1
                    or (self._DragInput and input == self._DragInput) then
                    self:_EndDrag()
                end
            end)

            self:_Connect(UserInputService.WindowFocusReleased, function()
                self:_EndDrag()
            end)
        end)

        if not success then
            self:Destroy()
            error("Slider creation failed: " .. tostring(errorMessage), 0)
        end
        return self
    end

    return Slider
end