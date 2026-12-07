# Blox Fruits — Simple Tools

Lightweight Roblox executor scripts with separate loadstrings. Fast Attack and Auto Stat are maintained as separate modules under `src/`, while `main.lua` remains the single entry point. Auto Farm Level has been removed from runtime and archived while it is redesigned.

## 1. Fast Attack

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/main/main.lua"))()
```

- Fast Attack starts OFF.
- No manual M1 or HitId capture is required.
- Each attack cycle sends one attack registration and one grouped hit request for up to 10 nearest living NPCs in range.
- Adjust Attack interval (default 0.12 s) and Attack range (default 60 studs).
- The separate **LOCK** toggle applies a best-effort local freeze to targeted NPCs by disabling movement/jumping and holding local velocity at zero. LOCK works even when Fast Attack is OFF and remains enabled when Fast Attack is toggled.
- Saved movement values are restored when LOCK is disabled, targets leave range/die, or the script is reloaded.
- NPC freezing is client-side: server-owned NPC simulation may override local changes, so verify the result in a live session.
- **Auto Stat** is in its own tab. Set the batch size (1–1000) and choose up to three unique stats in priority order: Melee, Defense, Sword, Gun, or Blox Fruit. Choose **None** to skip a priority slot.
- It fills the first selected stat while the game accepts points, then tries the next priority when that stat no longer accepts points. Each request uses `CommF_:InvokeServer("AddPoint", stat, amount)`.
- Auto Stat starts OFF. When unspent points reach zero, it waits without turning the toggle OFF and resumes when points become available. Request errors are shown in the tab and retried.

### Saved settings

Attack interval, attack range, the LOCK preference, Auto Stat batch size, and the three stat priorities are saved automatically after changes. They are restored the next time the main script runs.

- Settings are stored in the executor file `MyBloxFruitScript_Settings.json`.
- The executor must support both `readfile` and `writefile` for persistent settings. Without them, the script still runs but settings are not saved between executions.
- Fast Attack and Auto Stat are session toggles and start OFF on each execution. LOCK is a saved preference and restores its previous ON/OFF state.

Source: [main.lua](main.lua)

The loader fetches `src/Config.lua`, `src/UI.lua`, `src/FastAttack.lua`, `src/AutoStat.lua`, and `src/EnemyUtils.lua` from this repository. Keep the folder structure intact. The executor must support `game:HttpGet` and `loadstring` for module loading. Running the same single loadstring still starts the active features.

## 2. Auto Farm Level — archived

Auto Farm Level is currently **disabled and removed from the runtime loader** while it is redesigned from scratch. The complete previous implementation and its integration snapshots are preserved under `archive/auto-farm-level-v1/` for reference only. Nothing in that archive is loaded by `main.lua`.

The active UI currently contains only Fast Attack and Auto Stat. No previous farm modules or behaviors are active.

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
