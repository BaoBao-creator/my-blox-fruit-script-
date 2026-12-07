# Sea-aware requestEntrance tween shortcuts

Status: ACTIVE

## Goal
Shorten long Auto Farm travel by using a known Blox Fruits entrance RemoteFunction for the matching destination region and current Sea, then Tween only the remaining distance.

## Decisions
- Integrate route selection into the shared `Movement.MoveTo` path so quest-giver, spawn, and target movement use the same logic.
- Classify the current Sea from recognized `game.PlaceId` values. Unknown places never receive entrance requests.
- Sea 1 user-verified routes: Underwater City and Whirlpool, with measured post-call root positions from the user's Remote Inspector output.
- Sea 1 community-referenced candidates: Skylands 2 and Skylands 3.
- Sea 2 community-referenced candidate: Cursed Ship.
- Sea 3 community-referenced candidates: Castle on the Sea, Hydra Island, and Mansion.
- Do not reuse a route's coordinates in another Sea. Public scripts provide evidence that these are separate Sea-specific entrances, not proof that current servers still accept every route.
- A shortcut is eligible only when the target is near its intended region and the player is at least 5,000 studs away. The Whirlpool route is a special exit used only from the Underwater City region toward the mainland.
- After every call, verify both proximity to the expected landing and meaningful displacement. Sea 1 uses measured arrival locations; other routes use their request coordinate provisionally. If the check fails, continue with direct Tween from the current root.
- Preserve movement cancellation/generation checks, existing hover behavior, and a global entrance cooldown.

## Implemented
- Added recognized Sea PlaceId mapping and individual route tables for Sea 1, Sea 2, and Sea 3.
- Added target-region matching, per-route expected-arrival validation, Whirlpool exit routing, and direct-Tween fallback.
- Bumped the module build identifier and updated README, PROJECT, and STRUCTURE.

## Verification
- Static source/integration checks: PASS (Sea gates, route definitions, one RemoteFunction call site, target-region selection, landing/displacement validation, fallback, cancellation checks, build identifier, and one ACTIVE SDA task).
- Luau compiler: NOT RUN.
- Live Roblox executor/game test: NOT RUN.

## Next step
Test each route from a different far-away region in the corresponding Sea. Confirm the character reaches the expected destination before the remaining Tween, verify a rejected/ineffective route falls back without hanging, and ensure no route from another Sea is ever called.
