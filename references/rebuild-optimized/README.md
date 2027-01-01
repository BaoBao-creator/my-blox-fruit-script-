# My Blox Fruit Script — Rebuild

The rebuild now contains a small UI framework, Auto Farm Level, single-target Fast Attack, flying Bring/Lock Mob, and one shared character-movement controller for all player travel.

## Launch

Run this bootstrap in the Roblox executor. It resolves the latest Rebuild commit first, then loads every source file from that exact commit:

~~~lua
local H = game:GetService("HttpService")
local E = (type(getgenv) == "function" and getgenv()) or _G
local nonce = H:GenerateGUID(false)
local api = "https://api.github.com/repos/BaoBao-creator/my-blox-fruit-script-/branches?per_page=100&cache=" .. nonce
local branches = H:JSONDecode(game:HttpGet(api))
local sha
for _, item in ipairs(branches) do
    if item.name == "feature/full-script-optimization" then
        sha = item.commit and item.commit.sha
        break
    end
end
sha = assert(sha, "Could not resolve latest Rebuild commit")
E.BloxFruitSourceRef = sha
local url = "https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/" .. sha .. "/main.lua?load=" .. nonce
local source = game:HttpGet(url)
local chunk, err = loadstring(source)
assert(chunk, err)
chunk()
~~~

The **Reload Script** button uses the same SHA-pinned loading flow. Each runtime prints its loaded commit prefix in the executor console.

## Farm

- Farm Mode currently has one option: Level.
- Auto Farm starts OFF.
- Level farming uses the quest selection, quest acceptance, spawn lookup, hover movement, weapon equip, and Sea 2 unlock flow from the previous main implementation.
- Auto Farm coordinates the independent systems through their public APIs; it does not write Fast Attack's internal state.

## Independent systems

- Fast Attack owns one worker and its own manual toggle. Its external API is limited to `FastAttack:SetEnabled(boolean)` and `FastAttack:SetPriorityTargets(names)`. It has no dependency on Bring or Auto Farm state.
- The saved manual Fast Attack preference and external activation are separate. Auto Farm can request attacks without changing the user's saved toggle.
- Auto Farm enables Fast Attack when the Auto Farm session starts and keeps external activation asserted throughout the session, including quest travel, quest refresh, weapon wait, and recovery. It calls the enable API only when the requested state changes and disables Fast Attack only when Auto Farm is turned off or shut down. The worker naturally idles when no valid NPC is in range. Auto Farm updates only Fast Attack's priority list as the quest target changes.
- Bring owns its autonomous worker, script-managed mob-name set, destination selection and Lock Mob subsystem. It does not depend on Auto Farm; other systems use its public API. Its settings controls are attached by `SettingsUI.lua`, not created inside Fast Attack.
- Movement is the only character-movement controller. Auto Farm and SeaUnlock use its `MoveTo(position, holdAfterArrival)`, `Stop()` and `Release()` commands; all features share the same 200-stud/second nominal speed, and no other feature owns player Tweens, AntiGravity or hover.
- Team Selection uses the saved preferred faction (`Marines` or `Pirates`) and requests `CommF_:InvokeServer("SetTeam2", team)` on script load only while the player has no assigned team. It is a separate tracked worker.
- The Misc `Preferred Team` dropdown selects which faction Auto Select Team will request on the next unassigned server entry. Changing the dropdown while unassigned and Auto Select Team is ON applies the new preference immediately.
- `Join Marines` and `Join Pirates` are manual one-shot actions. They request the chosen faction even when the player currently belongs to the other faction; they do not change the saved Preferred Team dropdown value.


## Settings

- Fast Attack starts ON, uses a fixed 40-stud range and 0.3-second client interval, and sends exactly one NPC per attack cycle. The `RE/RegisterAttack` request keeps its 0.1 protocol argument; this is separate from the client interval.
- Target selection checks the script-owned PriorityTargets array first. If multiple priority names are present in range, the nearest matching NPC wins; if none are present, the nearest living NPC wins.
- Bring starts ON. `BringOnlySelectedMobs` also starts ON and is user-persistent; its toggle controls whether the script-managed `BringMobNames` set is enforced. Other systems add/remove names through `AddMobName`, `RemoveMobName` and `ClearMobNames`; names are not user settings. With selected-only OFF, every eligible NPC within range of the explicit destination is considered. Bring only operates when `BringPosition` is a valid `Vector3`; when it is `nil`, no NPCs are touched and previously managed NPCs are released. Bring never selects an anchor or infers a destination. Matching unanchored NPCs initially within 200 studs of the supplied destination are pulled using BodyPosition physics forces at a 600-stud/second target rate. Managed NPC BaseParts become non-collidable and restore their original CanCollide states when released. Bring does not use PivotTo or set NPC CFrames.
- Bring exposes `SetEnabled`, `SetOnlySelectedMobs`, `AddMobName`, `RemoveMobName`, `ClearMobNames`, and `SetBringPosition`. `BringPosition` is runtime-only and is not persisted. `BringMobNames` is independent from Fast Attack's `PriorityTargets`.
- Server-visible physics requires executor support for sethiddenproperty so the script can request a large SimulationRadius before applying BodyPosition. This hidden executor API is not guaranteed by Roblox; without it, Bring skips movement rather than showing a client-only fake pull.
- Auto Farm updates Bring's script-owned name set as quest targets change and explicitly supplies the selected farm NPC's position as BringPosition. It does not operate Bring's worker.
- Lock Mob starts ON and is an internal Bring subsystem. It locks each brought NPC only after it reaches within 2.5 studs of the explicit destination. Changing BringPosition releases existing locks so NPCs can travel to the new destination, then locks them again on arrival. Clearing BringPosition releases all managed NPCs and restores their captured Humanoid and collision properties. Assemblies are never anchored.
- Allow Paid Submarine Routes is also a direct Settings toggle; it defaults OFF.

## Misc

- Reload Script stops the current runtime, resolves the latest branch commit SHA, then downloads `main.lua` and every module from that exact commit. The loaded build SHA prefix is printed in the executor console.
- Close Script performs the same cleanup without starting another loader.
- Auto Select Team is a Misc toggle that defaults ON and is saved per Roblox UserId. Preferred Team is a separate persistent dropdown, defaulting to Marines. On each script initialization, including after a server teleport, the script requests the preferred faction only while `LocalPlayer.Team` is nil. The two Join buttons can switch the current faction immediately regardless of the automatic-selection toggle.
- For automatic selection after a server change, Auto Load After Server Change must also remain ON so the script is loaded in the destination server.

To add built-in priority names, edit the PriorityTargets array near the top of main.lua. Another feature module can append a name with:

~~~lua
table.insert(Context.PriorityTargets, "NPC Name")
~~~

This array belongs to the script runtime. It is not a user setting or a JSON field.

## Movement and Persistence

- `src/Movement.lua` owns the only character Tween controller. Its public command API is `MoveTo(position, holdAfterArrival)`, `Stop()` and `Release()`. The shared nominal travel speed is 200 studs/second.
- `MoveTo(position, true)` flies to the destination and continues holding the character there. `MoveTo(position, false)` releases flight after confirmed arrival. A failed/corrected movement stays held at its current position rather than allowing an unintended fall.
- `Stop()` cancels current travel and holds the character at its current position. `Release()` cancels travel, removes hover and AntiGravity, and returns control to normal Roblox physics. `Release()` is the OFF operation; a separate toggle API is unnecessary.
- Every feature uses the same 200-stud/second nominal speed; no caller can override it. Dijkstra entrance shortcuts, server-correction/rollback detection, adaptive slowdown and gradual recovery remain internal to Movement. Adaptive Speed can temporarily reduce actual speed after a detected server rollback, then recover toward 200.
- The Settings tab contains Fast Attack, Bring, Bring Only Selected Mobs, Lock Mob, and Allow Paid Submarine Routes as direct Tab controls. Fast Attack creates only its own toggle; Bring-related controls are attached separately by SettingsUI. Bring Only Selected Mobs defaults ON; paid route permission defaults OFF.
- Player settings are stored in BF Script/<Roblox UserId>.json. The file stores Fast Attack, Bring, Bring Only Selected Mobs, Lock Mob, paid-route, Auto Load After Server Change, Auto Select Team enabled state, and the preferred team. BringMobNames and BringPosition are runtime-only script state. Auto Farm remains session-only and starts OFF on a normal load.

The executor must expose readfile and writefile to persist settings. makefolder is used to create the BF Script directory. Without file support, the script uses defaults for the current session.

## Manual checks

- tests/Features/TargetSelectorTest.lua checks priority-first and nearest-target selection.
- tests/Features/FastAttackIsolationTest.lua verifies Fast Attack initializes without a Bring dependency and exposes only its two external control methods.
- tests/Features/SettingsSmokeTest.lua checks per-UserId persistence and the setting defaults.
- tests/Features/TeamSelectionSmokeTest.lua checks both automatic preferences, the assigned-team guard, and manual switching to either faction.
- tests/Features/BringSmokeTest.lua checks no-position inactivity, explicit BringPosition pulling, script-managed name filtering, destination replacement/clearing, Lock Mob and collision restoration.
- tests/UI/WindowSmokeTest.lua checks the UI framework, direct Tab components, and cascading cleanup.
- tests/Features/RuntimeShutdownSmokeTest.lua verifies tracked worker cancellation, shared connection cleanup, feature cleanup, UI destruction and idempotent shutdown. Running it intentionally closes the active script.

The runtime smoke test intentionally shuts down the loaded script; run it last. These tests still need to be run in a Roblox executor. Movement's MoveTo/Stop/Release behavior, live entrance routes, server-correction recovery, NPC physics, network ownership, and server acceptance of combat requests have not been runtime-verified.
