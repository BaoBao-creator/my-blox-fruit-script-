# PvP Player-Target Soru

Status: ACTIVE

## Goal
Add a PvP tab with an optional Soru Player mode. When the game's normal Soru request is made, select the nearest visible player near the mouse cursor and redirect the existing request to that player's HumanoidRootPart when the target is within 200 studs. Otherwise preserve the game's original request.

## Scope
- Add the PvP page to the shared UI.
- Add a session-only Soru Player toggle and adjustable cursor FOV.
- Install a persistent, generation-safe namecall hook that rewrites only the game's `CommE:FireServer("Soru", ...)` request; never send a duplicate request.
- Keep the game's original Soru arguments unchanged when no valid target is found.
- Update README and SDA architecture/map notes.

## Decisions
- Default OFF; FOV defaults to 120 screen pixels and is configurable from 30–300.
- Target selection uses camera projection, cursor distance, line-of-sight, and the observed 200-stud Soru range measured from argument 2's source CFrame.
- Redirect only argument 3 (destination CFrame), preserving the original destination rotation, source, timestamp, and remaining arguments.
- The outgoing game request is rewritten and forwarded once; it is not suppressed and replayed as a second request.
- The hook dispatcher is kept in the executor environment across reloads, is disabled during teardown, and can rebind if the CommE instance changes.

## Implementation
- Added `src/PvP.lua`, the PvP tab/page, loader integration, and reload cleanup.
- Updated README, PROJECT.md, and STRUCTURE.json.
- Added a visible cursor-centered FOV outline while Soru Player is enabled.

## Verification
- PASS: static checks confirmed loader/module wiring, seven-tab UI wiring, reload cleanup, single hook installation path, exact CommE/Soru filtering, 200-stud range check, FOV selection, line-of-sight check, destination-only rewrite, default-request fallback, and SDA map/docs consistency.
- NOT RUN: Luau compilation in the target executor, live Roblox Remote Inspector interaction, server acceptance, and actual Soru landing.
- Next: test with a player in the FOV and within 200 studs, then with no player in FOV while aiming at a Part; confirm the second case follows the game's default Soru behavior.
