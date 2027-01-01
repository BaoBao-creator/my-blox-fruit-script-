# Minimal root runtime and lifecycle API

Status: ACTIVE

## Goal

Restore a small runnable root script on main using the UI framework from references/rebuild-optimized, with exactly two tabs and one initial gameplay feature.

## Requested UI

- Setting tab → Farm Setting section → Fast Attack toggle only.
- Misc tab → Script section → Reload and Close buttons only.

## Implementation decisions

- Root runtime is main.lua plus src/. Reference snapshots remain untouched and are never loaded by the runtime.
- Fast Attack is session-only and starts OFF. OFF has no worker or polling. ON creates one tracked worker; OFF and Destroy cancel and unregister it.
- getgenv().BloxFruitScriptAPI exposes Reload(), Close(), and GetStatus() for external executor scripts. Internal modules use the shared lifecycle context.
- Reload resolves the newest main commit and preflights modules before replacing the current runtime.
- Close performs a full runtime shutdown. The lightweight public API handle remains available for status inspection and a later Reload call.

## Current state

- Root entry point, minimal feature/UI modules, and public lifecycle API implemented.
- UI framework copied from the Rebuild reference snapshot without changing that snapshot.
- Old Raid automation task paused and moved to the archive; no Raid implementation was changed by this task.

## Verification

- PASS: reviewed module dependency order and Fast Attack startup/stop paths statically.
- PASS: validated STRUCTURE.json syntax and mapped-path intent before writing.
- NOT RUN: Luau compiler, Roblox executor test, live remote acceptance, UI interaction, and actual Reload/Close behavior.

## Next step

Run tests/Features/FastAttackLifecycleTest.lua in an executor, then smoke-test both UI tabs, ON/OFF, Reload, and Close. Keep this task ACTIVE until those runtime checks are complete.
