# Auto Farm Level — rewrite from scratch

Status: ACTIVE

## Goal
Implement and stabilize the quest-driven Auto Farm Level feature as a modular runtime system integrated with current Fast Attack, LOCK, UI, and settings architecture.

## Decisions
- Use live `ReplicatedStorage.Quests` and `GuideModule.Data.NPCList`; do not hardcode quest/NPC coordinates.
- Capture both arguments from `QuestUpdate.OnClientEvent`; use visible quest UI as a fallback for active quest/progress.
- Skip boss quests. Explicit tier flags take precedence; count-one single-objective quests are the fallback classifier. Exclude Bartilo/Citizen special chains.
- Bring Distance defaults to **300 studs**. It is the maximum scan distance from the selected anchor, not a verified server leash distance or a single-move distance.
- Farm-controlled hits must filter to the exact active quest mob.
- Auto Farm uses temporary attack/LOCK overrides and must not alter the manual Fast Attack toggle or persisted LOCK preference.
- Settings dropdown selects Melee, Sword, Gun, or Blox Fruit and persists the choice.
- Farm weapon defaults to Melee; Bring defaults OFF; Auto Farm starts OFF.

## Implemented
- Added `QuestData.lua`, `Movement.lua`, `Bring.lua`, `AutoFarm.lua`, and `Settings.lua`.
- Extended `EnemyUtils.lua` with exact-name target filtering, living mob lookup, and dynamic spawn-marker enumeration.
- Added version 2 config migration while preserving version 1 saved values.
- Added `AutoHaki.lua`: check `Character:FindFirstChild("HasBuso")` before calling `CommF_:InvokeServer("Buso")`, with retry throttling.
- Added a persistent Auto Haki toggle to Settings, default ON for new configurations.
- Added Farm/Attack/Stats/Settings tabs and persistent weapon/Bring Distance controls.
- Added Fast Attack APIs for independent manual and Auto Farm state, including farm-only target filtering and temporary LOCK.
- Added Auto Farm quest selection, boss skipping, StartQuest flow, QuestUpdate tracking, selected category equip, hover movement, and optional Bring.
- Reworked Bring from up to 12 immediate model teleports into paced movement: wait for newly detected NPCs to stabilize, move at most four NPCs per pass, cap each move to 70 studs, verify progress on the next pass, and cool down targets that appear to be corrected back by the server.
- Removed the forced hidden `SimulationRadius` increase; it did not establish that the client owned or could authoritatively move each NPC.
- Updated `main.lua`, README, PROJECT.md, and STRUCTURE.json.

## Bring stability investigation — initial patch (SUPERSEDED)
The previous Bring implementation could instantly move up to 12 same-name NPC models per call, including models detected just after spawning. It counted a successful `pcall(PivotTo)` as a successful move without checking whether the position persisted. This made client-side/server-side position disagreement a plausible cause of NPCs snapping back or disappearing locally; the exact Blox Fruits server behavior is not confirmed.

The initial conservative patch treated 300 studs as an acquisition radius and moved NPCs in steps no larger than 70 studs, with a 0.60-second first-seen delay, 0.45-second progress check, and four-second retry cooldown. These provisional values were replaced by the Bring and hover optimization below.

## Bring and hover optimization — 2026-12-07
- Changed cluster selection to cache each living NPC's root position once, then score candidate anchors by `groupSize² / (playerDistance + 100)`, capped at the 10-target Fast Attack batch. This favors dense same-name clusters while accounting for travel distance.
- Bring now manages one anchor plus up to nine non-anchor NPCs. Stable slots persist for living NPCs until they die, disappear, or leave the configured acquisition radius; the selected anchor's old slot is released when it becomes the new anchor.
- Bring prioritizes nearby unassigned NPCs, moves at most four NPCs per 0.4-second pass, caps each movement step at 55 studs, applies a 0.4-second first-seen grace period, and verifies progress after 0.4 seconds. Targets that appear to be corrected back receive a 2.5-second retry cooldown.
- Movement now separates tween cancellation from hover release. The hover constraint uses stronger force/responsiveness, and vertical fall velocity is damped while holding.
- Auto Farm no longer resets its hover height when the anchor dies or no matching NPC is visible. It holds the current altitude while waiting at spawn markers or without a spawn marker, and the `QuestUpdate` completion callback also preserves hover only while Auto Farm remains enabled. The baseline resets when the selected quest changes. Full 3D tweens are used for horizontal repositioning; vertical errors are left to AlignPosition instead of repeatedly restarting the tween.
- The bring pack size is limited to nine moved NPCs plus the anchor, matching Fast Attack's ten-target batch.

## Verification
- Loader/module path audit: PASS (all 11 loaded modules existed before this Bring-only change; loader was not modified).
- SDA STRUCTURE.json parse and mapped path/type audit: PASS before this change; STRUCTURE description updated with this change.
- Static delimiter/block-balance review: PASS (Bring.lua, Movement.lua, AutoFarm.lua, and FastAttack.lua; lexical balance only, not a Luau compile).
- Static behavior invariants: PASS (10-target grouping cap, stable slots, four-model batch cap, 55-stud step cap, cached cluster scoring, persistent hover during no-mob wait, progress completion and `QuestUpdate` completion while Auto Farm is enabled, and horizontal-only repositioning).
- SDA STRUCTURE.json parse: PASS.
- Luau compiler: NOT RUN; no compiler result is available.
- Live Roblox executor/game test: NOT RUN. NPC grouping, server-side NPC movement acceptance/reward registration, and whether hover remains stable under combat physics still require in-game testing.

## Current state
- The quest-driven Auto Farm implementation remains active on `main`.
- Bring's 300-stud setting is now a scan radius; individual movement is paced and capped.
- This task remains ACTIVE until live gameplay verification is completed and any observed regressions are fixed.

## Next step
Test the new build in-game with Bring ON: confirm the group contains at most ten targets including the anchor, the selected cluster is dense and nearby, and already-gathered NPCs keep their positions after the anchor dies. Observe at least 30 kills; separately verify that hover height stays constant during combat, immediately after a kill, and while waiting for respawn. Compare Bring OFF only if NPC disappearance or reward loss continues.
