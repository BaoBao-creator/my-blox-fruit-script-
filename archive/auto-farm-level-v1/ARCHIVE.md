# Auto Farm Level v1 — Archived Reference

Status: ARCHIVED / REFERENCE ONLY
Archived from the repository main branch on 2026-12-06.

This directory preserves the complete previous Auto Farm Level implementation and its integration state before the feature is rebuilt from scratch.

## Important
- Nothing in this directory is loaded by `main.lua`.
- These files are preserved for inspection and learning only; do not restore them wholesale as the new implementation.
- The previous implementation had unstable movement, unreliable boss quest/spawn selection, and Fast Attack state coupling. Static review did not reproduce live executor behavior.
- Fast Attack and Auto Stat remain active independently in `src/`; the archived integration snapshots below document how the old farm was connected.

## Preserved runtime files
- `main.lua`: previous module loader and shared context.
- `src/AutoFarmLevel.lua`: complete previous farm state machine.
- `src/Movement.lua`: previous movement implementation.
- `src/EnemyUtils.lua`: previous enemy/spawn helper.
- `src/Bring.lua`: previous Bring feature.
- `src/QuestData.lua`: previous quest discovery and quest-giver resolver.
- `src/FastAttack.lua`, `src/Config.lua`, `src/UI.lua`: integration snapshots showing the old Fast Attack ownership, settings state, and Auto Farm UI tab.

## Preserved project context
- `README.md`, `SDA/PROJECT.md`, `SDA/STRUCTURE.json`, and `SDA/TASK/ACTIVE/auto-farm-level.md` are snapshots of the documentation/task state at archive time.
