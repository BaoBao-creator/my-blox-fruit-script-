# Auto Farm Level — rewrite from scratch

Status: PAUSED

## Goal
Implement and stabilize the quest-driven Auto Farm Level feature as a modular runtime system integrated with Fast Attack, UI, and settings architecture.

## Decisions
- Use live `ReplicatedStorage.Quests` and `GuideModule.Data.NPCList`; do not hardcode quest/NPC coordinates.
- Capture both arguments from `QuestUpdate.OnClientEvent`; use visible quest UI as a fallback for active quest/progress.
- Skip boss quests. Explicit tier flags take precedence; count-one single-objective quests are the fallback classifier. Exclude Bartilo/Citizen special chains.
- Bring Distance defaults to **200 studs**. It is only the radius of each candidate NPC's own spawn-centered 3D sphere; the assigned destination must be inside that sphere. Auto Farm uses a separate fixed 200-stud radius for initial same-name cluster scoring.
- Farm-controlled hits must filter to the exact active quest mob.
- Auto Farm supplies the selected mob name to FastAttack; the attack worker remains active independently of Auto Farm travel and quest states.
- Settings dropdown selects Melee, Sword, Gun, or Blox Fruit and persists the choice.
- Farm weapon defaults to Melee; Bring defaults ON and persists its ON/OFF preference; Auto Farm starts OFF.

## Implemented
- Added `QuestData.lua`, `Movement.lua`, `Bring.lua`, `AutoFarm.lua`, and `Settings.lua`.
- Extended `EnemyUtils.lua` with exact-name target filtering, living mob lookup, and dynamic spawn-marker enumeration.
- Added config version 3 migration for version 1 and 2 settings, including migration of the old 300-stud default to 200.
- Added `AutoHaki.lua`: check `Character:FindFirstChild("HasBuso")` before calling `CommF_:InvokeServer("Buso")`, with retry throttling.
- Added persistent Auto Haki and Bring ON/OFF preferences; both default ON when no saved preference exists.
- Added Farm/Attack/Stats/Settings tabs and persistent weapon/Bring Distance controls.
- Added Fast Attack APIs for independent manual and Auto Farm state, including farm-only target filtering and temporary LOCK.
- Added Auto Farm quest selection, boss skipping, StartQuest flow, QuestUpdate tracking, selected category equip, hover movement, and optional Bring.
- Reworked Bring into cluster-aware grouping with a 10-target total pack (one anchor plus nine others), stable slots, cached cluster selection, and paced client-side movement.
- Removed the forced hidden `SimulationRadius` increase; it did not establish that the client owned or could authoritatively move each NPC.
- Updated `main.lua`, README, PROJECT.md, and STRUCTURE.json.

## Bring stability investigation — initial patch (SUPERSEDED)
The previous Bring implementation could instantly move up to 12 same-name NPC models per call, including models detected just after spawning. It counted a successful `pcall(PivotTo)` as a successful move without checking whether the position persisted. This made client-side/server-side position disagreement a plausible cause of NPCs snapping back or disappearing locally; the exact Blox Fruits server behavior is not confirmed.

The initial conservative patch treated 300 studs as an acquisition radius and moved NPCs in steps no larger than 70 studs, with a 0.60-second first-seen delay, 0.45-second progress check, and four-second retry cooldown. These provisional values were replaced by the Bring and hover optimization below.

## Bring and hover optimization — 2026-12-07
- Changed cluster selection to cache each living NPC's root position once, then score candidate anchors by `groupSize² / (playerDistance + 100)`, capped at the 10-target Fast Attack batch. This favors dense same-name clusters while accounting for travel distance.
- Bring now manages one anchor plus up to nine non-anchor NPCs. Stable slots persist for living NPCs until they die, disappear, or leave the configured acquisition radius; the selected anchor's old slot is released when it becomes the new anchor.
- Bring prioritizes nearby unassigned NPCs, moves at most four NPCs per 0.4-second pass, caps each movement step at 55 studs, applies a 0.4-second first-seen grace period, and verifies progress after 0.4 seconds. Targets that appear to be corrected back receive a 2.5-second retry cooldown.
- Movement now reapplies hover immediately when a mob/spawn travel tween completes, eliminating the 0.2-second gravity gap before the next Auto Farm loop. Auto Farm travel speed is reduced from 225 to 180 studs/s (20%).
- When selecting a replacement anchor, Auto Farm recalibrates the hover target to that NPC's root Y + 22 studs. While the same anchor remains selected, the target height only rises if that NPC moves higher.
- Vertical fall velocity is damped while holding.
- Auto Farm no longer resets its hover height when the anchor dies or no matching NPC is visible. It holds the current altitude while waiting at spawn markers or without a spawn marker, and the `QuestUpdate` completion callback also preserves hover only while Auto Farm remains enabled. The baseline resets when the selected quest changes. Full 3D tweens are used for horizontal repositioning; vertical errors are left to AlignPosition instead of repeatedly restarting the tween.
- The bring pack size is limited to nine moved NPCs plus the anchor, matching Fast Attack's ten-target batch.
- Bring Distance is now 200 by default. Config v3 migrates legacy saved value 300 to 200 but preserves other custom distances.
- Bring ON/OFF is saved in `AutoFarmBringEnabled`; the default is ON when no saved preference exists. The toggle now calls `SaveSettings()`.
- Bring Distance and Auto Haki were already being read from and written to the settings file; their existing persistence paths are retained and verified.

## NPC disappearance / KillAura audit — 2026-12-07
- Root-cause hypothesis: the previous Bring slots used the anchor's fixed Y for every NPC and then applied a 3D PivotTo delta. On slopes, cliffs, stacked terrain, island edges, or water, that could place an NPC at an unsupported or unsafe position. This is plausible from the source code, but has not yet been reproduced in a live game.
- Added ground-aware placement: raycast both the NPC's current floor and each candidate slot; reject water, missing ground, roots below the detected surface, and source/destination floors more than 12 studs above/below the anchor floor. Compute root clearance from the model bounding box where possible. Limit each movement step to 55 studs horizontally and 8 studs vertically; unsafe slots are skipped rather than forced.
- Audited public KillAura implementations. One public script variant uses a tag-triggered handler that locally writes `Humanoid.Health = 0`, enlarges the root hitbox, disables collision, and forces SimulationRadius. Roblox documents `Humanoid.Health` as Not Replicated, so this can create a local visual death without proving a server-credited kill. A separate legacy variant simply teleports the player to each enemy and performs M1 clicks. These are different mechanisms; neither proves that this project's Bring caused the current disappearance.
- Checked the active project code: `FastAttack.lua` sends `RE/RegisterAttack` and `RE/RegisterHit`; active `Bring.lua`, `AutoFarm.lua`, and `EnemyUtils.lua` do not assign enemy `Humanoid.Health = 0`. The active Farm/Bring/FastAttack files also do not use a hidden SimulationRadius override.
- Diagnostic implication: temporarily disable any unrelated hub/KillAura while testing this loader. Otherwise a client-side fake-death routine could be confused with a Bring failure.

## Verification
- Loader/module path audit: PASS (all 11 loaded modules existed before this Bring-only change; loader was not modified).
- SDA STRUCTURE.json parse and mapped path/type audit: PASS before this change; STRUCTURE description updated with this change.
- Static delimiter/block-balance review: PASS (Bring.lua, Movement.lua, AutoFarm.lua, and FastAttack.lua; lexical balance only, not a Luau compile).
- Static behavior invariants: PASS (source/destination ground raycasts, water/no-ground/below-surface/cross-floor rejection, 12-stud floor tolerance, 55-stud horizontal and 8-stud vertical caps, 10-target pack, post-move verification, and no local health-zero or SimulationRadius logic in active Farm/Bring/FastAttack).
- Static lexical delimiter/block checks: PASS for Bring.lua, AutoFarm.lua, FastAttack.lua, EnemyUtils.lua, and Config.lua; this is not a Luau compile.
- SDA STRUCTURE.json parse: PASS.
- Settings persistence contract: PASS by static inspection (Bring Distance and Auto Haki are read/written; Bring ON/OFF is now read/written; v1/v2 migration to v3 accepts old files and converts legacy 300 default to 200).
- Luau compiler: NOT RUN; no compiler result is available.
- Live Roblox executor/game test: NOT RUN. It remains unverified whether ground-aware positioning prevents the reported NPC disappearance or whether the server accepts each client-side Bring move.

## Current state
- The quest-driven Auto Farm implementation remains active on `main`.
- Bring's default scan radius is 200 studs; individual movement remains paced and capped. Bring defaults ON and its preference persists.
- Resumed on 2026-12-07 to diagnose and fix the reported player hover failure: Auto Farm reaches a mob but gravity pulls the character down before/during farming.

## Next step
Test with unrelated hubs/KillAura disabled. Start with regular mobs on a broad, flat island area, then test near a slope/shore. Check whether NPCs remain in workspace and whether XP/Beli is credited. Unsafe water/no-ground/cross-floor slots should be skipped; do not interpret a skipped NPC as a kill. If the issue persists, capture whether the model leaves workspace, its Humanoid health, and whether reward/progress changes.


## Player hover regression investigation — 2026-12-07
- Current source evidence: `Movement.MoveTo` releases the hover constraint for the full travel tween, then creates a soft `AlignPosition` only after tween completion. The constraint uses `RigidityEnabled = false`, `MaxVelocity = 110`, and `Responsiveness = 55`; vertical velocity is damped only when `HoldPosition` is called by the Auto Farm loop (nominally every 0.2 seconds). This leaves hover stability dependent on a relatively soft constraint and intermittent velocity correction.
- `FastAttack.lua` LOCK affects enemy Humanoids/root parts only; it does not intentionally anchor or modify the player's character. `Bring.lua` also only moves enemy models. No code in these modules explains a direct player fall.
- Working root-cause hypothesis: the hover controller is not continuously enforcing the target strongly enough after the travel tween. This is source-supported but still requires live-game reproduction to confirm.
- Implemented in `src/Movement.lua`: persistent `HoverTarget`, rigid/high-response AlignPosition, and a Heartbeat controller that continuously reasserts the target and damps vertical fall velocity. Travel clears the target while the tween owns the root; a successful mob/spawn tween restores the hold before returning to Auto Farm.
- Static source review: PASS for persistent hover state, rigid alignment settings, Heartbeat enforcement, travel/Stop cleanup, and character respawn cleanup. Luau compiler: NOT RUN. Live Roblox executor/game test: NOT RUN; user confirmation is still required to establish whether this resolves the fall.

- The Shop feature was implemented in a separate task while this Auto Farm task was paused; this task is now the sole active SDA task.

## Vector3 position error and fall regression — 2026-12-07
- User runtime log reported repeated `Position is not a valid member of Vector3` errors from Auto Farm.
- Confirmed failure chain in source: an exception from `RunFarmStep` entered the error handler, which called `StopFarmMotion()`; that called `Movement.Stop()`, clearing `HoverTarget` and destroying the hover constraint. This directly explains why a farm-step error can make the player fall.
- Updated `AutoFarm.lua` to normalize spatial values at quest-giver and spawn-marker boundaries, accepting `Vector3`, `CFrame`, `BasePart`, `Attachment`, and `Model` values before accessing coordinates. Hover target calculations now stay in `Vector3` form.
- Changed farm-step error recovery to disable attack and reassert the current hover instead of releasing it. Error reporting now includes a traceback when the runtime exposes `debug.traceback`, to identify any remaining invalid access.
- Verification: source-level checks only; live executor reproduction and Luau compiler remain NOT RUN.


## Bring traceback root cause — 2026-12-07
- New runtime traceback pinpointed `Bring()`: `Position is not a valid member of Vector3`.
- Confirmed exact type mismatch: `GetGroundAt()` returns `RaycastResult.Position`, which is already a `Vector3`; the caller incorrectly read `AnchorGround.Position.Y`. Replaced it with `AnchorGround.Y`.
- This error occurred during optional Bring processing after the player had reached the mob. The previous Auto Farm error recovery now preserves hover, so this exception should no longer release the player's hover while Bring fails.
- Static source verification: PASS for the corrected access and no remaining `AnchorGround.Position` usage. Live executor reproduction and Luau compilation: NOT RUN.


## Stale module cache investigation — 2026-12-07
- User repeated the same `Bring()` traceback after the line-327 fix.
- Re-fetched the current GitHub default-branch source: `src/Bring.lua` line 327 is `AnchorGround.Y`; there is no remaining `AnchorGround.Position` expression. The remaining `.Position` accesses in Bring apply to RaycastResult/CFrame/BasePart or Vector3 values in appropriate ways.
- Strong diagnosis: the executor is likely executing a cached copy of the old module. Before this change, `main.lua` requested every module from a stable raw.githubusercontent.com URL without a build query parameter; README's launcher URL was also stable.
- Added a versioned query parameter to module fetches and to the documented main.lua launch URL. Startup log now prints build ID `20261207-bring-vector3-fix-2` so runtime version can be confirmed.
- Verification: re-fetched source and checked version/build strings and launch command. Runtime cache-bypass behavior still requires the user's executor test; Luau compiler NOT RUN.


## Handoff — 2026-12-07
- Paused while switching to the independent UI resize/layout redesign.
- All Auto Farm implementation changes remain on \`main\`; do not roll back the Bring, hover, or module cache fixes when resuming.
- Resume with live executor testing of the current build, especially the reported Bring/hover behavior and cache-bypass confirmation.


## Duplicate same-name quest giver — 2026-12-08
- User-provided runtime inspector output confirms `GuideModule.Data.NPCList` contains two distinct Mole quest-giver Instances for the same `SkyExp1Quest`: Sky 1 at (-4309.401, 1085.800, -556.286) and Upper Skylands at (-5949.067, 5467.940, 2086.515).
- Root cause confirmed in `QuestData.AddQuestGiver`: records were de-duplicated by `NPCName`, so one distinct Mole Instance was discarded.
- Corrected de-duplication to use Instance identity when present. Name-based de-duplication now applies only to fallback records where both Instances are nil.
- `AutoFarm.RunFarmStep` already passes `PlayerRoot.Position` to `QuestData.GetBestQuest`; `SelectGiver` already compares the distance to every retained giver. Keeping both records allows a player in Upper Skylands to select the Upper Skylands Mole.
- Static source checks: PASS — duplicate-name de-duplication now requires identical non-nil Instance references; both distinct Mole Instances are retained. AutoFarm still passes the current PlayerRoot.Position into GetBestQuest, and SelectGiver compares each retained giver's distance to that origin.
- Live executor verification: pending. Verify in Upper Skylands and Sky 1 that the nearest same-quest giver is selected and StartQuest succeeds. Verify from Upper Skylands and Sky 1 that the nearest same-quest giver is chosen and quest acceptance still succeeds.

## Previous next step — duplicate Sky quest giver verification
Verify the nearest-giver selection in a live session. If any same-named NPC pair is still selected incorrectly, capture the chosen giver's path and distance rather than adding name-specific coordinate exceptions.

## Pirate vs Marine starter quest selection — 2026-12-08
- Confirmed the two level-0 starter quests are different quest entries: Pirate uses `BanditQuest1` / Bandit Quest Giver and targets Bandits; Marine uses `MarineQuest` / Marine Leader and targets Trainees.
- Root cause: `GetBestQuest` previously returned the first eligible entry in reverse-sorted order. Since both quests have the same minimum level, the choice depended on quest-name ordering rather than the player's spawn position. The existing nearest-giver resolver only compared duplicate giver Instances within the already-selected quest, so it could still choose the opposite faction's island.
- Updated `SelectGiver` to return the closest giver's distance as well as its Instance. Updated `GetBestQuest` to retain the highest eligible level tier, then compare giver distances across all different quests tied at that level. This also preserves the existing same-quest duplicate-Instance behavior for locations such as the two Mole givers.
- No NPC display-name or island coordinate is hardcoded; selection uses live quest/giver data and the player's current root position.
- Bumped the module cache key and made the startup log report the same build ID.
- Static verification: PASS — source confirms highest-level priority, nearest-giver distance comparison across equal-level quest names, current player-root position passed by AutoFarm, updated module cache key, and valid STRUCTURE.json. Luau compiler: NOT RUN. Live Pirate/Marine spawn test: NOT RUN.

## Previous next step — starter quest selection
Test Pirate and Marine starter quest selection and the duplicate Mole giver behavior in Sky 1 and Upper Skylands.


## Runtime lookup and polling audit — 2026-12-08

- Found repeated full enemy-folder scans in the 0.08–0.12s Fast Attack cycle, the 0.4s Bring pass, and spawn-marker lookup. Auto Farm's no-mob wait calls spawn lookup from its 0.2s controller, which previously rescanned all EnemySpawns descendants each time.
- `FindBestAnchor` performs an O(n²) cluster score, but it runs only when the active anchor is absent, dead, or invalid; it is not executed on every 0.2s controller tick.
- Replaced repeated enemy-folder enumeration with a weak-key registry initialized once and maintained by `Enemies.ChildAdded` / `ChildRemoved`. Exact-name lookups iterate only the indexed mob bucket; unfiltered manual Fast Attack still evaluates all indexed NPCs. Health, root, and position are read live.
- Bring now obtains same-name candidates through `EnemyUtils.GetAlive(Name)`, sharing the NPC registry rather than performing an independent full-folder scan.
- Replaced repeated `EnemySpawns:GetDescendants()` scans with a per-name spawn index. It is built once per folder binding and maintained through `DescendantAdded` / `DescendantRemoving`; positions/CFrames are read live during lookup and deduplicated by position.
- Added loader build ID `20261208-event-driven-enemy-index-7` and updated the README launch URL to include the matching cache-busting query.
- Static review: PASS — initial enemy enumeration occurs once at module initialization; subsequent membership changes use ChildAdded/ChildRemoved; spawn descendants are enumerated only when the EnemySpawns folder is first bound or replaced; FastAttack uses the indexed GetTargets path; Bring uses GetAlive(Name).
- Luau compiler and automated tests: NOT RUN. Live executor/game performance and spawn-streaming behavior: NOT RUN.
- Constraint: the NPC index keys models by their name at registration. This matches the observed stable NPC model naming; if a future game build renames live NPC models in place, the index will need a Name-change reindex listener.
- Remaining audit items: consider caching quest UI progress text updates if QuestUpdate snapshots frequently omit Progress; consider event-driven Auto Haki wakeups; measure the actual runtime cost of LOCK property writes and the standalone Remote Inspector before changing their cadence.


## Fixed spawn-origin Bring — 2026-12-08 (superseded formation center)

- User reported that NPCs no longer disappear but can remain visually/staticly stuck when Bring repeatedly repositions them against a server spawn/leash correction. The requested change was to use a stable spawn center and radius rather than treating each NPC's current position as the center.
- `EnemyUtils.lua` now captures each model's first available HumanoidRootPart/PrimaryPart position as `SpawnOrigin`. The map is weak-keyed and stored in shared `State.EnemySpawnOrigins`, so a loader reload does not replace the original point with a later roaming/corrected position. A model ChildAdded listener handles streamed models whose root arrives after the model is parented.
- `Bring.lua` uses the anchor's `SpawnOrigin` as the fixed formation center. A candidate is eligible only when its proposed destination lies within the 3D sphere centered on that candidate's own `SpawnOrigin`; current NPC position is used only for the movement delta and result verification.
- Historical intermediate rule: 40-stud leash / 32-stud destination budget, later raised to 200 / 180 based on user observation. Both margin-based rules are superseded by the per-NPC sphere semantics recorded below. Server correction near the captured origin still triggers an 8-second cooldown rather than repeated push attempts.
- Kept existing ground/water/cross-floor checks, 10-target group cap, four-move pass cap, and 0.4-second verification interval.
- Bumped build ID to `20261208-attack-zone-bring-tune-14`; README launch URL uses the matching query.
- Static verification: source and loader references re-fetched after edits; the shared spawn-origin registry is exported and consumed by Bring; Bring no longer uses the anchor's current position as its formation center; target slot validation is measured from each NPC's immutable origin. Luau compiler and live Roblox tests: NOT RUN.
- First live test should begin in a fresh server/with new NPC model instances so initial origins are captured before any old Bring movement. The current rule is destination distance <= the full configured per-NPC sphere radius (200 by default), with no margin. Confirm whether destinations near the sphere boundary persist or are corrected by the server.

## Per-NPC spawn-sphere semantics — 2026-12-08

- User clarified the intended rule: each NPC has its own 3D sphere centered on its immutable `SpawnOrigin`; a proposed Bring destination is allowed exactly when the destination point lies inside that NPC's sphere.
- The configured `FarmBringDistance` is the sphere radius (200 studs by default). No 20-stud margin is subtracted.
- At this intermediate stage, the anchor's immutable spawn origin was still used as the formation center. The later player attack-zone layout below supersedes that center while retaining each NPC's own spawn sphere as its leash test.
- `GetSlot` tests available player-centered formation samples; `GetSafeDestination` performs the authoritative full 3D check against both spheres. The step guard preserves the NPC's own spawn-sphere boundary.
- Auto Farm's initial same-name cluster search uses a separate fixed 200-stud radius; changing Bring Distance affects only each candidate's spawn sphere.
- Build ID updated to `20261208-attack-zone-bring-tune-14`.
- Static checks must verify no 180-stud margin remains, no candidate-to-anchor spawn-distance rejection remains, and the destination check uses the configured radius. Live boundary behavior remains unverified.


## Player attack-zone Bring and Fast Attack tuning — 2026-12-08

- User clarified that NPCs do not need to stack near one anchor point; each only needs a destination inside the active player's attack range.
- `Bring.lua` now uses the player's current `HumanoidRootPart.Position` as the attack center, matching `FastAttack.GetTargets`. The optional NPC targets choose among sixteen outer samples (90% of Attack Range) and eight inner samples (50%), allowing more spawn-sphere intersections without stacking targets.
- A candidate destination is valid only when its actual 3D position is inside both the candidate's own configured spawn sphere and the player's configured Attack Range sphere. NPCs already inside attack range are left where they are. A broad-phase check rejects only when the two spheres cannot intersect: spawn-origin-to-player distance greater than Bring Distance + Attack Range.
- AutoFarm passes the current `Config.AttackRange` into Bring. The anchor remains an attack target; the other targets spread around the player instead of stacking around its spawn.
- Fast Attack slider limits are now Attack interval 0.12–0.14 s (default 0.12 s) and Attack range 55–60 studs (default 60). `Config.lua` applies the same clamps, including to previously saved values outside these bounds.
- Kept up to nine additional targets, four moves per 0.4-second pass, each NPC's full spawn-sphere radius, ground/water checks, and server-correction verification.
- Build ID updated to `20261208-attack-zone-bring-tune-14`.
- Static source verification: PASS — the Bring destination uses the player's live HRP as attack origin, checks both 3D spheres, skips already-in-range NPCs, samples 24 distributed slots, and uses the configured AttackRange passed by AutoFarm. Fast Attack slider and Config bounds match; neither exceeds the known-good defaults. Luau compiler and live Roblox test: NOT RUN.

## Dynamic Bring intersection and ground cache — 2026-12-08

- Replaced the 16 outer + 8 inner fixed destination samples with nine angular sectors. For each sector, `GetIntersectionSlot` projects both 3D spheres onto the expected grounded root-height plane, solves the ray/sphere entry distance, and chooses the nearest point that preserves a minimum separation radius. This continuously adjusts radial distance to the actual spawn/player sphere intersection instead of relying on 24 fixed coordinates.
- The geometric planner uses a 2-stud margin inside Attack Range. After the destination raycast snaps the proposed X/Z to real ground, `GetSafeDestination` authoritatively checks the exact 3D point against the full configured spawn radius and full Attack Range. Existing water, missing-ground, and 12-stud cross-floor rejection remains.
- Added a weak-key per-model spawn-ground cache, tied to the immutable `SpawnOrigin`. Successful floor results are reused; failed lookups are retried after 3 seconds so a not-yet-streamed spawn area can recover.
- Removed the unconditional 24 destination-floor raycasts per pass. Bring raycasts the player's floor once per pass, processes at most four candidates per pass, and probes no more than three candidate destination floors total per NPC (including a previously assigned slot); a target with no safe slot enters the existing 1.5-second unsafe-slot cooldown. The four-move-per-0.4-second cap, 55-stud horizontal / 8-stud vertical step caps, and server-correction verification remain.
- Updated loader build ID to `20261208-smart-bring-intersection-15` and synchronized the README launcher.
- Static GitHub verification: PASS — Bring source re-fetched with matching blob SHA; fixed 24-slot builder is absent; dynamic two-sphere solver, per-NPC spawn-ground cache, max-three total destination-probe cap, max-four candidate-processing cap, and final full 3D sphere checks are present; README, PROJECT, STRUCTURE, and loader build ID are synchronized.
- Additional structural check: PASS — lexical Lua block counts balance (21 `function` + 55 `if` + 5 `do` = 81 `end`), and `STRUCTURE.json` parses as valid JSON. This is not a Luau compiler check.
- Luau compiler, automated Luau tests, and live Roblox executor/game validation: NOT RUN. Client-side `PivotTo` success still does not prove server acceptance, hit registration, or XP credit.
- Trade-off to monitor: limiting destination-floor probing to the three geometrically closest slots reduces raycasts, but an otherwise valid floor outside those three candidates may be missed; the NPC will retry after its short cooldown.

## Current next step — dynamic Bring runtime verification

- Launch build `20261208-smart-bring-intersection-15` in a fresh server so NPCs capture their true immutable spawn origins.
- Verify same-name NPCs are distributed around the player, including when the spawn sphere only partially intersects Attack Range. Check several distances near the overlap boundary and confirm each actual destination stays inside both full 3D spheres.
- Confirm no NPC is placed on water or a floor more than 12 studs above/below the player's attack-area floor; check that terrain at a spawn is raycast only once after cache warm-up.
- Verify up to nine additional NPCs can be assigned, no more than four move per 0.4-second pass, failed terrain candidates retry after cooldown, and the server does not pull targets back to spawn.
- Luau compiler and live game validation remain outstanding; observe actual Fast Attack hits, XP, and server corrections rather than treating local `PivotTo` as proof.



## Physics movement controller — 2026-12-10

- Replaced the HRP CFrame Tween backend in `Movement.lua` with a `LinearVelocity` controller updated during `PreSimulation`. Target velocity is acceleration-limited, uses remaining-distance braking, and scales maximum force to character assembly mass plus gravity.
- Travel never writes HRP CFrame. Vector3 destinations preserve the current facing direction; explicit CFrame destinations use a non-rigid `AlignOrientation`, preserving measured portal-facing targets without CFrame tweening. `PostSimulation` checks actual displacement and stops travel after repeated clear backwards corrections instead of indefinitely pushing against them.
- Hover remains `AlignPosition`, but is now non-rigid with mass-scaled force and bounded velocity/responsiveness. Removed the per-frame Y-velocity overwrite that could fight the physics solver.
- Entrance route selection, source/arrival validation, portal M1 action, remote arguments, and the public Movement API remain unchanged. Portal source CFrames retain their measured orientation through soft `AlignOrientation`; ordinary Vector3 Auto Farm targets leave facing unchanged.
- Updated loader cache key and README/project/structure descriptions.
- Static source checks: PASS — lexical block balance, no legacy TweenService/HRP CFrame movement path, LinearVelocity/AlignPosition/AlignOrientation lifecycle, PreSimulation/PostSimulation hooks, public Movement API, preserved entrance route names, loader cache-key consistency, and STRUCTURE JSON parsing. Auto Farm travel speed cap is 240 studs/s (raised from 180). Luau compiler: NOT RUN (no Luau compiler is available in the current environment). Live executor/game test: NOT RUN. Camera smoothness, achieved speed, server corrections, portal orientation, and hover stability still require a live Blox Fruits session.

## Handoff — slower physics travel and scoped noclip (2026-12-10)

- User's first live test confirmed the controller is smoother, but the 240-stud/s Auto Farm speed can still trigger backwards server correction. Reduced the farm cap to 160 studs/s, capped the movement primitive at 180, and softened acceleration/braking to 900 studs/s². The arrival radius is 2 studs and the stop threshold is 10 studs/s.
- Added travel-scoped noclip: capture each character BasePart's original CanCollide value, keep it disabled while Travel is active, and restore all values on completion, correction, cancellation, or character teardown. CanTouch is unchanged to preserve physical portal triggers.
- Static source checks must cover collision-state capture/restore, cleanup on every ReleaseTravel path, descendant additions, speed constants, and portal CanTouch preservation. Luau compilation and live retest remain NOT RUN at handoff.
- Resume this paused task only if the slower speed, noclip, portal behavior, or Auto Farm travel needs further correction. First live test: short travel through a wall, then a longer route with a physical portal, cancellation, and respawn.

## Noclip interruption diagnosis — 2026-12-10

- User confirmed the first noclip build lets the character pass through walls for one segment, then collision returns temporarily before noclip works again. The same runtime also logged `Travel timed out (remaining 267.4 studs)`.
- Root cause verified in code: the previous noclip session was stored on each `PhysicsMoveTo` Travel object and restored by `ReleaseTravel`. `TryEntranceShortcut` can finish a source approach and then wait for a physical portal (up to 8 seconds), clear the Sky cloud gate (up to 25 seconds), or wait for a remote landing. During these internal phases, `MoveTo` had not finished but noclip had already been restored. This matches the observed intermittent collision window.
- Fix: manage one collision session at the public `MoveTo` scope. Keep `CanCollide=false` across internal travel legs and portal waits; enforce it in `PreSimulation` and for newly added character parts. Restore original `CanCollide` values once `MoveTo` returns, errors, is cancelled, or the character respawns. `CanTouch` remains unchanged.
- User confirmed the Fruit tab's Random Fruit feature works; that feature task was marked complete and archived. The Fruit implementation itself is unchanged in this follow-up.
- Static verification: pending. Luau compiler and live retest remain NOT RUN until the user tests the new build.
- Next live test: repeat the same wall/long travel path that showed intermittent noclip, confirm there is no collision gap between route legs or portal waits, then test cancellation/respawn restoration and check whether the 267.4-stud timeout still reproduces.

## Ground/water locomotion fighting physics travel — 2026-12-10

- User confirmed noclip continuity is fixed, but Travel loses speed or stops flying when the character's feet touch ground or Terrain water; the default Humanoid appears to resume Running/Swimming locomotion.
- Roblox Creator Hub documents `Humanoid.EvaluateStateMachine = false` as disabling the Humanoid's internal physics/state machine, including forces, floor/water sensors, collision changes, and automatic state transitions. `HumanoidStateType.Physics` also relinquishes Humanoid force control and does not automatically transition.
- Updated the MoveTo-scoped travel session to capture the Humanoid's original `EvaluateStateMachine` value, disable it during movement, and set the Humanoid to `Physics`. The session reasserts these settings before every simulation step. If the property is unavailable, it falls back to manually setting `Physics`.
- On completion/cancellation/error/respawn, restore the original `EvaluateStateMachine` value and transition to `Freefall` so the enabled state machine can resolve the current environment (ground or water), then restore the captured collision values. If the property was already disabled before movement, preserve that state.
- Static source checks: pending. Luau compiler and live retest: NOT RUN. Test travel starting on land, entering Terrain water, leaving water, and returning to normal movement at the endpoint; confirm Auto Farm hover still works.


## Client-owned NPC Bring and visual-only targets — 2026-12-10

- User reported occasional NPCs appearing at the brought position but taking no damage. The likely failure mode is a client/server position mismatch: a local `Model:PivotTo()` can move the displayed NPC even when the client does not own the assembly's physics simulation; the game server may keep the original position and reject grouped hits against the local pose.
- Roblox documents that client physics authority applies only to assemblies assigned to that client, and that client-side changes generally do not replicate unless an applicable networking/ownership condition is met. `BasePart.ReceiveAge` is a local read-only signal for time since the last physics update; it is used here only as a conservative ownership heuristic, not as a documented ownership API.
- `src/Bring.lua` now attempts movement only for unanchored assemblies whose `AssemblyRootPart.ReceiveAge` remains at or below 0.01 seconds across two samples 0.08 seconds apart. Anchored, unreadable, or likely server-owned assemblies are skipped and retried after 1.5 seconds rather than locally repositioned.
- A weak-key target gate is shared with `src/FastAttack.lua`: the moved NPC is excluded from both LOCK and hit submission for 0.65 seconds. It is released only when the requested step remains within 7 studs; otherwise the model is excluded for 2.5 seconds, or 8 seconds when it has returned close to its spawn origin.
- Loader build ID: `20261210-bring-network-owner-20`. README launch URL synchronized.
- Static review: pending final readback and lexical balance. Luau compiler: NOT RUN. Live Roblox test: NOT RUN.
- Live verification still needed: compare ordinary attacks on skipped server-owned NPCs, confirm brought NPCs remain server-visible after the verification window, and check actual damage/XP instead of local appearance alone.


## FastAttack target omission after Bring synchronization guard — 2026-12-10

- User reported some visibly valid NPCs stopped receiving hits after the network-aware Bring patch.
- Root cause: FastAttack called `EnemyUtils.GetTargets(..., 10)`, which sorted and truncated to 10 before removing pending/rejected Bring models. Filtered entries consumed slots, so valid NPCs ranked 11+ were never considered. The rejected Bring retry cooldown was also incorrectly reused as an attack exclusion.
- Fix: FastAttack now collects the full sorted in-range list, excludes only models whose Bring move is still pending reconciliation, then trims the remaining list to 10. Bring retry cooldown remains solely inside Bring candidate scheduling; it no longer affects LOCK or hit submission. Rejected NPCs may be attacked normally at their current observed position.
- Build ID: `20261210-fastattack-refill-21`; README launch URL synchronized.
- Static verification and lexical block-balance: pending. Luau compiler/live test: NOT RUN.


## Anchor pending-gate and Auto Farm LOCK desynchronization — 2026-12-10

- User described that brought NPCs appeared valid, but the selected overhead/anchor NPC did not receive hits; suspected LOCK was keeping NPCs locally fixed while the server position remained elsewhere.
- Confirmed anchor promotion bug: `Bring` cleared `PendingMoves[Anchor]` but failed to clear `PendingBringTargets[Anchor]`. If a previously moved NPC became the active anchor, FastAttack continued filtering it out indefinitely. It now clears both records when selected as anchor.
- Changed the pending attack gate from an unbounded boolean to an expiry timestamp (`VERIFY_DELAY + BRING_INTERVAL + 0.20s`). It is cleared when verification completes, when the model becomes anchor, or when the expiry is observed by FastAttack; stopping Bring cannot leave an NPC permanently excluded.
- Confirmed Auto Farm automatically set `AutoFarmLockEnabled = true` for every active farm attack. The old FreezeTarget also zeroed assembly linear/angular velocity and attached a 100,000-force `BodyVelocity`, which could hold a client-local pose while the server owns/simulates the assembly.
- Auto Farm no longer forces LOCK. Manual LOCK is paused while hit submission is active and remains available as a standalone action. Its freeze implementation now changes Humanoid movement properties only; it no longer writes assembly velocities or creates BodyVelocity. Legacy force instances are still removed during restore.
- Build ID: `20261210-lock-sync-anchor-23`; README and STRUCTURE synchronized. README launch URL uses the plain `main.lua` path without a `?build` query; internal module cache versioning remains in the loader.
- Static verification and lexical block-balance: PASS after final readback. Luau compiler: NOT RUN. Live Blox Fruits damage/XP test of anchor promotion, LOCK pause, Bring verification, and normal NPC movement: NOT RUN.

- Final ordering fix: when hit submission is active, `RunAttackCycle` restores any prior standalone LOCK before `GetTargets()` reads NPC positions; this prevents a stale frozen pose from entering the current hit batch. Build ID advanced to `20261210-lock-sync-anchor-24`.

- Final static GitHub readback: PASS — anchor promotion clears both pending records; pending timestamps are finite and self-expiring; FastAttack reads the timestamp, filters before the 10-target cap, and restores prior locks before scanning positions; AutoFarm never enables AutoFarmLock; the active freeze path no longer creates BodyVelocity or writes assembly velocities; README launch URL is plain main.lua; loader/STRUCTURE build ID is 20261210-lock-sync-anchor-24; one active SDA task remains.
- Lexical block-balance: PASS for Bring.lua, FastAttack.lua, and AutoFarm.lua. Luau compiler: NOT RUN (not installed in the available environment). Live Blox Fruits damage/XP and server-reconciliation test: NOT RUN; requires the user's Roblox session.


## Bring regression — remove the ReceiveAge pre-gate — 2026-12-10

- Code-level diagnosis: the latest Bring path required AssemblyRootPart.ReceiveAge <= 0.01 across two samples 0.08 seconds apart before it attempted PivotTo. This heuristic could skip server-simulated NPCs before testing whether the requested move would persist. Live ReceiveAge values were not available, so the runtime cause is strongly indicated by the new gate but not yet confirmed in-game.
- Fix: replaced the strict ownership pre-check with an anchored-assembly guard. Unanchored candidates can be attempted; the existing 0.65-second position verification decides whether the step stayed within 7 studs. Rejected moves still receive their separate retry cooldown, longer after a spawn snapback.
- Fast Attack remains enabled during Auto Farm. Only the specific NPC with a move awaiting reconciliation is temporarily omitted from hit submission; other valid targets continue filling the 10-hit batch. Auto Farm still never enables LOCK, and manual LOCK remains paused while Fast Attack is active.
- Loader build ID: 20261210-bring-verify-fallback-25; README, PROJECT, and STRUCTURE descriptions synchronized.
- Static readback: PASS — Bring contains no ReceiveAge ownership pre-gate, keeps the anchored-assembly guard and delayed position verification, AutoFarm still invokes Bring, FastAttack keeps the per-target pending filter, and AutoFarmLockEnabled remains false. STRUCTURE JSON parse: PASS; loader/STRUCTURE build ID match; README no longer documents the old 0.01-second gate. Lexical Lua block balance: PASS for Bring.lua (23 function + 57 if + 5 do = 85 end). Luau compiler: NOT RUN. Live executor/game test: NOT RUN; verify whether brought NPCs remain at the destination and receive server-credited damage/XP.


## Direct Bring and attack/LOCK separation — 2026-12-10

- User requested Fast Attack to attempt hits against every in-range NPC of the Auto Farm Level-selected mob, including local-predicted/ghost, moving, Bring-pending, or server-corrected NPCs. Hit selection does not use Bring state as an exclusion; it still submits at most 10 living in-range targets and leaves acceptance to the server.
- Auto Farm's selected mob name is retained separately from the temporary attack-enabled flag. Fast Attack keeps that name filter during travel and quest-handling pauses, and clears it when Auto Farm stops, loses its quest target, or completes the quest.
- LOCK filtering is separate from hit filtering. It skips only NPCs whose Bring move is still awaiting position verification or whose move was rejected/server-corrected within the 1-second recovery window. Such NPCs remain fully eligible for hit submission. Manual LOCK may run alongside Fast Attack; Auto Farm still never enables LOCK.
- Bring uses one direct PivotTo to the final ground-validated destination rather than 55-stud horizontal / 8-stud vertical steps. It retains the sphere, ground, water, and post-move verification checks; at most four NPCs are attempted per 0.4-second pass. If a pending NPC becomes the active anchor, the pending position is verified there rather than being cleared before server reconciliation.
- All per-NPC Bring retry states use a 1-second cooldown. This cooldown is consulted only by Bring candidate scheduling; FindBestAnchor continues to consider those NPCs for hover/anchor selection.
- Loader build ID: 20261210-fastattack-direct-bring-26. README, PROJECT, and STRUCTURE synchronized. Static readback: PASS — hit scan does not read Bring pending/rejected state; only GetLockTargets uses those maps; Auto Farm retains the selected mob filter through temporary attack pauses; direct Bring has no intermediate step caps; the single retry constant is 1.0 seconds; anchor selection remains independent of Bring cooldown; pending anchor moves are verified before the LOCK guard is cleared; loader/STRUCTURE build IDs match; STRUCTURE JSON parses. Lexical block balance: PASS — Bring.lua (23 function + 56 if + 5 do = 84 end), FastAttack.lua (27 function + 32 if + 7 do = 66 end), AutoFarm.lua (27 function + 61 if + 8 do = 96 end). Luau compiler: NOT RUN. Live executor/game test: NOT RUN; verify hit acceptance, direct-move persistence, server snapback, and LOCK behavior.


## Automatic Second Sea unlock — 2026-12-10

- Research compared multiple public implementations: `sigmachadface/Script` (Min Gaming Hub / Min XT), `GooD1020/sazx-hub`, `Iamkhnah/AndepzaiOpenSource`, `Sankeurr/OpenSource-Blox-Fruits-Script`, plus public Auto Sea 2 snippets. Repeated contracts: `CommF_:InvokeServer("DressrosaQuestProgress", "Detective")`, no-argument `DressrosaQuestProgress` returning `UsedKey` and `KilledIceBoss`, `DressrosaQuestProgress("UseKey")`, Ice Admiral name `Ice Admiral [Lv. 700] [Boss]`, and `TravelDressrosa`. The wiki confirms Level 700, Military Detective, Ice Admiral, return to Detective, then Experienced Captain.
- Added `src/SeaUnlock.lua` and integrated it into Auto Farm Level. When the Auto Farm toggle is ON at Level 700+ in Sea 1, normal quest farming pauses and the state machine handles: query progress -> travel/interact with Military Detective -> receive/equip Key -> approach the user-provided door location -> send a rate-limited UseKey request -> verify server UsedKey or open-door state -> move above/fight the live Ice Admiral via existing Fast Attack -> verify KilledIceBoss -> return/talk to Detective -> move/talk to Experienced Captain -> invoke TravelDressrosa.
- The current sea is exposed from Movement's existing PlaceId map. Progress polling is throttled to 1.5 seconds; NPC talk, UseKey, and failed movement/travel attempts have bounded retry intervals. It does not locally kill/anchor the boss or set SimulationRadius.
- Before Captain travel, it sets `State.ResumeAutoFarmAfterSea2` and queues the normal loader through `queue_on_teleport` when available. On loader initialization in Sea 2, Auto Farm consumes the resume flag and starts automatically.
- User's Remote Inspector log had SEND OFF. Its own UI states that eligible remote calls are captured but not forwarded when SEND is OFF. This can suppress the game's DressQuestPro `UseKey` requests as well as this module's progress/talk/travel calls. Sea 2 testing requires the logger to be unloaded or SEND ON.
- Reference implementations: [Min Gaming Hub](https://github.com/sigmachadface/Script/blob/main/Min_Gaming_Hub_V1_VIETNAMESE), [Sazx Hub](https://github.com/GooD1020/sazx-hub), [Andepzai Open Source](https://github.com/Iamkhnah/AndepzaiOpenSource/blob/main/CuttayAnDepZaiHub.lua), and [OpenSource Blox Fruits Script](https://github.com/Sankeurr/OpenSource-Blox-Fruits-Script/blob/main/src/teleport.lua). Public implementations vary in movement coordinates and often omit validation; only the observed remote names/flags and progression order were reused.
- Static final readback: PASS — SeaUnlock is present and loaded by main.lua; Movement exposes current sea ID using the existing PlaceId map; Level 700/Sea 1 gate; UsedKey/KilledIceBoss types are validated; Detective, UseKey, Ice Admiral, Detective report, Experienced Captain, and TravelDressrosa paths are present; the user's door coordinate is wired; queued resume flag is written before teleport and consumed by main.lua; AutoFarm restarts when the resumed loader is in Sea 2; no local boss Health write or SimulationRadius override. STRUCTURE JSON parse: PASS; loader build ID and STRUCTURE build ID both `20261210-auto-sea2-unlock-27`. Lexical block balance: PASS — SeaUnlock.lua (30 function + 57 if + 1 do = 88 end), Movement.lua (47 function + 114 if + 6 do + 2 repeat = 167 end + 2 until), AutoFarm.lua (27 function + 65 if + 8 do = 100 end). Luau compiler: NOT RUN. Live account test: NOT RUN; server Key award, door opening, Ice Admiral kill credit, Experienced Captain dialogue, and Sea 2 teleport require in-game validation. Remote Inspector must be unloaded or SEND ON during this test because SEND OFF suppresses Remote calls.

- Runtime error triage (2026-12-10): user reported `attempt to index nil with 'Magnitude'` in `Bring`. Root cause confirmed at the reported Bring line: `Delta` was never assigned, yet code indexed `Delta.Magnitude`. Fixed by computing `MoveDelta = Destination - Root.Position` and reading `MoveDelta.Magnitude`. Bumped module cache/build ID to `20261210-bring-delta-fix-28`; STRUCTURE importance/build metadata updated. Static source verification is recorded after commit; live Roblox reproduction remains NOT RUN.


## Faster Auto Farm and Tween movement rollback — 2026-12-10

- User reported slow farming, FastAttack being disabled between Auto Farm actions, and the physics travel controller oscillating and causing unwanted Humanoid Swimming/Running states.
- FastAttack now treats a non-empty `State.AutoFarmTargetName` as an independent automatic attack-enable signal. It keeps running at the configured attack interval while Auto Farm supplies a mob name, even when Auto Farm temporarily sets its own attack flag false during travel or quest handling. The manual toggle still enables standalone unfiltered attacks.
- While hit submission is active, LOCK restores previously frozen NPCs before target positions are scanned and does not re-freeze them. The UI shows `LOCK PAUSED` during active hits; changing/clearing the Auto Farm target immediately refreshes both Attack and LOCK indicators.
- Restored the prior `TweenService` linear CFrame travel implementation from the pre-physics controller revision, retaining current source-aware portal routes and adding the later `GetSeaId` API required by SeaUnlock. Removed travel-wide noclip and Humanoid state-machine/Physics overrides by returning to that implementation.
- Raised Auto Farm and SeaUnlock travel speed from 160 to 240 studs/s. Reduced successful Auto Farm controller cadence from 0.20s to 0.05s, quest retry cooldown from 1.5s to 0.75s, pending quest wait from 4s to 1.5s, and quest-abandon settling from 0.30s to 0.10s. Bring first-seen grace/pass interval are 0.25s; pending LOCK flags expire automatically after verification slack even if Auto Farm stops; its 0.65s position verification and 1.0s retry cooldown remain unchanged.
- Build ID: `20261210-fast-auto-tween-30`. README, PROJECT, and STRUCTURE updated to match implementation.
- Static source readback: PASS — loader and STRUCTURE build IDs match; TweenService is imported and passed into Movement; Movement exposes GetSeaId and has no LinearVelocity travel instance, Humanoid Physics/state-machine override, or travel-wide noclip; FastAttack is enabled by target name independently of the manual toggle; LOCK is suspended during hits and pending Bring flags expire; Auto Farm/SeaUnlock speed and timing constants match the documented values.
- Lexical block balance: PASS — Movement.lua (96 opens / 96 closes), AutoFarm.lua (100 / 100), FastAttack.lua (70 / 70), Bring.lua (84 / 84), and SeaUnlock.lua (88 / 88).
- STRUCTURE.json parse: PASS. Loader/STRUCTURE build ID: `20261210-fast-auto-tween-30`.
- Luau compilation: NOT RUN. Live executor/game test: NOT RUN. Live validation must check straight-line travel speed, no oscillation or Swimming/Running interference, automatic hits through travel/quest waits, server correction behavior, Bring stability, and Sea 2 travel.


## Remove NPC immobilization feature — 2026-12-10

- User tested the accelerated build and confirmed that the NPC immobilization feature caused visual desynchronization/ghosting. User requested complete removal rather than another tuning pass.
- Removed the LOCK button and all active freeze/restore/target-filter logic from `FastAttack.lua`. FastAttack now only gathers matching targets and submits hits; it does not modify NPC movement properties.
- Removed Bring's pending/rejected maps that existed only for immobilization filtering. Bring retains `PendingMoves`, post-move position verification, and retry cooldown solely for deciding when another Bring attempt may be made; these states do not affect hit eligibility.
- Removed immobilization state from AutoFarm and Config, stopped reading/writing `FreezeTargets`, and advanced settings schema to v5. Versions 1–4 remain readable; the old preference is ignored and omitted from newly written settings.
- Added one-time upgrade cleanup in Config: restore any Humanoid movement properties saved by the old feature and remove the legacy `BF_FastAttackFreeze` force instance, then discard the old state.
- Bumped loader/module cache build to `20261210-no-lock-31`. README, PROJECT, and STRUCTURE updated. Historical task entries about the old feature are retained as superseded investigation history.
- Static readback: PASS — FastAttack has no freeze button/helpers/force writes; Bring has no lock-only pending/rejected maps; AutoFarm has no lock state; Config ignores and omits the retired preference while accepting saved settings versions 1–4; the loader and STRUCTURE build IDs match `20261210-no-lock-31`. The upgrade path restores prior saved Humanoid movement values and removes the old `BF_FastAttackFreeze` force if present.
- Lexical block balance: PASS — FastAttack.lua (35 opens / 35 closes), Bring.lua (84 / 84), Config.lua (52 / 52), and AutoFarm.lua (100 / 100). STRUCTURE.json parse: PASS.
- Luau compilation: NOT RUN. Live test: NOT RUN. Verify ordinary NPC movement, no visual ghosting, continued hit submission, and Bring verification/retry behavior with the feature absent.


## 2026-12-10 — Stable travel and continuous hover
- Root cause: Vector3 destinations were converted to `CFrame.new(position)` and tweened through `HumanoidRootPart.CFrame`, which unnecessarily reset character orientation during travel and could make the camera appear to twitch. Position-only travel now tweens `HumanoidRootPart.Position`; explicit CFrames are retained only for routes that need a measured facing direction.
- Hover previously rewrote vertical assembly velocity from both `HoldPosition` and every Heartbeat while a rigid AlignPosition was already controlling the root. Those repeated writes are removed; the constraint target updates only when it meaningfully changes.
- Auto Farm now keeps hover through quest waits, quest switches, and empty-spawn waits. It rises to higher targets immediately and rate-limits descent toward lower anchors/spawns at 48 studs/s, avoiding sudden altitude snaps.
- Removed repeated work: cache the selected quest by level, retry unavailable quest data on a slower interval, cache the equipped tool, skip unchanged attack/target state writes, and run the farm controller at 0.1s. FastAttack timing and Bring implementation are unchanged.
- Static review only: live Roblox camera smoothness, vertical transitions, server movement acceptance, and measured farm throughput still require an in-game test.


## 2026-12-10 — Correct tween property and rollback recovery
- The previous stable-flight patch changed ordinary travel to tween `BasePart.Position`. This was not the right replication choice for character movement: Roblox's BasePart reference marks `Position` as hidden/not replicated, while `CFrame` is the transform property used by the common Blox Fruits tween implementations inspected.
- Ordinary Vector3 targets now tween `HumanoidRootPart.CFrame` while retaining the root's starting rotation, avoiding the default `CFrame.new(position)` yaw reset that could disturb camera orientation. Explicit CFrame targets continue to preserve measured portal facing.
- Auto Farm travel baseline increased from 240 to 300 studs/s, consistent with the 250–300 studs/s examples found in public Blox Fruits scripts. Movement now detects a material backward correction during travel or shortly after local tween completion, then retries from the latest root position with speed reduced by 20%, up to three retries and a 150 studs/s floor.
- The retry logic is recovery, not a server-authority bypass. If the game rejects client movement, no client tween implementation can guarantee that the server will accept it.
- Static review only; verify in a live game whether the new CFrame tween replicates reliably and whether rollback detection fires under actual server latency.

- Follow-up resilience: when rollback retries still fail, the reduced speed is retained across subsequent Auto Farm moves instead of resetting to 300 every 0.1-second controller cycle. After accepted movement, the speed recovers gradually toward that call's requested speed.


## Tween anti-gravity and Auto Farm Noclip — 2026-12-11
- Confirmed the movement gap in source: `MoveTo` destroyed the hover `AlignPosition` for the full tween and recreated it only after successful completion. When tween travel was rejected or exhausted its rollback retries, the function could return without restoring a hold. Auto Farm's reposition branches then tried again on the next controller pass, matching the reported fall-then-rise behavior.
- Added a character-only `VectorForce` that counteracts the local character assembly's weight while Auto Farm Level is enabled. It is retained across regular mob travel, quest-giver travel, spawn waits, route transitions, and SeaUnlock; it does not change `Workspace.Gravity`.
- On successful `HoldAfter` movement, rigid `AlignPosition` holds the requested arrival point. If a movement attempt fails but is not cancelled, it now holds the character at its actual stop position instead of leaving it unsupported by the hover controller.
- Added a Misc Noclip toggle with a persisted manual preference. While Auto Farm Level is enabled, Noclip is automatically forced on regardless of the manual toggle; the Misc control shows `AUTO` in that state. When Auto Farm stops, manual Noclip preference takes over. The implementation records each local character BasePart's original `CanCollide` value and restores it on disable, respawn, or loader cleanup.
- Settings migrated from version 5 to version 6; versions 1–5 remain readable. Loader build ID: `20261211-antigravity-noclip-34`.
- Static verification: PASS — re-fetched all changed source/docs from `main`; checked that VectorForce applies `AssemblyMass * Workspace.Gravity` only to the character (no global gravity write), failed HoldAfter movement pins the actual stop position, Auto Farm synchronizes flight on enable/resume/worker shutdown, Noclip is forced by AutoFarmEnabled, new character parts are tracked, original CanCollide values are restored, settings v1–6 migration/load/save is present, loader build ID matches, and STRUCTURE.json parses. Luau compiler: NOT RUN. Live Roblox executor/game test: NOT RUN; actual hover stability, collision behavior, and server movement acceptance remain unverified.


## Safe same-server reload — 2026-12-11
- Added a Misc-tab `Reload Script` action and executor API `getgenv().BloxFruitReload()`. The callback fetches the latest `main.lua` with a fresh cache-busting query key, and the loader fetches all modules using its current build ID.
- Added a monotonic loader token. If multiple executions overlap during module downloads, only the newest invocation may proceed to initialization.
- Config teardown flushes delayed settings writes before loading saved values, increments the shared generation to invalidate old workers, calls explicit Misc/Movement/Noclip cleanup, then disconnects registered connections before the new runtime and UI are initialized.
- Explicit Misc teardown destroys the water platform, restores original character `CanCollide` values, and disconnects its Heartbeat/Stepped workers. Movement teardown cancels Tween/hover and removes the anti-gravity force.
- Reload does not change the game server. Session-only Auto Farm, Auto Stat, Fast Attack, and Auto Random Fruit are not automatically resumed; persistent preferences are preserved. Sea 2 teleport resume remains supported.
- Static verification: PASS — re-fetched main.lua, Config.lua, Misc.lua, README, PROJECT, STRUCTURE, and active task from `main`; confirmed fresh cache-key reload URL, loader-token increment before module downloads and latest-token guard before initialization, single-flight reload API, failure callback/UI retry, settings flush before disk read, generation invalidation before cleanup, explicit water/Noclip/movement cleanup, registered-connection teardown, single generation increment, and valid STRUCTURE.json with module-key paths and matching build ID. Luau compiler: NOT RUN. Live same-server executor reload test: NOT RUN.


## Movement altitude and Walk on Water adjustment

- Movement now clamps all managed Vector3/CFrame travel targets and persistent hover targets to world Y >= 10; CFrame orientation is preserved when the target is raised.
- Walk on Water now creates an invisible anchored 100x100x1 platform at world Y=5 when the current Humanoid enters Swimming. The platform follows the active root on X/Z every Heartbeat and raises a submerged root onto its top.
- Platform ownership is tied to the active Character/Humanoid. It is destroyed on Humanoid.Died, CharacterRemoving/CharacterAdded, disabling the toggle, dry-ground detection, Auto Farm activation, and loader cleanup. A respawned character can create a new platform when it enters water.
- Updated module cache build to `20261211-water-platform-36`.
- Static source/structure checks: PASS (17/17 targeted assertions, including valid STRUCTURE.json and loader build alignment). Luau compiler/executor tests were not run. Live executor/gameplay behavior, including whether the client-only platform fully prevents server-credited Devil Fruit water damage, remains unverified.


## Walk on Water jitter fix

- Root cause confirmed in current code: the Noclip Stepped worker disabled collision on every character BasePart even while Walk on Water was active; meanwhile `HoldAbovePlatform` repeatedly teleported the root upward each Heartbeat. These mechanisms could fight the Humanoid swimming/physics controller and produce a fall/warp loop.
- `WaterPlatformActive` now temporarily suspends Noclip while the platform exists. The UI shows `PAUSED` if a configured Noclip mode is suspended; the user's manual preference is retained and re-applied after platform cleanup.
- Removed repeated per-frame root CFrame correction. The player is lifted once on platform creation using the current Humanoid HipHeight and root size, then natural collision physics should keep the player standing on the fixed-Y=5 platform.
- Updated module cache build to `20261211-water-platform-37`.
- Static verification: PASS (13/13 targeted assertions, including Noclip suspension, single initial lift, natural platform collision, death/respawn teardown, documentation, and build alignment). Luau compiler and live executor/gameplay result: NOT RUN; test the platform in a live server to confirm local collision and water-damage behavior.


## Walk on Water — real collision surface revision

- Removed the water raycast/dry-ground test from the active-platform loop. A raycast could hit terrain/ocean floor beneath the water and destroy the platform while the character was still over water.
- Added a small invisible, massless collidable support pad welded to the active HumanoidRootPart. It is positioned below the feet and remains excluded from Noclip's collision suppression, so the avatar has an actual collidable body part to contact the platform.
- The platform updates from `RunService.PreSimulation` (Heartbeat fallback) and remains stationary while the player is within its central 30-stud radius. It only recenters near the edge of its 100x100 surface, reducing platform/character feedback.
- Restored Noclip's normal toggle/AutoFarm behavior; no global Noclip suspension remains.
- Updated module build to `20261211-water-platform-38`.
- Static verification: PASS (17/17 targeted assertions covering platform/support collision setup, weld, Noclip exemption, PreSimulation edge recentering, removal of ocean-floor raycast deletion, dry-ground debounce, death/respawn cleanup, documentation, and build alignment). Luau compiler and live executor/gameplay verification: NOT RUN.


## Walk on Water follow-up — foot geometry and land cleanup

- The welded support pad offset now uses the lowest actual LeftFoot/RightFoot or R6 Left Leg/Right Leg bounds, falling back to the Humanoid hip-height formula only if no foot parts are found.
- A platform is no longer removed based on a downward raycast that can hit terrain under the sea. It is removed only after 0.35 seconds of sustained non-Air, non-Water, non-platform-floor contact while the Humanoid is not Swimming.
- Updated module build to `20261211-water-platform-39`.
- Static verification and live gameplay result: pending.


## Handoff — paused for Walk on Water diagnostic (2026-12-11)
- Paused this task without changing its implementation; resume after the independent Walk on Water diagnostic is complete.
- Existing Auto Farm implementation and pending live gameplay verification are preserved.
