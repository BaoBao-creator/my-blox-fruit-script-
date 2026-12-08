# Source-aware Tween and Sky gate routes

Status: ACTIVE

## Goal
Select the shortest route to each destination while handling physical gates, direct Remote shortcuts, and action-gated Sky transitions correctly.

## Route cost
- Physical/action gate: `distance(currentPosition, Source) + distance(Arrival, target)`.
- Direct Remote shortcut: `distance(Arrival, target)`; the Remote places the character at its expected arrival, so no physical travel-to-source term is added.
- Direct Tween: `distance(currentPosition, target)`.
- Choose the smallest cost, then validate the actual character position after the transition.

## Measured Sky coordinates
- Sky 1 -> Sky 2 source: (-4207.001, 1092.881, -372.310), ground `Workspace.Map.Sky.cloud`; source facing was captured and is preserved for the Melee attack.
- Sky 1 -> Sky 2 arrival: (-6023.577, 5469.574, 2203.308), ground `Workspace.Map.SkyArea2.cloud`.
- Sky 2 -> Sky 1 physical portal source: (-6023.423, 5469.574, 2214.820), ground `Workspace.Map.SkyArea2.Meshes/Bloxfruits_SkyPathing1`; captured facing is preserved.
- Sky 2 -> Sky 1 stable arrival: (-4166.610, 1092.881, -347.162), ground `Workspace.Map.Sky.ExitPoint`.
- Sky 2 -> Sky 1 recorder captured 5,400.022 studs of displacement; its 20 pre-teleport samples were stable at Source.

## Sky behavior
- Sky 1 -> Sky 2 is not a completed Remote teleport. Tween to the measured Source, equip a Melee tool, send repeated simulated left mouse clicks through executor `mouse1click()` or `mouse1press()`/`mouse1release()`, with official Roblox `VirtualInput` fallback to clear the cloud barrier, and wait for the actual transition to the measured Arrival. Do not use FastAttack's NPC-only `RE/RegisterAttack` / `RE/RegisterHit` batch for cloud clearing.
- Sky 2 -> Sky 1 is a physical portal. Tween to its measured Source and wait for the game-triggered transition to its measured Arrival. Do not invent or call a reverse Remote.
- `WeaponUtils.lua` centralizes tool-category detection/equipment and left mouse input simulation; it prefers executor mouse click APIs and falls back to Roblox `VirtualInput` when available. Auto Farm also uses it to equip the configured weapon.

## Other routes
- Direct Remote routes without a Source use only `distance(Arrival, target)` in route selection.
- Sea 1 Whirlpool/Underwater City and the existing Sea 2/Sea 3 candidates remain configured.
- Unknown PlaceIds never issue entrance calls.
- Preserve MovementToken/Generation cancellation, landing displacement/tolerance checks, direct-Tween fallback, and hover restoration.

## Verification
- GitHub source updates: committed to the default branch, including `WeaponUtils.lua`, loader cache bump, README, and SDA docs. Current M1 backend uses simulated left mouse clicks; the previous `Tool:Activate()` method was removed.
- Static integration checks: PASS — measured route coordinates, three route modes, source/arrival cost formulas, simulated M1 click wiring, Auto Farm shared equipment, loader initialization order, and SDA index were checked from fetched source.
- Luau compiler: NOT RUN; no repository-local compiler/test command is defined.
- Live Roblox executor/game test: user confirmed the simulated left mouse click now works; cloud-clear animation/input behavior is confirmed. Full Sky transition and both-direction route verification are still pending.
- Fallback behavior: MeleePortal waits up to 25 seconds; the Sky 2 physical portal waits up to 8 seconds; Remote landing validation waits up to 2.5 seconds. On timeout/rejection, `MoveTo` continues with a direct Tween to the requested destination. This fallback is client-side movement and is not guaranteed to be accepted or completed by the server.
- Still verify actual teleport completion in both Sky directions, route cost selection against direct Tween, and fallback behavior under live server correction.

## Next step
Live-test Sky 1 -> Sky 2 and Sky 2 -> Sky 1. Confirm M1 visibly hits the cloud barrier and the game teleports after the barrier is cleared; inspect logs and tune activation interval/timeout only from observed results.
