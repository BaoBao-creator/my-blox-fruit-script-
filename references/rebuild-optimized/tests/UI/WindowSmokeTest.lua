-- Manual Window smoke test.
-- Run this file in a client executor while the player is in-game.
-- It loads only the UI foundation from the feature branch; no gameplay modules are started.

local BASE_URL = "https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/feature/full-script-optimization/src/UI/"

local function LoadInitializer(fileName)
    local cacheKey = tostring(math.floor(os.clock() * 1000000))
    local source = game:HttpGet(BASE_URL .. fileName .. ".lua?test=" .. cacheKey)
    local chunk, compileError = loadstring(source)

    assert(chunk, compileError or ("Could not compile UI module: " .. fileName))

    local success, initializer = pcall(chunk)
    assert(success, tostring(initializer))
    assert(type(initializer) == "function", fileName .. " must return an initializer function.")

    return initializer
end

local Environment = _G
if type(getgenv) == "function" then
    local success, result = pcall(getgenv)
    if success and type(result) == "table" then
        Environment = result
    end
end

local Players = game:GetService("Players")
local Context = {
    LocalPlayer = Players.LocalPlayer,
    UserInputService = game:GetService("UserInputService"),
    Workspace = workspace,
    Env = Environment,
}

Context.UITheme = LoadInitializer("Theme")(Context)
Context.UILabel = LoadInitializer("Components/Label")(Context)
Context.UIButton = LoadInitializer("Components/Button")(Context)
Context.UIToggle = LoadInitializer("Components/Toggle")(Context)
Context.UISlider = LoadInitializer("Components/Slider")(Context)
Context.UIDropdown = LoadInitializer("Components/Dropdown")(Context)
Context.UIInput = LoadInitializer("Components/Input")(Context)
Context.UISection = LoadInitializer("Section")(Context)
Context.UITab = LoadInitializer("Tab")(Context)
Context.UIWindow = LoadInitializer("Window")(Context)

local UIFactory = LoadInitializer("init")
local UI = UIFactory(Context)
local Window = UI:CreateWindow({
    Title = "UI Window Smoke Test",
})

assert(not Window:IsDestroyed(), "Window should be alive after creation.")
assert(not Window:IsMinimized(), "Window should start expanded.")

local combatTab = Window:CreateTab({Name = "Combat"})
local raidTab = Window:CreateTab({Name = "Raid"})
local fruitTab = Window:CreateTab({Name = "Fruit"})

assert(combatTab:IsSelected(), "The first Tab should be selected automatically.")
assert(combatTab._Page:IsA("ScrollingFrame"), "Tab content should scroll vertically.")

local cleanupSection = raidTab:CreateSection({Name = "Cleanup Test"})
assert(cleanupSection._Frame.BackgroundTransparency == 0,
    "Sections should have a visible card surface, not blend into the Tab background.")
assert(cleanupSection._Frame.BackgroundColor3 == Context.UITheme.Colors.Section,
    "Section cards should use the dedicated Section theme color.")
assert(cleanupSection._Frame:FindFirstChildOfClass("UICorner"),
    "Section cards should have rounded corners.")
local sectionStroke = cleanupSection._Frame:FindFirstChildOfClass("UIStroke")
assert(sectionStroke and sectionStroke.Color == Context.UITheme.Colors.SectionBorder,
    "Section cards should have a visible outline.")
local sectionPadding = cleanupSection._Frame:FindFirstChildOfClass("UIPadding")
assert(sectionPadding and sectionPadding.PaddingLeft.Offset > 0
    and sectionPadding.PaddingTop.Offset > 0,
    "Section content should be inset from the card edges.")

local cleanupLabel = cleanupSection:Label({Text = "This child should be destroyed with its Tab."})
local cleanupButton = cleanupSection:Button({Name = "Cleanup Button"})
local cleanupToggle = cleanupSection:Toggle({Name = "Cleanup Toggle"})
local cleanupSlider = cleanupSection:Slider({Name = "Cleanup Slider", Min = 0, Max = 10})
local cleanupDropdown = cleanupSection:Dropdown({Name = "Cleanup Dropdown", Options = {"One", "Two"}})
local cleanupMultiChoiceDropdown = cleanupSection:Dropdown({Name = "Cleanup Multi Choice", MultiChoice = true, Options = {"One", "Two"}})
local cleanupInput = cleanupSection:Input({Name = "Cleanup Input"})

local directLabel = raidTab:Label({Text = "Direct Tab Label"})
local directButton = raidTab:Button({Name = "Direct Tab Button"})
local directToggle = raidTab:Toggle({Name = "Direct Tab Toggle"})
local directSlider = raidTab:Slider({Name = "Direct Tab Slider", Min = 0, Max = 10})
local directDropdown = raidTab:Dropdown({Name = "Direct Tab Dropdown", Options = {"One", "Two"}})
local directInput = raidTab:Input({Name = "Direct Tab Input"})
assert(directLabel._Label.Parent == raidTab._Page, "Tab:Label should parent directly to the Tab page.")
assert(directButton._Button.Parent == raidTab._Page, "Tab:Button should parent directly to the Tab page.")
assert(directToggle._Row.Parent == raidTab._Page, "Tab:Toggle should parent directly to the Tab page.")
assert(directSlider._Root.Parent == raidTab._Page, "Tab:Slider should parent directly to the Tab page.")
assert(directDropdown._Root.Parent == raidTab._Page, "Tab:Dropdown should parent directly to the Tab page.")
assert(directInput._Root.Parent == raidTab._Page, "Tab:Input should parent directly to the Tab page.")
local directSeparator = raidTab._Page:FindFirstChild("TabComponentSeparator")
assert(directSeparator and directSeparator.Parent == raidTab._Page,
    "Tab-level controls created after Sections should have their own divider.")
assert(directSeparator.LayoutOrder < directLabel._Label.LayoutOrder,
    "The Tab-level divider should appear before the first direct Tab control.")
assert(directToggle._Row.Parent ~= cleanupSection._Content,
    "A direct Tab control must not be parented into a Section.")

local farmSection = combatTab:CreateSection({Name = "Auto Farm"})
local statusLabel = farmSection:Label({Text = "Status: idle"})
assert(statusLabel._Label.Text == "Status: idle", "Label should display its initial text.")
assert(statusLabel:SetText("Status: ready"), "Label should support text updates.")
assert(statusLabel._Label.Text == "Status: ready", "Label text should update in place.")

local buttonCalls = 0
local actionButton = farmSection:Button({
    Name = "Test Button",
    Callback = function()
        buttonCalls = buttonCalls + 1
    end,
})
assert(actionButton:_InvokeCallback(), "Button callback invocation should succeed.")
assert(buttonCalls == 1, "Button callback should execute exactly once.")
actionButton:_SetInteractionState("Hover")
assert(actionButton._Button.BackgroundColor3 == Context.UITheme.Colors.ControlHover,
    "Button hover feedback should use the shared theme color.")
actionButton:_SetInteractionState("Pressed")
assert(actionButton._Button.BackgroundColor3 == Context.UITheme.Colors.ControlPressed,
    "Button pressed feedback should use the shared theme color.")
actionButton:_SetInteractionState("Idle")
assert(actionButton._Button.BackgroundColor3 == Context.UITheme.Colors.Control,
    "Button should return to its normal visual state.")

local toggleCalls = 0
local autoFarmToggle = farmSection:Toggle({
    Name = "Auto Farm",
    Default = false,
    Callback = function(enabled)
        toggleCalls = toggleCalls + 1
    end,
})
assert(not autoFarmToggle:GetValue(), "Toggle should use its default value.")
assert(autoFarmToggle:SetValue(true), "Toggle should accept a programmatic value.")
assert(autoFarmToggle:GetValue(), "Toggle should update its stored value.")
assert(toggleCalls == 0, "Programmatic Toggle updates should not call the callback by default.")
assert(autoFarmToggle._Track.BackgroundColor3 == Context.UITheme.Colors.Accent, "Toggle visuals should reflect the enabled state.")
assert(autoFarmToggle:_SetValue(false, true), "A user-style Toggle update should change its state.")
assert(toggleCalls == 1, "Toggle callback should execute once when explicitly notified.")
assert(not autoFarmToggle:GetValue(), "Toggle should reflect its new value.")
assert(autoFarmToggle._Track.BackgroundColor3 == Context.UITheme.Colors.Control, "Toggle visuals should reflect the disabled state.")
assert(autoFarmToggle:SetValue(true), "Toggle should accept another programmatic update.")
assert(toggleCalls == 1, "Programmatic Toggle updates should continue to suppress the callback.")
autoFarmToggle:_SetInteractionState("Hover")
assert(autoFarmToggle._Row.BackgroundTransparency < 1,
    "Toggle hover feedback should highlight its row.")
autoFarmToggle:_SetInteractionState("Pressed")
assert(autoFarmToggle._Row.BackgroundColor3 == Context.UITheme.Colors.ControlPressed,
    "Toggle pressed feedback should use the shared theme color.")
autoFarmToggle:_SetInteractionState("Idle")
assert(autoFarmToggle._Row.BackgroundTransparency == 1,
    "Toggle should return to its transparent normal state.")

local sliderCalls = 0
local bringDistanceSlider = farmSection:Slider({
    Name = "Bring Distance",
    Min = 25,
    Max = 250,
    Step = 25,
    Default = 125,
    Callback = function(value)
        sliderCalls = sliderCalls + 1
    end,
})
assert(bringDistanceSlider:GetValue() == 125, "Slider should use its default value.")
assert(bringDistanceSlider:SetValue(176), "Slider should accept a programmatic value.")
assert(bringDistanceSlider:GetValue() == 175, "Slider should snap values to its configured step.")
assert(sliderCalls == 0, "Programmatic Slider updates should not call the callback by default.")
assert(bringDistanceSlider._ValueLabel.Text == "175", "Slider should display its current value.")
assert(bringDistanceSlider:_SetValue(200, true), "Slider should support callback notification.")
assert(sliderCalls == 1, "Slider callback should execute exactly once.")
assert(bringDistanceSlider:SetValue(300), "Slider should accept values above its maximum by clamping.")
assert(bringDistanceSlider:GetValue() == 250, "Slider should clamp values to its maximum.")
assert(bringDistanceSlider._Fill.Size.X.Scale == 1, "Slider fill should reach the end at its maximum.")
assert(bringDistanceSlider:SetValue(-50), "Slider should accept values below its minimum by clamping.")
assert(bringDistanceSlider:GetValue() == 25, "Slider should clamp values to its minimum.")
assert(bringDistanceSlider._Fill.Size.X.Scale == 0, "Slider fill should be empty at its minimum.")

local dropdownCalls = 0
local targetDropdown = farmSection:Dropdown({
    Name = "Target",
    Options = {"Nearest", "Farthest", "Boss"},
    Default = "Nearest",
    Callback = function(value)
        dropdownCalls = dropdownCalls + 1
    end,
})
assert(targetDropdown:GetValue() == "Nearest", "Dropdown should apply its default selection.")
assert(not targetDropdown.MultiChoice, "Dropdown should default to single-choice mode.")
assert(targetDropdown:SetOpen(true), "Dropdown should expand when options are available.")
assert(targetDropdown:IsOpen() and targetDropdown._OptionsFrame.Visible, "Dropdown option list should become visible.")
assert(targetDropdown._OptionsFrame.Parent == Window._ScreenGui,
    "Dropdown options should render in the ScreenGui overlay, outside clipped content.")
assert(targetDropdown._OptionsFrame.ZIndex > Window._Frame.ZIndex,
    "Dropdown popover should render above the main Window.")
local dropdownAnchorCenter = targetDropdown._SelectButton.AbsolutePosition
    + targetDropdown._SelectButton.AbsoluteSize / 2
assert(not targetDropdown:_HandleOutsideInput(dropdownAnchorCenter),
    "Clicking the Dropdown anchor should not be treated as an outside click.")
local dropdownPopoverCenter = targetDropdown._OptionsFrame.AbsolutePosition
    + targetDropdown._OptionsFrame.AbsoluteSize / 2
assert(not targetDropdown:_HandleOutsideInput(dropdownPopoverCenter),
    "Clicking inside the Dropdown popover should keep it open.")
local popupPosition = targetDropdown._OptionsFrame.AbsolutePosition
local popupSize = targetDropdown._OptionsFrame.AbsoluteSize
assert(popupPosition.X >= 0 and popupPosition.Y >= 0
    and popupPosition.X + popupSize.X <= workspace.CurrentCamera.ViewportSize.X
    and popupPosition.Y + popupSize.Y <= workspace.CurrentCamera.ViewportSize.Y,
    "Dropdown popover should stay within the viewport.")
assert(targetDropdown:_HandleOutsideInput(Vector2.new(0, 0)),
    "Clicking outside the Dropdown should close its popover.")
assert(not targetDropdown:IsOpen(), "Outside click should close the Dropdown.")
assert(targetDropdown:SetValue("Farthest"), "Dropdown should accept a valid programmatic selection.")
assert(targetDropdown:GetValue() == "Farthest", "Dropdown should update its selected value.")
assert(not targetDropdown:IsOpen(), "Selecting a value should close the Dropdown.")
assert(dropdownCalls == 0, "Programmatic Dropdown updates should not call the callback by default.")
assert(targetDropdown:_SetValue("Boss", true), "Dropdown should support callback notification.")
assert(dropdownCalls == 1, "Dropdown callback should execute exactly once.")
assert(targetDropdown:SetOptions({"Nearest", "Farthest", "Elite"}), "Dropdown should accept replacement options.")
assert(targetDropdown:GetValue() == "Nearest", "Dropdown should select the first option when its previous value is removed.")
assert(dropdownCalls == 1, "Programmatic option updates should suppress callback notification.")
assert(targetDropdown:SetValue("Farthest"), "Dropdown should select another available option.")
assert(targetDropdown:SetOptions({"Farthest", "All"}), "Dropdown should update options while keeping a valid selection.")
assert(targetDropdown:GetValue() == "Farthest", "Dropdown should preserve its selection when still available.")

local emptyDropdown = farmSection:Dropdown({Name = "Empty List", Options = {}})
assert(emptyDropdown:GetValue() == nil, "An empty Dropdown should have no selected value.")
assert(not emptyDropdown:SetOpen(true), "An empty Dropdown should not open.")
assert(not emptyDropdown._SelectButton.Active, "An empty Dropdown should disable its selector.")
assert(emptyDropdown:SetOptions({"Sea 1"}), "An empty Dropdown should accept options later.")
assert(emptyDropdown:GetValue() == "Sea 1", "Dropdown should select the first option when populated.")

local multiChoiceCalls = 0
local multiChoiceLastValue = nil
local fruitOptions = farmSection:Dropdown({
    Name = "Fruit Options",
    MultiChoice = true,
    Options = {"Melee", "Sword", "Fruit", "Gun"},
    Default = {"Fruit", "Melee"},
    Callback = function(values)
        multiChoiceCalls = multiChoiceCalls + 1
        multiChoiceLastValue = values
    end,
})
assert(fruitOptions.MultiChoice, "Dropdown should enable multi-selection only when requested.")
assert(fruitOptions._ValueLabel.Text == "2 selected",
    "MultiChoice Dropdown should show a compact selection count.")
local initialMultiValues = fruitOptions:GetValues()
assert(table.concat(initialMultiValues, ",") == "Melee,Fruit",
    "MultiChoice Dropdown values should follow option order.")
initialMultiValues[1] = "Changed"
assert(fruitOptions:GetValues()[1] == "Melee", "GetValues should return an independent array.")
assert(fruitOptions:SetOpen(true), "MultiChoice Dropdown should expand when options are available.")
assert(fruitOptions:IsOpen() and fruitOptions._OptionsFrame.Parent == Window._ScreenGui,
    "MultiChoice options should use the floating ScreenGui popover.")
assert(fruitOptions:_ToggleOption("Sword", true), "MultiChoice Dropdown should allow adding a selection.")
assert(fruitOptions:IsOpen(), "Selecting an option should keep the MultiChoice popover open.")
assert(multiChoiceCalls == 1, "User-style MultiChoice selection should invoke the callback once.")
assert(table.concat(multiChoiceLastValue, ",") == "Melee,Sword,Fruit",
    "MultiChoice callback should receive a copy in option order.")
assert(fruitOptions:SetValues({"Gun", "Fruit"}), "MultiChoice Dropdown should accept programmatic selections.")
assert(table.concat(fruitOptions:GetValues(), ",") == "Fruit,Gun",
    "MultiChoice Dropdown should normalize selected values to option order.")
assert(fruitOptions._ValueLabel.Text == "2 selected",
    "MultiChoice Dropdown should display a count instead of concatenating selected names.")
assert(multiChoiceCalls == 1, "Programmatic MultiChoice updates should suppress callbacks.")
assert(fruitOptions:SetValues({"Sword", "Gun"}, true),
    "MultiChoice Dropdown should support callback notification.")
assert(multiChoiceCalls == 2, "Explicit MultiChoice callback notification should run once.")
assert(fruitOptions:SetOptions({"Sword", "Fruit", "Boss"}),
    "MultiChoice Dropdown should accept replacement options.")
assert(table.concat(fruitOptions:GetValues(), ",") == "Sword",
    "MultiChoice Dropdown should preserve valid selections and discard removed options.")
assert(multiChoiceCalls == 2, "Replacing options should suppress callbacks by default.")
assert(fruitOptions:_ToggleOption("Sword", true), "MultiChoice Dropdown should allow deselecting an option.")
assert(#fruitOptions:GetValues() == 0, "Deselecting the last option should clear the selection.")
assert(multiChoiceCalls == 3, "Deselecting an option should invoke the callback once.")
assert(fruitOptions:SetValues({"Fruit"}, true), "MultiChoice Dropdown should select another option.")
assert(multiChoiceCalls == 4, "Selecting after clearing should invoke the callback.")
assert(fruitOptions:SetOpen(true), "MultiChoice popover should be reopenable.")
local originalWindowPosition = Window._Frame.Position
Window._Frame.Position = UDim2.fromOffset(
    originalWindowPosition.X.Offset + 12,
    originalWindowPosition.Y.Offset + 8
)
fruitOptions:_UpdatePopoverPosition()
assert(fruitOptions._OptionsFrame.Parent == Window._ScreenGui,
    "Popover should remain in the overlay while the Window moves.")
Window._Frame.Position = originalWindowPosition
fruitOptions:_UpdatePopoverPosition()
assert(fruitOptions:_HandleOutsideInput(Vector2.new(0, 0)),
    "Clicking outside the MultiChoice Dropdown should close its popover.")
assert(not fruitOptions:IsOpen(), "MultiChoice popover should close on outside click.")
assert(fruitOptions:SetOpen(true), "MultiChoice popover should reopen before Tab-switch testing.")
assert(fruitTab:Select(), "Another Tab should be selectable while a popover is open.")
task.wait()
assert(not fruitOptions:IsOpen(), "Changing Tabs should close the previous Tab's popover.")
assert(combatTab:Select(), "The original Tab should be selectable again.")
assert(fruitOptions:SetOpen(true), "MultiChoice popover should reopen before Window-hide testing.")
Window:SetVisible(false)
task.wait()
assert(not fruitOptions:IsOpen(), "Hiding the Window should close an open popover.")
Window:SetVisible(true)
assert(fruitOptions:SetOptions({}, true), "MultiChoice Dropdown should accept an empty option list.")
assert(multiChoiceCalls == 5 and #multiChoiceLastValue == 0,
    "Clearing the option list should notify only when the selection changed.")
assert(not fruitOptions:SetOpen(true), "An empty MultiChoice Dropdown should not open.")
assert(fruitOptions:SetOptions({"Sea 1", "Sea 2"}),
    "MultiChoice Dropdown should accept options after an empty state.")
assert(#fruitOptions:GetValues() == 0, "Populating an empty MultiChoice Dropdown should not auto-select values.")
assert(fruitOptions:SetValues({"Sea 2"}), "MultiChoice Dropdown should allow selecting after repopulation.")
assert(fruitOptions._ValueLabel.Text == "1 selected",
    "MultiChoice Dropdown should keep its compact count display.");

local inputCalls = 0
local inputLastValue = nil
local inputLastEnterPressed = nil
local playerNameInput = farmSection:Input({
    Name = "Player Name",
    Placeholder = "Enter a player name...",
    Default = "Player",
    Callback = function(value, enterPressed)
        inputCalls = inputCalls + 1
        inputLastValue = value
        inputLastEnterPressed = enterPressed
    end,
})
assert(playerNameInput:GetValue() == "Player", "Input should use its default text.")
assert(playerNameInput._TextBox.PlaceholderText == "Enter a player name...",
    "Input should display its placeholder.")
playerNameInput:_SetFocused(true)
assert(playerNameInput._Stroke.Color == Context.UITheme.Colors.Accent
    and playerNameInput._Stroke.Transparency == 0,
    "Input focus should highlight its border.")
playerNameInput:_SetFocused(false)
assert(playerNameInput._Stroke.Color == Context.UITheme.Colors.Border,
    "Input border should return to its normal color after focus is lost.")
assert(playerNameInput:SetValue("Programmatic"), "Input should accept programmatic text updates.")
assert(inputCalls == 0, "Programmatic Input updates should not invoke callbacks by default.")
assert(not playerNameInput:_Commit(false), "Programmatic text should already be committed.")

playerNameInput._TextBox.Text = "Player One"
assert(playerNameInput:_Commit(true), "Input should commit user-entered text when focus is lost.")
assert(inputCalls == 1 and inputLastValue == "Player One" and inputLastEnterPressed,
    "Input callback should receive the submitted text and Enter state.")
assert(not playerNameInput:_Commit(false), "Input should not commit an unchanged value twice.")

playerNameInput._TextBox.Text = "Player Three"
assert(playerNameInput:_Commit(false), "Input should commit changed text when focus is lost without Enter.")
assert(inputCalls == 2 and inputLastValue == "Player Three" and not inputLastEnterPressed,
    "Input callback should report when text was committed without Enter.")
assert(playerNameInput:SetValue("Player Two", true),
    "Input should support explicit programmatic callback notification.")
assert(inputCalls == 3 and inputLastValue == "Player Two" and not inputLastEnterPressed,
    "Programmatic Input callback should report a non-Enter update.")

assert(not raidTab:IsSelected() and not fruitTab:IsSelected(), "New Tabs should not steal selection.")

assert(raidTab:Select(), "The Raid Tab should be selectable.")
assert(raidTab:IsSelected() and not combatTab:IsSelected(), "Selecting a Tab should update selection.")
assert(directDropdown:SetOpen(true), "A Dropdown attached directly to a Tab should open.")
assert(directDropdown._OptionsFrame.Parent == Window._ScreenGui,
    "A direct Tab Dropdown should use the shared ScreenGui popover overlay.")
assert(directDropdown:SetOpen(false), "A direct Tab Dropdown should close.")
assert(combatTab:Select(), "The original Tab should be selectable after direct Dropdown testing.")

assert(raidTab:Destroy(), "Destroying a Tab should succeed.")
assert(cleanupSection:IsDestroyed(), "Destroying a Tab should destroy its Sections.")
assert(cleanupLabel:IsDestroyed(), "Destroying a Tab should destroy Labels.")
assert(cleanupButton:IsDestroyed(), "Destroying a Tab should destroy Buttons.")
assert(cleanupToggle:IsDestroyed(), "Destroying a Tab should destroy Toggles.")
assert(cleanupSlider:IsDestroyed(), "Destroying a Tab should destroy Sliders.")
assert(cleanupDropdown:IsDestroyed(), "Destroying a Tab should destroy Dropdowns.")
assert(cleanupMultiChoiceDropdown:IsDestroyed(),
    "Destroying a Tab should destroy a Dropdown configured for multiple selection.")
assert(cleanupInput:IsDestroyed(), "Destroying a Tab should destroy Inputs.")
assert(directLabel:IsDestroyed(), "Destroying a Tab should destroy direct Labels.")
assert(directButton:IsDestroyed(), "Destroying a Tab should destroy direct Buttons.")
assert(directToggle:IsDestroyed(), "Destroying a Tab should destroy direct Toggles.")
assert(directSlider:IsDestroyed(), "Destroying a Tab should destroy direct Sliders.")
assert(directDropdown:IsDestroyed(), "Destroying a Tab should destroy direct Dropdowns.")
assert(directInput:IsDestroyed(), "Destroying a Tab should destroy direct Inputs.")
assert(combatTab:IsSelected(), "Destroying the selected Tab should select the first remaining Tab.")

assert(fruitTab:Select(), "The Fruit Tab should be selectable after another Tab is removed.")
assert(fruitTab:IsSelected() and not combatTab:IsSelected(), "Tab selection should remain valid after removal.")
assert(combatTab:Select(), "The Combat Tab should remain selectable.")

assert(Window._ResizeHandle and Window._ResizeHandle.Parent == Window._Frame, "The resize grip should exist.")
assert(Window._MinimizeButton and Window._MinimizeButton.Parent.Name == "TitleBar", "The title-bar minimize button should exist.")
assert(Window._MinimizeButton.Visible, "The title-bar minimize button should be visible.")
assert(Window._MinimizeButton.ZIndex > Window._Frame.ZIndex, "The minimize button should render above the Window.")
local minimizeIcon = Window._MinimizeButton:FindFirstChild("MinimizeIcon")
assert(minimizeIcon and minimizeIcon.Visible, "The minimize button should contain a visible horizontal-line icon.")
assert(Window:IsVisible(), "Window should start visible.")
assert(Window._ToggleButton.Visible, "The floating UI button should be visible on startup.")

local viewportSize = workspace.CurrentCamera.ViewportSize
local toggleButtonAbsolutePosition = Window._ToggleButton.AbsolutePosition
local toggleButtonSize = Window._ToggleButton.AbsoluteSize
assert(Window._ToggleButton.AnchorPoint == Vector2.new(0, 0.5),
    "The floating UI button should use its left-middle point as its anchor.")
assert(math.abs(toggleButtonAbsolutePosition.X) < 1,
    "The floating UI button should start flush against the left screen edge.")
assert(math.abs(toggleButtonAbsolutePosition.Y + toggleButtonSize.Y / 2 - viewportSize.Y / 2) < 1,
    "The floating UI button should start vertically centered on the left screen edge.")
local toggleButtonCenter = toggleButtonAbsolutePosition + toggleButtonSize / 2
assert(Window:_IsToggleButtonHit(toggleButtonCenter), "The floating UI button should detect a press at its center.")
assert(not Window:_IsToggleButtonHit(toggleButtonCenter + Vector2.new(100, 100)), "The floating UI button should ignore presses outside its bounds.")

local initialWindowPosition = Window._Frame.Position
local startTogglePosition = Window._ToggleButton.Position
Window:_BeginToggleButtonDrag({
    UserInputType = Enum.UserInputType.MouseButton1,
    Position = Vector2.new(100, 100),
})
Window:_UpdateToggleButtonDrag(Vector2.new(150, 140))
Window:_EndToggleButtonDrag(false)

local movedTogglePosition = Window._ToggleButton.Position
assert(movedTogglePosition ~= startTogglePosition, "Dragging the floating UI button should move it.")
assert(Window:IsVisible(), "Dragging the UI button should not change Window visibility.")
assert(Window._Frame.Position == initialWindowPosition, "Moving the UI button should not move the Window.")

Window:_BeginToggleButtonDrag({
    UserInputType = Enum.UserInputType.MouseButton1,
    Position = Vector2.new(150, 140),
})
Window:_UpdateToggleButtonDrag(Vector2.new(viewportSize.X + 1000, viewportSize.Y + 1000))
local maxButtonX = math.max(0, viewportSize.X - Window._ToggleButton.AbsoluteSize.X)
local buttonHalfHeight = Window._ToggleButton.AbsoluteSize.Y / 2
local maxButtonCenterY = math.max(buttonHalfHeight, viewportSize.Y - buttonHalfHeight)
assert(Window._ToggleButton.Position.X.Offset == maxButtonX, "The floating UI button should stay within the right screen edge.")
assert(Window._ToggleButton.Position.Y.Offset == maxButtonCenterY, "The floating UI button should stay within the bottom screen edge.")
Window:_EndToggleButtonDrag(false)

Window:SetVisible(false)
assert(not Window:IsVisible(), "The title-bar hide action should hide the Window.")
assert(not Window._Frame.Visible, "The main Window should be hidden after the minus action.")
assert(Window._ToggleButton.Visible, "The floating UI button should remain visible while the Window is hidden.")

Window:_BeginToggleButtonDrag({
    UserInputType = Enum.UserInputType.MouseButton1,
    Position = Vector2.new(150, 140),
})
Window:_EndToggleButtonDrag(true)
assert(Window:IsVisible(), "Clicking the floating UI button should show a hidden Window.")
assert(Window._Frame.Visible, "The main Window should be visible after toggling it on.")
assert(Window._ToggleButton.Visible, "The floating UI button should remain visible while the Window is shown.")

Window:_BeginToggleButtonDrag({
    UserInputType = Enum.UserInputType.MouseButton1,
    Position = Vector2.new(150, 140),
})
Window:_EndToggleButtonDrag(true)
assert(not Window:IsVisible(), "Clicking the floating UI button should hide a visible Window.")
assert(Window._ToggleButton.Visible, "The floating UI button should remain visible after toggling the Window off.")

Window:SetVisible(true)
assert(Window:IsVisible(), "Window should be able to show again after being hidden.")
assert(Window._Frame.Position == initialWindowPosition, "The floating UI button should not alter the Window position.")

print("[UI Test] Window, direct Tab components, Section components, Dropdown single/multi-choice, and cascading cleanup assertions passed.")
print("[UI Test] The floating UI button should always remain visible; click it to toggle the Window and drag it independently. Test both Dropdown modes, popover outside-click dismissal, Input focus highlighting, Button/Toggle feedback, Slider dragging, Tab scrolling, and Window resizing.")
local environmentName = Environment == _G and "_G" or "getgenv()"
print("[UI Test] Cleanup command: " .. environmentName .. ".MyBloxFruitScriptUIWindow:Destroy()")
