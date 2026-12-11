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
- Static source/interface checks: PASS (page references, one connection per toggle, v4 migration, water-state/raycast lifecycle, and loader module path).
- Luau compiler: NOT RUN.
- Live Roblox executor/game test: NOT RUN.

## Next step
Verify the new build in the executor: entering water, walking across it, reaching shore, toggling OFF, respawning, Auto Haki toggle, Auto Stat operation, and Auto Farm interaction.


## Static verification — 2026-12-07
- Auto Stat points to the shared Misc page; the Settings page no longer creates an Auto Haki control.
- Misc binds each toggle once and persists both preferences through settings v4.
- Walk on Water creates a local platform on Swimming, checks the surface below, removes on a definite dry surface, and suppresses the platform during Auto Farm.
- Static Luau delimiter/block checks: PASS for UI.lua, AutoStat.lua, Settings.lua, Config.lua, Misc.lua, and main.lua.


## Handoff — paused 2026-12-07
- Implementation and static checks are recorded above.
- Live testing remains pending for swimming entry/exit, moving to shore, toggle OFF, respawn, Auto Haki, Auto Stat, and Auto Farm interaction.
- Resume this task before further changes to Walk on Water or its Misc controls; do not duplicate it while the entrance-shortcut task is active.


## Diagnostic update — 2026-12-11
- Resumed after the user reported unreliable Walk on Water behavior.
- Set both the 100×100 anchored platform and welded foot support pad to `Transparency = 0.5` so their positions and contact geometry are visible during testing.
- Kept collision, anchoring, positioning, swimming detection, recentering, cleanup, and Noclip interaction unchanged.
- Next: live executor test while entering water and walking; observe whether both parts appear in the expected positions and whether the character remains supported. Use those observations to guide the next fix.
- Verification: source-level review only; live Roblox executor test remains pending.
