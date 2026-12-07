# Auto Farm Level — rewrite from scratch

Status: ACTIVE

## Goal
Implement the new Auto Farm Level feature as a modular runtime system integrated with current Fast Attack, LOCK, UI, and settings architecture.

## Decisions
- Use live `ReplicatedStorage.Quests` and `GuideModule.Data.NPCList`; do not hardcode quest/NPC coordinates.
- Capture both arguments from `QuestUpdate.OnClientEvent`; use the visible quest UI as a fallback for active quest/progress.
- Skip boss quests. Explicit tier flags take precedence; count-one single-objective quests are the fallback classifier. Exclude Bartilo/Citizen special chains.
- Bring Distance defaults to **300 studs** as the initial configurable same-name grouping radius. It is not a verified server leash distance.
- Farm-controlled hits must filter to the exact active quest mob.
- Auto Farm uses a temporary attack/LOCK override and must not alter the manual Fast Attack toggle or persisted LOCK preference.
- Settings dropdown selects Melee, Sword, Gun, or Blox Fruit and persists the choice.
- Farm weapon defaults to Melee; Bring defaults OFF; Auto Farm starts OFF.

## Implemented
- Added `QuestData.lua`, `Movement.lua`, `Bring.lua`, `AutoFarm.lua`, and `Settings.lua`.
- Extended `EnemyUtils.lua` with exact-name target filtering, living mob lookup, and dynamic spawn-marker enumeration.
- Added version 2 config migration while preserving version 1 saved values.
- Added Farm/Attack/Stats/Settings tabs and persistent weapon/Bring Distance controls.
- Added Fast Attack APIs for independent manual and Auto Farm state, including farm-only target filtering and temporary LOCK.
- Added Auto Farm quest selection, boss skipping, StartQuest flow, QuestUpdate tracking, selected category equip, hover movement, and optional Bring.

## Current state
- All new files and runtime loader/UI/config integration have been committed to `main`.
- README, PROJECT.md, and STRUCTURE.json have been updated.
- Static source review is in progress; no Lua/Luau compiler or live Roblox executor is available in this environment.
- Bring Distance is currently 300 studs. Actual server leash behavior, NPC movement replication, QuestUpdate payloads on the current game version, grouped attack acceptance, and tool category matching remain live-test items.

## Next step
Finish static contract review and verify that every loader path, UI page, state setter, config key, and SDA map entry matches the committed source. Then ask the user to run the script in-game and report observable issues; do not mark runtime behavior verified without that test.
