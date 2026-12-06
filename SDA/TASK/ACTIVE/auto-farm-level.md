# Auto Farm Level

Status: ACTIVE

## Goal
Add a level-based quest farming feature while keeping reusable movement and enemy operations separate from feature logic.

## Decisions
- Build quest tiers from `ReplicatedStorage.Quests`; resolve actual quest-giver instances and stored positions from `GuideModule.Data.NPCList` by `InternalQuestName`. Use `workspace.NPCs` only as a fallback.
- Add `Movement.lua` for cancellable character tween movement.
- Add `EnemyUtils.lua` for shared enemy discovery, spawn lookup, and target filtering.
- Add `Bring.lua` as a separate shared service for enemy grouping with built-in rate limiting.
- Add `AutoFarmLevel.lua` as the feature state machine; keep Fast Attack as the shared combat loop and scope its target filter to the current quest mob while Auto Farm is active.
- Runtime toggles start OFF. Bring is independently toggleable and starts OFF.
- Do not assume live gameplay verification; record it as pending until the user tests in an executor.

## Scope
Auto-select the highest level-eligible regular quest available in the current server, travel to its quest giver, accept it through the existing `CommF_` RemoteFunction, locate the matching mob, and farm only that mob. Re-evaluate the target after level changes.

## Implementation
- Added `Movement.lua`, `EnemyUtils.lua`, `Bring.lua`, `QuestData.lua`, and `AutoFarmLevel.lua`.
- Added the Auto Farm UI tab; Bring remains a separate OFF-by-default toggle.
- Fast Attack reuses the shared enemy target lookup and filters to the active quest mob while Auto Farm is driving it.
- Quest giver resolution uses `GuideModule.Data.NPCList`: the game's NPC registry is keyed by actual instances and each record provides `InternalQuestName`, `NPCName`, and `Position`. This avoids requiring the NPC model to be streamed into `workspace.NPCs`.
- Bring keeps a stable anchor mob, moves the player above it, and arranges other matching mobs around the anchor; the shared service enforces a 0.75-second rate limit.
- Missing game modules are retried every five seconds; cached quest state is ignored when the quest UI is hidden; visible UI progress is used when the quest event omits it.

## Verification
- Static GitHub checks: module paths, UI wiring, GuideModule NPC resolution, anchor-based Bring flow, target filtering, runtime toggle reset, quest request wiring, and SDA paths validated.
- Lua/Luau compiler and live Roblox Executor checks are NOT RUN in this environment.
- Live test remains required for current GuideModule NPCList compatibility, quest acceptance, tween movement, attack progression, and server replication of Bring.
