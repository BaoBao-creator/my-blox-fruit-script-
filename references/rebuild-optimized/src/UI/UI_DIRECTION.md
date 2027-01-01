# UI Direction

Status: **Window, Tab, Section, and six core controls implemented; runtime verification pending**

## 1. Purpose and priorities

Build a UI framework for the script that is reliable, responsive, lightweight, and easy to maintain.

Priority order:

1. **Stability:** predictable creation, updates, destruction, and reload behavior. One component failure must not unnecessarily corrupt unrelated UI.
2. **Responsiveness:** interactions should feel immediate; avoid unnecessary work, repeated Instance creation, per-frame loops, and expensive layout updates.
3. **Maintainability:** clear ownership, consistent APIs, cohesive modules, and straightforward debugging.
4. **Simplicity:** keep the design and code no more complex than required. Do not remove necessary safeguards merely to reduce line count.

Visual design is intentionally restrained. Use a consistent neutral palette, readable text, restrained accent colors, consistent spacing and sizing, and clear control states. Avoid decorative gradients, glow, excessive shadows, and animations that do not improve feedback.

## 2. UI hierarchy

Use this explicit ownership hierarchy:

```text
UI
└── Window
    └── Tab
        └── Section
            └── Component
```

- **UI:** public entry point used by feature modules.
- **Window:** owns the main window, title bar, tab strip, content host, drag/resize behavior, visibility state, active Tab selection, and top-level destruction. It also owns the independent floating UI toggle button.
- **Tab:** represents a major feature category. It owns one tab button, one content page, and its Sections; it controls whether its page is visible.
- **Section:** groups related controls inside a Tab. It has a restrained card surface, visible outline, internal padding, a heading and a separator. The card distinguishes owned controls from direct Tab-level controls; nested Sections are not supported.
- **Component:** an individual control such as Label, Button, Toggle, Slider, Dropdown, or Input.

Each creation method returns a handle to the object it creates. Callers retain those handles and create children through the explicit parent object. Do not route controls to a hidden “currently selected” or “most recently created” Tab.

## 3. Public API direction

Prefer an explicit, parent-to-child API:

```lua
local window = UI:CreateWindow({
    Title = "My Blox Fruit Script"
})

local combatTab = window:CreateTab({
    Name = "Combat"
})

local farmSection = combatTab:CreateSection({
    Name = "Auto Farm"
})

local statusLabel = farmSection:Label({
    Text = "Ready"
})

local actionButton = farmSection:Button({
    Name = "Start",
    Callback = function()
        -- Feature behavior belongs to the feature module.
    end
})

local autoFarmToggle = farmSection:Toggle({
    Name = "Auto Farm",
    Default = false,
    Callback = function(enabled)
        -- Feature behavior belongs to the feature module.
    end
})
```

The exact method signatures may be refined during implementation, but preserve these API properties:

- A control is created through its Section; a Section through its Tab; a Tab through its Window.
- Sections and their controls are arranged vertically in creation order. Tab pages scroll vertically when their content exceeds the visible area.
- Creation order determines visual order within the same parent.
- A component does not need `Tab` or `Section` names in its own arguments.
- Explicit handles make it safe to add controls to an earlier-created Tab later.
- Feature modules declare controls and callbacks; they do not construct the underlying Roblox Instances or layout manually.

## 4. Window behavior

`Window.lua` owns the window and its title-bar controls.

- The default UI parent is the local player's `PlayerGui`. Callers can supply an explicit `Parent` when a different supported container is required.
- The Window creates one persistent `ScreenGui` with `ResetOnSpawn = false`; ordinary character respawns must not recreate the UI.
- The title bar has a dedicated drag area and a clearly bordered minimize button with a centered horizontal-line icon. The button is layered above the title bar content and only hides the main Window; it does not close the script or affect the independent floating UI button.
- A compact draggable `UI` button is a separate control in the same ScreenGui and remains visible whether the main Window is shown or hidden. It starts flush against the left screen edge, vertically centered; clicking it toggles Window visibility, while dragging it only changes the floating button's own position and never moves or restores the Window to that position.
- Detect floating-button presses through UserInputService against its absolute bounds. A click toggles visibility only on release without movement; dragging moves the button within the screen bounds.
- The bottom-right resize grip changes the window width and height in place. Resizing is event-driven, has minimum dimensions, and is clamped to the available screen area.
- Window dragging, floating-button dragging, and resizing use input events only. Do not use a RenderStepped/Heartbeat loop for movement or sizing.
- The tab strip scrolls horizontally when its buttons exceed the available width.
- The first created Tab is selected automatically. Later Tabs do not steal selection; callers can switch explicitly through `tab:Select()`.
- Removing the selected Tab selects the first remaining Tab. Removing a non-selected Tab does not change the current selection.
- Window destruction disconnects its input/click connections, destroys owned child handles, and destroys the ScreenGui, including the floating UI button.
- The UI facade keeps a reference to the current Window in the executor environment so a later UI initialization can destroy the previous instance and avoid duplicate windows.

The framework intentionally avoids decorative animation and a separate close button. Reconsider them only when a concrete requirement appears.

## 5. Available components

The current component set covers the common configuration needs of gameplay features without adding speculative controls:

1. **Label** — display static or explicitly updated text.
2. **Button** — execute an action callback on user activation.
3. **Toggle** — hold a boolean value, reflect it visually, and notify the feature module when changed by user interaction.
4. **Slider** — choose a bounded numeric value with configurable minimum, maximum, step, and default; supports mouse/touch dragging and programmatic updates.
5. **Dropdown** — choose one string by default, or enable multi-selection with `MultiChoice = true`. The option list opens as a floating popover, closes on outside click, and preserves valid selections when its options change.
6. **Input** — enter a single line of text; invokes its callback when focus is lost and the text has changed, reporting whether Enter confirmed the value. Its border highlights while focused. Its border highlights while focused.

Slider example:

```lua
local bringDistance = farmSection:Slider({
    Name = "Bring Distance", Min = 25, Max = 250, Step = 25, Default = 125,
    Callback = function(value)
        -- Apply the selected distance in the feature module.
    end
})
```

`Slider:GetValue()` reads the current value. `Slider:SetValue(number, fireCallback)` clamps to the range and snaps to the configured step; callback notification is disabled by default. User dragging invokes the callback when the value changes.

Dropdown supports both selection modes through one API:

```lua
-- Single selection is the default.
local targetMode = farmSection:Dropdown({
    Name = "Target",
    Options = {"Nearest", "Farthest", "Boss"},
    Default = "Nearest",
    Callback = function(value)
        -- value is one string.
    end
})

-- Multi-selection is enabled explicitly.
local weaponTypes = farmSection:Dropdown({
    Name = "Weapon Types",
    MultiChoice = true,
    Options = {"Melee", "Sword", "Fruit", "Gun"},
    Default = {"Melee", "Sword"},
    Callback = function(values)
        -- values is a fresh array ordered to match Options.
    end
})
```

`MultiChoice` defaults to `false`. In single mode, use `GetValue()` and `SetValue(string, fireCallback)`; changing an option closes the list. In multi mode, use `GetValues()` and `SetValues(array, fireCallback)`; selecting an option keeps the list open, and the closed control displays a selection count instead of concatenating long names. `SetOptions(array, fireCallback)` works in both modes: single mode preserves the current choice or falls back to the first option, while multi mode preserves only still-available selections and does not auto-select. An empty option list is supported in both modes.

The options panel is rendered in a ScreenGui-level overlay, so it is not clipped by the Tab's scrolling content or Window frame. It positions itself above or below the control depending on available screen space, tracks scrolling/window movement, and closes when the user clicks outside, changes tabs, hides the Window, or releases window focus.

Input example:

```lua
local playerName = farmSection:Input({
    Name = "Player Name",
    Placeholder = "Enter a player name...",
    Default = "",
    Callback = function(value, enterPressed)
        -- enterPressed is true when Enter confirmed the text.
    end
})
```

`Input:GetValue()` reads the current text. `Input:SetValue(string, fireCallback)` updates it programmatically without callback notification by default. User-entered text is committed when the TextBox loses focus; the callback runs only if the text differs from the last committed value. The callback receives the text and a boolean indicating whether Enter was pressed. The text is retained after focus is lost.

For Toggle, support programmatic updates through a handle, for example:

```lua
autoFarmToggle:SetValue(true)
```

A Label supports explicit text updates through `SetText(string)`.
A Button invokes its optional callback once per user activation. Callback errors are caught and reported without breaking the UI.
Programmatic Toggle updates through `SetValue(boolean)` synchronize the internal value and visual state without invoking the user callback by default. Passing `true` as the optional second argument explicitly requests callback notification. User interaction invokes the callback once with the new boolean value.

## 6. Module and folder organization

Start with this organization:

```text
src/
└── UI/
    ├── UI_DIRECTION.md
    ├── init.lua
    ├── Window.lua
    ├── Tab.lua
    ├── Section.lua
    ├── Theme.lua
    └── Components/
        ├── Label.lua
        ├── Button.lua
        ├── Toggle.lua
        ├── Slider.lua
        ├── Dropdown.lua
        └── Input.lua
```

Responsibilities:

| File | Responsibility |
|---|---|
| `init.lua` | Create the public UI entry point and expose the supported API. |
| `Window.lua` | Main window, title bar, drag/resize, visibility, floating UI toggle button, tab host, and destruction. |
| `Tab.lua` | Tab button/page, selection state, and Section ownership. |
| `Section.lua` | Section heading, separator, layout, and Component ownership. |
| `Theme.lua` | Shared colors, typography, dimensions, and spacing. |
| `Components/Label.lua` | Label creation, text updates, and destruction. |
| `Components/Button.lua` | Button creation, visual interaction states, callback, and destruction. |
| `Components/Toggle.lua` | Boolean state, visual synchronization, user callback, programmatic updates, and destruction. |
| `Components/Slider.lua` | Bounded numeric Slider state, step snapping, mouse/touch interaction, callback, and cleanup. |
| `Components/Dropdown.lua` | Single/multi selection, floating popover, outside-click dismissal, option replacement, callback, and cleanup. |
| `Components/Input.lua` | Single-line text entry, placeholder/default text, focus-loss commit, callback, and cleanup. |

Do not split every helper function into its own file. Do not add generic Helpers, Utils, Managers, or Services folders pre-emptively. Extract shared code only when a real repeated responsibility appears.

## 7. Ownership, state, and cleanup

- The object that creates a child owns and destroys that child.
- Each object tracks the connections and other disposable resources it creates.
- Destruction is safe to call once; repeated destruction should not produce avoidable errors.
- Destroying a parent cascades to all owned descendants.
- Do not leave old connections, input handlers, tweens, or instances active after destruction or reload.
- Create component Instances once and update their properties when state changes; do not rebuild a component for ordinary state changes.
- Keep feature state and persistence outside the UI component. The feature module owns feature behavior; the Config layer will own saving/loading when introduced.
- Validate required arguments and reject invalid values at public API boundaries.
- Handle callback errors so a faulty callback does not silently break the entire UI. Use the project's chosen logging mechanism once one exists; do not invent a second logger just for UI.

## 8. Performance and visual rules

- Prefer Roblox layout objects and constraints where they make sizing and ordering predictable.
- Avoid unnecessary per-frame connections, polling loops, repeated full-tree searches, and redundant property writes.
- Avoid unnecessary tweens. Any animation must have a clear interaction benefit and a bounded lifecycle.
- Use a small, consistent set of spacing, dimensions, typography, and theme values.
- Keep text readable and controls large enough to interact with reliably.
- Do not add visual effects solely for decoration.

## 9. Initial implementation and verification sequence

Implement incrementally in this order:

1. Window
2. Tab
3. Section
4. Label
5. Button
6. Toggle

Verify each layer before proceeding. At minimum, runtime verification should cover:

- Create a Window, multiple Tabs, Sections, and controls in the expected order.
- Switch between Tabs without duplicating or losing content.
- Hide/show the main Window through both the title-bar `−` button and the independent floating `UI` toggle button; the floating button remains visible in either state.
- Drag the floating `UI` button independently without moving the main Window.
- Resize from the bottom-right grip; verify minimum dimensions and screen-edge clamping.
- Destroy the Window and confirm owned descendants and connections are cleaned up.
- Activate Button and confirm its callback is called once.
- Toggle on/off and confirm the value and visuals stay synchronized.
- Update Toggle programmatically and confirm visuals update without invoking the callback by default.
- Create, destroy, and recreate the UI to check for stale instances or duplicate event handlers.
- Drag Slider with mouse and touch; verify endpoint clamping, step snapping, callback behavior, and connection cleanup.
- Open Dropdown in both modes; verify the floating popover is not clipped, outside clicks close it, it repositions while scrolling/window movement occurs, and option replacement preserves/falls back/clears selections correctly.
- Enter text into Input, confirm with Enter and by moving focus away, and verify callback arguments, unchanged-value suppression, programmatic updates, and cleanup.

Static inspection can verify API shape and resource ownership, but live behavior must be tested in the intended Roblox runtime. Mark unavailable live checks as **NOT RUN**.

## 10. Tab behavior

- Create a Tab through its Window: `local tab = window:CreateTab({ Name = "Combat" })`.
- A Tab handle can be retained and selected later with `tab:Select()`; components never infer a parent from whichever Tab was created most recently.
- Tab buttons use consistent dimensions. The horizontal ScrollingFrame accommodates additional tabs without allowing them to overflow the window.
- Tab owns its vertically scrolling content page and Section children. Destroying a Tab removes its page/button and releases its child resources.
- Section owns its card surface, outline, padding, heading, separator, component layout, and all component handles, including Dropdown and Input. Destroying a Section destroys all of its components.
- Direct Tab-level components remain direct children of the Tab page. When a Tab already contains a Section, the first direct component added afterward is preceded by a standalone divider and spacing so it cannot visually read as part of the previous Section.

## 11. Scope boundaries

This document defines direction, not an instruction to implement every possible control. Keep the framework focused on the current Window/Tab/Section foundation and the six implemented controls. Keybind/Hotkey is deliberately deferred and should only be added after the user explicitly requests it. Do not add further controls unless a concrete feature needs them.
