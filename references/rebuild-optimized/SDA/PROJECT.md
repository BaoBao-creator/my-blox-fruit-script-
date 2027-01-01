# Project

## Purpose
Rebuild the My Blox Fruit Script project from a clean foundation. The goal is a reliable, responsive, lightweight, and maintainable Roblox script—not a line-for-line rewrite of the previous implementation.

## Current state
- Active development branch: `feature/full-script-optimization`.
- The branch began from a clean source tree and is being rebuilt incrementally.
- The UI framework is implemented at source level; its manual Roblox runtime verification remains pending. Its API and design are documented in [UI_DIRECTION.md](../src/UI/UI_DIRECTION.md).
- The UI tabs are Farm → Settings → Misc. Settings contains a Farm Setting section (Farm Weapon, Fast Attack, Bring, Bring Only Selected Mob and Auto Haki) and a Tween section (Allow Paid Submarine Route). Misc is grouped into Stat (Auto Stat, batch size and three unique stat priorities), Team Selection (preferred faction, automatic selection and manual Join buttons), Movement (Walk on Water and Noclip), and Script (Auto Load Script, Reload Script and Close Script). Auto Load Script persists its preference and refreshes the teleport queue when changed. Auto Select Team defaults ON and requests the saved preference only while the player has no assigned team; manual Join buttons can switch the current faction immediately.
- Tabs and Sections both support Label, Button, Toggle, Slider, Dropdown and Input components. Sections use a subtle filled surface, outline and internal padding so their controls read as one group; direct Tab-level controls remain outside the card and get a standalone divider when added after a Section.
- The runtime owns a centralized idempotent Shutdown path. Reload resolves a commit when possible, fetches and compiles the entry point, then preflights every required module source and initializer factory before replacing the active runtime. Module download/compile/evaluation failures preserve the current runtime; Reload verifies the new runtime completed initialization before reporting success. GitHub API/commit failures fall back to the branch URL. Auto Farm and Fast Attack workers are tracked; Bring, Movement, shared connections and UI expose explicit cleanup.
- Gameplay systems own separate workers and public control APIs. Fast Attack exposes only `SetEnabled()` and `SetPriorityTargets()` to external systems; it does not depend on Bring or Auto Farm state. Auto Farm coordinates Fast Attack and Bring through their public APIs, while Auto Farm and SeaUnlock route every player movement request through the shared Movement controller. Auto Haki and Auto Stat use tracked workers; MiscMovement owns the invisible sea-level platform, Noclip collision restoration, and shutdown cleanup.
- `FastAttack.lua` owns the single-target attack worker and public runtime API; `Features/SettingsUI.lua` owns the Fast Attack preference control alongside the other Farm Setting controls. Auto Farm only requests external Fast Attack while the saved preference is enabled. Bring owns a script-managed NPC-name set and requires an explicit runtime `BringPosition`; a nil destination means no Bring. Lock Mob is an internal Bring subsystem.
- `src/Movement.lua` is the single character-movement controller. Its public command API is `MoveTo(position, holdAfterArrival)`, `Stop()` and `Release()`; it owns Tween playback, entrance shortcuts, server-correction detection, Adaptive Speed, AntiGravity and hover. Every caller uses the shared nominal travel speed of 200 studs/second; Adaptive Speed may temporarily lower it after server correction and then recover toward 200.
- User preferences are stored per Roblox account under `BF Script/<UserId>.json`, including Farm Weapon, Auto Haki, Walk on Water, manual Noclip, Auto Stat batch size/priorities, Fast Attack, Bring, paid-route and Auto Load Script settings, plus Auto Select Team state and preferred faction. Auto Stat enabled state remains session-only and starts OFF. Script-owned Fast Attack priority names and Bring NPC names remain runtime data and are not user settings. BringPosition is runtime-only and must be supplied explicitly by the calling feature.

## Engineering principles
- Prefer the smallest complete design that satisfies the actual requirement.
- Prioritize stability, predictable behavior, responsive interaction, and maintainability.
- Keep code direct and cohesive. Avoid unnecessary abstractions, duplicated state, speculative features, and decorative complexity.
- Minimal code must not mean missing validation, cleanup, error handling, or recovery behavior.
- Give each component a clear owner and lifecycle. Clean up connections, instances, and other owned resources when an object is destroyed or replaced.
- Prefer event-driven updates. Avoid continuous polling and per-frame work unless a measured or demonstrated requirement justifies it.
- Optimize for demonstrated bottlenecks or clear user-perceptible benefits; do not trade correctness for micro-optimizations.

## Module loading convention
- Runtime Lua modules return an initializer function that receives the shared `Context`.
- The loader is responsible for loading modules and injecting their dependencies through `Context`; UI components are initialized before `UISection`, followed by `UITab`, `UIWindow`, and the public `UI` facade. The manual UI test records the exact component load order: UITheme → UILabel → UIButton → UIToggle → UISlider → UIDropdown → UIInput → UISection → UITab → UIWindow → UI.
- Do not make UI modules depend on Roblox `script.Parent`/ModuleScript paths; the project uses source files loaded by the executor rather than a prebuilt ModuleScript hierarchy.

## Runtime and verification
- The project targets the Roblox client runtime and uses Luau-compatible source.
- The UI defaults to the local player's `PlayerGui`, with an explicit parent override for supported use cases. Do not assume executor-only APIs exist; probe optional environment capabilities before using them.
- Verify actual runtime/executor capabilities before relying on environment-specific APIs.
- Distinguish static inspection from execution in Roblox. A passing static check does not prove live UI or gameplay behavior.
- Report checks as PASS, FAIL, or NOT RUN; never imply an unrun live test passed.

## Project knowledge
- `SDA/STRUCTURE.json` is a selective navigation map, not a complete file inventory.
- Active work and handoff details belong in `SDA/TASK/ACTIVE/`; archive completed or paused task folders without overwriting existing records.
