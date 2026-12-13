# Remove PvP and Fighting Style purchase UI; add island Teleport

Status: ACTIVE

## Goal
Remove the PvP/Soru feature and the ineffective Fighting Style purchase UI, then add a Sea-aware island dropdown with shared Movement tweening and Sea 3 Castle portal support.

## Scope and decisions
- Replace the PvP UI tab with Teleport; remove the PvP page, loader initialization, and PvP module.
- Move legacy Soru dispatcher disablement to loader startup before removing the PvP module, so earlier hook state is left pass-through.
- Do not expose Fighting Style purchase buttons: the game checks NPC proximity/interaction manually, so direct CommF requests from this menu are not a useful purchase path. Keep the Haki group.
- Teleport lists destinations for the recognized current Sea and uses shared Movement at 300 studs/s, retaining entrance-shortcut, rollback, and cancellation behavior.
- For Sea 3 destinations with Castle portals, try BoatCastleTeleporters:InvokeServer with InitiateTeleport and the matching MapTeleport model; verify arrival near the requested destination and fall back to shared Movement tween if unavailable, rejected, or misrouted. MapTeleportA/B/C labels are a provisional mapping and must be validated live.
- Keep the task active until static verification and a live Roblox test are completed.

## Implementation
Implemented: loader/UI PvP removal, legacy Soru dispatcher cleanup, Haki-only Shop UI (Fighting Styles group and unused purchase helper removed), shared Movement shortcut-skip option, Sea-aware Teleport module, README, PROJECT, and STRUCTURE map.

## Verification
- PASS: static source assertions confirm one Teleport loader initialization, no PvP loader/UI references, Haki-only Shop UI with no Fighting Style remote definitions, shared Movement use, and a valid SDA JSON map.
- PASS: repository diff confirms src/PvP.lua was deleted and src/Teleport.lua was added.
- NOT RUN: Luau compilation, executor runtime, the provisional MapTeleportA/B/C destination mapping, portal arrival, island coordinate accuracy, and live tween rollback/cancellation behavior.

## Next step
Run source-level assertions and inspect the final GitHub diff. Live-test the Sea 3 A/B/C portal mapping, landing positions, and all island tween targets; update this task with actual results.
