# Misc tab and Walk on Water

Status: PAUSED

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


## Single-platform replacement — 2026-12-11
- User confirmed the standalone local Part test works: one anchored collidable Part placed at `footY - 0.75` supports the character.
- Replaced the old 100×100 platform plus welded support pad with exactly one invisible 18×1×18 anchored Part. It uses the tested root/HipHeight/Root.Size foot-height calculation, follows X/Z during PreSimulation, and keeps its initial Y.
- Removed the support-pad weld, one-time character lift, support-specific Noclip exclusion, and old support-pad runtime creation. Initialization/respawn cleanup removes legacy support pads from the prior build.
- Dry-surface detection now raycasts downward while excluding the character and platform, so the moving platform does not mask the underlying water/land material.
- Updated the loader module-build key so executor reload fetches the new Misc.lua instead of a cached old module.
- Static source review: PASS for one Part creation path, no active support-pad creation/weld, PreSimulation following, toggle/death/respawn/Auto Farm/reload cleanup, and loader cache version update.
- Luau compiler: NOT RUN. Integrated live Roblox executor test: NOT RUN; the standalone Part test is confirmed by the user, but the integrated feature still needs a gameplay check.
- Next: reload the script in-game and test entering water, walking continuously, reaching shore, toggling OFF, respawning, and Noclip/Auto Farm interactions.


## Follow-up correction — 2026-12-11
- User reported the integrated build 40 did not work although the standalone Part test did.
- Identified two unverified differences from the test: the integrated version moved the anchored Part every PreSimulation frame, and a failed/non-water raycast was treated as proof of dry land, deleting the Part after 0.35s.
- Removed raycast cleanup. Creation now accepts either Swimming state or FloorMaterial=Water. Shore cleanup uses FloorMaterial and ignores Air, Water, and ForceField (the platform's own material).
- Restored stationary-platform behavior: keep the 18×18 Part fixed while the player walks on it and recenter only when the player is 5 studs from its center, keeping a margin before reaching the edge.
- Increased loader cache build to `20261211-single-water-platform-41`.
- Live integration remains NOT RUN. Static checks to confirm one Part and no support pad remain necessary.


## Fixed sea-level platform — 2026-12-11
- User clarified the required behavior: always create one Part to prevent falling into the sea; sea-surface height is approximately world Y=0.
- Simplified the feature to one invisible, anchored, collidable 100×1×100 local Part. Its top face is fixed at Y=0 (center Y=-0.5).
- The Part is created immediately whenever the Walk on Water toggle is ON, without waiting for Swimming. No raycasts, FloorMaterial checks, support pad, weld, or character lift.
- Keep the Part at a fixed Y and recenter only horizontally when the player approaches its edge. Remove it when disabled/reloading or the character root is unavailable; recreate after respawn.
- Loader cache build updated to `20261211-water-surface-y0-42`.
- Live executor verification remains pending.


## Handoff — paused for independent Shop update
- Current Walk on Water implementation remains the fixed anchored 100×1×100 platform with its top face at world Y=0.
- Static/source implementation is recorded above; integrated live executor verification remains pending.
- Resume this task before making further Walk on Water changes.
