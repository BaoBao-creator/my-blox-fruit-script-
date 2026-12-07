# Misc tab and Walk on Water

Status: ACTIVE

## Goal
Group Auto Stat, Auto Haki, and Walk on Water under one Misc tab, while keeping Farm, Attack, Shop, and Settings separate.

## Decisions
- Reuse the current Stats page as the new Misc page so there is one clear home for Auto Stat rather than an empty duplicate Stats tab.
- Move the Auto Haki toggle out of Settings without changing the existing AutoHaki runtime loop or persistence behavior.
- Add Walk on Water using a local invisible anchored platform that appears on Swimming, follows horizontally while water remains below, and is removed when disabled, on a definite dry surface, after respawn, or whenever Auto Farm is enabled.
- Persist Walk on Water preference in settings schema v4; continue reading existing schema versions 1–3.
- Keep the feature client-side and describe it as a platform-based movement aid, not guaranteed server-side damage immunity.

## Implemented
- Reused the Stats page as Misc and moved the existing Auto Stat controls there.
- Moved the Auto Haki toggle out of Settings and added Walk on Water controls and platform lifecycle handling.
- Added settings v4 migration and persistence for WalkOnWaterEnabled.

## Verification
- Static source/interface checks: PENDING.
- Luau compiler: NOT RUN.
- Live Roblox executor/game test: NOT RUN.

## Next step
Verify the new build in the executor: entering water, walking across it, reaching shore, toggling OFF, respawning, Auto Haki toggle, Auto Stat operation, and Auto Farm interaction.
