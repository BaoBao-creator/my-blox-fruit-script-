# Remove PvP and Fighting Style purchase UI; add island Teleport

Status: PAUSED

## Goal
Remove the PvP/Soru feature and the ineffective Fighting Style purchase UI, then add a Sea-aware island dropdown with shared Movement tweening and Sea 2/3 portal routing, including all measured Submarine routes and Dijkstra multi-hop planning.

## Scope and decisions
- Replace the PvP UI tab with Teleport; remove the PvP page, loader initialization, and PvP module.
- Move legacy Soru dispatcher disablement to loader startup before removing the PvP module, so earlier hook state is left pass-through.
- Do not expose Fighting Style purchase buttons: the game checks NPC proximity/interaction manually, so direct CommF requests from this menu are not a useful purchase path. Keep the Haki group.
- Teleport lists destinations for the recognized current Sea and sends every destination through shared Movement at 300 studs/s, retaining entrance-shortcut, rollback, and cancellation behavior. Submerged Island is a normal Movement target; its source-aware Submarine gate is owned by Movement, not Teleport.
- Sea 3 physical portals are bidirectional Touch routes using the user-measured positions: Mansion ↔ Castle on the Sea; Castle on the Sea ↔ Hydra Island; Castle on the Sea ↔ Tiki Outpost. For each candidate edge, compare player-to-source plus arrival-to-destination against direct distance. After a confirmed portal arrival, recalculate so trips can chain multiple gates. Do not call BoatCastleTeleporters or unverified requestEntrance remotes for these gates.
- Sea 2 has no requestEntrance Remote shortcut routes. Its physical Touch edges are bidirectional pairs for Cursed Ship outside (-6505.018, 83.469, -121.978) ↔ inside (919.730, 125.339, 32839.566), and Mansion (-288.183, 306.143, 591.541) ↔ Swan Room (2285.114, 15.434, 911.555). The Teleport dropdown's Cursed Ship target uses the measured interior entrance.
- Submarine route graph: Tiki Outpost → Submerged uses Submarine Worker at `(-16268.519, 25.473, 1374.306)` with `OnTalkToNPC` + `RF/SubmarineWorkerSpeak("TravelToSubmergedIsland")`, landing `(11520.801, -2154.739, 9829.513)`. From Submerged, the Worker at `(11427.613, -2154.762, 9727.649)` uses `RF/SubmarineTransportation` (`GetAvailableLocations`, then `InitiateTeleport`, destination name) for 15 measured exits. Preserve duplicate names/coordinates as separate destination entries and trust server availability/prices.
- Dijkstra treats each route as a directed edge; cost is current-to-first-source + each previous-arrival-to-next-source + final-arrival-to-target. It recomputes after confirmed transitions. `Price > 0` routes are excluded when `Config.AllowPaidSubmarineTravel` is OFF; the toggle is persisted in Settings (default OFF).
- Keep the task active until static verification and a live Roblox test are completed.

## Implementation
Implemented: loader/UI PvP removal, legacy Soru dispatcher cleanup, Haki-only Shop UI (Fighting Styles group and unused purchase helper removed), shared Movement shortcut-skip option, Sea-aware Teleport module with bidirectional multi-hop physical portal routes for Sea 2 Cursed Ship and Mansion/Swan Room plus Sea 3, corrected Cursed Ship interior dropdown target, Submerged Island entry plus 15 outbound SubmarineTransport routes in shared Movement; Dijkstra multi-hop planning; Settings toggle and version-7 persistence for paid Beli routes; updated README, PROJECT, and STRUCTURE map.

Sea 3 Teleport refinement: the normal Great Tree dropdown target now matches the Submarine Worker 2 `Great Tree` landing (`2040.978, 21.984, -6523.986`), and a separate `Great Tree Peak` target was added at the user-measured summit (`3033.624, 2281.360, -7325.256`).

Latest Teleport UI refinement: updated the Sea 3 Port Town, Hydra Island, Floating Turtle, Castle on the Sea, and Candy Cane Island coordinates to the user-provided waypoints; removed only the Sea 3 Mansion dropdown entry (Sea 2 Mansion and physical portal routes remain unchanged). Replaced the one-shot Tween action with an ON/OFF Teleport toggle: enabling starts the selected shared movement, and disabling increments a local session guard and calls the existing `Movement.Stop()` cancellation API. Compactened the card and made the dropdown render above its underlying toggle/status controls, so it no longer needs reserved blank space.

## Verification
- PASS: static source assertions confirm one Teleport loader initialization, no PvP loader/UI references, Haki-only Shop UI with no Fighting Style remote definitions, and a valid SDA JSON map.
- PASS: Sea 3 has six directed Touch route entries using all supplied coordinates; route cost includes approach + exit-to-target and re-evaluates after each confirmed gate. Castle remote attempts are removed.
- PASS: Submerged Island's NPC interaction and `SubmarineWorkerSpeak` travel path are owned by the shared `Movement.lua` Submarine route, not `Teleport.lua`; the Teleport dropdown only supplies the measured landing target to `Movement.MoveTo`.
- PASS: static route inventory contains all 15 supplied Submarine destinations (including distinct names sharing identical positions), exact source/arrival points and prices; Dijkstra filters paid edges unless the persisted setting is enabled. Server location names/prices are checked before `InitiateTeleport`.
- PASS: Sea 3 Teleport contains separate `Great Tree` and `Great Tree Peak` entries with the exact requested coordinates; the normal Great Tree target matches the Worker 2 `SubmarineTransport` arrival. Live standability remains unverified.
- PASS: Teleport source includes the five user-provided Sea 3 coordinate updates, omits Sea 3 Mansion while preserving Sea 2 Mansion, uses the existing `Movement.Stop()` API for the OFF toggle, guards stale async completions, and places the dropdown above the compact panel controls.
- NOT RUN: live Roblox verification of the new landing points, dropdown layering on screen, and cancelling a route during active tween/portal handling.
- PASS: Sea 2 has four directed Touch route entries for the measured Cursed Ship outside/inside and Mansion/Swan Room pairs; the four previous Sea 2 requestEntrance routes are removed. The Cursed Ship dropdown target matches the measured interior gate.
- PASS: Movement no longer forces Vector3/CFrame targets to Y>=10; target validation preserves the requested Y value. Portal transitions still use the game's physical trigger.
- PASS: repository diff confirms src/PvP.lua was deleted and src/Teleport.lua was added.
- NOT RUN: Luau compilation, executor runtime, live Dijkstra route choice against all 15 Submarine destinations, both Submarine Worker NPC lookups, server price/name matching, paid-route toggle persistence in a real executor, actual Submarine landings and server result shape, physical portal activation, and tween rollback/cancellation behavior.

## Handoff
Teleport UI and coordinate changes are committed. Live route, landing, dropdown layering, and mid-tween cancellation tests remain outstanding; resume this task to continue those checks.

## Next step
Run source-level assertions and inspect the final GitHub diff. Live-test the Sea 3 A/B/C portal mapping, both Great Tree waypoints (especially summit footing), the five updated Sea 3 landing positions, dropdown overlay behavior, and stopping an active teleport; update this task with actual results.
