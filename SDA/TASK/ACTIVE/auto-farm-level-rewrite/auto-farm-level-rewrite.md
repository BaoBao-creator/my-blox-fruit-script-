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

## Bring stability investigation — 2026-12-07
The previous Bring implementation could instantly move up to 12 same-name NPC models per call, including models detected just after spawning. It counted a successful `pcall(PivotTo)` as a successful move without checking whether the position persisted. This made client-side/server-side position disagreement a plausible cause of NPCs snapping back or disappearing locally; the exact Blox Fruits server behavior is not confirmed.

The new implementation treats 300 studs as an acquisition radius and moves NPCs in steps no larger than 70 studs. It limits each pass to four models, waits 0.60 seconds after first detecting a model, checks position progress after 0.45 seconds, and pauses retries for four seconds when the move appears not to persist. This is a conservative reliability trade-off and may gather distant NPCs more slowly.

## Verification
- Loader/module path audit: PASS (all 11 loaded modules existed before this Bring-only change; loader was not modified).
- SDA STRUCTURE.json parse and mapped path/type audit: PASS before this change; STRUCTURE description updated with this change.
- Static delimiter/block-balance review: PASS (Bring.lua, AutoFarm.lua, and FastAttack.lua; lexical balance only, not a Luau compile).
- Bring behavior invariants: PASS (no forced SimulationRadius call, four-model batch cap, 70-stud step cap, spawn grace, movement verification, and retry cooldown).
- Luau compiler: NOT RUN; no compiler result is available.
- Live Roblox executor/game test: NOT RUN. It remains unknown whether this reduces NPC despawns or changes XP/Beli reward registration.

## Current state
- The quest-driven Auto Farm implementation remains active on `main`.
- Bring's 300-stud setting is now a scan radius; individual movement is paced and capped.
- This task remains ACTIVE until live gameplay verification is completed and any observed regressions are fixed.

## Next step
Run a controlled comparison with Bring OFF and then ON, keeping the quest, weapon, Fast Attack, and LOCK settings unchanged. Observe at least 30 NPC kills per mode, including whether NPCs visibly snap back, vanish, or fail to award XP/Beli. Capture the farm status and any executor errors if the issue remains.
