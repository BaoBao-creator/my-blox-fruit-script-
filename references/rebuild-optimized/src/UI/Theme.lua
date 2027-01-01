-- Shared visual tokens for the UI framework.
-- Keep this deliberately small; add tokens only when a component needs them.

return function()
    return {
        Colors = {
            Window = Color3.fromRGB(25, 27, 31),
            TitleBar = Color3.fromRGB(31, 33, 38),
            TabBar = Color3.fromRGB(34, 37, 42),
            Content = Color3.fromRGB(25, 27, 31),
            Section = Color3.fromRGB(31, 34, 40),
            SectionBorder = Color3.fromRGB(70, 76, 86),
            Border = Color3.fromRGB(58, 62, 70),
            Text = Color3.fromRGB(235, 237, 240),
            MutedText = Color3.fromRGB(158, 164, 173),
            Control = Color3.fromRGB(43, 47, 54),
            ControlHover = Color3.fromRGB(55, 60, 69),
            ControlPressed = Color3.fromRGB(35, 39, 46),
            Accent = Color3.fromRGB(91, 126, 168),
        },

        Fonts = {
            Regular = Enum.Font.Gotham,
            Semibold = Enum.Font.GothamSemibold,
        },

        Dimensions = {
            WindowWidth = 560,
            WindowHeight = 390,
            TitleBarHeight = 38,
            TabBarHeight = 36,
            WindowCornerRadius = 7,
            TitleTextSize = 14,
            ControlTextSize = 13,
            ControlCornerRadius = 5,
            TabButtonWidth = 88,
            TabButtonHeight = 26,
            TabSpacing = 6,
            TabContentPadding = 12,
            SectionSpacing = 12,
            SectionPadding = 10,
            SectionCornerRadius = 7,
            SectionBorderTransparency = 0.18,
            TabComponentSeparatorHeight = 16,
            SectionHeaderHeight = 20,
            SectionHeaderTextSize = 13,
            ComponentSpacing = 6,
            ControlHeight = 30,
            SliderHeight = 44,
            SliderTrackHeight = 6,
            SliderKnobSize = 14,
            DropdownOptionHeight = 28,
            DropdownMaxHeight = 120,
            ToggleWidth = 36,
            ToggleHeight = 18,
            ToggleKnobSize = 14,
        },
    }
end
