# Sea-aware requestEntrance tween shortcuts

Status: ACTIVE

## Goal
Shorten long Auto Farm travel by using the observed Blox Fruits entrance RemoteFunction where a known Sea 1 transition applies, then Tween only the remaining distance.

## Decisions
- Integrate the route check into the existing `Movement.MoveTo` path so Auto Farm quest-giver, spawn, and target movement share the behavior.
- Classify the current Sea from recognized `game.PlaceId` values. Unknown places must not receive entrance requests.
- Enable only the user's inspected Sea 1 pair: `requestEntrance(61163.8515625, 11.6800079, 1819.7840576)` for Underwater City and `requestEntrance(3864.6879883, 6.7369995, -1926.2139893)` for Whirlpool.
- Do not reuse either Sea 1 coordinate in Sea 2 or Sea 3. Research shows other scripts use separate Sea 2 entrance coordinates, but those routes are not enabled without an independently verified call/landing sample.
- Treat the remote return as insufficient proof. Confirm that HumanoidRootPart reaches the observed landing area; otherwise continue with the regular Tween from the current character position.
- Keep cancellation, generation checks, and existing hover restore behavior intact. Apply a cooldown to avoid repeated remote requests.

## Implemented
- Added Sea detection and the two Sea 1 route endpoints to `src/Movement.lua`.
- Added route selection for travel into Underwater City and from the Underwater City region to the mainland via Whirlpool.
- Added landing-position verification, cooldown, cancellation checks, and direct-Tween fallback.
- Bumped the module build identifier and documented the behavior in README and PROJECT.

## Verification
- Static source/interface checks: pending.
- Luau compiler: NOT RUN.
- Live Roblox executor/game test: NOT RUN.

## Next step
Test long travel from the mainland to Underwater City, travel from Underwater City back to a mainland target, confirm Sea 2 and Sea 3 never issue these Sea 1 remote requests, and verify direct-Tween fallback when a route does not teleport.
