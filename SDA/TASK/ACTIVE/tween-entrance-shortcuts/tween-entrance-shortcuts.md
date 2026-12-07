# Sea-aware shortest entrance route selection

Status: ACTIVE

## Goal
Choose the shortest movement option for each MoveTo destination by comparing direct Tween with every configured requestEntrance arrival point in the current Sea.

## Decisions
- Use the existing `Movement.MoveTo` integration so quest-giver, spawn, and target movement share the route selector.
- Classify the current Sea through recognized `game.PlaceId` values used by Blox Fruits scripts. Unknown places never issue entrance calls.
- For direct movement, calculate `distance(currentPosition, target)`.
- For each entrance, calculate `distance(expectedArrivalPosition, target)`; choose the smallest option across direct Tween and all entrances. Since requestEntrance relocates the character, do not add a physical distance-to-portal term.
- Do not apply a minimum player distance, minimum target distance, or target-region radius cutoff. A route is chosen strictly by shortest remaining Euclidean distance.
- Use separate `Remote` and `Arrival` values. Underwater City and Whirlpool have user-measured arrival values; other routes use provisional public-script coordinates until verified in game.
- Current candidate list: Sea 1 Whirlpool and Underwater City only; Sea 2 Dock, Cafe, Ice Castle approach, Cursed Ship; Sea 3 Mansion, Castle on the Sea, Hydra Island. The old Skylands shortcuts were removed until fresh coordinates can be captured after the Sea 1 map rework.
- After a selected remote, wait for the character root to reach its expected landing. If validation fails or the remote errors, use direct Tween from the current root.
- Preserve cancellation/generation checks and existing hover behavior.

## Implemented
- Replaced route-radius and minimum-source-distance filtering with a shortest-distance selector over direct Tween and every entrance for the active Sea.
- Added all candidate routes from the researched public route table and retained measured user arrivals for Underwater City and Whirlpool.
- Included every entrance in the same selection process, including Whirlpool; removed the special source-position threshold.
- Updated build identifier, README, PROJECT, and STRUCTURE.

## Verification
- Static source/integration checks: pending.
- Luau compiler: NOT RUN.
- Live Roblox executor/game test: NOT RUN.

## Next step
Verify shortest-route selection with targets near several entrance locations and with a direct route shorter than all candidates. Live-test each candidate to refine provisional arrival positions and remove endpoints that are rejected by the current server.
