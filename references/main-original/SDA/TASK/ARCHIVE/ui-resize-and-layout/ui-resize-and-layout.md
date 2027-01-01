# UI resize and layout redesign

Status: COMPLETED

## Goal
Make the shared control window user-resizable, prevent tab contents from drawing outside the window, and replace the horizontal minimized strip with a compact rounded-square restore button.

## Scope and decisions
- Keep the existing five tabs and all feature controls/logic unchanged.
- Use vertically scrollable, clipped tab pages so long content stays inside the panel.
- Allow resizing from a bottom-right grip with sensible minimum/maximum dimensions and screen-bound clamping.
- Preserve the last expanded size when minimizing and restoring.
- Minimize to a 48×48 rounded BF button; dragging remains available in both expanded and minimized states.

## Implemented
- Reworked \`src/UI.lua\` to use responsive tab widths, clipped \`ScrollingFrame\` pages, a resize grip, and a rounded-square minimize/restore state.
- Kept existing page references and helper APIs so feature modules continue using the same controls and callbacks.

## Verification
- Static source and interface-contract review: PASS (existing feature modules still receive the same page references and UI helper functions).
- Luau compiler: NOT RUN.
- Live Roblox executor/UI interaction test: NOT RUN.

## Next step
Verify resize/drag/minimize behavior in the executor, including long Shop and Auto Stat pages, and adjust any runtime-specific input or scrolling behavior that differs from Roblox UI expectations.


## Minimize-button drag regression — 2026-12-07
- Root cause: minimizing hides `DragArea`, but the previous window-drag handler was attached only to that area. The visible 48×48 BF button had no drag handler.
- Updated the button to track its own press. While minimized, movement beyond 6 pixels drags the square and clamps it within screen bounds; a release without movement restores the full window. In expanded mode, a normal button press still minimizes the window.
- Static source review: PASS for drag threshold, minimized-only movement, viewport clamping, click-to-restore, and removal of the old click callback to avoid double toggles.
- Live Roblox mouse/touch input test: NOT RUN.


## Completion — 2026-12-07
- Resizable and scrollable shared UI implemented; the minimized restore button also supports click-to-restore and drag-to-move.
- Static source checks passed. Live Roblox executor interaction remains unverified and is recorded as NOT RUN.
