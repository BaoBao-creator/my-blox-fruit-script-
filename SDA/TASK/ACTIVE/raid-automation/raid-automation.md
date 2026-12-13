# Raid Automation

Status: ACTIVE

## Goal
Provide a dedicated Sea 2/3 Raid tab for farming Fragments. Select a normal/advanced Raid, request a Special Microchip, equip and summon it, recognize Raid state/island waves, and clear only Raid NPCs with the existing server-validated FastAttack path.

## Research findings
- Scientist dialogue uses CommF:InvokeServer("RaidsNpc", "Check") to check Level 1100 / Advanced unlocks and CommF:InvokeServer("RaidsNpc", "Select", raidName) to request the selected chip. Select result 1 means accepted; 0 means Level 1100 is missing; a string is the server's display/error text. The decompiled dialogue lists normal chips at $100,000 every 2 hours or a physical-fruit trade; the server controls advanced chip terms and purchase eligibility.
- ReplicatedStorage.Raids provides normal and advanced lists (the decompiled v4623 list currently includes Flame, Ice, Quake, Light, Dark, Spider, Magma, Buddha, Sand; advanced Phoenix and Dough).
- Public scripts locate Special Microchip, equip it, then use the Sea-specific summon ClickDetector: Sea 2 Map.CircleIsland.RaidSummon2.Button.Main.ClickDetector; Sea 3 Map["Boat Castle"].RaidSummon2.Button.Main.ClickDetector.
- The public event pattern listens to ReplicatedStorage.Remotes.Raids.OnClientEvent: StartTimer begins and Finished ends the Raid. PlayerGui.Main.Timer.Visible is a fallback.
- Island markers are Workspace._WorldOrigin.Locations["Island 1".."Island 5"]; public code searches markers near the player and routes to islands with active enemies.
- Public KillAura implementations that assign Humanoid.Health = 0 and force SimulationRadius do not establish server-credited kills. Do not copy them.
- Existing project APIs: EnemyUtils.GetTargets indexes Workspace.Enemies; FastAttack.lua submits RegisterAttack / grouped RegisterHit for up to 10 in-range NPCs; WeaponUtils.Equip(Config.FarmWeapon) equips the current configured category.

## Implementation
- Added Raid.lua and the Raid tab/page. The type list comes from ReplicatedStorage.Raids, with safe fallbacks if that module is unavailable.
- The Buy button and Auto Raid use RaidsNpc Check/Select, enforce the Level/Advanced unlock response, and apply retry backoff to server errors. Explicit two-hour cooldown text triggers a two-hour retry pause. Auto Raid starts OFF and is Sea 2/3 only.
- When a chip is present, Auto Raid equips Special Microchip, moves to the current Sea's summon ClickDetector, then invokes the executor's fireclickdetector. If the executor does not expose that function, the UI reports that a manual click is required; it does not claim the Raid started.
- Raids.StartTimer/Finished is the primary state signal; PlayerGui.Main.Timer.Visible is the fallback.
- The worker scans Island 1..5 markers and live Models under Workspace.Enemies; assigns each living enemy to its nearest Raid marker, chooses the nearest marker with active NPCs, and rejects targets outside the selected marker's region. When no Raid wave is present it disables Raid hits.
- Enemies.ChildAdded schedules an early scan/attack request. FastAttack keeps its configured interval/shared throttle and uses the current Config.AttackRange; it sends the existing server hit remotes, not local health writes. The Raid worker equips Config.FarmWeapon before enabling hits.
- Raid suspends Auto Farm movement when Auto Farm was already ON. It restores the previous state only after the Raid is finished and the timer/settle period clears; if Auto Raid is manually stopped mid-Raid, Auto Farm stays locked until that same stable end state, whether or not it was previously enabled. Reload cleanup stops Raid first and never resumes an invalidated Auto Farm worker.
- Raid reuses configured attack range and does not increase range or force client network ownership. Rewards/Fragments remain server-controlled.

## Verification
- PASS (research): verified the Scientist dialogue, Raid configuration, public summon paths, Raid event pattern, island markers, and client/server limits of KillAura approaches.
- PASS (static): Raid UI is exported and loaded after Auto Farm/FastAttack; Auto Farm can be paused/restored; Raid event and EnemyAdded listeners are connected and reload-cleaned; target predicate requires an active wave, Workspace.Enemies membership, and nearest selected Raid marker; selected FarmWeapon is equipped before hit mode; Auto Raid starts OFF; no local Humanoid.Health or SimulationRadius writes exist in Raid.
- PASS (static structure): 29/29 focused checks passed, including Lua token/block delimiter balance for Raid, FastAttack, AutoFarm, Config, main, and UI; STRUCTURE.json parses.
- NOT RUN: Luau compiler, live RaidsNpc Check/Select, chip appearance, executor fireclickdetector, summon acceptance, StartTimer/Finished order, island progression, real server damage/kill credit, and Fragment rewards.

Loader build: 20261213-raid-init-diagnostics-71. The Raid initializer is isolated with xpcall; if UI construction fails, the Raid page shows the captured traceback and other modules continue loading.

## Next step
Live-test with a normal Raid in Sea 2 first: purchase one chip, confirm equip and summon, then watch island status and whether a newly spawned Raid NPC enters the grouped hit request. Verify completion gives Fragments before testing repeat raids/advanced types.
