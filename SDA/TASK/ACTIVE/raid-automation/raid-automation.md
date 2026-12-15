# Raid tab rebuild

Status: ACTIVE

## Current scope

Continue the existing active Raid module without restoring the archived all-in-one controller. Preserve the Normal chip preparation flow and add three separate session-only controls:

1. **Auto Activate**: equip an existing Special Microchip and activate the Sea-specific summon ClickDetector. This does not buy a chip.
2. **Auto Raid**: after the Raid starts, move to the active island; use local Instant Kill only for Tanky variants and themed Raid Bosses, while normal mobs are fought through the same selected-weapon, FastAttack, and optional Bring path as Auto Farm Level.
3. **Auto Awaken**: after the Raid finishes and the game performs its completion/teleport sequence, request awakening until the server indicates there are no more available abilities.

Advanced chip purchasing remains manual-only.

## Existing chip preparation (preserved)

- Normal Raid dropdown reads `ReplicatedStorage.Raids.raids`, filters out entries in `advancedRaids`, and falls back to Flame, Ice, Quake, Light, Dark, Spider, Magma, Buddha, and Sand.
- The purchase guard validates the selected raid against the filtered Normal list before calling `RaidsNpc / Select`.
- `Select Fruits to Buy Chip` is a multi-select dropdown populated from `CommF_:InvokeServer("GetFruits", false)`, sorted by server price, and supports Select all / Clear selection / Done. Its popup overlays controls below instead of reserving layout space.
- Auto Buy Chip priority: first handle an unselected carried/excess fruit (store it if capacity allows; trade it first only when Trade Maxed Fruits is ON and its per-fruit storage is full), then use selected carried fruits, then automatically load selected stored fruits in selection order, then use 100,000 Beli. No Auto Load toggle remains; clearing the dropdown disables selected-fruit trades.
- A carried unselected fruit is offered to `StoreFruitTool` before selected-fruit lookup. When storage is full, Trade Maxed Fruits OFF keeps it and falls back to Beli; ON allows that maxed fruit to be traded before selected fruits.
- A successful Beli purchase or server-reported cooldown stores a two-hour Unix cooldown timestamp. Fruit trades are not blocked by that timer.
- Auto Buy Chip defaults OFF on a fresh settings file and persists its ON/OFF preference. The worker checks for a carried Special Microchip first and waits until it is used; otherwise it pauses during summon activation, an active Raid, and the post-Finished return wait. It resumes after Raid Finished if Auto Raid is OFF; if Auto Raid remains ON, it waits for the return teleport to be confirmed.
- Selected stored fruit is loaded automatically through `LoadFruit` before `RaidsNpc / Select`; this is controlled by the selected-fruit dropdown, not a separate Auto Load toggle. The purchase path does not force-equip fruit Tools.

## New Raid execution controls

### Auto Activate

- Session-only; defaults OFF after every reload.
- First flies to the Sea-specific Raid summon area, then waits up to 15 seconds for the summon button to stream in. Sea 2 approaches Hot and Cold at `(-6438.735, 250.645, -4501.507)`; Sea 3 calls `requestEntrance` for Castle on the Sea, then approaches `(-5017.409, 314.844, -2823.013)`. Once `RaidSummon2.Button.Main.ClickDetector` exists, it resolves the owning BasePart's live `Position` and moves there plus 3 studs before clicking. Status distinguishes the area approach, streaming wait, and button approach.
- Sea 2 path: `Workspace.Map.CircleIsland.RaidSummon2`.
- Sea 3 path: `Workspace.Map["Boat Castle"].RaidSummon2`.
- Retries no faster than every 14 seconds while no Raid is active. After a ClickDetector click is sent, a 30-second pending guard prevents a duplicate flight back to the summon pad while waiting for `StartTimer`. The actual summon pad interaction is still required to activate a held chip; it is not a chip-purchase step. The module does not invoke a Remote to activate the chip and does not buy chips.

### Auto Raid

- Session-only; defaults OFF after every reload.
- Raid state comes from `ReplicatedStorage.Remotes.Raids.OnClientEvent` (`StartTimer` / `Finished`) with `PlayerGui.Main.Timer.Visible` as a fallback.
- Reads all streamed `Island 1`–`Island 5` markers from `Workspace._WorldOrigin.Locations` and progresses in strict order (`Island 1` → `Island 5`). It searches only the current stage for living NPCs, preventing a later marker from skipping an empty intermediate island.
- When the current island wave is observed and then cleared, Auto Raid moves to the exact next numbered island marker before waiting for that island's NPCs. The staging destination is 22 studs above the marker; after arrival it holds that fixed destination while the proximity-triggered wave spawns. On `StartTimer`, Auto Raid immediately equips `Config.FarmWeapon`, enables independent `State.RaidNormalAttackEnabled`, and starts the normal-mob attack batch. This flag remains ON while moving and during empty waves; it is not toggled per target.
- Raid group 1 is every normal mob. `FastAttack.lua` scans all living enemy names inside AttackRange, excludes the Instant Kill group, and submits up to 10 targets per RegisterAttack/RegisterHit cycle. Optional Bring uses a nil-name Raid mode to gather normal NPCs across names, while excluding Tanky/Boss/MaxHealth-special models; it processes up to four moves per pass.
- Raid group 2 is Tanky variants, named Boss/Master mobs, and the previous MaxHealth >= 15,000 fallback. Local `Humanoid.Health = 0` is attempted only within 60 studs; farther special targets are approached first using a 22-stud hover offset. Both horizontal and vertical distance therefore participate in movement decisions.
- Auto Raid tracks one current island stage. It does not wait on Island 1 for Island 2 NPCs: after the current wave disappears it travels to the next marker, then waits at a cached 22-stud hover point. `HoldRaidCurrentPosition` captures the root position once rather than reassigning a new hold target on every 0.2-second worker iteration, preventing the waiting point from drifting with small physics/network corrections.
- Raid anti-gravity is owned by Auto Raid or the summon approach, not by a disabled Auto Raid session. Turning Auto Raid OFF mid-run always cancels the movement tween, destroys AlignPosition, disables Raid anti-gravity and returns normal gravity/manual character control; Auto Farm remains paused so it cannot compete with the player before Raid Finished. If Auto Raid remains ON after `Finished`, it removes AlignPosition hover and enables Heartbeat velocity/angular-velocity damping instead; this prevents gradual sinking but does not pin CFrame, allowing the server return teleport. The stabilizer is released only after return is detected within 800 studs of the summon area or a large teleport displacement is observed, then the prior Auto Farm state may resume.
- Detected Raid sessions pause Auto Farm through `State.SetAutoFarmEnabled` to prevent conflicting movement. After `Finished`, Auto Awaken runs when enabled, but `RestoreAutoFarmAfterRaid` remains gated while the return teleport is pending. Once the exit monitor confirms the player has returned near the summon point or a large teleport displacement occurred, Auto Farm resumes only after Auto Awaken is also done. Turning Auto Raid OFF does not cancel the game Raid; it only releases script-owned flight/hover so the player can move manually.
- The local health write is now restricted to Tanky/Boss targets. Roblox documents `Humanoid.Health` as Not Replicated; successful client-side writes do not by themselves prove server kill credit or Fragment reward. Normal mobs use the server hit-remote path, but server acceptance and Fragment credit still require live-game verification.

### Auto Awaken

- Session-only; defaults OFF after every reload.
- On Raid `Finished`, waits one second for the completion/teleport sequence, invokes `CommF_:InvokeServer("Awakener", "Check")` once, then invokes `("Awakener", "Awaken")` until the server result is not `1` / `true`.
- Each run is capped at 30 attempts with a 0.25-second interval. Turning the toggle OFF invalidates the active worker. When left ON, it runs after each subsequent Raid finish.

## Shared-state and lifecycle contracts

- **Flight ownership regression found and fixed:** `AutoFarm.lua` initialized and toggled anti-gravity correctly, but its background polling loop also called `SetAutoFarmFlight(Config.AutoFarmEnabled)` every 0.2 seconds. During a Raid or Auto Activate, Auto Farm is intentionally OFF while the temporary controller needs anti-gravity ON; the two workers therefore alternated `SetAutoFarmFlight(false/true)`, destroying and recreating the `VectorForce` and causing repeated vertical jolts. The polling call is removed. Auto Farm now initializes flight once and changes it only through `SetAutoFarmEnabled`; Raid/Auto Activate retain temporary ownership while Auto Farm is paused.

- Auto Farm exposes `State.SetAutoFarmEnabled` so Raid can pause and restore it through the existing UI/state transition instead of changing `Config.AutoFarmEnabled` directly.
- `State.StopRaid` invalidates the Auto Buy Chip, Auto Activate, Auto Raid, and Auto Awaken workers, clears the Raid fruit-preparation lock, and stops Raid-owned movement during loader teardown.
- `State.RaidFruitPreparationBusy` and `State.AutoStoreFruitBusy` coordinate Fruit Storage operations: Auto Store pauses new work during Raid preparation, and Raid waits for an in-flight Auto Store request before selecting a trade fruit.
- `Config.lua`  increments `State.Generation` before calling `State.StopRaid`, resets temporary storage-operation locks, and preserves the saved Auto Store Fruit preference; teardown must not restore Auto Farm into the stale generation.
- Auto Activate / Auto Raid / Auto Awaken are session-only. Auto Buy Chip, Trade Maxed Fruits, selected raid/fruits, Beli cooldown, and Auto Store Fruit are saved in settings version 9.
- The archived controller is reference-only. Its old FastAttack/RaidTargetFilter integration is not restored.

## Verification

- PASS (static): preserved Normal Raid filtering and purchase guard still reject Advanced/unknown raid names.
- PASS (static): `GetFruits(false)` populates ordered multi-select; Trade Maxed Fruits gates only full-capacity unselected carried fruit; selected stored fruits load automatically; Beli remains the last fallback with a persisted two-hour cooldown; no Auto Load control or setting remains in the active UI/logic.
- PASS (static): Auto Buy Chip checks for a carried chip before Raid state, pauses during summon/Raid/return activity, rechecks chip and Raid state after fruit preparation, and retains the one-chip pending guard before `RaidsNpc / Select`.
- PASS (static): Auto Activate equips a found Special Microchip, travels to the Sea 2 Hot and Cold / Sea 3 Castle on the Sea approach before looking for `RaidSummon2`, uses `requestEntrance` for the Sea 3 approach, polls up to 15 seconds for the ClickDetector to stream in, resolves its live BasePart, uses `fireclickdetector`, and does not call the chip-purchase remote.
- PASS (static): Auto Raid classifies two groups consistently: Tanky/Boss/Master and `MaxHealth >= 15,000` use local Instant Kill only within 60 studs; normal mobs of every name are scanned continuously by a separate Raid FastAttack batch (up to 10 in AttackRange). Selected weapon equip is triggered on `StartTimer`; FastAttack remains active through movement/empty waves; Bring nil-name mode gathers only group-1 NPCs across names.
- PASS (static): Auto Raid reads streamed Island 1–5 markers without the former 4,500-stud player-distance cutoff and sorts them ascending. It searches only the current island; once live targets have been observed and cleared, it travels to the exact next marker even while that island has no NPCs, then holds the cached marker+22-stud destination until the wave appears. It cannot skip an empty intermediate island. Combat still approaches real targets with full 3D distance checks and the existing 22-stud target hover. After `Finished`, Heartbeat zeroes linear/angular velocity while preserving server CFrame teleport; the stabilizer is cleared before Auto Farm restoration.
- PASS (static): Auto Activate checks `RaidSummonPendingUntil` in its loop guard and will not repeat the summon-pad travel after a ClickDetector click while waiting for StartTimer.
- PASS (static): Auto Raid OFF cancels the movement tween and hover constraint, disables Raid anti-gravity during the active Raid, and does not restore Auto Farm until the Raid finishes; the post-Finished return monitor still retains anti-gravity/stabilization.
- PASS (static): Auto Awaken calls `Awakener / Check` once and limits `Awakener / Awaken` to 30 attempts, stopping on non-success.
- PASS (static): Auto Activate / Auto Raid / Auto Awaken remain session-only; Auto Buy Chip and Trade Maxed Fruits persist in RaidSettings; Auto Store Fruit loads/saves its preference through settings version 9, which continues accepting versions 1–8.
- PASS (static): Auto Farm pause/resume setter is exported and cleared on reload. Anti-gravity is initialized once, changed through explicit state transitions, and is no longer rewritten by the 0.2-second Auto Farm polling loop; Raid and Auto Activate can retain flight while Auto Farm is paused.
- PASS (static): shared Movement attaches `AlignPosition` to a `HoldAfter` destination immediately on tween completion, releases the constraint before a rollback retry, and Auto Farm / Teleport request 220 studs/s instead of 300.
- PASS (static): Raid UI removes the preparation/header labels and Auto Load control, uses Select Raid Type / Select Fruits to Buy Chip, and positions both option popups over the compact control stack. README, PROJECT.md, STRUCTURE.json, and loader build metadata are updated.
- PASS (static): wait-position holding now reuses one cached Vector3 rather than calling `HoldPosition(Root.Position)` with a newly sampled position every 0.2-second loop; the next island's marker staging position is also cached after arrival.
- PASS (static): staged movement is invalidated on Auto Raid OFF, a new `StartTimer`, and loader teardown; existing combat movement cancellation, weapon equip, normal FastAttack, Bring, Instant Kill range, and Finished/return stabilization paths remain present.
- NOT RUN: Luau compiler, live executor, actual next-island marker availability and movement acceptance, proximity-triggered wave spawn, visible hover stability/jolt behavior, weapon equip timing, RegisterAttack/RegisterHit acceptance, Bring server reconciliation, close-range Instant Kill server credit, post-Finished return teleport, Fragment award, and Awakener response in the current game server.

## Historical context

The complete former Raid controller and pre-extraction integration snapshots remain in `archive/raid-legacy/`. The current implementation was rebuilt incrementally in the active `src/Raid.lua`; archived FastAttack and AutoFarm Raid hooks were not re-enabled.
