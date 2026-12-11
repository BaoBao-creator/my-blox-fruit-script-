# PvP Player-Target Soru

Status: ACTIVE

## Goal
Add a PvP tab with an optional Soru Player mode. When the game's normal Soru request is made, select the nearest visible player near the mouse cursor and redirect the existing request to that player's HumanoidRootPart when the target is within 200 studs. Otherwise preserve the game's original request.

## Scope
- Add the PvP page to the shared UI.
- Add a session-only Soru Player toggle and adjustable cursor FOV.
- Install one persistent, generation-safe namecall hook that rewrites only the game's `CommE:FireServer("Soru", ...)` request; never send a duplicate request.
- Keep the game's original Soru arguments unchanged when no valid target is found.
- Update README and SDA architecture/map notes.

## Decisions
- Default OFF; FOV defaults to 120 screen pixels and is configurable from 30–300.
- Target selection uses camera projection, cursor distance, line-of-sight, and the observed 200-stud Soru range.
- Redirect only argument 3 (destination CFrame), preserving the original source, destination rotation, timestamp, and other arguments.
- Live server acceptance and actual in-game landing must be verified in Roblox after the source change.

## Verification
- Static source review and repository/SDA consistency checks are required.
- NOT RUN: live Roblox executor test, Remote Inspector interaction, and actual Soru landing.
