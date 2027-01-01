-- Label displays text inside a Section and supports explicit text updates.

return function(Context)
    assert(type(Context) == "table", "Label requires a shared Context.")
    assert(Context.UITheme, "UITheme must be initialized before UILabel.")

    local Label = {}
    Label.__index = Label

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

    function Label:SetText(text)
        assert(type(text) == "string", "Label:SetText expects a string.")
        if self._Destroyed then
            return false
        end
        self._Label.Text = text
        return true
    end

    function Label:IsDestroyed()
        return self._Destroyed
    end

    function Label:Destroy()
        if self._Destroyed then
            return false
        end
        self._Destroyed = true

        if self._Label then
            pcall(function()
                self._Label:Destroy()
            end)
            self._Label = nil
        end

        local section = self._Section
        if section and not section:IsDestroyed() then
            section:_UnregisterChild(self)
        end
        self._Section = nil
        return true
    end

    function Label.new(section, options)
        assert(type(section) == "table", "Label.new expects a component host (Tab or Section).")
        assert(type(options) == "table", "Label.new expects an options table.")
        assert(type(section.IsDestroyed) == "function" and not section:IsDestroyed(), "Cannot create a Label for a destroyed component host.")
        assert(typeof(section._Content) == "Instance", "Component host container is unavailable.")

        local text = options.Text
        assert(type(text) == "string", "Label Text must be a string.")

        local theme = section._Theme
        local colors = theme.Colors
        local fonts = theme.Fonts
        local dimensions = theme.Dimensions
        local textSize = options.TextSize or dimensions.ControlTextSize or 13
        local textColor = options.Color
        if textColor == nil then
            textColor = colors.Text
        end
        local wrapped = options.Wrapped
        if wrapped == nil then
            wrapped = true
        end

        assert(type(textSize) == "number" and textSize > 0 and textSize < math.huge, "Label TextSize must be a finite positive number.")
        assert(typeof(textColor) == "Color3", "Label Color must be a Color3.")
        assert(type(wrapped) == "boolean", "Label Wrapped must be a boolean.")

        local order = section:_NextComponentOrder()
        local self = setmetatable({_Section = section, _Destroyed = false}, Label)
        local success, errorMessage = pcall(function()
            self._Label = Create("TextLabel", {
                Name = "Label" .. tostring(order),
                LayoutOrder = order,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Text = text,
                TextColor3 = textColor,
                TextSize = textSize,
                Font = fonts.Regular or Enum.Font.Gotham,
                TextWrapped = wrapped,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Top,
            }, section._Content)
        end)
        if not success then
            self:Destroy()
            error("Label creation failed: " .. tostring(errorMessage), 0)
        end
        return self
    end

    return Label
end