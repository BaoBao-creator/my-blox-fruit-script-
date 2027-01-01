# Farm Settings and Misc Features

Status: **ACTIVE**

## Goal
Port the requested Main-branch Stat, Auto Haki, Walk on Water and Noclip behaviors into the modular rebuild, while grouping Farm Settings and Misc controls into clear Sections.

## Decisions
- Persist the selected farm weapon per Roblox UserId: `Melee`, `Sword`, `Blox Fruit`, or `Gun`; default to `Melee`.
- Keep the existing `FastAttackEnabled` preference, but move its only UI toggle into the `Farm Setting` section. When disabled, Auto Farm must not force-enable Fast Attack; changing the preference while farming should immediately update the external Fast Attack request.
- Settings section order is `Farm Setting`, then `Tween`.
- `Auto Load Script` belongs in the Misc tab's `Script` section alongside Reload Script and Close Script; it keeps the existing persisted preference and teleport-queue refresh behavior.
- Preserve existing persisted values and migrate older settings by defaulting new preferences safely: Farm Weapon to `Melee`, Auto Haki ON, Walk on Water/Noclip OFF, and Auto Stat amount/priorities to the legacy defaults.
- Keep Auto Stat's enabled state session-only and OFF after each reload; persist its batch size and stat priority order.

## Implementation
- [x] Add schema version 8 and persist/validate `FarmWeapon`.
- [x] Initialize runtime `Config.FarmWeapon` from saved Settings.
- [x] Apply the Farm Weapon selector in Settings and retain `WeaponUtils.Equip(category)` as the existing Auto Farm equipment path.
- [x] Move Fast Attack preference UI ownership from `FastAttack.lua` to `Features/SettingsUI.lua`.
- [x] Gate Auto Farm's external Fast Attack request by the saved preference and expose an immediate refresh callback.
- [x] Add `Farm Setting` and `Tween` sections and place `Auto Load Script` at the bottom outside both.
- [x] Extend Settings persistence and Fast Attack isolation smoke tests.
- [x] Add a Settings UI adapter test for section order, component placement and callbacks.
- [x] Style Sections as distinct inset cards with a subtle surface, outline and internal padding.
- [x] Add a standalone divider before direct Tab-level controls created after Sections.
- [x] Update `SDA/PROJECT.md` and `SDA/STRUCTURE.json`.
- [x] Port Auto Stat to the Misc Stat section with batch size, three unique priorities, Blox Fruit-to-Demon Fruit mapping and a tracked worker.
- [x] Port the tracked Auto Haki worker and put its toggle inside Farm Setting.
- [x] Port Walk on Water's invisible sea-level platform and Noclip's collision tracking/restoration into a dedicated cleanup-aware controller.
- [x] Add mocked Auto Stat/Misc UI tests and a live-client MiscMovement cleanup smoke test.
- [x] Group Misc controls into Stat, Team Selection, Movement and Script sections.
- [x] Move Auto Load Script from Settings into Misc → Script without changing its persistence or teleport-queue behavior.
- [x] Fix Reload Script to preflight all 27 required module sources (download, compile and factory evaluation) before shutting down the active runtime; reuse the preloaded factories, preserve the old runtime on preflight failure, and verify the new runtime completed initialization before reporting success.

## Verification
- Static review: PASS for persisted farm-weapon defaults/validation/migration, shared Config initialization, existing WeaponUtils equipment path, single Fast Attack control ownership, immediate preference refresh, section ordering, and Auto Load Script ownership in Misc → Script.
- UI source review: PASS for Section card surface/outline/padding and a divider before the first direct Tab-level component added after Sections.
- Static integration review: PASS for the AutoStat/AutoHaki/MiscMovement loader order, tracked workers, cleanup registration, persisted preference setters, the four Misc sections, and reload preflight/fallback ordering.
- `SDA/STRUCTURE.json` JSON parse: PASS.
- Reload module-preflight static checks: PASS (all 27 `Initialize()` module paths are present in the preflight manifest; preflight runs before `PreviousState.Shutdown`; `LoadFactory()` uses the cached factory table; Reload verifies `State.IsInitialized` before reporting success).
- Reload button end-to-end Roblox test: NOT RUN; no Roblox executor/runtime is connected in this session.
- Roblox smoke tests (`SettingsSmokeTest.lua`, `FastAttackIsolationTest.lua`, `SettingsUITest.lua`, `AutoStatSmokeTest.lua`, `MiscUITest.lua`, `MiscMovementSmokeTest.lua`): NOT RUN; no Roblox executor/runtime is connected in this session.
- Live server acceptance of Buso/AddPoint, Walk on Water collision, Noclip behavior and UI rendering: NOT RUN.

## Remaining work
1. Execute `SettingsSmokeTest.lua`, `SettingsUITest.lua`, `AutoStatSmokeTest.lua`, `MiscUITest.lua` and `FastAttackIsolationTest.lua` in a Roblox executor.
2. In-game verify all four farm weapon categories, Fast Attack preference gating and Auto Haki activation/retry behavior.
3. Verify Auto Stat's batch allocation and priority order, including Blox Fruit, duplicate rejection and no-points/error states.
4. Execute `MiscMovementSmokeTest.lua`; verify Walk on Water platform positioning/recentering and that Noclip restores each part's original `CanCollide` value after being disabled, respawned or shut down.
5. Verify the Misc sections and Settings section layout in a live client.
