# Fast Attack — multi-target and NPC freeze

Status: ACTIVE

## Goal
Upgrade Fast Attack so one attack cycle can submit a grouped hit list for multiple nearby NPCs, with an optional reversible local freeze for those same NPCs.

## Implemented
- Collect and distance-sort living NPCs from `workspace.Enemies`.
- Batch up to 10 nearest targets into one `RegisterHit` request per attack cycle.
- Add a separate LOCK toggle; it is available only while Fast Attack is ON.
- Apply a best-effort local freeze to targeted NPCs and restore saved movement properties/remove the script-owned force when LOCK is disabled, Fast Attack is turned off, targets leave range/die, or the script is reloaded.
- Update README, PROJECT.md, and STRUCTURE.json.

## Constraints
- Keep Auto Stat and Logger outside this task.
- Preserve the existing attack interval/range controls and module loader contract.
- Freeze is client-side best effort; server-owned NPC simulation may override local changes.
- The grouped hit payload follows a public multi-target pattern, but the current game server's acceptance of this repo's existing two-argument `RegisterHit` signature is not confirmed.

## Verification
- Static source review: PASS (grouped request, 10-target cap, restore path, UI gating, and delimiter/block balance checked).
- SDA STRUCTURE JSON: PASS.
- Lua/Luau compiler: NOT RUN (no compiler installed in the environment).
- Live executor/game verification: NOT RUN; user test required.
