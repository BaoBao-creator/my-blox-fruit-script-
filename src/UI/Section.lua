-- Section owns its layout and all UI control components it creates.

return function(Context)
    assert(type(Context) == "table", "Section requires a shared Context.")

    local Theme = assert(Context.UITheme, "UITheme must be initialized before UISection.")
    local LabelModule = assert(Context.UILabel, "UILabel must be initialized before UISection.")
    local ButtonModule = assert(Context.UIButton, "UIButton must be initialized before UISection.")
    local ToggleModule = assert(Context.UIToggle, "UIToggle must be initialized before UISection.")
    local SliderModule = assert(Context.UISlider, "UISlider must be initialized before UISection.")
    local DropdownModule = assert(Context.UIDropdown, "UIDropdown must be initialized before UISection.")
    local InputModule = assert(Context.UIInput, "UIInput must be initialized before UISection.")

    local Section = {}
    Section.__index = Section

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

    function Section:_NextComponentOrder()
        self._NextOrder = self._NextOrder + 1
        return self._NextOrder
    end

    function Section:_RegisterChild(child)
        assert(not self._Destroyed, "Cannot add a Component to a destroyed Section.")
        assert(type(child) == "table" and type(child.Destroy) == "function", "Section child must expose Destroy().")
        self._Children[#self._Children + 1] = child
        return child
    end

    function Section:_UnregisterChild(child)
        for index = #self._Children, 1, -1 do
            if self._Children[index] == child then
                table.remove(self._Children, index)
                return true
            end
        end
        return false
    end

    function Section:_CreateComponent(module, options)
        assert(not self._Destroyed, "Cannot create a Component in a destroyed Section.")
        assert(type(options) == "table", "Component options must be a table.")
        local component = module.new(self, options)
        self:_RegisterChild(component)
        return component
    end

    function Section:Label(options)
        return self:_CreateComponent(LabelModule, options)
    end

    function Section:Button(options)
        return self:_CreateComponent(ButtonModule, options)
    end

    function Section:Toggle(options)
        return self:_CreateComponent(ToggleModule, options)
    end

    function Section:Slider(options)
        return self:_CreateComponent(SliderModule, options)
    end

    function Section:Dropdown(options)
        return self:_CreateComponent(DropdownModule, options)
    end

    function Section:Input(options)
        return self:_CreateComponent(InputModule, options)
    end

    function Section:IsDestroyed()
        return self._Destroyed
    end

    function Section:Destroy()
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
                    warn("[UI] Section component cleanup failed: " .. tostring(errorMessage))
                end
            end
        end

        if self._Frame then
            pcall(function()
                self._Frame:Destroy()
            end)
            self._Frame = nil
        end

        local tab = self._Tab
        if tab and not tab:IsDestroyed() then
            tab:_UnregisterChild(self)
        end

        self._Tab = nil
        self._Content = nil
        self._Theme = nil
        return true
    end

    function Section.new(tab, options)
        assert(type(tab) == "table", "Section.new expects a Tab handle.")
        assert(type(options) == "table", "Section.new expects an options table.")
        assert(type(tab.IsDestroyed) == "function" and not tab:IsDestroyed(), "Cannot create a Section for a destroyed Tab.")
        assert(typeof(tab._Page) == "Instance", "Tab page is unavailable.")

        local name = options.Name
        assert(type(name) == "string" and name:match("%S"), "Section Name must be a non-empty string.")

        local theme = tab._Theme or Theme
        assert(type(theme) == "table" and type(theme.Colors) == "table"
            and type(theme.Fonts) == "table" and type(theme.Dimensions) == "table",
            "Section Theme must define Colors, Fonts, and Dimensions.")

        local colors = theme.Colors
        local fonts = theme.Fonts
        local dimensions = theme.Dimensions
        local headerHeight = dimensions.SectionHeaderHeight or 18
        local headerTextSize = dimensions.SectionHeaderTextSize or dimensions.ControlTextSize or 13
        local componentSpacing = dimensions.ComponentSpacing or 6

        assert(type(headerHeight) == "number" and headerHeight > 0, "Theme SectionHeaderHeight must be positive.")
        assert(type(headerTextSize) == "number" and headerTextSize > 0, "Theme SectionHeaderTextSize must be positive.")
        assert(type(componentSpacing) == "number" and componentSpacing >= 0, "Theme ComponentSpacing must be non-negative.")

        local order = tab:_NextComponentOrder()
        local self = setmetatable({
            Name = name,
            _Tab = tab,
            _Theme = theme,
            _Children = {},
            _NextOrder = 0,
            _Destroyed = false,
        }, Section)

        local success, errorMessage = pcall(function()
            self._Frame = Create("Frame", {
                Name = "Section" .. tostring(order),
                LayoutOrder = order,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundColor3 = colors.Section or colors.Control,
                BackgroundTransparency = 0,
                BorderSizePixel = 0,
            }, tab._Page)

            Create("UICorner", {
                CornerRadius = UDim.new(0, dimensions.SectionCornerRadius or 7),
            }, self._Frame)

            Create("UIStroke", {
                Color = colors.SectionBorder or colors.Border,
                Transparency = dimensions.SectionBorderTransparency or 0.18,
                Thickness = 1,
            }, self._Frame)

            local sectionPadding = dimensions.SectionPadding or 10
            Create("UIPadding", {
                PaddingLeft = UDim.new(0, sectionPadding),
                PaddingRight = UDim.new(0, sectionPadding),
                PaddingTop = UDim.new(0, sectionPadding),
                PaddingBottom = UDim.new(0, sectionPadding),
            }, self._Frame)

            Create("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                HorizontalAlignment = Enum.HorizontalAlignment.Left,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 5),
            }, self._Frame)

            self._Header = Create("TextLabel", {
                Name = "Header",
                LayoutOrder = 1,
                Size = UDim2.new(1, 0, 0, headerHeight),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Text = name,
                TextColor3 = colors.Text,
                TextSize = headerTextSize,
                Font = fonts.Semibold or Enum.Font.GothamSemibold,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Center,
            }, self._Frame)

            self._Separator = Create("Frame", {
                Name = "Separator",
                LayoutOrder = 2,
                Size = UDim2.new(1, 0, 0, 1),
                BackgroundColor3 = colors.Border,
                BorderSizePixel = 0,
            }, self._Frame)

            self._Content = Create("Frame", {
                Name = "Components",
                LayoutOrder = 3,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
            }, self._Frame)

            Create("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                HorizontalAlignment = Enum.HorizontalAlignment.Left,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, componentSpacing),
            }, self._Content)
        end)

        if not success then
            self:Destroy()
            error("Section creation failed: " .. tostring(errorMessage), 0)
        end
        return self
    end

    return Section
end