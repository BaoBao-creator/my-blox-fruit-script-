# Blox Fruits — Simple Tools

Lightweight Roblox executor scripts with separate loadstrings. Fast Attack, Auto Stat, and Auto Farm Level are maintained as separate modules under `src/`, while `main.lua` remains the single entry point.

## 1. Fast Attack

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/main/main.lua"))()
```

- Fast Attack starts OFF.
- No manual M1 or HitId capture is required.
- One attack registration is sent per cycle, followed by one hit request for each living NPC in range.
- Adjust Attack interval (default 0.12 s) and Attack range (default 60 studs).
- **Auto Stat** is in its own tab. Set the batch size (1–1000) and choose up to three unique stats in priority order: Melee, Defense, Sword, Gun, or Blox Fruit. Choose **None** to skip a priority slot.
- It fills the first selected stat while the game accepts points, then tries the next priority when that stat no longer accepts points. Each request uses `CommF_:InvokeServer("AddPoint", stat, amount)`.
- Auto Stat starts OFF. When unspent points reach zero, it waits without turning the toggle OFF and resumes when points become available. Request errors are shown in the tab and retried.

### Saved settings

Attack interval, attack range, Auto Stat batch size, and the three stat priorities are saved automatically after changes. They are restored the next time the main script runs.

- Settings are stored in the executor file `MyBloxFruitScript_Settings.json`.
- The executor must support both `readfile` and `writefile` for persistent settings. Without them, the script still runs but settings are not saved between executions.
- Fast Attack, Auto Stat, Auto Farm Level, and Bring toggles are deliberately **not** saved; all start OFF every time for safety.

Source: [main.lua](main.lua)

The loader fetches `src/Config.lua`, `src/UI.lua`, `src/FastAttack.lua`, `src/AutoStat.lua`, `src/Movement.lua`, `src/EnemyUtils.lua`, `src/Bring.lua`, `src/QuestData.lua`, and `src/AutoFarmLevel.lua` from this repository. Keep the folder structure intact. The executor must support `game:HttpGet` and `loadstring` for module loading. Running the same single loadstring still starts the full script.

## 2. Auto Farm Level

Run the same main loader to use the **Auto Farm** tab.

- Selects the highest level-eligible quest and resolves its quest giver from live GuideModule data. Single-target/boss quests are checked at their spawn before acceptance; if no live boss appears after the player reaches the marker, that boss is temporarily skipped and the next eligible regular quest is selected.
- Reads quest tiers from `ReplicatedStorage.Quests` and resolves quest-giver instances and stored positions from `GuideModule.Data.NPCList` by `InternalQuestName`. It no longer depends on the NPC model being visible in `workspace.NPCs`.
- Moves to the quest giver, accepts the quest through `CommF_:InvokeServer("StartQuest", quest, slot)`, then farms only that quest's mob.
- Re-evaluates the quest after level changes and abandons the previous leveling quest before switching.
- The player uses a fixed hover altitude above a stable anchor mob; an AlignPosition hold prevents gravity-driven drop/re-rise cycles. Travel speed is reduced from 250 to 225 (10%). The dedicated Bring service still groups other matching mobs around that anchor. **Bring matching mobs** is a separate toggle and starts OFF.
- Auto Farm Level and Bring both start OFF every time the script runs.

Quest tiers and quest-giver locations are discovered from the running game instead of a large hardcoded level/coordinate table. The GuideModule NPC list maps actual instances and stored positions to their internal quest names. Internal game modules can still change, so live testing is required after updates. Bring remains best-effort: client-side enemy repositioning may not replicate to the server without network ownership. Bring is best-effort: it uses client-side enemy repositioning and optional executor simulation-radius support; whether those moves replicate to the server depends on network ownership and may vary by executor/game update.

## 3. Remote Inspector / Logger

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
