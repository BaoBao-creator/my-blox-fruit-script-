# Raid tab rebuild

Status: PAUSED

## Current scope

Continue the existing active Raid module without restoring the archived all-in-one controller. Preserve the Normal chip preparation flow and add three separate session-only controls:

1. **Auto Activate**: equip an existing Special Microchip and activate the Sea-specific summon ClickDetector. This does not buy a chip.
2. **Auto Raid**: use group-2 local freeze/Instant Kill attempts (Tanky, Boss/Master, and MaxHealth-special) within 1,000 studs, while normal mobs use selected-weapon FastAttack and optional Bring. When enabled mid-Raid, select the highest-numbered currently streamed island marker because later markers appear only after the previous island is cleared.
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
- Retries no faster than every 14 seconds while no Raid is active. After a ClickDetector click is sent, a 30-second pending guard prevents duplicate summon attempts while waiting for `StartTimer`. `RaidsNpc / Select` purchases the chip remotely and does not require travel to the Raid NPC. For activation, an already-streamed ClickDetector is used directly; the Sea-specific area waypoint is only a fallback to make the button stream in. The actual summon pad interaction is still required to activate a held chip.

### Auto Raid

- Session-only; defaults OFF after every reload.
- Raid state comes from `ReplicatedStorage.Remotes.Raids.OnClientEvent` (`StartTimer` / `Finished`) with `PlayerGui.Main.Timer.Visible` as a fallback.
- Reads all streamed `Island 1`–`Island 5` markers from `Workspace._WorldOrigin.Locations` and progresses in strict order (`Island 1` → `Island 5`) on a fresh Raid. If Auto Raid is enabled after the Raid is already active, it selects the highest-numbered currently streamed marker; later island markers appear only after the previous island is cleared, so the highest available marker identifies the current stage. It searches only that stage and does not restart at Island 1.
- When the current island wave is observed and then cleared, Auto Raid moves to the exact next numbered island marker before waiting for that island's NPCs. The staging destination is 22 studs above the marker; after arrival it holds that fixed destination while the proximity-triggered wave spawns. On `StartTimer`, Auto Raid immediately equips `Config.FarmWeapon`, enables independent `State.RaidNormalAttackEnabled`, and starts the normal-mob attack batch. This flag remains ON while moving and during empty waves; it is not toggled per target.
- Raid group 1 is every normal mob. `FastAttack.lua` scans all living enemy names inside AttackRange, excludes the Instant Kill group, and submits at most two targets per RegisterAttack/RegisterHit cycle. Optional Bring uses a nil-name Raid mode to select across normal NPC names, while excluding Tanky/Boss/MaxHealth-special models; it brings at most one secondary NPC beside the current hover target and waits for each move's verification before another attempt.
- Raid group 2 is Tanky variants, names containing Boss or Master, and `MaxHealth >= 15,000`. On first observation, the client locally sets movement/jump to zero, enables PlatformStand, zeros root velocity and anchors the target's HumanoidRootPart. It verifies those local lock properties persist across one 0.2-second worker interval before the first local `Humanoid.Health = 0` attempt; subsequent attempts repeat every pass while within 1,000 studs. The target remains tracked after its local Health reads zero so the assignment can be retried until the model is removed. These local changes do not confirm server kill credit. When group 1 is empty, the controller visits group-2 targets in sequence, holds each at a 22-stud hover for 0.8 seconds, then moves to the next target while Instant Kill attempts continue.
- Auto Raid tracks one current island stage. It does not wait on Island 1 for Island 2 NPCs: after the current wave disappears it travels to the next marker, then waits at a cached 22-stud hover point. `HoldRaidCurrentPosition` captures the root position once rather than reassigning a new hold target on every 0.2-second worker iteration, preventing the waiting point from drifting with small physics/network corrections.
- Raid anti-gravity is owned by Auto Raid or the summon approach, not by a disabled Auto Raid session. Turning Auto Raid OFF mid-run always cancels the movement tween, destroys AlignPosition, disables Raid anti-gravity and returns normal gravity/manual character control; Auto Farm remains paused so it cannot compete with the player before Raid Finished. If Auto Raid remains ON after `Finished`, it removes AlignPosition hover and enables Heartbeat velocity/angular-velocity damping instead; this prevents gradual sinking but does not pin CFrame, allowing the server return teleport. The stabilizer is released only after return is detected within 800 studs of the summon area or a large teleport displacement is observed, then the prior Auto Farm state may resume.
- Detected Raid sessions pause Auto Farm through `State.SetAutoFarmEnabled` to prevent conflicting movement. After `Finished`, Auto Awaken runs when enabled, but `RestoreAutoFarmAfterRaid` remains gated while the return teleport is pending. Once the exit monitor confirms the player has returned near the summon point or a large teleport displacement occurred, Auto Farm resumes only after Auto Awaken is also done. Turning Auto Raid OFF does not cancel the game Raid; it only releases script-owned flight/hover so the player can move manually.
- Group-2 immobilization and `Humanoid.Health = 0` are local-client attempts. Roblox documents `Humanoid.Health` as Not Replicated; neither a successful assignment nor a frozen local model proves server kill credit or Fragment reward. Normal mobs use the server hit-remote path, but hit acceptance and Fragment credit still require live-game verification. Local freeze values and the prior local Health value are restored when Auto Raid stops or the Raid exits.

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
- Auto Activate / Auto Raid / Auto Awaken are session-only. Auto Buy Chip, Trade Maxed Fruits, selected raid/fruits, Beli cooldown, and Auto Store Fruit are saved in settings version 10. The pre-v10 default Bring distance of 200 migrates to 125; other custom distances remain intact.
- The archived controller is reference-only. Its old FastAttack/RaidTargetFilter integration is not restored.

## Verification

- PASS (static): preserved Normal Raid filtering and purchase guard still reject Advanced/unknown raid names.
- PASS (static): `GetFruits(false)` populates ordered multi-select; Trade Maxed Fruits gates only full-capacity unselected carried fruit; selected stored fruits load automatically; Beli remains the last fallback with a persisted two-hour cooldown; no Auto Load control or setting remains in the active UI/logic.
- PASS (static): Auto Buy Chip checks for a carried chip before Raid state, pauses during summon/Raid/return activity, rechecks chip and Raid state after fruit preparation, and retains the one-chip pending guard before `RaidsNpc / Select`.
- PASS (static): Auto Activate equips a found Special Microchip, uses an already-streamed `RaidSummon2` ClickDetector directly, and only travels to the Sea 2 Hot and Cold / Sea 3 Castle on the Sea streaming waypoint when the detector is unavailable. It uses `requestEntrance` for Sea 3, polls up to 15 seconds after the fallback approach, resolves the detector's live BasePart, uses `fireclickdetector`, and does not call the chip-purchase remote.
- PASS (static): Auto Raid classifies two groups consistently (including Master names at the start of the string): Tanky/Boss/Master and `MaxHealth >= 15,000` are locally frozen on first observation; local lock properties must still be present after one 0.2-second worker interval before the first `Health = 0` attempt. The assignment is retried within 1,000 studs every pass, and tracked targets remain eligible after local Health reaches zero. When group 1 is empty, movement rotates through group-2 targets at a 22-stud hover for 0.8 seconds each. FastAttack and Bring both exclude the same Tanky/Boss/Master/MaxHealth-special group. Normal mobs of every name are scanned by a separate Raid FastAttack batch (up to two in AttackRange). Bring selects across names but adds at most one secondary normal mob beside the current hover target; it checks for a server rollback after 0.4 seconds and skips that NPC for 2 seconds when rejected. Selected weapon equip is triggered on `StartTimer`; FastAttack remains active through movement/empty waves.
- PASS (static): Auto Raid reads streamed Island 1–5 markers without the former 4,500-stud player-distance cutoff and sorts them ascending. It searches only the current island; once live targets have been observed and cleared, it travels to the exact next marker even while that island has no NPCs, then holds the cached marker+22-stud destination until the wave appears. It cannot skip an empty intermediate island. Combat still approaches real targets with full 3D distance checks and the existing 22-stud target hover. After `Finished`, Heartbeat zeroes linear/angular velocity while preserving server CFrame teleport; the stabilizer is cleared before Auto Farm restoration.
- PASS (static): Auto Activate checks `RaidSummonPendingUntil` in its loop guard and will not repeat the summon-pad travel after a ClickDetector click while waiting for StartTimer.
- PASS (static): Auto Raid OFF cancels the movement tween and hover constraint, disables Raid anti-gravity during the active Raid, and does not restore Auto Farm until the Raid finishes; the post-Finished return monitor still retains anti-gravity/stabilization.
- PASS (static): Auto Awaken calls `Awakener / Check` once and limits `Awakener / Awaken` to 30 attempts, stopping on non-success.
- PASS (static): Auto Activate / Auto Raid / Auto Awaken remain session-only; Auto Buy Chip and Trade Maxed Fruits persist in RaidSettings; Auto Store Fruit loads/saves its preference through settings version 10, which continues accepting versions 1–9.
- PASS (static): Auto Farm pause/resume setter is exported and cleared on reload. Anti-gravity is initialized once, changed through explicit state transitions, and is no longer rewritten by the 0.2-second Auto Farm polling loop; Raid and Auto Activate can retain flight while Auto Farm is paused.
- PASS (static): shared Movement attaches `AlignPosition` to a `HoldAfter` destination immediately on tween completion, releases the constraint before a rollback retry, and Auto Farm / Teleport request 220 studs/s instead of 300.
- PASS (static): Raid UI removes the preparation/header labels and Auto Load control, uses Select Raid Type / Select Fruits to Buy Chip, and positions both option popups over the compact control stack. README, PROJECT.md, STRUCTURE.json, and loader build metadata are updated.
- PASS (static): wait-position holding now reuses one cached Vector3 rather than calling `HoldPosition(Root.Position)` with a newly sampled position every 0.2-second loop; the next island's marker staging position is also cached after arrival.
- PASS (static): enabling Auto Raid during an active Raid sets a late-attach flag; the worker selects the streamed Island 1–5 marker with the greatest numeric Index and never scans wave counts or falls back to player distance. Because later markers appear only after the previous island is cleared, the highest available marker is the intended active stage. Group-2 local freeze state is restored on Auto Raid OFF, Raid completion, and loader teardown. Staged movement is invalidated on Auto Raid OFF and loader teardown; normal FastAttack, Bring, and Finished/return stabilization paths remain present.
- NOT RUN: Luau compiler, live executor, actual group-2 local immobilization behavior, whether a local `Health = 0` write causes any server-side kill (not expected from the documented replication behavior), highest-numbered marker availability/timing in a live Raid, movement/0.8-second target rotation, summon ClickDetector availability from a remote position, server chip acceptance, proximity-triggered wave spawn, visible hover stability, weapon equip timing, RegisterAttack/RegisterHit acceptance, Bring reconciliation, return teleport, Fragment award, and Awakener response in the current game server.

## Historical context

The complete former Raid controller and pre-extraction integration snapshots remain in `archive/raid-legacy/`. The current implementation was rebuilt incrementally in the active `src/Raid.lua`; archived FastAttack and AutoFarm Raid hooks were not re-enabled.


## Pause note

Paused on 2027-01-01 to switch to the separate minimal root-runtime rebuild. No Raid source code was changed by this task switch.
