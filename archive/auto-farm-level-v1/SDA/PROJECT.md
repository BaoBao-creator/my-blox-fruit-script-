# My Blox Fruit Script

## Purpose
A small collection of client-side Roblox executor scripts for Blox Fruits:
- `main.lua` loads the modular control UI with Fast Attack, Auto Stat, and Auto Farm Level.
- `logger.lua` is a separate Remote Inspector for client-visible remote API calls.

## Architecture
- `main.lua` is the modular loader. It downloads the configuration, UI, feature, and shared-service modules from `src/` on the repository's `main` branch, builds shared context, then starts the UI and feature modules.
- `src/Config.lua` initializes shared configuration and runtime state in `getgenv()` when available, otherwise `_G`. It loads and debounces persistence of user-adjustable settings, validates values, advances a generation counter, and manages UI connection cleanup.
- `src/UI.lua` creates the shared control window, tabs, drag/minimize behavior, and UI helpers used by feature modules.
- `src/FastAttack.lua` implements target selection, attack interval/range controls, and the shared attack loop; Auto Farm temporarily enables this same toggle and restores its prior state.
- `src/AutoStat.lua` implements stat batch sizing, priority selection, and the automatic stat-allocation loop.
- `src/Movement.lua` provides cancellable character tween movement and an AlignPosition hover hold shared by farm features.
- `src/EnemyUtils.lua` provides shared enemy discovery, spawn lookup, and attack target filtering.
- `src/Bring.lua` places matching enemies around a stable anchor mob with a built-in rate limit; executor network-ownership support is optional.
- `src/QuestData.lua` builds level quest entries from `ReplicatedStorage.Quests`, resolves quest-giver positions from `GuideModule.Data.NPCList`, marks one-target boss quests, and supports temporary quest exclusions.
- `src/AutoFarmLevel.lua` probes a boss spawn before accepting a boss quest, falls back to a lower regular quest when the boss is absent, moves to matching mobs, and coordinates quest-scoped Fast Attack.
- `logger.lua` is standalone. It installs client-side remote-call observation, applies its filter before retaining calls, groups recorded calls, and renders the inspector UI. Its SEND toggle controls whether captured calls are forwarded to the original namecall once or suppressed.

## Settings persistence
- The main script stores `AttackSpeed`, `AttackRange`, `AutoStatAmount`, and `AutoStatPriority` in the executor file `MyBloxFruitScript_Settings.json`.
- The executor must expose both `readfile` and `writefile`; without them, the script continues to work with in-memory/default settings only.
- Runtime toggles are intentionally reset to OFF on each execution and are never restored from disk. Auto Farm Level and Bring also start OFF.
- Auto Farm Level reads live `ReplicatedStorage.Quests` and `GuideModule.Data.NPCList`; it resolves the quest giver by `InternalQuestName` and uses the stored NPC position even when that NPC is not rendered in `workspace.NPCs`. One-target quest entries are treated as boss quests: the player checks the boss spawn and waits for the enemy model to appear before accepting; if it does not appear, that boss entry is skipped temporarily and the next eligible quest is selected. `workspace.NPCs` remains a fallback.
- Movement and enemy operations are shared services; Auto Farm Level owns the quest/farming state machine, while Fast Attack can target only the active quest mob when requested.
- Bring uses a stable anchor enemy: the player moves above it, and other matching enemies are grouped around that enemy rather than around the player.

## Runtime constraints
- The executor must support `game:HttpGet` and `loadstring` to run the modular loader.
- The logger additionally requires `hookmetamethod`, `getnamecallmethod`, and `newcclosure`. Caller labels and clipboard export use optional executor APIs when available.
- The logger observes client-visible Remote API calls; it is not a raw network packet capture and cannot establish whether the server accepted or acted on a request.
- Live executor testing is required to validate game module shape, quest-giver resolution, tween reliability, enemy network ownership / server replication during Bring, and server-side quest acceptance.
- SEND is ON by default. Eligible calls are recorded before being forwarded to the original namecall exactly once. SEND OFF records eligible calls but suppresses forwarding; RemoteFunction calls return nil locally while sending is disabled.
- Keep the `src/` paths and module filenames aligned with the URLs in `main.lua`.

## Verification
- Use the loadstring examples in `README.md` to launch each entry point in the intended Roblox executor environment.
- Verify UI behavior and game-side results in a live session after changes to runtime code. A normal local build/test command is not defined in the repository currently.
- When changing module paths or responsibilities, update this document and `STRUCTURE.json` as needed.
