# Auto Farm Level

Status: ACTIVE

## Goal
Add a level-based quest farming feature while keeping reusable movement and enemy operations separate from feature logic.

## Decisions
- Build quest tiers from the live `ReplicatedStorage.Quests` module and resolve quest-giver NPCs from the live dialogue/NPC registry. Avoid a large coordinate table that becomes stale after game updates.
- Add `Movement.lua` for cancellable character tween movement.
- Add `EnemyUtils.lua` for shared enemy discovery, spawn lookup, target filtering and optional bring behavior.
- Add `AutoFarmLevel.lua` as the feature state machine; keep Fast Attack as the shared combat loop and scope its target filter to the current quest mob while Auto Farm is active.
- Runtime toggles start OFF. Bring is independently toggleable and starts OFF.
- Do not assume live gameplay verification; record it as pending until the user tests in an executor.

## Scope
Auto-select the highest level-eligible regular quest available in the current server, travel to its quest giver, accept it through the existing `CommF_` RemoteFunction, locate the matching mob, and farm only that mob. Re-evaluate the target after level changes.

## Verification
- Inspect source contracts and Lua/Luau syntax where tooling permits.
- Validate module URLs, UI wiring, settings/state reset, and `STRUCTURE.json`.
- Live test in Roblox Executor remains required.
