# Auto Farm Level — rewrite from scratch

Status: PAUSED

## Goal
Create a new Auto Farm Level implementation from a clean design. The previous v1 implementation is reference-only and must not be restored wholesale or treated as a design constraint.

## Current state
- Previous implementation and integration snapshots are preserved in `archive/auto-farm-level-v1/`.
- Legacy farm modules and their active UI/loader integration have been removed.
- Fast Attack and Auto Stat remain active and independent.

## Pause reason
A separate Fast Attack multi-target and NPC-freeze upgrade is being handled as the only active task. No Auto Farm rewrite work is discarded.

## Next step
Resume by defining and verifying the new farm state model and movement/quest contracts before implementing feature code. Keep the initial rewrite small, observable, and independently testable. Record live executor verification separately from static review.
