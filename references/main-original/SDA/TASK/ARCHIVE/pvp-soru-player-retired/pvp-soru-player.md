# PvP Player-Target Soru

Status: PAUSED

## Goal
Provide an optional PvP Soru Player mode. While enabled, pressing G directly sends one custom Soru request. It prioritizes a visible player near the cursor within FOV and 200 studs; otherwise it targets a cursor raycast hit Part/surface within 200 studs. Native game R input and Soru Remote calls are not intercepted.

## Scope
- Keep the PvP page in the shared UI.
- Keep the session-only Soru Player toggle and adjustable cursor FOV.
- Use G as the custom trigger; leave native R behavior untouched.
- Remove the custom module's namecall interception and bypass mechanism.
- Disable any persistent Soru hook dispatcher left by earlier builds during initialization.
- Update README and SDA architecture/map notes.

## Decisions
- Default OFF; FOV defaults to 120 screen pixels and is configurable from 30–300.
- G is handled by UserInputService.InputBegan; typing into a focused TextBox does not trigger Soru.
- Player selection scans `Workspace.Characters:GetChildren()` first, resolves each model with `Players:GetPlayerFromCharacter()` and a player-name fallback, then adds valid `Player.Character` models not already seen as a respawn/streaming fallback. It uses camera projection, cursor distance, line-of-sight, and a 200-stud root-to-root range. The mouse position is compared directly with `WorldToViewportPoint` output; both use viewport-origin coordinates, so GUI inset must not be subtracted.
- When no player qualifies, cursor raycast fallback sends Soru to a hit Part/surface within 200 studs; no hit means no custom request.
- Custom Remote argument shape remains based on the observed log: "Soru", source CFrame, destination CFrame, tick(), random integer. The fifth argument's exact semantics remain UNVERIFIED.
- The custom request is sent directly through CommE:FireServer; this module no longer blocks or rewrites native Soru calls.
- Prior builds installed a persistent namecall wrapper. The new module sets its old dispatcher to pass-through; the wrapper itself may remain installed because executor hooks are not removed here.

## Implementation
- Updated src/PvP.lua to use G and direct Remote sending, scan Workspace.Characters before Player.Character, retain FOV/visibility/200-stud range and cursor Part/surface fallback, and label the UI status as client-side request sending rather than server-confirmed Soru.
- Updated loader build to 20261211-pvp-soru-player-fix-50.
- Updated README.md, PROJECT.md, and STRUCTURE.json.

## Verification
- PASS: source-level checks confirm the custom module no longer installs a hook or contains an interception/bypass send path; G is the only custom trigger.
- PASS: legacy hook dispatcher states are explicitly disabled on initialization.
- PASS: static review confirms Workspace.Characters is scanned first and Player.Character remains a deduplicated fallback.
- PASS: static review confirms cursor FOV uses raw GetMouseLocation coordinates with WorldToViewportPoint and does not apply an extra GUI-inset offset.
- NOT RUN: Luau compilation in the target executor, live G-key interaction, Remote Inspector observation, server acceptance, cooldown behavior, and actual Soru landing.
- Latest user test reported that the previous R-triggered version did not work, and the user could not confirm whether native Soru calls were blocked. This change removes that interception dependency; it does not establish server acceptance of the custom request.
- Next: reload build 50, enable Soru Player, and press G with a visible player in FOV; verify the selected player is reported and test actual Soru landing. Keep Remote Inspector SEND ON if checking whether CommE receives the request.


## Handoff
Paused on 2026-12-13 because the user chose to remove the PvP feature entirely and replace its UI tab with island Teleport. The previous PvP implementation is retained in this archive for history; it is not part of the active product scope.
