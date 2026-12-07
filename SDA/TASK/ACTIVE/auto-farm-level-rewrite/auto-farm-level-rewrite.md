# Auto Farm Level — rewrite from scratch

Status: ACTIVE

## Goal
Implement the new Auto Farm Level feature as a small, modular runtime system integrated with the current Fast Attack, LOCK, and shared UI/configuration architecture.

## Decisions
- Use runtime `ReplicatedStorage.Quests` and `GuideModule.Data.NPCList` for quest tiers and quest-giver locations; do not hardcode quest coordinates.
- Use `QuestUpdate.OnClientEvent` (both arguments) and the visible quest UI as a fallback for active quest state/progress.
- Skip all boss quests. Use explicit boss flags when available and the verified one-objective/count-one quest pattern as a fallback; exclude special quest chains such as Bartilo/Citizen.
- Default Bring Distance to **300 studs**, based on the user's observation. Treat it as an initial configurable grouping radius, not a verified server-side NPC leash threshold; adjust after live testing.
- Integrate the active grouped Fast Attack module. Filter hits and farm LOCK to the selected quest mob only.
- Keep manual Fast Attack and saved LOCK preference independent from Auto Farm overrides. Farm must not corrupt the user's manual toggle or persisted LOCK setting.
- Add a Settings tab dropdown for weapon category: Melee, Sword, Gun, or Blox Fruit. Persist the selection; equip matching tools from Character/Backpack through Humanoid:EquipTool.
- Keep the farm toggle session-only; Bring toggle and status/quest display live in the Farm tab.

## Implementation scope
- Add QuestData, Movement, Bring, and AutoFarm modules.
- Extend EnemyUtils for name-filtered attack collection, mob lookup, and dynamic spawn-marker lookup.
- Extend Config with backward-compatible saved settings, selected weapon, and Bring Distance.
- Extend UI with Farm and Settings tabs and expose the pages to feature modules.
- Add the new modules to main.lua's loader and shared context.
- Update README, PROJECT.md, and STRUCTURE.json.

## Current research
- Public v4623 decompile shows quest tiers use `LevelReq`, `Name`, `Task`; guide NPC records are keyed by an Instance/HRP and carry `InternalQuestName`, `NPCName`, `Position`, and `Levels`.
- The quest tracker receives snapshot data in the first QuestUpdate argument; controller metadata such as `Context == "Complete"` can be in the second.
- The old archived AutoFarm/Movement/Bring code is reference only. Reuse useful patterns selectively; do not restore it wholesale.
- Public scripts' BringDistance values are implementation radii, not evidence of the game's server leash distance.
- The active FastAttack currently selects nearest NPCs globally; it needs a name filter and a setter/API for coordinated manual and farm state.

## Current state
- Research and repository architecture inspection complete.
- No runtime implementation changes made yet.
- Relevant previous v1 modules remain under `archive/auto-farm-level-v1/`.
- Repository live-testing is unavailable from GitHub; executor verification must be reported separately.

## Next step
Implement the modules and integration, validate source contracts/config migration/UI paths statically, and leave all in-game behavior explicitly marked for live verification.
