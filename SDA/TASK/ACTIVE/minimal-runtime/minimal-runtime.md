# Minimal root runtime and FastAttack worker lifecycle

Status: ACTIVE

## Goal

Restore a small runnable root script on main using the UI framework from references/rebuild-optimized, with exactly two tabs and one initial gameplay feature.

## Requested UI

- Setting tab → Farm Setting section → Fast Attack toggle only.
- Misc tab → Script section → Reload and Close buttons only.

## Implementation decisions

- Root runtime is main.lua plus src/. Reference snapshots remain untouched and are never loaded by the runtime.
- Fast Attack is session-only and starts OFF. OFF has no worker or polling. ON creates one tracked worker; OFF and Destroy cancel and unregister it.
- Reload and Close remain local functions in main.lua and are passed directly to MiscUI. Do not create a public script-wide API.
- Reload resolves the newest main commit and preflights modules before replacing the current runtime.
- Close performs a full runtime shutdown. Reload downloads and initializes the latest main source. Neither action is exposed through getgenv() or _G.

## Current state

- Root entry point and minimal feature/UI modules implemented. Reload/Close are local main.lua handlers.
- UI framework copied from the Rebuild reference snapshot without changing that snapshot.
- Old Raid automation task paused and moved to the archive; no Raid implementation was changed by this task.

## Verification

- PASS: reviewed module dependency order and Fast Attack startup/stop paths statically.
- PASS: validated STRUCTURE.json syntax and mapped-path intent before writing.
- NOT RUN: Luau compiler, Roblox executor test, live remote acceptance, UI interaction, and actual Reload/Close button behavior.

## Next step

Run tests/Features/FastAttackLifecycleTest.lua in an executor, then smoke-test both UI tabs, ON/OFF, Reload, and Close. Keep this task ACTIVE until those runtime checks are complete.
