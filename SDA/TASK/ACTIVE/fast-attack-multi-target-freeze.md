# Fast Attack — multi-target and NPC freeze

Status: ACTIVE

## Goal
Upgrade Fast Attack so one attack cycle can submit a grouped hit list for multiple nearby NPCs, with an optional reversible local freeze for those same NPCs.

## Scope
- Collect and distance-sort living NPCs from `workspace.Enemies`.
- Batch up to 10 nearest targets into one `RegisterHit` request per attack cycle.
- Add an independent Freeze NPC toggle that suppresses local movement/jumping and local velocity while targets are in range.
- Restore saved movement properties and remove the script-owned force when freeze is disabled, Fast Attack is turned off, targets leave range/die, or the script is reloaded.
- Update relevant project documentation and `STRUCTURE.json`.

## Constraints
- Keep Auto Stat, Logger, and the Auto Farm rewrite outside this task.
- Preserve the existing attack interval/range controls and module loader contract.
- Freeze is client-side best effort; server-owned NPC simulation may override it.
- Do not report live-game behavior as verified without an executor test.

## Verification
- Static source review and repository consistency checks are required.
- Live executor verification: NOT RUN by the assistant; user testing is required.
