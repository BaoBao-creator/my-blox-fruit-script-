# Auto Farm Level — v1 archived

Archived on 2026-12-06 after user reported that the implementation was unstable. Preserve this record for historical context only; do not use its implementation as the starting architecture for the rewrite.

Status: ARCHIVED — REFERENCE ONLY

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
Auto-select the highest level-eligible quest available in the current server. Before accepting a single-target/boss quest, travel to its spawn marker and verify that its live enemy model appears; otherwise temporarily skip it and choose the next eligible regular quest. Accept the selected quest through the existing `CommF_` RemoteFunction, locate the matching mob, and farm only that mob. Re-evaluate the target after level changes.

## Implementation
- Added `Movement.lua`, `EnemyUtils.lua`, `Bring.lua`, `QuestData.lua`, and `AutoFarmLevel.lua`.
- Added the Auto Farm UI tab; Bring remains a separate OFF-by-default toggle.
- Fast Attack reuses the shared attack loop. Auto Farm enables the existing toggle only when it was OFF and restores OFF on exit only when it enabled it; while Auto Farm runs, attacks are limited to the active quest mob.
- Quest giver resolution uses `GuideModule.Data.NPCList`: the game's NPC registry is keyed by actual instances and each record provides `InternalQuestName`, `NPCName`, and `Position`. This avoids requiring the NPC model to be streamed into `workspace.NPCs`.
- Bring keeps a stable anchor mob, moves the player above it, and arranges other matching mobs around the anchor; the shared service enforces a 0.75-second rate limit.
- Missing game modules are retried every five seconds; cached quest state is ignored when the quest UI is hidden; visible UI progress is used when the quest event omits it.
- One-target quest entries are treated as boss quests. Before accepting one, Auto Farm moves to its spawn marker and waits for a live enemy model; if none appears, it temporarily excludes that boss and chooses the next eligible quest.
- Farm travel speed is reduced from 250 to 225. Hover altitude is fixed to the anchor's initial Y offset and held with AlignPosition, avoiding repeated vertical chase corrections.
- Spawn marker lookup tolerates bracketed level/boss suffixes and can resolve BaseParts, Models, and Attachments.
- GuideModule NPC positions also accept coordinate-table representations.

## Verification
- Static source review: module wiring, boss spawn preflight/fallback path, hover hold cleanup, Fast Attack state restoration, spawn-name matching, and SDA path alignment reviewed.
- Lua/Luau compiler checks and live Roblox Executor testing are NOT RUN in this environment.
- Live test remains required for current GuideModule NPCList compatibility, quest acceptance, tween movement, attack progression, and server replication of Bring.
