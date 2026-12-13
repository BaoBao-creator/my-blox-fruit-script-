# Remove PvP and Fighting Style purchase UI; add island Teleport

Status: ACTIVE

## Goal
Remove the PvP/Soru feature and the ineffective Fighting Style purchase UI, then add a Sea-aware island dropdown with shared Movement tweening, Sea 3 portal routing, and direct below-sea-level tweening for Submerged Island.

## Scope and decisions
- Replace the PvP UI tab with Teleport; remove the PvP page, loader initialization, and PvP module.
- Move legacy Soru dispatcher disablement to loader startup before removing the PvP module, so earlier hook state is left pass-through.
- Do not expose Fighting Style purchase buttons: the game checks NPC proximity/interaction manually, so direct CommF requests from this menu are not a useful purchase path. Keep the Haki group.
- Teleport lists destinations for the recognized current Sea and sends every destination through shared Movement at 300 studs/s, retaining entrance-shortcut, rollback, and cancellation behavior. Submerged Island is a normal negative-Y destination, not an NPC/Remote special case. Initial waypoint below Sub Port 01: (-16269.704, -2100, 1373.660); this is provisional until live position verification.
- Sea 3 physical portals are bidirectional Touch routes using the user-measured positions: Mansion ↔ Castle on the Sea; Castle on the Sea ↔ Hydra Island; Castle on the Sea ↔ Tiki Outpost. For each candidate edge, compare player-to-source plus arrival-to-destination against direct distance. After a confirmed portal arrival, recalculate so trips can chain multiple gates. Do not call BoatCastleTeleporters or unverified requestEntrance remotes for these gates.
- Sea 2 has no requestEntrance Remote shortcut routes. Its physical Touch edges are bidirectional pairs for Cursed Ship outside (-6505.018, 83.469, -121.978) ↔ inside (919.730, 125.339, 32839.566), and Mansion (-288.183, 306.143, 591.541) ↔ Swan Room (2285.114, 15.434, 911.555). The Teleport dropdown's Cursed Ship target uses the measured interior entrance.
- For Submerged Island, do not interact with Submarine Worker or call submarine remotes. Use the shared Movement tween directly to the provisional underwater waypoint and validate that the character remains below Y=-100 and within 220 studs after arrival. Retain the existing Movement behavior that preserves negative Y targets.
- Keep the task active until static verification and a live Roblox test are completed.

## Implementation
Implemented: loader/UI PvP removal, legacy Soru dispatcher cleanup, Haki-only Shop UI (Fighting Styles group and unused purchase helper removed), shared Movement shortcut-skip option, Sea-aware Teleport module with bidirectional multi-hop physical portal routes for Sea 2 Cursed Ship and Mansion/Swan Room plus Sea 3, corrected Cursed Ship interior dropdown target, direct Submerged Island tween integration through shared Movement; updated README, PROJECT, and STRUCTURE map.

## Verification
- PASS: static source assertions confirm one Teleport loader initialization, no PvP loader/UI references, Haki-only Shop UI with no Fighting Style remote definitions, and a valid SDA JSON map.
- PASS: Sea 3 has six directed Touch route entries using all supplied coordinates; route cost includes approach + exit-to-target and re-evaluates after each confirmed gate. Castle remote attempts are removed.
- PASS: Submerged Island's NPC interaction and `SubmarineWorkerSpeak` travel path are removed from `Teleport.lua`; the destination now uses the same `Movement.MoveTo` path as ordinary islands with a negative-Y waypoint and post-tween position validation.
- PASS: Sea 2 has four directed Touch route entries for the measured Cursed Ship outside/inside and Mansion/Swan Room pairs; the four previous Sea 2 requestEntrance routes are removed. The Cursed Ship dropdown target matches the measured interior gate.
- PASS: Movement no longer forces Vector3/CFrame targets to Y>=10; target validation preserves the requested Y value. Portal transitions still use the game's physical trigger.
- PASS: repository diff confirms src/PvP.lua was deleted and src/Teleport.lua was added.
- NOT RUN: Luau compilation, executor runtime, below-sea-level tween acceptance and behavior, Cursed Ship and Mansion/Swan Room Touch activation in both directions, physical portal trigger activation at all six Sea 3 directions, multi-hop route choices, Submerged Island direct-tween acceptance and exact underwater waypoint calibration, portal arrival, island coordinate accuracy, and live tween rollback/cancellation behavior.

## Next step
Run source-level assertions and inspect the final GitHub diff. Live-test the Sea 3 A/B/C portal mapping, landing positions, and all island tween targets; update this task with actual results.
