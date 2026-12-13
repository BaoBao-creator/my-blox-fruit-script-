# Raid Automation

Status: ACTIVE

## Goal
Add a dedicated Raid tab for Second/Third Sea: select Raid type, purchase a Special Microchip, start the Raid, detect the active Raid/island, and clear Raid NPCs using the existing server-validated FastAttack pipeline.

## Research findings
- The current decompiled Scientist dialogue uses `CommF_:InvokeServer("RaidsNpc", "Check")` to check Level 1100 and Advanced Raid unlocks, and `CommF_:InvokeServer("RaidsNpc", "Select", raidName)` to acquire the selected chip. `Select` result 1 means accepted; 0 means level too low; a string is a displayed error.
- `ReplicatedStorage.Raids` contains normal raid types and `advancedRaids` (currently normal: Flame, Ice, Quake, Light, Dark, Spider, Magma, Buddha, Sand; advanced: Phoenix, Dough).
- Public implementations identify the carried chip as `Special Microchip`, equip it, then interact with the Sea-specific summon ClickDetector: Sea 2 `Map.CircleIsland.RaidSummon2.Button.Main.ClickDetector`; Sea 3 `Map["Boat Castle"].RaidSummon2.Button.Main.ClickDetector`.
- Public Raid automation listens to `ReplicatedStorage.Remotes.Raids.OnClientEvent`: `StartTimer` and `Finished`; `PlayerGui.Main.Timer.Visible` is a secondary active-state signal.
- Island markers are `Workspace._WorldOrigin.Locations["Island 1".."Island 5"]`. Public implementations search markers within 3000 studs of the player.
- Public scripts also contain a client-only KillAura that assigns `Humanoid.Health = 0` and forces SimulationRadius. This is not evidence of server-accepted kills and must not be copied.
- The project already has `EnemyUtils.GetTargets` indexing `Workspace.Enemies`, and `FastAttack.lua` sends `RegisterAttack` / grouped `RegisterHit` requests for up to 10 in-range NPCs. Raid targeting should reuse that path with a raid-region predicate; do not write NPC health locally.

## Architecture
- Add `Raid.lua` plus a UI Raid page/tab. Keep the selected chip type explicit.
- Auto Raid is session-only and starts OFF. It may acquire a chip only when one is absent, then equip and trigger the Sea-specific summon interaction.
- Raid active-state is driven by the Raids RemoteEvent and corroborated by the Timer GUI.
- Identify the target island through the live `Island 1..5` markers and nearby live NPCs. Filter Raid targets by Workspace.Enemies membership and proximity to the active Raid island, not by arbitrary global nearest-Humanoid scans.
- Use the existing FastAttack remote pipeline with a Raid-only target predicate. Enemies.ChildAdded should request an early attack cycle; the normal configured attack interval remains authoritative.
- Coordinate with Auto Farm so its quest movement does not compete with Raid movement. Preserve the Auto Farm state for a deliberate restore when Raid finishes.
- Disable all Raid workers, filters, and event connections when toggled OFF, finished, respawned, or reloaded.

## Verification
- PASS (research): verified the Scientist dialogue, raid configuration, current public raid module, island-marker approach, and the client/server distinction in kill-aura approaches.
- NOT RUN: source implementation, Luau compile, chip purchase, summon interaction, Raid event order, island progression, server-accepted damage, and fragment reward verification.

## Next step
Implement the Raid tab and event-driven state machine; then statically verify task cancellation, reload cleanup, target filtering, and no local Humanoid.Health writes.
