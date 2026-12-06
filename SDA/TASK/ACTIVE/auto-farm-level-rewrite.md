# Auto Farm Level — rewrite from scratch

Status: ACTIVE

## Goal
Create a new Auto Farm Level implementation from a clean design. The previous v1 implementation is reference-only and must not be restored wholesale or treated as a design constraint.

## Current state
- Previous implementation and integration snapshots are preserved in `archive/auto-farm-level-v1/`.
- Legacy farm modules and their active UI/loader integration have been removed.
- Fast Attack and Auto Stat remain active and independent.

## Next step
Define and verify the new farm state model and movement/quest contracts before implementing feature code. Keep the initial rewrite small, observable, and independently testable. Record live executor verification separately from static review.
