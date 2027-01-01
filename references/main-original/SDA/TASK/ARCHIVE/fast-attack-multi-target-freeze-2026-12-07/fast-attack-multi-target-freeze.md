# Fast Attack — multi-target and NPC freeze

Status: PAUSED

## Goal
Upgrade Fast Attack so one attack cycle can submit a grouped hit list for multiple nearby NPCs, with an optional reversible local freeze for those same NPCs.

## Implemented
- Collect and distance-sort living NPCs from `workspace.Enemies`.
- Batch up to 10 nearest targets into one `RegisterHit` request per attack cycle.
- Add a separate LOCK toggle that works independently of Fast Attack.
- Keep LOCK state unchanged when Fast Attack is toggled.
- Persist `FreezeTargets` in `MyBloxFruitScript_Settings.json` and restore it at startup.
- Apply a best-effort local freeze to targeted NPCs and restore saved movement properties/remove the script-owned force when LOCK is disabled, targets leave range/die, or the script is reloaded.
- Update README, PROJECT.md, and STRUCTURE.json.

## Constraints
- Keep Auto Stat and Logger outside this task.
- Preserve the existing attack interval/range controls and module loader contract.
- Freeze is client-side best effort; server-owned NPC simulation may override local changes.
- The grouped hit payload follows a public multi-target pattern; the user has confirmed it hits multiple NPCs in a live session.
- LOCK remains client-side best effort; current server ownership/physics behavior must be judged in live gameplay.

## Verification
- Static source review: PASS (grouped request, 10-target cap, independent LOCK state, persistent setting read/write, restore path, and delimiter/block balance checked).
- SDA STRUCTURE JSON: PASS.
- Lua/Luau compiler: NOT RUN (no compiler installed in the environment).
- Live executor/game verification: NOT RUN for the most recent LOCK persistence/toggle adjustment; user testing remains necessary.

## Pause reason
Auto Farm Level rewrite is being resumed as the current independent task. Preserve this task and return to it after the farm implementation if further LOCK regressions are reported.
