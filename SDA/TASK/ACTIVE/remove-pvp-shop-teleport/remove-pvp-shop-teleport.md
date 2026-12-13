# Remove PvP, simplify Fighting Style purchases, and add island Teleport

Status: ACTIVE

## Goal
Remove the PvP/Soru feature, make Fighting Style buttons send their purchase remotes directly, and add a Sea-aware island dropdown with shared Movement tweening and Sea 3 Castle portal support.

## Scope and decisions
- Replace the PvP UI tab with Teleport; remove the PvP page, loader initialization, and PvP module.
- Move legacy Soru dispatcher disablement to loader startup before removing the PvP module, so earlier hook state is left pass-through.
- Fighting Style buttons must not perform client-side prerequisite, ownership, NPC-distance, NPC-dialogue, quest, access, or purchase-status checks. Send the observed CommF payloads directly; Dragon Claw retains its observed two-call BlackbeardReward sequence.
- Teleport lists destinations for the recognized current Sea and uses shared Movement at 300 studs/s, retaining entrance-shortcut, rollback, and cancellation behavior.
- For Sea 3 destinations with Castle portals, try BoatCastleTeleporters:InvokeServer with InitiateTeleport and the matching MapTeleport model; verify arrival near the requested destination and fall back to shared Movement tween if unavailable, rejected, or misrouted. MapTeleportA/B/C labels are a provisional mapping and must be validated live.
- Keep the task active until static verification and a live Roblox test are completed.

## Implementation
Implemented: loader/UI PvP removal, legacy Soru dispatcher cleanup, direct Fighting Style purchase remotes, shared Movement shortcut-skip option, Sea-aware Teleport module, README, PROJECT, and STRUCTURE map.

## Verification
- PASS: static source assertions confirm one Teleport loader initialization, no PvP loader/UI references, direct Fighting Style remotes without client prerequisite/NPC/quest checks, the two Dragon Claw calls, shared Movement use, and a valid SDA JSON map.
- PASS: repository diff confirms src/PvP.lua was deleted and src/Teleport.lua was added.
- NOT RUN: Luau compilation, executor runtime, live Fighting Style remote behavior, the provisional MapTeleportA/B/C destination mapping, portal arrival, island coordinate accuracy, and live tween rollback/cancellation behavior.

## Next step
Run source-level assertions and inspect the final GitHub diff. Live-test the Sea 3 A/B/C portal mapping, landing positions, and all island tween targets; update this task with actual results.
