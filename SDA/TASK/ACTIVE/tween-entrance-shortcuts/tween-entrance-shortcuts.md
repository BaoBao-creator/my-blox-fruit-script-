# Sea-aware shortest entrance route selection

Status: ACTIVE

## Goal
Choose the best movement route for each MoveTo destination by comparing direct Tween with source-aware portal/entrance routes and configured Sea shortcuts.

## Verified Sky coordinates
- Sky 1 -> Sky 2 source: (-4207.001, 1092.881, -372.310), ground `Workspace.Map.Sky.cloud`.
- Sky 1 -> Sky 2 requestEntrance argument: (-6023.5767, 5469.7197, 2203.3083); expected landing: (-6023.583, 5469.574, 2203.316). The user previously tested this route successfully only after clearing the cloud barrier. The current code now approaches the measured Sky 1 source before invoking it.
- Sky 2 -> Sky 1 physical portal source: (-6023.423, 5469.574, 2214.820), ground `Workspace.Map.SkyArea2.Meshes/Bloxfruits_SkyPathing1`.
- Sky 2 -> Sky 1 first arrival: (-4166.610, 1093.647, -347.162); stable arrival: (-4166.610, 1092.881, -347.162), ground `Workspace.Map.Sky.ExitPoint`.
- Teleport recorder observed 5,400.022 studs of displacement. All 20 pre-teleport samples were stable at the Source coordinate; they confirm the pre-transition position but do not reveal the approach direction.
- The reverse route is treated as a physical portal: Tween to the captured Source and wait for the game-triggered transition. No reverse requestEntrance argument is inferred or called.

## Implementation
- Keep the existing `Movement.MoveTo` integration so quest-giver, spawn, and target movement share route selection.
- Sea classification remains gated by recognized `game.PlaceId`; unknown places never call entrance remotes.
- Source-aware route cost is `distance(current, Source) + distance(Arrival, target)`. It is compared against direct Euclidean Tween distance.
- Sky 1 -> Sky 2 approaches the measured Sky 1 source before invoking the known requestEntrance argument. The cloud-barrier prerequisite remains unchanged.
- Sky 2 -> Sky 1 approaches the measured physical portal point, detects an early teleport during the approach tween, waits up to 8 seconds for the expected landing, and continues toward the requested target only after validation.
- Remote and physical portal arrivals validate both landing tolerance and minimum displacement. Failure or timeout falls back to direct Tween from the current root.
- The Tween primitive is shared by portal approach and final travel, preserving MovementToken/Generation cancellation. Hover is released before travel and restored after a successful HoldAfter move.
- Existing Whirlpool, Underwater City, Sea 2, and Sea 3 routes remain otherwise unchanged.

## Verification
- GitHub source update: committed.
- Static review of the updated Movement.lua structure and route data: performed.
- Luau compiler: NOT RUN (no repository-local compiler/test command is defined).
- Live Roblox executor/game test: NOT RUN. Must test both Sky directions, cloud-barrier prerequisite, source approach, portal activation timeout/fallback, and a normal direct route.

## Next step
Live-test Sky 1 -> Sky 2 from outside the measured source and Sky 2 -> Sky 1 from Upper Skylands. Confirm the character reaches each Source, game accepts the transition, stable Arrival matches the configured tolerance, and movement continues to the target without breaking hover or cancellation.
