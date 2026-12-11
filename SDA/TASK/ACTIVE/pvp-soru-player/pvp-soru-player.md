# PvP Player-Target Soru

Status: ACTIVE

## Goal
Add an optional PvP Soru Player mode that blocks native game Soru remotes while enabled and handles R directly. It should prioritize a player near the cursor within FOV and 200 studs; otherwise target a cursor raycast hit Part/surface within 200 studs.

## Scope
- Add the PvP page to the shared UI.
- Add a session-only Soru Player toggle, R hotkey, and adjustable cursor FOV.
- Install one persistent namecall hook that suppresses game-originated `CommE:FireServer("Soru", ...)` calls while enabled.
- Allow only the module's scoped custom Soru request through the hook.
- Preserve native Soru behavior when the toggle is OFF.
- Update README and SDA architecture/map notes.

## Decisions
- Default OFF; FOV defaults to 120 screen pixels and is configurable from 30–300.
- R is handled by `UserInputService.InputBegan`; typing into a focused TextBox does not trigger Soru.
- Player selection uses camera projection, cursor distance, line-of-sight, and a 200-stud root-to-root range.
- When no player qualifies, cursor raycast fallback sends Soru to a hit Part/surface within 200 studs; no hit means no custom request.
- Custom Remote argument shape is based on the observed log: `"Soru", source CFrame, destination CFrame, tick(), random integer`. The fifth argument's exact semantics remain UNVERIFIED.
- The custom request preserves source/destination rotation from the local root and sends once through a scoped hook bypass.
- Legacy rewrite hook state is explicitly disabled; the new dispatcher is stored in the executor environment and remains single-install across reloads.

## Implementation
- Added `src/PvP.lua`, PvP tab/page, loader integration, and reload cleanup.
- Updated README, PROJECT.md, and STRUCTURE.json.
- Added a visible cursor-centered FOV outline while Soru Player is enabled.

## Verification
- PASS: prior static checks confirmed loader/module wiring, seven-tab UI wiring, reload cleanup, 200-stud player check, FOV selection, line-of-sight, and SDA map/docs consistency.
- PASS: current source review confirms one StopPvp/SetEnabled/InstallHook definition, an R input handler, one scoped custom send path, and a persistent hook that blocks native Soru calls unless the bypass is active.
- NOT RUN: Luau compilation in the target executor, live Roblox Remote Inspector interaction, server acceptance, cooldown behavior, and actual Soru landing.
- Next: test with an in-FOV player within 200 studs, then aim at a Part within 200 studs with no valid player; verify no request is sent when neither target exists. Check whether the server accepts the generated fifth argument.
