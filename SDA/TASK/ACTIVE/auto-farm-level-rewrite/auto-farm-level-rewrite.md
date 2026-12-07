# Auto Farm Level — rewrite from scratch

Status: ACTIVE

## Goal
Implement the new Auto Farm Level feature as a modular runtime system integrated with current Fast Attack, LOCK, UI, and settings architecture.

## Decisions
- Use live `ReplicatedStorage.Quests` and `GuideModule.Data.NPCList`; do not hardcode quest/NPC coordinates.
- Capture both arguments from `QuestUpdate.OnClientEvent`; use visible quest UI as a fallback for active quest/progress.
- Skip boss quests. Explicit tier flags take precedence; count-one single-objective quests are the fallback classifier. Exclude Bartilo/Citizen special chains.
- Bring Distance defaults to **300 studs**. It is the maximum distance from the selected anchor to same-name mobs that Bring will move; it is not a verified server leash distance.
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
- Updated `main.lua`, README, PROJECT.md, and STRUCTURE.json.

## Verification
- Loader/module path audit: PASS (all 11 loaded modules exist on the current main branch).
- SDA STRUCTURE.json parse and mapped path/type audit: PASS.
- Static delimiter/block-balance review: PASS across main.lua and all 11 active src Lua files.
- Integration contract checks: PASS (config v1 migration, saved settings keys, page exports, target-name filtering, farm state API, temporary LOCK, and Bring Distance default).
- Luau compiler: NOT RUN; a delimiter/block check is not a compiler.
- Static Auto Haki contract review: PASS (HasBuso guard, Buso command, generation-bound loop, retry delay, saved preference, and Settings control).
- Live Roblox executor/game test: NOT RUN. Quest acceptance, current QuestUpdate payloads, weapon category metadata/equip, movement/hover replication, grouped attack acceptance, Bring replication, actual snap-back threshold, and live HasBuso/Buso behavior remain unverified.

## Current state
- Implementation and static review are complete on `main`.
- Bring Distance is set to 300 studs as the initial anchor-to-mob grouping radius.
- This task remains ACTIVE until live gameplay verification is completed and any observed regressions are fixed.

## Next step
Run the current loadstring in-game and confirm Auto Haki activates when HasBuso is absent, does not issue repeated Buso requests while active, and retries after respawn. Then test Auto Farm OFF first, a regular non-boss quest, selected weapon equip, Fast Attack/LOCK interaction, and Bring ON at 300 studs. Reduce the radius if NPCs snap back; report exact status text or executor errors for any failure.
