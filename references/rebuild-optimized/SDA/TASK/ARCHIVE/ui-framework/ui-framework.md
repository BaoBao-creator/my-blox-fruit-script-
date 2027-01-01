# UI Framework Foundation

Status: **PAUSED**

## Goal
Establish the new UI framework foundation on `feature/full-script-optimization`, beginning with the accepted UI direction and then implementing the Window/Tab/Section hierarchy and a small set of controls.

## Scope
- Record and preserve the agreed UI direction.
- Implement and verify the Window/Tab/Section hierarchy and the six controls: Label, Button, Toggle, Slider, unified single/multi-choice Dropdown, and Input.
- Keep the framework stable, responsive, lightweight, and maintainable.
- Verify resource cleanup, independent Window hide/show controls, tab switching, Slider mouse/touch behavior, Dropdown single/multi-choice popover positioning and outside-click dismissal, Input focus behavior, and all control callbacks in the intended Roblox runtime.

Out of scope for this control expansion: Keybind/Hotkey, feature-specific gameplay systems, and speculative generic framework layers.

## Accepted decisions
- UI priorities: stability, responsiveness, maintainability, then simplicity.
- Hierarchy: UI → Window → Tab → Section → Component.
- Use explicit parent handles: create controls through their Section, not through an implicit current Tab.
- Each major component has its own module file; do not split every helper function into a file.
- Tab pages scroll vertically; Sections and their controls use creation-order layouts.
- Window owns a clearly visible, bordered title-bar minimize button with a horizontal-line icon, plus the resize grip.
- A separate floating `UI` toggle button remains visible whether the main Window is visible or hidden. It starts flush against the left screen edge and vertically centered. Clicking it toggles Window visibility; dragging only changes the button position and does not move the Window.
- The title-bar `−` button only hides the main Window. The floating button is detected through global UserInputService hit-testing and stays clamped within the screen bounds.
- Resizing is performed from the bottom-right grip and is clamped to minimum dimensions and screen bounds.
- Section groups related controls with a heading and separator; no nested Sections initially.
- Initial controls: Label, Button, Toggle.
- Extended controls: bounded numeric Slider, one Dropdown with optional `MultiChoice = true`, and single-line Input.
- Keybind/Hotkey is deliberately deferred until the user explicitly requests it.
- Programmatic Toggle updates synchronize visuals but do not invoke the user callback by default.
- Feature behavior and persistence remain outside UI components.
- Details and implementation contract: [UI_DIRECTION.md](../../../../src/UI/UI_DIRECTION.md).

## Completed
- [x] Confirmed the new feature branch is empty and separate from `main`.
- [x] Agreed on UI design priorities, hierarchy, file organization, API direction, and initial component scope.
- [x] Initialized SDA project orientation and structure map.
- [x] Recorded the accepted UI direction.
- [x] Verified the previous loader's initializer-function contract and the previous UI's PlayerGui-first parenting choice.
- [x] Implemented the initial Theme module.
- [x] Implemented the Window foundation: ScreenGui creation, title bar, bounded drag handling, independent floating visibility toggle, bottom-right resizing, and idempotent cleanup.
- [x] Implemented the public UI facade with a single-window/reload cleanup contract.
- [x] Added a standalone manual executor smoke-test script for the Window layer.
- [x] Implemented Tab creation, explicit selection, automatic first-Tab selection, and child cleanup.
- [x] Added horizontal Tab-strip scrolling and stable creation order after Tab removal.
- [x] Extended the manual smoke test to cover Tab creation, selection, removal fallback, separate floating UI-button movement/toggle behavior, and resize-grip presence.
- [x] Implemented Section creation, vertical content layout, and cascading component cleanup.
- [x] Implemented Label text updates, Button callbacks, and Toggle state/callback behavior.
- [x] Added vertical scrolling to Tab content pages.
- [x] Extended the manual smoke test for Section ownership, control APIs, callback behavior, and cascading cleanup.
- [x] Implemented Slider with bounded numeric values, step snapping, mouse/touch dragging, programmatic updates, and callback handling.
- [x] Implemented single-select Dropdown with replaceable string options, scrolling list, empty state, selection preservation/fallback, and callback handling.
- [x] Integrated Slider and Dropdown into Section, Theme, documentation, and the manual smoke test.
- [x] Implemented multi-selection in Dropdown with an empty-selection state, option replacement, preserved valid selections, callbacks, and cleanup.
- [x] Implemented single-line Input with placeholder/default text, focus-loss commit, Enter-state callback reporting, programmatic updates, and cleanup.
- [x] Integrated Input and the unified Dropdown modes into Section, dependency initialization, documentation, and the manual smoke test.

## Remaining work
1. Add the UI module initialization sequence to the new runtime loader when that loader is built.
2. Run the manual executor smoke test and focused live Roblox checks; fix any runtime-specific issues.
3. Revisit the Section/controls foundation only if runtime feedback reveals a concrete defect.

## Implementation notes
- `Theme.lua`, `Tab.lua`, `Window.lua`, and `init.lua` each return initializer functions for the loader.
- Manual test initialization order is `UITheme` → `UILabel` → `UIButton` → `UIToggle` → `UISlider` → `UIDropdown` → `UIInput` → `UISection` → `UITab` → `UIWindow` → `UI`; the resulting objects are provided through those `Context` fields. The future runtime loader must use this dependency order.
- `Window.new(options)` accepts `Title`, optional numeric `Width`/ `Height`, optional numeric `DisplayOrder`, optional Roblox Instance `Parent`, and an optional `Theme` override.
- The default parent is `LocalPlayer.PlayerGui`. The window ScreenGui is named `MyBloxFruitScriptUI`, has `ResetOnSpawn = false`, and a later initialization removes a stale copy with that name.
- `Window:SetVisible(boolean)`, `Window:ToggleVisible()`, `Window:IsVisible()`, `Window:IsDestroyed()`, and `Window:Destroy()` are implemented. The title-bar `−` uses `SetVisible(false)`; the independent floating UI button toggles visibility on click and remains visible in both states. Dragging the floating button never moves the Window.
- Backward-compatible `SetMinimized`, `ToggleMinimized`, and `IsMinimized` aliases map to Window visibility.
- The bottom-right resize grip updates the window dimensions through event-driven input handling. The width/height minimums are 240×180 pixels, capped down when the initial window is smaller; resizing is clamped to the available viewport.
- The Window exposes a horizontally scrolling `TabContainer` and a `ContentContainer`; `Window:CreateTab(options)` creates and registers a Tab, and the first Tab is selected automatically.
- Window dragging uses event connections only; no per-frame loop or tween is used.
- `Window:_SelectTab(tab)` updates the selected page/button state. Removing the selected Tab automatically selects the first remaining Tab.
- `Tab:Select()`, `Tab:SetSelected(boolean)`, `Tab:IsSelected()`, `Tab:IsDestroyed()`, and `Tab:Destroy()` are implemented. Tabs own their Section children and expose `Tab:CreateSection(options)`.
- `Section:Label(options)`, `Section:Button(options)`, `Section:Toggle(options)`, `Section:Slider(options)`, `Section:Dropdown(options)`, and `Section:Input(options)` create explicit child handles. Sections own a heading, separator, vertical control layout, and cascading cleanup.
- Slider exposes `GetValue()` and `SetValue(number, fireCallback)`, clamps to Min/Max, snaps to Step, and invokes its callback for user drag changes. Programmatic callback notification is disabled by default.
- Dropdown exposes `MultiChoice` (default `false`), `GetValue()`/`SetValue()` in single mode, `GetValues()`/`SetValues()` in multi mode, `SetOptions()`, `SetOpen()`, `ToggleOpen()`, and `IsOpen()`. Its ScreenGui-level popover is not clipped by scrolling content, repositions with the anchor, and closes on outside click, Tab change, Window hide, focus loss, or when its anchor scrolls out of view. Multi mode displays a compact selected-count summary.
- Input exposes `GetValue()` and `SetValue(string, fireCallback)`. It is single-line, retains text after focus loss, and commits changed text when focus is lost; its callback receives the current text and an Enter-pressed boolean. Programmatic callback notification is disabled by default.
- Label exposes `SetText(string)`; Button invokes its optional callback on activation; Toggle exposes `GetValue()` and `SetValue(boolean, fireCallback)`, with callback notification disabled by default.
- Tab pages use a vertically scrolling `ScrollingFrame` with automatic canvas sizing so Sections remain reachable when content exceeds the viewport.
- The UI facade exposes `UI:CreateWindow(options)` and `UI:Destroy()`. Creating a new window destroys the previous environment-held window first.

## Latest UI feedback
- The title-bar minimize control was technically present but visually subtle because it relied on a small font glyph and had no explicit stacking order.
- Replaced the glyph with a centered horizontal-line icon, added a visible outline, increased the hit area slightly, and assigned an explicit ZIndex above the Window.
- Extended the manual smoke test to assert the minimize button and icon are present and visible.

## Latest component refinement
- Merged multi-selection into the existing Dropdown using `MultiChoice = true`; the default remains single-select. Mode-specific accessors are `GetValue/SetValue` or `GetValues/SetValues`.
- Moved the option list into a ScreenGui-level floating popover so Window/Tab clipping does not cut it off. It is anchored to its control, repositions on relevant movement/scroll changes, and closes on outside click, Tab switch, Window hide, or focus loss.
- MultiChoice mode displays a compact selected-count label rather than joining all selected names.
- Input now highlights its border while focused. Button and Toggle share the same theme-based hover/pressed feedback.
- The separate MultiDropdown module/API is removed; Keybind/Hotkey remains deferred until explicitly requested.

## Verification
- SDA and branch state were rechecked before editing.
- Targeted static contract checks: **PASS** (module interfaces, range/step normalization, event-driven input wiring, Dropdown option validation/selection behavior, dependency order, cleanup hooks, test coverage, and SDA mapping).
- Source files, test harness, SDA JSON, and task documentation were reviewed statically after the unified Dropdown/popover and component feedback changes.
- The manual smoke test loads six component modules before Section/Tab/Window and checks both Dropdown modes, floating popover/outside-click behavior, Input focus border, Button/Toggle interaction feedback, component callbacks and cleanup, plus existing Window/Tab/Slider behavior.
- Luau parser/compiler: **NOT RUN** (no Luau compiler is available in the current environment).
- Manual executor smoke test: **NOT RUN**; the test script is ready, but no executor session is connected.
- Live Roblox UI behavior: **NOT RUN**; no executor session is connected.
- Gameplay systems: **NOT RUN**; none have been implemented in the new branch.


## Pause handoff
- Paused on 2026-12-28 to switch to the first gameplay feature, Fast Attack.
- UI framework implementation remains complete at source level; its manual Roblox executor smoke test and live UI checks are still **NOT RUN**.
- Resume this task only if runtime feedback reveals a concrete UI framework defect or when the remaining UI-only verification is explicitly scheduled.
