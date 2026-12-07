# My Blox Fruit Script

## Purpose
A small collection of client-side Roblox executor scripts for Blox Fruits:
- `main.lua` loads the modular control UI with Fast Attack and Auto Stat. Auto Farm Level is disabled pending a full rewrite; the former implementation is preserved in `archive/auto-farm-level-v1/` as reference only.
- `logger.lua` is a separate Remote Inspector for client-visible remote API calls.

## Architecture
- `main.lua` is the modular loader. It downloads the configuration, UI, feature, and shared-service modules from `src/` on the repository's `main` branch, builds shared context, then starts the UI and feature modules.
- `src/Config.lua` initializes shared configuration and runtime state in `getgenv()` when available, otherwise `_G`. It loads and debounces persistence of user-adjustable settings, validates values, advances a generation counter, preserves the NPC-freeze restoration map across reloads, and manages UI connection cleanup.
- `src/UI.lua` creates the shared control window, tabs, drag/minimize behavior, and UI helpers used by feature modules.
- `src/FastAttack.lua` batches up to 10 nearest living NPCs into one grouped hit request per cycle, exposes attack interval/range controls, and runs optional reversible client-side NPC freezing independently of the attack toggle.
- `src/AutoStat.lua` implements stat batch sizing, priority selection, and the automatic stat-allocation loop.
- `src/EnemyUtils.lua` returns distance-sorted living NPC records (model, humanoid, root part, and hit part) and retains a root-part lookup helper.
- The previous Auto Farm Level modules and their loader/UI/config integration are preserved under `archive/auto-farm-level-v1/`; they are not part of the active runtime.
- `logger.lua` is standalone. It installs client-side remote-call observation, applies its filter before retaining calls, groups recorded calls, and renders the inspector UI. Its SEND toggle controls whether captured calls are forwarded to the original namecall once or suppressed.

## Settings persistence
- The main script stores `AttackSpeed`, `AttackRange`, `FreezeTargets`, `AutoStatAmount`, and `AutoStatPriority` in the executor file `MyBloxFruitScript_Settings.json`.
- The executor must expose both `readfile` and `writefile`; without them, the script continues to work with in-memory/default settings only.
- Fast Attack and Auto Stat are session toggles and reset to OFF on each execution. The LOCK preference is persisted and restored from the settings file; it can be enabled independently of Fast Attack.
- The old Auto Farm Level implementation is archived for reference only and must not be treated as current behavior or loaded from the runtime.

## Runtime constraints
- The executor must support `game:HttpGet` and `loadstring` to run the modular loader.
- NPC freezing is client-side best effort; Blox Fruits server-owned NPC physics or server scripts may override the local movement and velocity changes.
- The logger additionally requires `hookmetamethod`, `getnamecallmethod`, and `newcclosure`. Caller labels and clipboard export use optional executor APIs when available.
- The logger observes client-visible Remote API calls; it is not a raw network packet capture and cannot establish whether the server accepted or acted on a request.
- Live executor testing is required to validate the grouped Fast Attack hit payload and local NPC freeze against current game state. Neither behavior is considered live-verified by static repository review. A new Auto Farm implementation will require its own runtime verification after it is written.
- SEND is ON by default. Eligible calls are recorded before being forwarded to the original namecall exactly once. SEND OFF records eligible calls but suppresses forwarding; RemoteFunction calls return nil locally while sending is disabled.
- Keep the `src/` paths and module filenames aligned with the URLs in `main.lua`.

## Verification
- Use the loadstring examples in `README.md` to launch each entry point in the intended Roblox executor environment.
- Verify UI behavior and game-side results in a live session after changes to runtime code. A normal local build/test command is not defined in the repository currently.
- When changing module paths or responsibilities, update this document and `STRUCTURE.json` as needed.
