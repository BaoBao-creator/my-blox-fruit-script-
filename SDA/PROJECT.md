# My Blox Fruit Script

## Purpose
A small collection of client-side Roblox executor scripts for Blox Fruits:
- `main.lua` loads the modular control UI with Fast Attack and Auto Stat.
- `logger.lua` is a separate Remote Inspector for client-visible remote API calls.

## Architecture
- `main.lua` is the modular loader. It downloads `Config`, `UI`, `FastAttack`, and `AutoStat` from `src/` on the repository's `main` branch, builds shared context, then starts the UI and feature modules.
- `src/Config.lua` initializes shared configuration and runtime state in `getgenv()` when available, otherwise `_G`. It validates settings, advances a generation counter, and manages UI connections.
- `src/UI.lua` creates the shared control window, tabs, drag/minimize behavior, and UI helpers used by feature modules.
- `src/FastAttack.lua` implements target selection, attack interval/range controls, and the attack loop.
- `src/AutoStat.lua` implements stat batch sizing, priority selection, and the automatic stat-allocation loop.
- `logger.lua` is standalone. It installs client-side remote-call observation, applies its filter before retaining calls, groups recorded calls, and renders the inspector UI.

## Runtime constraints
- The executor must support `game:HttpGet` and `loadstring` to run the modular loader.
- The logger additionally requires `hookmetamethod`, `getnamecallmethod`, and `newcclosure`. Caller labels and clipboard export use optional executor APIs when available.
- The logger observes client-visible Remote API calls; it is not a raw network packet capture and cannot establish whether the server accepted or acted on a request.
- Keep the `src/` paths and module filenames aligned with the URLs in `main.lua`.

## Verification
- Use the loadstring examples in `README.md` to launch each entry point in the intended Roblox executor environment.
- Verify UI behavior and game-side results in a live session after changes to runtime code. A normal local build/test command is not defined in the repository currently.
- When changing module paths or responsibilities, update this document and `STRUCTURE.json` as needed.
