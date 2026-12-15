# Blox Fruits — Modular Client Tools

Lightweight Roblox executor scripts with separate loadstrings. The main entry point starts Auto Farm Level (including automatic Sea 2 unlock), Fast Attack, Raid chip preparation and activation, Raid island clearing, fruit awakening, island Teleport, Zioles Fruit Gacha, Auto Store Fruit, and the shared UI. Auto Stat, Auto Haki, Walk on Water, and Noclip are grouped in the Misc tab.

## Launch

The loader version-tags its module URLs and uses a fresh query key when reloading `main.lua`.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/main/main.lua?reload=" .. tostring(os.time())))()
```

After the first launch, reload in the same server using either:

- Click **Misc → Reload Script**.
- Run `getgenv().BloxFruitReload()` in the executor.

Reload downloads the latest loader and all modules, invalidates the old generation, stops Auto Farm and other workers, cancels movement, restores Noclip and auxiliary parts, flushes saved settings, disconnects registered connections, and then creates one new UI/runtime. Auto Farm and Auto Stat remain OFF after reload because they are session controls; saved preferences such as manual Noclip remain intact.

Feature modules initialize independently: a failure in Fruit, Raid, or another feature no longer prevents later tabs from initializing. Initialization failures are shown on the affected page and recorded in `getgenv().BloxFruitInitErrors`; module status is available in `getgenv().BloxFruitInitStatus`. The shared `BFCoreUI` is parented to `LocalPlayer.PlayerGui` rather than `gethui()` so game ModuleScript calls cannot block later tab controls through hidden-GUI capability restrictions.

## 1. Auto Farm Level

- Starts **OFF**. Selects the highest eligible regular level quest using live `ReplicatedStorage.Quests` data and `GuideModule.Data.NPCList`; quest-giver coordinates are not hardcoded. Distinct quest-giver Instances are preserved even when they share the same NPC name, and the nearest giver is selected from the player's current position.
- Boss quests are skipped. Explicit boss flags are checked first; the inspected quest data's single-objective/count-one pattern is the fallback classifier.
- Accepts the selected quest and listens to `QuestUpdate`. It selects a dense same-name NPC cluster, moves to the group, and maintains a stable hover altitude across target deaths, quest-completion events, and spawn waits.
- Fast Attack runs automatically whenever Auto Farm Level supplies a target mob name; Auto Farm no longer needs to keep its attack toggle enabled during every action. The selected-name filter remains active through travel and quest handling. Its manual toggle still enables unfiltered standalone attacks. It attempts the nearest 10 living in-range targets and leaves hit acceptance to the server.
- **Bring matching mobs** starts ON by default; its ON/OFF preference is saved and restored on the next load. It forms a pack of up to 10 NPCs total: one anchor plus up to nine same-name mobs. `EnemyUtils` captures each model's first stable root position as an immutable spawn origin and preserves it across loader reloads. The anchor remains an attack target. Other NPCs use up to nine angular slots inside the geometric intersection of the candidate's own spawn sphere and the player's Attack Range sphere. For each direction, Bring solves the nearest feasible radial distance instead of testing 24 fixed outer/inner coordinates; a 50% minimum radius of the smaller projected sphere cross-section keeps targets from stacking on the player. The solver plans with a 2-stud Attack Range margin, then validates the final ground-snapped destination against both full 3D spheres. NPCs already in attack range are left where they are, and the broad-phase intersection bound still uses the sum of both sphere radii.
- Bring Distance defaults to **200 studs** and is the full radius of each candidate NPC's own 3D spawn sphere. Auto Farm uses a separate fixed 200-stud radius when scoring the initial same-name mob cluster. Bring validates ground-snapped destinations against both the NPC's spawn sphere and the player's Attack Range sphere, rejecting water/missing ground and floors more than 12 studs above or below the player's attack-area floor. It probes at most three destination-floor candidates per NPC and moves at most four NPCs per 0.25-second pass using one direct `PivotTo`. Position persistence is checked after 0.65 seconds; failures receive a 1-second Bring-only retry cooldown. This verification controls only future Bring attempts and never suppresses hit submission.
- When Auto Farm Level is enabled at **Level 700+ in Sea 1**, the SeaUnlock state machine takes over: reads `DressrosaQuestProgress`, talks to Military Detective, obtains/equips `Key`, approaches the Ice Door at the configured position, and requests `UseKey` at a controlled interval. It waits for `UsedKey` / the open-door state, fights the live `Ice Admiral [Lv. 700] [Boss]` using the existing Fast Attack pipeline, returns to Military Detective after `KilledIceBoss`, then talks to Experienced Captain and invokes `TravelDressrosa`. It does not write local boss health or force `SimulationRadius`.
- Auto Farm uses linear `TweenService` CFrame travel at **220 studs/s** with rollback-aware retries. Movement preserves requested Vector3/CFrame target altitudes, including values below sea level; no global minimum-Y clamp is applied. A character-only `VectorForce` counteracts the player's weight for the full Auto Farm session, including travel and wait states. For moves with `HoldAfter`, `AlignPosition` attaches to the destination immediately when the tween completes, before the server-correction check, reducing the gravity-only handoff gap. A failed tween pins the character where it stopped instead of releasing it to gravity. This does not change `Workspace.Gravity` or bypass server movement validation. Source-aware entrance routing and measured Sky portal behavior are preserved. Anti-gravity ownership is event-driven: Auto Farm initializes it once and changes it through its toggle setter, while Raid/Auto Activate can temporarily own flight when Auto Farm is paused. The Auto Farm worker does not mirror its OFF state every 0.2 seconds, which previously fought those temporary owners and repeatedly removed the flight force.

## Raid Instant Kill scope

Raid combat has two groups. Tanky variants, names containing Boss or Master, and special NPCs with `Humanoid.MaxHealth >= 15,000` are group 2. On first observation, the client attempts to immobilize each group-2 NPC locally (zero movement/jump, PlatformStand, and an anchored HumanoidRootPart); the lock must remain in place across one 0.2-second Raid worker interval before the first local write, then the script repeatedly writes `Humanoid.Health = 0` while it remains in the active island snapshot and is within **1,000 studs**. These are client-side attempts, not proof of server kill credit. When no group-1 mob remains, Auto Raid moves between group-2 targets in sequence, holding each at a 22-stud hover for 0.8 seconds while the attempts continue. Every other Raid mob is group 1: Auto Raid equips the selected Auto Farm weapon as soon as `StartTimer` is detected, then Fast Attack continuously submits grouped `RegisterAttack` / `RegisterHit` requests for up to 10 normal mobs of any name inside Attack Range. When Bring is enabled, it gathers normal mobs across names while excluding group 2. If Auto Raid is enabled during an active Raid, it first selects a marker with the strongest live-wave evidence; if no wave is visible, it falls back to the marker nearest the player's current position instead of restarting at Island 1. Local freezing and health writes do not prove server kill credit or Fragment reward; confirm the Raid counter and reward in a live server.

## 2. Fast Attack

- Starts OFF. Each cycle sends one attack registration and one grouped hit request for up to 10 nearest living NPCs inside the configured range.
- Adjust **Attack interval** from 0.12–0.14 s (default 0.12 s) and **Attack range** from 55–60 studs (default 60 studs). The narrower bounds prevent extreme rates/ranges that may be rejected by the game.
- Manual Fast Attack can be toggled independently while Auto Farm is running.

## 3. Misc

### Auto Stat

- Runs in the Misc tab. Set the batch size (1–1000) and choose up to three unique stats in priority order: Melee, Defense, Sword, Gun, or Blox Fruit.
- Choose **None** to skip a priority slot.
- It fills the first selected stat while the game accepts points, then tries the next priority when that stat no longer accepts points. Auto Stat starts OFF.

### Auto Haki

- **Auto Armament Haki** checks the character's `HasBuso` marker and calls `CommF_:InvokeServer("Buso")` only when the marker is absent. It is ON by default and can be toggled in Misc.
- Disabling Auto Haki stops future automatic activation; it does not turn off Haki that is already active.

### Walk on Water

- While the toggle is ON, immediately creates and maintains exactly **one** invisible local anchored **100×1×100** Part, regardless of whether the character is Swimming or standing on land.
- The Part's top face is fixed at **world Y=0** (center Y=-0.5), matching the approximate sea-surface height. It uses `CanCollide = true` and `Transparency = 1`.
- The platform stays at its current X/Z position and recenters only when the player comes within 15 studs of its edge. It never follows the character vertically.
- No Swimming/FloorMaterial checks, raycasts, support pads, welds, or character-lift logic are used. The Part is removed when the toggle is OFF, during reload, and while no character root exists; it is recreated after respawn.
- The platform is created locally. Character physics and movement remain subject to Roblox/game validation.
### Noclip

- The Misc tab includes a manual Noclip toggle. It is OFF by default and its preference is saved.
- Auto Farm Level forces Noclip ON for its entire active session, including quest travel, enemy travel, spawn waits, and Sea 2 unlock. When Auto Farm stops, Noclip returns to the manual toggle's saved state.
- Noclip records each local character BasePart's original `CanCollide` value, disables collisions while active, and restores original values when disabled, on respawn, or during loader cleanup.

### Reload Script

- Reload is available from the bottom of the Misc tab and through `getgenv().BloxFruitReload()`.
- The loader uses a generation token so an older concurrent download cannot initialize after a newer execution. The current generation is invalidated before teardown; worker loops check that generation and exit.
- Reload flushes pending settings before re-reading the settings file, stops the Noclip/water/movement systems, disconnects registered events, and replaces the old UI. It does not rejoin or change the game server.

## 4. Settings

- **Farm weapon** selects the tool category Auto Farm equips: Melee, Sword, Gun, or Blox Fruit. The default is Melee.
- **Bring distance** controls the radius of each candidate NPC's spawn-centered 3D sphere. Its assigned destination must be inside that sphere; default radius is 200 studs.
- Farm weapon and Bring Distance are saved here. Auto Haki and Walk on Water preferences are controlled and saved in Misc.

## 5. Shop

- The **Haki** dropdown is collapsed by default. Expand it to show the Geppo, Buso, and Soru purchase buttons.
- Each button sends the observed `CommF_:InvokeServer("BuyHaki", itemName)` request for its item.
- Shop groups use one reusable dropdown builder. Add future categories by appending a group and its item request callbacks in `src/Shop.lua`.
- A **Sent** label means the remote call returned without a local error; it is not proof that the game server accepted or completed the purchase.


## 6. Fruit

- **Random once** checks Zioles Gacha, then sends the observed `RF/GachaNetworkRF` Purchase request for `ZiolesGacha`. The Check payload includes `SpokeNPC = "Blox Fruit Gacha"`; the Purchase payload uses `Context = "Purchase"`.
- **Auto Random Fruit** sends one attempt when enabled, then waits two hours before the next automatic attempt. It does not spam the RemoteFunction while the standard gacha cooldown is active. The normal gacha requires level 50+ and spends Beli; the server remains authoritative for eligibility, price, cooldown, and the actual result.
- The status line reports the RemoteFunction return value, not proof that the server accepted or granted a fruit. The toggle is session-only.
- **Auto Store Fruit** listens for new Tools in Backpack/Character and processes physical fruits after a short load-detection window. It also listens to `ItemReplicationService:ConnectOnKeyChanged(KEYS.QUANTITY)` and protects a Tool when a matching stored-fruit quantity decreases, so a fruit manually loaded from storage is not immediately stored again. A 5-second inventory scan remains as a fallback; eligible fruits are stored one at a time using `CommF_:InvokeServer("StoreFruit", OriginalName, fruitTool)`. Its ON/OFF preference is saved and restored after reload.
- The stored-fruit reader uses `ItemReplicationService:GetItems(KEYS.QUANTITY)`, filters `PhysicalMoveset`, and resolves each `StorageKey` through `ItemId`. The `getInventoryFruits` CommF request returned nil in the live test and is not used.
- Base storage is one copy of each fruit. The server's numeric `StoreFruit` response gives the per-fruit capacity when that type is full; Auto Store remembers that capacity and skips further copies of that type. Quantity-change events refresh the local count so loading a fruit frees the slot correctly. The repeatable `+1 Fruit Storage` product increases capacity by one for every fruit per purchase. Auto Store never purchases it.
- Reusable helpers are exposed as `Context.FruitStorage` (`GetStoredFruits`, `GetStoredFruitCounts`, `GetCarriedFruits`, `StoreFruitTool`, and `LoadStoredFruit`); only the Auto Store toggle is shown in the UI.

## 7. Raid

### Normal chip preparation
- The **Select Raid Type** dropdown uses `ReplicatedStorage.Raids.raids` and filters out every entry in `advancedRaids`. The fallback Normal list is Flame, Ice, Quake, Light, Dark, Spider, Magma, Buddha, and Sand.
- **Advanced chip purchasing is not automated**: Phoenix, Dough, and every entry in `advancedRaids` are excluded from the dropdown and rejected by the purchase guard. Buy Advanced chips manually in-game.
- **Select Fruits to Buy Chip** is a multi-select list populated from `CommF_:InvokeServer("GetFruits", false)`. Tap multiple rows to toggle selections; Select all, Clear selection, and Done are available. A selected carried fruit is used before selected stored fruits; selected stored fruit is loaded automatically in selection order.
- There is no Auto Load toggle. A fruit selected in the dropdown is automatically eligible from Fruit Storage when it is not already carried. Clear the entire dropdown selection to opt out of selected stored fruits.
- **Trade Maxed Fruits** is a saved ON/OFF toggle. An unselected carried fruit is stored first when its per-fruit capacity has room. If that fruit's storage is full, ON allows it to be traded as the first purchase choice; OFF keeps the fruit and falls back to Beli.
- **Auto Buy Chip** is a persistent toggle. Its priority is: stop while a Special Microchip is already carried; stop during summon activation, a Raid, or the post-Raid return wait; otherwise trade a maxed unselected carried fruit when Trade Maxed Fruits is ON; then use a selected carried/stored fruit; finally use Beli when no eligible fruit remains.
- Selected stored fruits load automatically; there is no separate Auto Load setting. Beli purchases are locally throttled for 2 hours after an accepted currency purchase or a server cooldown response. Fruit trades bypass the Beli cooldown. The timestamp is saved; the server remains authoritative.
- Advanced chip purchase remains manual. The purchase flow is `LoadFruit` followed by `RaidsNpc / Select`; the module does not force-equip fruit Tools for the purchase step.

### Chip activation
- **Auto Activate** starts OFF and is session-only. After a chip is already held, it flies to the Sea-specific Raid summon pad and clicks its live `RaidSummon2.Button.Main.ClickDetector`; this is the required activation interaction, not a trip to buy another chip. After a click is sent, a 30-second pending guard prevents repeated trips while waiting for `StartTimer`. It first flies to the Sea-specific Raid summon area: Sea 2 approaches the Hot and Cold Raid room at `(-6438.735, 250.645, -4501.507)`; Sea 3 requests the Castle on the Sea entrance, then flies to `(-5017.409, 314.844, -2823.013)`. Only after reaching the area does it wait up to 15 seconds for `RaidSummon2.Button.Main.ClickDetector` to stream in, read the live owning BasePart position, and move to that button plus 3 studs before firing. Status messages distinguish approach, streaming wait, and final button travel.
- Sea 2 uses `Workspace.Map.CircleIsland.RaidSummon2`; Sea 3 uses `Workspace.Map["Boat Castle"].RaidSummon2`. The button is a ClickDetector interaction, not a `CommF_` Remote request.
- The activation loop does not buy a chip; `RaidsNpc / Select` is the remote purchase path and needs no trip to the Raid NPC. When the summon ClickDetector is already streamed, Auto Activate travels directly to that button. It uses the Sea-specific approach waypoint only as a fallback when the button has not streamed in yet. It will not revisit the summon pad during the 30-second pending window after a click, and it waits while a Raid is active.

### Auto Raid
- **Auto Raid** starts OFF and is session-only. It waits for `ReplicatedStorage.Remotes.Raids` `StartTimer`, with `PlayerGui.Main.Timer.Visible` as a fallback state signal.
- It reads all streamed `Workspace._WorldOrigin.Locations` markers named `Island 1`–`Island 5` and progresses in strict order (**Island 1 → Island 5**). It searches only the current stage for live NPCs, preventing a later marker from skipping an empty intermediate island. After that island's wave has been seen and cleared, it moves to the next numbered marker even if that island has no NPCs yet; this is necessary because the next wave can spawn only after the player approaches it.
- For a not-yet-spawned wave, the island marker is the staging destination: Auto Raid flies to **22 studs above the next marker**, then holds that exact coordinate until enemies appear. It does not repeatedly retarget the hover to the changing `HumanoidRootPart.Position`, preventing the old wait-state drift/jolts. During combat it approaches a real target at a 22-stud hover offset. Tanky variants, names containing Boss/Master, and NPCs with `Humanoid.MaxHealth >= 15,000` are locally immobilized on first observation; the lock is checked again after one 0.2-second Raid interval before the first `Humanoid.Health = 0` write, then the client retries it within **1,000 studs** on each 0.2-second Raid pass. This remains client-side and server acceptance is unverified. When group 1 is empty, movement rotates through group-2 targets, spending 0.8 seconds at each before moving to the next. All remaining mobs are group 1: the selected weapon is equipped as soon as `StartTimer` arrives, and a separate Raid FastAttack mode continuously attacks up to 10 normal mobs of any name inside Attack Range. With Bring ON, Bring gathers normal mobs across different names and excludes the special group.
- Raid state detection pauses Auto Farm through its normal state setter. If Auto Raid is ON when `Finished` arrives, a velocity stabilizer keeps linear and angular drift at zero while anti-gravity remains active; it deliberately avoids an AlignPosition pin so the server can still perform the return teleport. Once the player reaches the saved summon area (800-stud radius) or a large return displacement is detected, the stabilizer is released and Auto Farm resumes (after Auto Awaken, when enabled). Turning Auto Raid OFF during the active Raid stops its normal-mob attack and movement, cancels any active tween, releases AlignPosition, and disables Raid anti-gravity so normal gravity and manual character control resume. Auto Farm remains paused until `Finished`.

### Auto Awaken
- **Auto Awaken** starts OFF and is session-only. After the Raid `Finished` event, it waits briefly for the game's completion/teleport sequence, calls `CommF_:InvokeServer("Awakener", "Check")`, then calls `("Awakener", "Awaken")` until the server stops returning success.
- Each run is capped at 30 awaken attempts with a 0.25-second interval; turning the toggle OFF invalidates the worker. It can awaken available moves after every subsequent Raid finish while left ON.

### Verification boundary
- Chip purchase remains a remote `RaidsNpc / Select` request with no NPC travel. Activation goes directly to an already-streamed ClickDetector; only an unavailable detector triggers the Sea-specific streaming fallback. Raid group-2 immobilization/Health writes are client-side attempts only. A local health write alone does not prove the server credited a kill or awarded F.
- Auto Activate, Auto Raid, and Auto Awaken are deliberately not persisted and always start OFF after reload. Auto Buy remains a saved preference.
- The retired all-in-one Raid controller remains preserved under `archive/raid-legacy/`; only its state-event, marker, and ClickDetector patterns were referenced. Its old RegisterAttack/RegisterHit combat integration was not restored.
 
## Saved settings

The main script stores these values in the executor file `MyBloxFruitScript_Settings.json`:

- Attack interval and range.
- Auto Stat batch size and stat priorities.
- Farm weapon category, Bring Distance, Auto Haki, Walk on Water, manual Noclip, and Bring enabled preferences.
- Raid type, selected fruits and order, Trade Maxed Fruits, Auto Buy Chip resume state, and Beli cooldown timestamp. Auto Activate, Auto Raid, and Auto Awaken are session-only and always start OFF. Auto Store Fruit is a separate saved preference.

Settings version 9 reads versions 1–8 and adds the saved Auto Store Fruit preference; earlier versions retain their Raid preferences and Beli cooldown timestamp. Version 7 introduced the paid Submarine route preference. The retired NPC immobilization preference remains removed. Legacy 300-stud Bring defaults are migrated to 200 only for pre-v4 files; custom distances remain unchanged.

The executor must support `readfile` and `writefile` for persistence. Without them, the script still runs with in-memory/default settings. Fast Attack, Auto Stat, Auto Farm, and Auto Random Fruit are session-only and start OFF. Bring defaults ON and its preference is saved. Auto Haki is a saved preference and defaults ON; Walk on Water is saved and defaults OFF. Paid Submarine routing defaults OFF and can be enabled in Settings; Raid preferences, Auto Buy Chip resume state, and Auto Store Fruit are also saved.

## Runtime modules

`main.lua` loads the active modules from `src/`:

- `Config.lua` — configuration, settings migration, and persistence.
- `UI.lua` — shared window and Farm, Attack, Misc, Shop, Fruit, Normal Raid chip-preparation, Settings, and Teleport tabs.
- `EnemyUtils.lua` — event-maintained per-name enemy index, immutable per-model spawn-origin registry preserved across reloads, living target lookup, and an `EnemySpawns` index updated by `DescendantAdded` / `DescendantRemoving`.
- `QuestData.lua` — quest tiers, boss filtering, quest givers, and quest destinations.
- `Movement.lua` — cancellable linear TweenService CFrame travel preserving requested Y, rollback-aware retries, immediate `AlignPosition` arrival hold for HoldAfter moves, and Dijkstra route planning across Touch, MeleePortal, Remote, and Submarine gates. It includes the measured Tiki-to-Submerged entry plus all 15 Submerged Worker exits; paid exits are opt-in through Settings.
- `Teleport.lua` — Sea-aware island dropdown; every island, including Submerged Island, uses shared `Movement.MoveTo`. Submerged Island delegates its Tiki Outpost entrance shortcut to the shared Movement route planner.
- `WeaponUtils.lua` — shared tool detection, equipment, and normal Tool activation used by Auto Farm and Sky portal cloud clearing.
- `Bring.lua` — solves final player-centered destinations inside each NPC's spawn sphere and the player's attack sphere, then attempts one direct PivotTo per NPC with 1-second Bring-only retry cooldowns.
- `AutoFarm.lua` — quest selection, quest state, weapon equip, movement, Sea 2 unlock takeover, and farm orchestration.
- `SeaUnlock.lua` — Level 700+ Sea 1 progression via Military Detective, Key/UseKey, Ice Admiral, Detective report, and Experienced Captain; validates the server `UsedKey` / `KilledIceBoss` flags and queues Auto Farm resumption after the sea transfer when the executor supports it.
- `Settings.lua` — farm weapon, Bring Distance, and the opt-in paid Submarine route toggle.
- `Misc.lua` — Auto Haki, one invisible local anchored 100×1×100 Walk on Water platform with its top fixed at Y=0, horizontal edge recentering, and toggle/respawn/reload cleanup.
- `Shop.lua` — reusable collapsed-by-default shop groups and server purchase requests.
- `Fruit.lua` — Zioles Gacha Check/Purchase calls, manual one-shot rolls, cooldown-aware Auto Random Fruit, persistent event-driven Auto Store Fruit with a periodic inventory fallback, and reusable storage inventory/store/load helpers.
- `Raid.lua` — compact overlapping Raid/Fruit dropdowns, remote chip purchase, direct-to-streamed-button Auto Activate with a streaming fallback, nearest-island resume during an active Raid, group-2 local freeze/1,000-stud repeated Instant Kill attempts and rotating special-target movement, plus session-only Auto Raid / Auto Awaken.
- `FastAttack.lua` — target-name-driven quest hits and manual standalone attack for up to 10 living in-range targets.
- The previous Raid controller and its pre-extraction integration snapshots are preserved under archive/raid-legacy/; they are not loaded by main.lua.
- `AutoHaki.lua` — checks the active `HasBuso` character marker and rate-limits `Buso` activation requests.
- `AutoStat.lua` — stat allocation on the Misc page.

Keep the folder structure intact. The executor must support `game:HttpGet` and `loadstring` for module loading.

## Runtime verification

Static source review cannot verify server-side quest flags, whether Military Detective awards the Key, whether `UseKey` opens the door, Ice Admiral damage credit, or whether `TravelDressrosa` transfers the player. Raid summon acceptance, client-side NPC health writes, island progression, Fragment credit, and Awakener results also require live verification. The retired all-in-one Raid controller remains an archive-only reference; its former combat hooks were not restored. The Remote Inspector's **SEND OFF** mode suppresses captured Remote calls instead of forwarding them; disable the inspector or turn SEND ON before testing Sea 2 progression, or `DressrosaQuestProgress`, `UseKey`, and travel requests may be blocked. Executors without `queue_on_teleport` may require auto-execute support or a manual loader rerun after teleport. Bring may leave an NPC unmoved when no spread slot lies inside both its own spawn sphere and the player's attack sphere, or when safe ground is unavailable.

## 6. Remote Inspector / Logger

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/main/logger.lua"))()
```

- Captures client-side `RemoteEvent:FireServer`, `UnreliableRemoteEvent:FireServer`, and `RemoteFunction:InvokeServer` calls.
- Records `InvokeServer` return values.
- Groups repeated calls by remote path, method, and caller; different argument patterns remain visible within each group.
- Includes search, pause/resume, clear, copy-all, a live filter toggle, and a **SEND ON/OFF** toggle.
- **SEND ON** records each eligible call first, then forwards that same original call to the server exactly once.
- **SEND OFF** still records eligible calls but suppresses them instead of forwarding them. RemoteFunction calls return `nil` locally while sending is OFF.
- Rerunning the logger replaces the UI and reuses its current hook.

Source: [logger.lua](logger.lua)

## Logger filters

Filtering is ON by default. The filter rules ignore known UI, clock, settings, analytics, and telemetry remotes observed in the user's sample log:

- `GetProfileBackgroundList`
- `GetIsComingSoon`
- `Clock.DelayedRequestFunction`
- `OnAnalyticsActivity`
- `OnAnalyticsUpdate`
- `InputTelemetry`
- `GetUpdates`
- `GetSetting`

When FILTER is ON, matching calls are passed through to the game but are completely ignored by the logger: no call count, path, reason, caller, arguments, or group is retained. When FILTER is OFF, all future matching calls are logged normally. Changing the toggle affects future calls only; previously captured entries remain until cleared. To change the default profile, edit `FILTER_RULES` near the top of `logger.lua`.

Unknown remotes are kept by default. `ReplicatedStorage.Remotes.xisd` is deliberately not filtered because the sample shows calls from both effect setup and a `Gun_M1` request path. `CommE` is also retained because its observed `Dodge` and `DoubleJump` calls are gameplay movement events.

## Sending captured calls

SEND is ON by default. For each supported Remote call, the logger records the call (when not paused or filtered), then invokes the original namecall once. This is a pass-through of the intercepted request, not a second replay, so it does not intentionally duplicate the server request.

Turn SEND OFF to capture eligible calls without forwarding them. This suppresses RemoteEvent calls; RemoteFunction calls return `nil` to the local caller because the server was not contacted. Turn SEND ON to resume forwarding. FILTER controls which calls are recorded, while PAUSE stops recording; neither changes forwarding. To inspect all calls while allowing them through, use FILTER OFF, PAUSE OFF, and SEND ON.

## What the sample log showed

The attached 367-call sample contained 332 calls matching the default filter profile and 35 calls retained:
- 164 profile-background requests, 17 coming-soon checks, 82 clock requests, 17 effect-analytics registrations, 11 performance updates, 17 input-telemetry batches, 2 update-panel requests, and 22 mobile-setting reads were classified as low-value noise for combat investigation.
- 8 `xisd` calls and 27 `CommE` calls were retained for inspection.

The sample did **not** contain `RE/RegisterAttack` or `RE/RegisterHit` groups. The `gun_m1/request_m1` string appeared inside the effect-analytics registration list; that is not itself evidence of an actual melee M1 remote call.

## Logger scope

This is a Roblox client-side Remote API inspector, **not** a raw network packet sniffer. It does not expose Roblox's internal transport packets, server-side processing, property/physics replication, HTTP traffic, or unsolicited server-to-client RemoteEvent payloads. A RemoteFunction return is visible because `InvokeServer` returns a value to the client; a RemoteEvent has no corresponding return value.

## Requirements and notes

- The Remote Inspector / Logger requires executor support for `hookmetamethod`, `getnamecallmethod`, and `newcclosure`; caller labels use `checkcaller` / `getcallingscript` when available. Fast Attack does not use these capture hooks.
- The logger observes calls made by client scripts and the executor that pass through Roblox's remote API methods. It cannot prove that the server accepted or acted on a request.
- Server-side validation and actual game behavior remain controlled by Blox Fruits.
- Use at your own risk and follow Roblox and game rules.



## Teleport
- The Teleport tab lists island destinations for the current recognized Sea and uses the shared Movement module at 220 studs/s. Existing entrance shortcuts, cancellation, and rollback-aware retry behavior remain in use.
- Sea 2 has no `requestEntrance` Remote shortcuts. Its measured physical Touch routes connect outside ↔ inside Cursed Ship and Mansion ↔ Swan Room, with both directions configured for each pair. Movement compares approach-to-source plus exit-to-destination against direct tweening and validates the landing before continuing. The Cursed Ship dropdown target is the measured interior entrance; Dock, Cafe, and Ice Castle use ordinary Movement tweening.
- Sea 3 uses the measured physical portals as bidirectional Touch routes: Mansion ↔ Castle on the Sea, Castle on the Sea ↔ Hydra Island, and Castle on the Sea ↔ Tiki Outpost. Movement compares the distance to each portal plus the remaining distance from its exit to the destination, then re-evaluates after each confirmed portal so multi-leg trips can use multiple gates. It approaches the measured trigger position and waits for the character to appear at the opposite end before continuing.
- Island coordinates are navigation targets, not server-authoritative spawn points. Great Tree has two distinct Sea 3 choices: **Great Tree** uses Submarine Worker 2's recorded landing `(2040.978, 21.984, -6523.986)`, while **Great Tree Peak** uses the measured summit `(3033.624, 2281.360, -7325.256)`. Both still need live arrival/footing validation.
- Submerged Island uses the same `Movement.MoveTo` path as every other island. The Sea 3 route planner approaches Submarine Worker at Tiki Outpost (`-16268.519, 25.473, 1374.306`), fires `OnTalkToNPC`, invokes `RF/SubmarineWorkerSpeak` with `TravelToSubmergedIsland`, and validates arrival near (`11520.801, -2154.739, 9829.513`). The Submarine route graph includes all 15 user-recorded paid/free destinations from the underwater Worker; paid routes are excluded unless Settings > Paid Submarine routes is ON. Route selection uses Dijkstra across all directed gates, including multiple Touch/Submarine hops, and failures stop instead of attempting a direct tween across the map.
