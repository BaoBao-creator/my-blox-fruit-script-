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
- Retries no faster than every 14 seconds while no Raid is active. It does not invoke a Remote to activate the chip and does not buy chips.

### Auto Raid

- Session-only; defaults OFF after every reload.
- Raid state comes from `ReplicatedStorage.Remotes.Raids.OnClientEvent` (`StartTimer` / `Finished`) with `PlayerGui.Main.Timer.Visible` as a fallback.
- Reads `Island 1`–`Island 5` markers from `Workspace._WorldOrigin.Locations`, keeps markers within 4,500 studs of the player, then selects the highest numbered marker in range. This follows the descending `Island 5` to `Island 1` selector found in public Raid scripts and detects a newly exposed later island without toggling Auto Raid OFF/ON.
- First moves to the selected marker plus 60 studs vertically, using shared `Movement.MoveTo(..., 180, true)` with character anti-gravity enabled for the Raid flight. When normal mobs are present, it moves to a 22-stud hover above the nearest regular target using `Movement.MoveTo(..., 220, true)`, then reasserts `HoldPosition` there while attacking. Anti-gravity remains enabled for the entire Raid; if Auto Raid is turned OFF mid-run, the controller anchors the current position and keeps flight active until Raid Finished. If Auto Raid remains ON after `Finished`, it removes the island hover constraint but retains anti-gravity so the server can teleport freely, then waits for the saved summon-area return (within 800 studs) or a large teleport displacement before releasing flight.
- Applies local `Humanoid.Health = 0` only to Tanky variants (`Tanky ...`), themed `... Master` Raid bosses / `Raid Boss`, or nearby Raid NPCs whose `Humanoid.MaxHealth >= 15,000`. All other mobs are normal targets: select the nearest, move to a 22-stud hover, equip `Config.FarmWeapon`, set the shared Auto Farm target-name filter so `FastAttack.lua` submits `RegisterAttack` / `RegisterHit`, and use `Bring.Bring` only when `AutoFarmBringEnabled` is ON. It does not alter NPC parts or force `SimulationRadius`.
- Rechecks every 0.2 seconds, advances in marker index order when the current island has no living targets, and holds the current island position while waiting for the next wave.
- Detected Raid sessions pause Auto Farm through `State.SetAutoFarmEnabled` to prevent conflicting movement. After `Finished`, Auto Awaken runs when enabled, but `RestoreAutoFarmAfterRaid` remains gated while the return teleport is pending. Once the exit monitor confirms the player has returned near the summon point or a large teleport displacement occurred, Auto Farm resumes only after Auto Awaken is also done. Turning Auto Raid OFF stops its clear/movement worker but does not cancel the game Raid or release the Raid flight hold; anti-gravity and the current position hold remain until Raid Finished.
- The local health write is now restricted to Tanky/Boss targets. Roblox documents `Humanoid.Health` as Not Replicated; successful client-side writes do not by themselves prove server kill credit or Fragment reward. Normal mobs use the server hit-remote path, but server acceptance and Fragment credit still require live-game verification.

### Auto Awaken

- Session-only; defaults OFF after every reload.
- On Raid `Finished`, waits one second for the completion/teleport sequence, invokes `CommF_:InvokeServer("Awakener", "Check")` once, then invokes `("Awakener", "Awaken")` until the server result is not `1` / `true`.
- Each run is capped at 30 attempts with a 0.25-second interval. Turning the toggle OFF invalidates the active worker. When left ON, it runs after each subsequent Raid finish.

## Shared-state and lifecycle contracts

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
- PASS (static): Auto Raid retains `StartTimer` / `Finished` detection, marker selection, island arrival hover, anti-gravity and return-teleport cleanup; special classification is limited to Tanky names, themed Master/Raid Boss names, or `MaxHealth >= 15,000`; regular targets use the shared Auto Farm weapon, 22-stud target hover, name-filtered FastAttack hit pipeline and optional Bring; attack filters and combat movement clear on toggle OFF, Raid finish, and reload.
- PASS (static): Auto Awaken calls `Awakener / Check` once and limits `Awakener / Awaken` to 30 attempts, stopping on non-success.
- PASS (static): Auto Activate / Auto Raid / Auto Awaken remain session-only; Auto Buy Chip and Trade Maxed Fruits persist in RaidSettings; Auto Store Fruit loads/saves its preference through settings version 9, which continues accepting versions 1–8.
- PASS (static): Auto Farm pause/resume setter is exported and cleared on reload.
- PASS (static): shared Movement attaches `AlignPosition` to a `HoldAfter` destination immediately on tween completion, releases the constraint before a rollback retry, and Auto Farm / Teleport request 220 studs/s instead of 300.
- PASS (static): Raid UI removes the preparation/header labels and Auto Load control, uses Select Raid Type / Select Fruits to Buy Chip, and positions both option popups over the compact control stack. README, PROJECT.md, STRUCTURE.json, and loader build metadata are updated.
- NOT RUN: Luau compiler, live executor, ClickDetector execution, Raid entry, hover/stun avoidance, server-confirmed NPC death, island wave progression, Fragment award, and Awakener response in the current game server.

## Historical context

The complete former Raid controller and pre-extraction integration snapshots remain in `archive/raid-legacy/`. The current implementation was rebuilt incrementally in the active `src/Raid.lua`; archived FastAttack and AutoFarm Raid hooks were not re-enabled.
