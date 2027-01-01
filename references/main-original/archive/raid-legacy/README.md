# Archived Raid implementation (pre-rebuild)

This folder preserves the complete Raid implementation removed from the active runtime on 2026-12-14.

## Snapshot files

- `src/Raid.lua`: the complete previous Raid controller, including chip selection/purchase, equip/summon flow, Raid state and island detection, target filtering, combat orchestration, UI construction, and reload cleanup.
- `integrations/main.lua`: previous loader integration and Raid initialization diagnostics.
- `integrations/UI.lua`: previous shared UI source with the Raid tab/page wiring.
- `integrations/FastAttack.lua`: previous Raid attack activation, target predicate, and early-cycle hook.
- `integrations/AutoFarm.lua`: previous Auto Farm pause/resume hook used by Raid.
- `integrations/Config.lua`: previous Raid worker cleanup and state reset during reload.

These are full-file snapshots from the same source state immediately before the Raid extraction. They are retained as reference material, not loaded by the active script.

## Active state after extraction

- The active Raid tab remains in the shared UI but contains no controls or automation.
- The active loader no longer loads or initializes the old Raid module.
- Fast Attack and Auto Farm no longer expose Raid-specific hooks.
- The old controller is not deleted from history; its preserved source is under this folder.

## Rebuild approach

Implement the Raid tab again one requested function at a time. Do not copy the entire legacy controller back into the active runtime. Reuse only the specific archived behavior that is reviewed and requested.
