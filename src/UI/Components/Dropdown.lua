-- Dropdown supports single or multi selection through one reusable popover control.

return function(Context)
    assert(type(Context) == "table", "Dropdown requires a shared Context.")
    assert(Context.UITheme, "UITheme must be initialized before UIDropdown.")

    local UserInputService = Context.UserInputService or game:GetService("UserInputService")
    local Workspace = Context.Workspace or workspace
    local Dropdown = {}
    Dropdown.__index = Dropdown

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

    local function ValidateOptions(options)
        assert(type(options) == "table", "Dropdown Options must be an array of strings.")

        local count = 0
        local maxIndex = 0
        local seen = {}
        local copy = {}

        for index, value in pairs(options) do
            assert(type(index) == "number" and index >= 1 and index % 1 == 0,
                "Dropdown Options must be a dense array.")
            assert(type(value) == "string" and value:match("%S"),
                "Dropdown options must be non-empty strings.")
            assert(not seen[value], "Dropdown options must be unique.")
            seen[value] = true
            count = count + 1
            maxIndex = math.max(maxIndex, index)
            copy[index] = value
        end

        assert(maxIndex == count, "Dropdown Options must not contain gaps.")
        return copy, seen, count
    end

    local function ValidateValues(values, optionLookup)
        assert(type(values) == "table", "Dropdown multi-choice values must be an array of strings.")

        local count = 0
        local maxIndex = 0
        local selected = {}

        for index, value in pairs(values) do
            assert(type(index) == "number" and index >= 1 and index % 1 == 0,
                "Dropdown multi-choice values must be a dense array.")
            assert(type(value) == "string" and optionLookup[value],
                "Every selected value must match an available Dropdown option.")
            assert(not selected[value], "Dropdown selected values must be unique.")
            selected[value] = true
            count = count + 1
            maxIndex = math.max(maxIndex, index)
        end

        assert(maxIndex == count, "Dropdown selected values must not contain gaps.")
        return selected
    end

    local function SameSelection(left, right)
        for value, selected in pairs(left) do
            if selected and not right[value] then
                return false
            end
        end
        for value, selected in pairs(right) do
            if selected and not left[value] then
                return false
            end
        end
        return true
    end

    local function IsPointInside(guiObject, position)
        if not guiObject or not guiObject.Visible then
            return false
        end

        local absolutePosition = guiObject.AbsolutePosition
        local absoluteSize = guiObject.AbsoluteSize
        return position.X >= absolutePosition.X
            and position.X <= absolutePosition.X + absoluteSize.X
            and position.Y >= absolutePosition.Y
            and position.Y <= absolutePosition.Y + absoluteSize.Y
    end

    function Dropdown:_Connect(signal, callback)
        local connection = signal:Connect(callback)
        self._Connections[#self._Connections + 1] = connection
        return connection
    end

    function Dropdown:_ConnectOpen(signal, callback)
        local connection = signal:Connect(callback)
        self._OpenConnections[#self._OpenConnections + 1] = connection
        return connection
    end

    function Dropdown:_GetSelectedValues()
        local values = {}
        for _, option in ipairs(self._Options) do
            if self._Selected[option] then
                values[#values + 1] = option
            end
        end
        return values
    end

    function Dropdown:_UpdateVisual()
        if self.MultiChoice then
            local selectedCount = #self:_GetSelectedValues()
            self._ValueLabel.Text = selectedCount > 0
                and (tostring(selectedCount) .. " selected")
                or (self._OptionCount == 0 and "No options" or "Select...")
            self._ValueLabel.TextColor3 = selectedCount > 0 and self._Colors.Text or self._Colors.MutedText
        else
            self._ValueLabel.Text = self._Value
                or (self._OptionCount == 0 and "No options" or "Select...")
            self._ValueLabel.TextColor3 = self._Value and self._Colors.Text or self._Colors.MutedText
        end

        self._SelectButton.Active = self._OptionCount > 0
    end

    function Dropdown:_UpdateOptionVisuals()
        for index, entry in ipairs(self._OptionEntries) do
            local selected = self.MultiChoice
                and self._Selected[self._Options[index]] == true
                or (not self.MultiChoice and self._Options[index] == self._Value)

            if self.MultiChoice then
                entry.Row.BackgroundColor3 = self._Colors.Content
                entry.Check.BackgroundColor3 = selected and self._Colors.Accent or self._Colors.Control
                entry.CheckStroke.Color = selected and self._Colors.Accent or self._Colors.Border
                entry.Mark.Text = selected and "✓" or ""
            else
                entry.Row.BackgroundColor3 = selected and self._Colors.Accent or self._Colors.Content
            end
        end
    end

    function Dropdown:_InvokeCallback()
        if self._Destroyed or not self._Callback then
            return not self._Destroyed
        end

        local value = self.MultiChoice and self:_GetSelectedValues() or self._Value
        local success, errorMessage = pcall(self._Callback, value)
        if not success then
            warn("[UI] Dropdown '" .. self.Name .. "' callback failed: " .. tostring(errorMessage))
            return false
        end
        return true
    end

    function Dropdown:_UpdatePopoverPosition()
        if self._Destroyed or not self._Expanded then
            return false
        end

        local camera = Workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
        local anchorPosition = self._SelectButton.AbsolutePosition
        local anchorSize = self._SelectButton.AbsoluteSize
        local anchorCenter = anchorPosition + anchorSize / 2
        if not self._Tab or not IsPointInside(self._Tab._Page, anchorCenter) then
            self:SetOpen(false)
            return false
        end

        local padding = 8
        local gap = 4
        local desiredHeight = math.min(
            self._OptionCount * self._OptionHeight + 8,
            self._MaxListHeight
        )

        local width = math.min(math.max(anchorSize.X, 140), math.max(1, viewport.X - padding * 2))
        local x = math.clamp(anchorPosition.X, padding, math.max(padding, viewport.X - width - padding))
        local spaceBelow = math.max(0, viewport.Y - anchorPosition.Y - anchorSize.Y - padding)
        local spaceAbove = math.max(0, anchorPosition.Y - padding)
        local placeBelow = spaceBelow >= desiredHeight or spaceBelow >= spaceAbove
        local availableHeight = placeBelow and spaceBelow or spaceAbove
        local height = math.max(1, math.min(desiredHeight, availableHeight))
        local y = placeBelow
            and (anchorPosition.Y + anchorSize.Y + gap)
            or (anchorPosition.Y - height - gap)

        y = math.clamp(y, padding, math.max(padding, viewport.Y - height - padding))

        self._OptionsFrame.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
        self._OptionsFrame.Size = UDim2.fromOffset(math.floor(width), math.floor(height))
        return true
    end

    function Dropdown:_HandleOutsideInput(position)
        if not self._Expanded or self._Destroyed then
            return false
        end

        if IsPointInside(self._SelectButton, position)
            or IsPointInside(self._OptionsFrame, position) then
            return false
        end

        self:SetOpen(false)
        return true
    end

    function Dropdown:_UpdateOptionLayout()
        self._OptionsFrame.CanvasPosition = Vector2.zero
        if self._Expanded then
            self:_UpdatePopoverPosition()
        else
            self._OptionsFrame.Size = UDim2.new(1, 0, 0, 0)
        end
    end

    function Dropdown:_SetValue(value, fireCallback)
        assert(not self.MultiChoice, "SetValue is only available when MultiChoice is false.")
        assert(fireCallback == nil or type(fireCallback) == "boolean",
            "Dropdown fireCallback must be a boolean.")
        if self._Destroyed then
            return false
        end

        if value ~= nil then
            assert(type(value) == "string" and self._OptionLookup[value],
                "Dropdown value must match one of its options.")
        else
            assert(self._OptionCount == 0, "Dropdown cannot clear a selection while options are available.")
        end

        if self._Value == value then
            self:SetOpen(false)
            return false
        end

        self._Value = value
        self:_UpdateVisual()
        self:_UpdateOptionVisuals()
        self:SetOpen(false)

        if fireCallback then
            self:_InvokeCallback()
        end
        return true
    end

    function Dropdown:SetValue(value, fireCallback)
        return self:_SetValue(value, fireCallback)
    end

    function Dropdown:GetValue()
        assert(not self.MultiChoice, "GetValue is only available when MultiChoice is false.")
        return self._Value
    end

    function Dropdown:_SetValues(values, fireCallback)
        assert(self.MultiChoice, "SetValues is only available when MultiChoice is true.")
        assert(fireCallback == nil or type(fireCallback) == "boolean",
            "Dropdown fireCallback must be a boolean.")
        if self._Destroyed then
            return false
        end

        local selected = ValidateValues(values, self._OptionLookup)
        if SameSelection(self._Selected, selected) then
            return false
        end

        self._Selected = selected
        self:_UpdateVisual()
        self:_UpdateOptionVisuals()

        if fireCallback then
            self:_InvokeCallback()
        end
        return true
    end

    function Dropdown:SetValues(values, fireCallback)
        return self:_SetValues(values, fireCallback)
    end

    function Dropdown:GetValues()
        assert(self.MultiChoice, "GetValues is only available when MultiChoice is true.")
        if self._Destroyed then
            return {}
        end
        return self:_GetSelectedValues()
    end

    function Dropdown:_ToggleOption(optionValue, fireCallback)
        if self._Destroyed then
            return false
        end
        assert(type(optionValue) == "string" and self._OptionLookup[optionValue],
            "Dropdown option must match an available option.")
        assert(fireCallback == nil or type(fireCallback) == "boolean",
            "Dropdown fireCallback must be a boolean.")
        if self.MultiChoice then
            local nextSelected = {}
            for selectedValue, selected in pairs(self._Selected) do
                if selected then
                    nextSelected[selectedValue] = true
                end
            end
            nextSelected[optionValue] = not nextSelected[optionValue]
            self._Selected = nextSelected
            self:_UpdateVisual()
            self:_UpdateOptionVisuals()
            if fireCallback then
                self:_InvokeCallback()
            end
            return true
        end

        return self:_SetValue(optionValue, fireCallback)
    end

    function Dropdown:SetOptions(options, fireCallback)
        assert(fireCallback == nil or type(fireCallback) == "boolean",
            "Dropdown fireCallback must be a boolean.")
        if self._Destroyed then
            return false
        end

        local newOptions, newLookup, newCount = ValidateOptions(options)
        local previousValue = self._Value
        local previousSelected = self._Selected
        local nextValue = previousValue
        local nextSelected = {}

        if self.MultiChoice then
            for _, option in ipairs(newOptions) do
                if previousSelected[option] then
                    nextSelected[option] = true
                end
            end
        else
            if nextValue == nil or not newLookup[nextValue] then
                nextValue = newOptions[1]
            end
        end

        local selectionChanged = self.MultiChoice
            and not SameSelection(previousSelected, nextSelected)
            or (not self.MultiChoice and previousValue ~= nextValue)

        self._Options = newOptions
        self._OptionLookup = newLookup
        self._OptionCount = newCount
        self._Value = nextValue
        self._Selected = nextSelected

        if newCount == 0 then
            self:SetOpen(false)
        end

        self:_UpdateOptionLayout()
        self:_UpdateVisual()
        self:_BuildOptionButtons()

        if fireCallback and selectionChanged then
            self:_InvokeCallback()
        end
        return true
    end

    function Dropdown:SetOpen(open)
        assert(type(open) == "boolean", "Dropdown:SetOpen expects a boolean.")
        if self._Destroyed then
            return false
        end

        if open and self._OptionCount == 0 then
            return false
        end
        if open == self._Expanded then
            return false
        end

        local window = self._Window
        local tab = self._Tab
        if open and (
            not window
            or window:IsDestroyed()
            or not window:IsVisible()
            or not tab
            or tab:IsDestroyed()
            or not tab:IsSelected()
        ) then
            return false
        end

        self._Expanded = open
        if open then
            self._OptionsFrame.Parent = window._ScreenGui
            self._OptionsFrame.Visible = true
            self:_UpdateOptionLayout()

            self:_ConnectOpen(UserInputService.InputBegan, function(input)
                local inputType = input.UserInputType
                if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
                    self:_HandleOutsideInput(Vector2.new(input.Position.X, input.Position.Y))
                end
            end)

            self:_ConnectOpen(UserInputService.WindowFocusReleased, function()
                self:SetOpen(false)
            end)

            self:_ConnectOpen(self._SelectButton:GetPropertyChangedSignal("AbsolutePosition"), function()
                self:_UpdatePopoverPosition()
            end)
            self:_ConnectOpen(self._SelectButton:GetPropertyChangedSignal("AbsoluteSize"), function()
                self:_UpdatePopoverPosition()
            end)
            self:_ConnectOpen(tab._Page:GetPropertyChangedSignal("CanvasPosition"), function()
                self:_UpdatePopoverPosition()
            end)
            self:_ConnectOpen(tab._Page:GetPropertyChangedSignal("Visible"), function()
                if not tab._Page.Visible then
                    self:SetOpen(false)
                else
                    self:_UpdatePopoverPosition()
                end
            end)
            self:_ConnectOpen(window._Frame:GetPropertyChangedSignal("Position"), function()
                self:_UpdatePopoverPosition()
            end)
            self:_ConnectOpen(window._Frame:GetPropertyChangedSignal("Size"), function()
                self:_UpdatePopoverPosition()
            end)
            self:_ConnectOpen(window._Frame:GetPropertyChangedSignal("Visible"), function()
                if not window._Frame.Visible then
                    self:SetOpen(false)
                else
                    self:_UpdatePopoverPosition()
                end
            end)

            local camera = Workspace.CurrentCamera
            if camera then
                self:_ConnectOpen(camera:GetPropertyChangedSignal("ViewportSize"), function()
                    self:_UpdatePopoverPosition()
                end)
            end
        else
            DisconnectAll(self._OpenConnections)
            self._OptionsFrame.Visible = false
            self._OptionsFrame.Parent = self._Root
            self._OptionsFrame.Position = UDim2.new(1, 0, 0, 0)
            self._OptionsFrame.Size = UDim2.new(1, 0, 0, 0)
        end
        return true
    end

    function Dropdown:ToggleOpen()
        return self:SetOpen(not self._Expanded)
    end

    function Dropdown:IsOpen()
        return not self._Destroyed and self._Expanded
    end

    function Dropdown:_ClearOptionButtons()
        DisconnectAll(self._OptionConnections)
        for index = #self._OptionEntries, 1, -1 do
            local entry = self._OptionEntries[index]
            self._OptionEntries[index] = nil
            if entry and entry.Row then
                pcall(function()
                    entry.Row:Destroy()
                end)
            end
        end
    end

    function Dropdown:_BuildOptionButtons()
        self:_ClearOptionButtons()

        for index, value in ipairs(self._Options) do
            local optionValue = value
            local selected = self.MultiChoice
                and self._Selected[value] == true
                or (not self.MultiChoice and value == self._Value)

            local row = Create("TextButton", {
                Name = "Option" .. tostring(index),
                LayoutOrder = index,
                Size = UDim2.new(1, 0, 0, self._OptionHeight),
                BackgroundColor3 = selected and self._Colors.Accent or self._Colors.Content,
                BorderSizePixel = 0,
                AutoButtonColor = true,
                Text = "",
                ZIndex = 41,
            }, self._OptionsFrame)

            local textPosition = 10
            if self.MultiChoice then
                local check = Create("Frame", {
                    Name = "CheckBox",
                    Position = UDim2.new(0, 8, 0.5, -8),
                    Size = UDim2.fromOffset(16, 16),
                    BackgroundColor3 = selected and self._Colors.Accent or self._Colors.Control,
                    BorderSizePixel = 0,
                    ZIndex = 42,
                }, row)

                Create("UICorner", {
                    CornerRadius = UDim.new(0, 3),
                }, check)

                local checkStroke = Create("UIStroke", {
                    Color = selected and self._Colors.Accent or self._Colors.Border,
                    Transparency = 0.1,
                    Thickness = 1,
                }, check)

                local mark = Create("TextLabel", {
                    Name = "Mark",
                    Size = UDim2.fromScale(1, 1),
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    Text = selected and "✓" or "",
                    TextColor3 = self._Colors.Text,
                    TextSize = 12,
                    Font = Enum.Font.GothamBold,
                    TextXAlignment = Enum.TextXAlignment.Center,
                    TextYAlignment = Enum.TextYAlignment.Center,
                    ZIndex = 43,
                }, check)
                self._OptionEntries[#self._OptionEntries + 1] = {
                    Row = row,
                    Check = check,
                    CheckStroke = checkStroke,
                    Mark = mark,
                }
                textPosition = 32
            else
                self._OptionEntries[#self._OptionEntries + 1] = {Row = row}
            end

            Create("TextLabel", {
                Name = "OptionText",
                Position = UDim2.new(0, textPosition, 0, 0),
                Size = UDim2.new(1, -textPosition - 8, 1, 0),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Text = optionValue,
                TextColor3 = self._Colors.Text,
                TextSize = self._TextSize,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Center,
                Font = self._Font,
                ZIndex = 42,
            }, row)

            local connection = row.Activated:Connect(function()
                if not self._Destroyed then
                    self:_ToggleOption(optionValue, true)
                end
            end)
            self._OptionConnections[#self._OptionConnections + 1] = connection
        end
        self:_UpdateOptionVisuals()
    end

    function Dropdown:IsDestroyed()
        return self._Destroyed
    end

    function Dropdown:Destroy()
        if self._Destroyed then
            return false
        end

        if self._Expanded then
            self:SetOpen(false)
        end
        self._Destroyed = true
        DisconnectAll(self._Connections)
        self:_ClearOptionButtons()

        if self._Root then
            pcall(function()
                self._Root:Destroy()
            end)
            self._Root = nil
        end

        if self._OptionsFrame then
            pcall(function()
                self._OptionsFrame:Destroy()
            end)
            self._OptionsFrame = nil
        end

        local section = self._Section
        if section and not section:IsDestroyed() then
            section:_UnregisterChild(self)
        end

        self._Section = nil
        self._Tab = nil
        self._Window = nil
        self._Callback = nil
        self._SelectButton = nil
        self._ValueLabel = nil
        self._OptionLookup = nil
        self._Selected = nil
        self._Colors = nil
        return true
    end

    function Dropdown.new(section, options)
        assert(type(section) == "table", "Dropdown.new expects a component host (Tab or Section).")
        assert(type(options) == "table", "Dropdown.new expects an options table.")
        assert(type(section.IsDestroyed) == "function" and not section:IsDestroyed(),
            "Cannot create a Dropdown for a destroyed component host.")
        assert(typeof(section._Content) == "Instance", "Component host container is unavailable.")

        local name = options.Name
        assert(type(name) == "string" and name:match("%S"), "Dropdown Name must be a non-empty string.")
        assert(options.Callback == nil or type(options.Callback) == "function",
            "Dropdown Callback must be a function.")

        local multiChoice = options.MultiChoice
        if multiChoice == nil then
            multiChoice = false
        end
        assert(type(multiChoice) == "boolean", "Dropdown MultiChoice must be a boolean.")

        local rawOptions = options.Options
        if rawOptions == nil then
            rawOptions = {}
        end
        local optionList, optionLookup, optionCount = ValidateOptions(rawOptions)

        local default = options.Default
        local value = nil
        local selected = {}
        if multiChoice then
            if default == nil then
                default = {}
            end
            selected = ValidateValues(default, optionLookup)
        else
            if default ~= nil then
                assert(type(default) == "string", "Dropdown Default must be a string when MultiChoice is false.")
                assert(optionLookup[default], "Dropdown Default must match one of its options.")
                value = default
            elseif optionCount > 0 then
                value = optionList[1]
            end
        end

        local theme = section._Theme
        local colors = theme.Colors
        local fonts = theme.Fonts
        local dimensions = theme.Dimensions
        local height = dimensions.ControlHeight or 30
        local textSize = dimensions.ControlTextSize or 13
        local optionHeight = dimensions.DropdownOptionHeight or 28
        local maxListHeight = dimensions.DropdownMaxHeight or 120

        assert(type(height) == "number" and height > 0, "Theme ControlHeight must be positive.")
        assert(type(textSize) == "number" and textSize > 0, "Theme ControlTextSize must be positive.")
        assert(type(optionHeight) == "number" and optionHeight > 0, "Theme DropdownOptionHeight must be positive.")
        assert(type(maxListHeight) == "number" and maxListHeight > 0, "Theme DropdownMaxHeight must be positive.")
        assert(colors.Control and colors.Content and colors.Border and colors.Text
            and colors.MutedText and colors.Accent, "Theme Dropdown colors are incomplete.")

        local order = section:_NextComponentOrder()
        local tab = section._Tab or section
        local window = tab and tab._Window
        local self = setmetatable({
            Name = name,
            MultiChoice = multiChoice,
            _Section = section,
            _Tab = tab,
            _Window = window,
            _Callback = options.Callback,
            _Colors = colors,
            _Font = fonts.Regular or Enum.Font.Gotham,
            _TextSize = textSize,
            _OptionHeight = optionHeight,
            _MaxListHeight = maxListHeight,
            _Options = optionList,
            _OptionCount = optionCount,
            _OptionLookup = optionLookup,
            _Value = value,
            _Selected = selected,
            _OptionEntries = {},
            _OptionConnections = {},
            _Connections = {},
            _OpenConnections = {},
            _Expanded = false,
            _Destroyed = false,
        }, Dropdown)

        local success, errorMessage = pcall(function()
            self._Root = Create("Frame", {
                Name = "Dropdown" .. tostring(order),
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
                Font = self._Font,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Center,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, self._Root)

            self._SelectButton = Create("TextButton", {
                Name = "SelectButton",
                LayoutOrder = 2,
                Size = UDim2.new(1, 0, 0, height),
                BackgroundColor3 = colors.Control,
                BorderSizePixel = 0,
                AutoButtonColor = true,
                Text = "",
            }, self._Root)

            Create("UICorner", {
                CornerRadius = UDim.new(0, dimensions.ControlCornerRadius or 5),
            }, self._SelectButton)

            Create("UIStroke", {
                Color = colors.Border,
                Transparency = 0.15,
                Thickness = 1,
            }, self._SelectButton)

            Create("UIPadding", {
                PaddingLeft = UDim.new(0, 9),
                PaddingRight = UDim.new(0, 9),
            }, self._SelectButton)

            self._ValueLabel = Create("TextLabel", {
                Name = "Value",
                Size = UDim2.new(1, -18, 1, 0),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Text = "",
                TextColor3 = colors.Text,
                TextSize = textSize,
                Font = self._Font,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Center,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, self._SelectButton)

            Create("TextLabel", {
                Name = "Arrow",
                Position = UDim2.new(1, -14, 0, 0),
                Size = UDim2.fromOffset(14, height),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Text = "v",
                TextColor3 = colors.MutedText,
                TextSize = textSize,
                Font = fonts.Semibold or Enum.Font.GothamSemibold,
            }, self._SelectButton)

            self._OptionsFrame = Create("ScrollingFrame", {
                Name = "Options",
                LayoutOrder = 3,
                Position = UDim2.new(1, 0, 0, 0),
                Size = UDim2.new(1, 0, 0, 0),
                BackgroundColor3 = colors.Control,
                BorderSizePixel = 0,
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                CanvasSize = UDim2.new(0, 0, 0, 0),
                ScrollBarThickness = 4,
                ScrollingDirection = Enum.ScrollingDirection.Y,
                ElasticBehavior = Enum.ElasticBehavior.Never,
                ClipsDescendants = true,
                Visible = false,
                ZIndex = 40,
            }, self._Root)

            Create("UICorner", {
                CornerRadius = UDim.new(0, dimensions.ControlCornerRadius or 5),
            }, self._OptionsFrame)

            Create("UIStroke", {
                Color = colors.Border,
                Transparency = 0.1,
                Thickness = 1,
            }, self._OptionsFrame)

            Create("UIPadding", {
                PaddingTop = UDim.new(0, 4),
                PaddingBottom = UDim.new(0, 4),
                PaddingLeft = UDim.new(0, 4),
                PaddingRight = UDim.new(0, 4),
            }, self._OptionsFrame)

            Create("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                HorizontalAlignment = Enum.HorizontalAlignment.Left,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 2),
            }, self._OptionsFrame)

            self:_BuildOptionButtons()
            self:_UpdateVisual()
            self:_Connect(self._SelectButton.Activated, function()
                self:ToggleOpen()
            end)
        end)

        if not success then
            self:Destroy()
            error("Dropdown creation failed: " .. tostring(errorMessage), 0)
        end
        return self
    end

    return Dropdown
end