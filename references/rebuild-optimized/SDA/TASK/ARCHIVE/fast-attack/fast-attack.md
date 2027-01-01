# Farm, Attack, Bring and Movement Foundation

Status: **PAUSED**

Paused while a separate Auto Select Team feature is implemented. The original foundation's remaining Roblox runtime checks are still outstanding.

## Goal
Build the first complete gameplay layer on the rebuilt branch while retaining the small shared UI framework.

## UI
- Tab order is Farm → Settings → Misc.
- Farm contains a single-choice Farm Mode dropdown with only Level and an Auto Farm toggle defaulting OFF; keep its shared Farm Section.
- Settings contains direct Tab toggles for Fast Attack, Bring, Bring Only Selected Mobs, Lock Mob, Allow Paid Submarine Routes, and Auto Load After Server Change. Do not create one-toggle Sections.
- Misc contains direct Tab buttons for Reload Script and Close Script.
- Tabs and Sections both support direct Label, Button, Toggle, Slider, Dropdown, and Input components. Sections are optional visual grouping, not a required parent.
- Runtime cleanup is centralized in State:Shutdown; Auto Farm/Fast Attack use tracked workers, Bring exposes destruction cleanup, and Movement exposes MoveTo/Stop/Release with Release used during shutdown. Shared connections are disconnected and the Window is destroyed. Reload shuts down first and starts a one-shot replacement-loader bootstrap; Close only shuts down.
- Each gameplay system owns its own worker and controls. Fast Attack exposes only `SetEnabled(boolean)` and `SetPriorityTargets(names)` to other systems; it must not import or inspect Bring/Auto Farm internals.
- Fast Attack creates only its own toggle. Bring, Bring Only Selected Mobs and Lock Mob controls belong to the Settings UI adapter, not Fast Attack.

## Gameplay
- Fast Attack is a standalone single-target worker with a fixed 40-stud range and 0.3-second client interval. `RE/RegisterAttack` retains its 0.1 protocol argument; it is not the client interval.
- Its only external control APIs are `SetEnabled(boolean)` and `SetPriorityTargets(names)`. Manual saved preference and external activation are independent; Auto Farm asserts external activation once when its session starts and keeps it enabled until Auto Farm is stopped/shut down; repeated farm steps do not resend unchanged enable requests. Quest travel, quest transitions, weapon waits and recovery must not toggle Fast Attack off/on. The worker idles naturally when no valid target is in range.
- Fast Attack owns target scanning, priority selection, validation and remote submission. It does not require Context.Bring or read Auto Farm state.
- Auto Farm Level is based on the quest, spawn, hover, weapon, and Sea 2 unlock implementation from main. It updates Fast Attack through `SetPriorityTargets` and `SetEnabled`, manages Bring's NPC-name set, explicitly supplies the selected farm NPC's position as BringPosition, and sends every player movement/hover request through Movement.
- Bring owns an independent worker and script-managed `BringMobNames` set. `BringOnlySelectedMobs` defaults ON; when OFF, all eligible NPCs are considered. Other systems use `AddMobName`, `RemoveMobName`, and `ClearMobNames`. Bring requires an explicit `BringPosition` supplied as a `Vector3`; when it is `nil`, Bring does not acquire or move NPCs and releases previously managed NPCs. It never chooses an anchor or infers a destination. NPCs initially within 200 studs of the supplied destination are pulled with BodyPosition physics forces at up to 600 studs/second.
- Bring requests a large SimulationRadius through executor sethiddenproperty and skips movement when that API is unavailable. This is an executor-specific, undocumented dependency; actual server replication remains unverified.
- All managed NPC BaseParts have CanCollide disabled and their original collision settings are restored on release. Lock Mob is an internal Bring subsystem: it locks each brought NPC only after arrival within 2.5 studs. Changing BringPosition releases existing locks so NPCs can move to the new destination and be locked again on arrival. Clearing BringPosition releases all managed NPCs and restores their captured properties. It never anchors assemblies.
- Movement is the single character-movement controller. Its command API is `MoveTo(position, holdAfterArrival)`, `Stop()` (cancel travel and hold at the current position), and `Release()` (cancel movement, remove hover/AntiGravity and return control to normal Roblox physics). All callers share its fixed nominal travel speed of 200 studs/second. It owns Tween playback, Dijkstra entrance routing, server-correction/rollback validation, adaptive slowdown and gradual speed recovery, AntiGravity, hover and cancellation. Adaptive Speed may temporarily reduce actual speed after server correction, then recover toward 200. Paid submarine routing remains opt-in from Settings.

## Persistence
- BF Script/<UserId>.json stores Fast Attack, Bring, Bring Only Selected Mobs, Lock Mob, Allow Paid Submarine Routes, and Auto Load After Server Change (default ON). BringMobNames and BringPosition are script-managed runtime data, not persisted user settings.
- PriorityTargets is script-owned runtime data and is never stored in settings.
- Auto Farm is session-only and defaults OFF on a normal start.

## Implemented
- [x] Added Farm tab with Level dropdown and Auto Farm toggle.
- [x] Added Bring and Lock Mob controls to the Settings tab; removed unnecessary explanatory Labels.
- [x] Added the final Settings tab for paid submarine route permission.
- [x] Ported Movement, EnemyUtils, QuestData, WeaponUtils, and SeaUnlock from main.
- [x] Rebuilt Bring around one anchor position with BodyPosition physics forces; supports one or multiple exact NPC names without PivotTo or CFrame assignment.
- [x] Added an executor SimulationRadius request and a fail-closed path when sethiddenproperty is unavailable.
- [x] Increased Bring target speed and BodyPosition response.
- [x] Added temporary NPC noclip for brought NPCs and the active anchor, with original CanCollide restoration.
- [x] Lock Mob holds the selected anchor and brought NPCs with physics forces instead of anchoring assemblies.
- [x] Extended per-UserId settings to include the new toggles and paid-route permission.
- [x] Updated the loader and Sea 2 resume URL to the rebuilt branch.
- [x] Calibrated Fast Attack to a fixed 40-stud range and 0.3-second client interval, preserving the 0.1 `RE/RegisterAttack` protocol argument.
- [x] Removed Fast Attack's Bring dependency and Bring/Lock Mob toggles; moved those controls to SettingsUI.
- [x] Replaced AutoFarm-specific shared attack flags with Fast Attack's two public control APIs.
- [x] Added manual tests for settings and Bring.
- [x] Rebuilt Bring as an independent controller with a script-managed NPC-name set and an explicit runtime BringPosition requirement; nil destination leaves it inactive.
- [x] Integrated Lock Mob as an internal Bring subsystem that releases locks when the destination changes and relocks on arrival; clearing the destination releases all managed NPCs.
- [x] Added the Bring Only Selected Mobs persistent setting (default ON) and moved Auto Farm to Bring's name-management API.
- [x] Unified player movement behind `MoveTo(position, holdAfterArrival)`, `Stop()`, and `Release()`; Auto Farm and SeaUnlock use the shared 200-stud/second nominal speed.
- [x] Separated automatic script reload after any server teleport into the persistent Settings toggle `Auto Load After Server Change` (default ON); Sea 2 unlock/travel remains independent of this preference.

## Runtime lifecycle
- A centralized State:Shutdown(reason) invalidates the runtime generation, disables Auto Farm and Auto Farm attack, invokes feature Stop callbacks, runs registered cleanup callbacks, disconnects shared connections, cancels tracked workers, and destroys the Window/UI.
- Auto Farm and Fast Attack workers use State:SpawnTracked. Bring owns and disconnects its Heartbeat; Movement owns its active Tween/hover/AntiGravity and its Release callback is invoked by runtime shutdown.
- Reload Script calls shutdown first, then starts one untracked one-shot loader bootstrap so the replacement runtime is not cancelled by the old runtime. Close Script only shuts down.

## Verification
- Static source inspection: PASS for Fast Attack's 40-stud range, 0.3-second client interval and separate 0.1 Remote argument; its two-method external API; absence of Bring/AutoFarm state dependencies; and AutoFarm integration through those APIs.
- Static source inspection: PASS for the single Movement Tween creation point, MoveTo/Stop/Release contract, removal of legacy movement/flight APIs, and Auto Farm/SeaUnlock caller migration. Live Roblox movement, route, server-correction and physics behavior: NOT RUN.
- Executor sethiddenproperty support, SimulationRadius acceptance, client network ownership, and server-visible BodyPosition movement: NOT RUN.
- Explicit-destination requirement, script-managed target updates, BringPosition replacement/clearing and Lock Mob relock flow: static source review only; Roblox executor test NOT RUN.
- Luau compilation: NOT RUN (no Luau compiler in this environment).
- Roblox UI, reload/close button interaction, task cancellation, quest, movement, NPC physics and remote acceptance: NOT RUN (no Roblox executor connected).
- RuntimeShutdownSmokeTest.lua added; NOT RUN (manual test intentionally closes the loaded runtime).

## Remaining work
1. Run tests/Features/FastAttackIsolationTest.lua, tests/Features/TargetSelectorTest.lua, tests/Features/SettingsSmokeTest.lua, and tests/Features/BringSmokeTest.lua.
2. Run tests/UI/WindowSmokeTest.lua with the rebuilt loader.
3. Verify shared 200-stud/second movement, MoveTo arrival with and without hold, Stop hover, Release gravity restoration, Adaptive Speed, entrance shortcuts, and Auto Farm/SeaUnlock coordination in Blox Fruits.
4. Verify Auto Farm Level, Bring pull behavior, Lock Mob restoration, and paid route selection in Blox Fruits.
