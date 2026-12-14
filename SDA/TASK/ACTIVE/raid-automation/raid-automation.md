# Raid tab rebuild

Status: ACTIVE

## Goal
Rebuild the Raid tab from a clean state, one function at a time, only as the user requests. The tab remains available in the UI but currently has no Raid controls or automation.

## Current direction
- Do not restore the previous all-in-one Raid controller.
- Add only the individual Raid function currently requested, with its own UI and verified behavior.
- Keep the existing shared RaidPage export in UI.lua for the future module.
- Treat all old Raid implementation details as historical until they are rechecked against current source/game behavior.

## Legacy archive
The complete previous implementation is preserved under `archive/raid-legacy/`:
- `src/Raid.lua`: previous chip selection/purchase, equip/summon, event detection, island/wave tracking, target filtering, combat orchestration, UI, and cleanup.
- `integrations/main.lua`, `UI.lua`, `FastAttack.lua`, `AutoFarm.lua`, and `Config.lua`: complete pre-extraction snapshots of every shared file that contained Raid integration.
- `README.md`: archive inventory and rebuild guidance.

These files are reference-only and are not loaded by the current script.

## Historical research notes
- Scientist dialogue used `CommF:InvokeServer("RaidsNpc", "Check")` to check access and `CommF:InvokeServer("RaidsNpc", "Select", raidName)` to request a chip. Prior observations reported return value 1 as accepted and 0 as insufficient level; strings were server display/error text. Reconfirm before implementing.
- The previous controller read `ReplicatedStorage.Raids` for normal/advanced types.
- Previous public path observations: Sea 2 `Map.CircleIsland.RaidSummon2.Button.Main.ClickDetector`; Sea 3 `Map["Boat Castle"].RaidSummon2.Button.Main.ClickDetector`. Reconfirm before use.
- Previous state detection listened to `ReplicatedStorage.Remotes.Raids.OnClientEvent` for `StartTimer` / `Finished`, with `PlayerGui.Main.Timer.Visible` as fallback.
- Previous island markers were `Workspace._WorldOrigin.Locations["Island 1".."Island 5"]`.
- The user performed a live single-NPC test with `Humanoid.Health = 0`: after leading the NPC away from its spawn and setting its health to zero, it returned to its spawn rather than remaining at the moved position. Treat this as game-specific evidence that warrants Raid testing; it does not by itself prove Fragment credit. Do not force `SimulationRadius`.
- Shared modules previously available: `EnemyUtils.GetTargets`, `WeaponUtils.Equip`, and server hit requests in `FastAttack.lua`. Recheck current contracts before reuse.

## Reset completed
- Archived the exact old controller and full pre-extraction integration files before modifying the active runtime.
- Removed Raid module loading and the Raid initialization diagnostic card from `main.lua`.
- Removed Raid attack activation/filter hooks from `FastAttack.lua`.
- Removed the Auto Farm Raid pause/resume guard and exported hook from `AutoFarm.lua`.
- Kept `Config.lua`'s `State.StopRaid` call only as compatibility cleanup for an older Raid controller still alive during the first reload; it clears legacy Raid state and is not an active feature.
- Kept the Raid tab and exported page in `UI.lua`, intentionally empty.

## Verification
- PASS (static): old implementation snapshots are present in the archive.
- PASS (static): active loader no longer loads the old Raid module.
- PASS (static): Fast Attack no longer references Raid attack/filter state.
- PASS (static): Auto Farm no longer blocks or exports a Raid pause/resume hook.
- NOT RUN: Luau compiler and live Roblox/executor test of the empty tab and reload transition.

## Next step
Wait for the user's first specific Raid function request. Implement only that function and its corresponding UI, then verify it before proceeding to the next function.

## First requested function: Raid Instant Kill

- User request: use the tested direct NPC-death behavior in Raid so waves can be cleared without manual attacks or hit requests.
- Live observation supplied by user: a single NPC led away from its spawn and assigned `Humanoid.Health = 0` returned to its spawn. This differs from the earlier assumption that this method would only leave a stationary local visual. It is evidence for a game-specific behavior, but not yet proof of Raid Fragment credit.
- Implemented `src/Raid.lua` as the first standalone Raid feature. It adds an Instant Kill toggle (default OFF), listens to `ReplicatedStorage.Remotes.Raids` for `StartTimer` / `Finished`, and falls back to `PlayerGui.Main.Timer.Visible` when the event state is unavailable.
- Target selection uses `Workspace._WorldOrigin.Locations["Island 1".."Island 5"]`. Each living NPC in `Workspace.Enemies` is assigned to its closest Raid marker; only NPCs on the closest active island marker within 1050 studs are processed. Markers farther than 4200 studs from the player are ignored.
- The loop scans every 0.12 seconds and also reacts to `Enemies.ChildAdded`, allowing newly spawned NPCs to be processed continuously. It only writes `Humanoid.Health = 0`; it does not send `RegisterAttack` / `RegisterHit`, equip a weapon, move the player, or change `SimulationRadius`.
- The toggle is session-only and must be enabled by the user. It remains enabled while waiting between Raid sessions and stops immediately when toggled OFF or the loader generation changes.

## Implementation and verification

- PASS (static review): active loader loads `src/Raid.lua`; the previous all-in-one controller remains archived and is not restored.
- PASS (static review): Raid processing is gated on Raid state, current Raid-island marker selection, and the `Workspace.Enemies` collection.
- NOT RUN: Luau compiler or live executor test of the new module.
- NOT RUN: full Raid wave progression, server-side NPC removal, and actual Fragment reward after this automatic loop.
- Next step: user tests the toggle in a real Raid and reports whether the wave count advances and F is awarded. Only then proceed to the next Raid function.

## Public KillAura repository comparison (2026-12-14)
Static source review of public repositories found several implementations with the same local-death pattern; none of the inspected KillAura functions demonstrates a server-authorized instant kill without damage.

Representative sources:
- `BLOXFRUIT-SCRIPT/REDZ-HUB-V2` — `REDZ HUB V2`, `KillAura()` directly sets each nearby enemy's `Humanoid.Health = 0`, changes its root part size/collision, and sets the local player's `SimulationRadius`. The routine does not call a damage remote. Treat as client-side visual/local manipulation, not verified server kill credit.
- `bravo08tpjp/flt-thz-v4` — `redz.lua`, same direct-health-zero pattern; it also iterates `ReplicatedStorage` children. This is not evidence of a separate server kill mechanic.
- `ppcat123/Red` — `Utils/Module.lua`: `Module.KillAura` tags nearby enemies; a `CollectionService:GetInstanceAddedSignal(KILLAURA_TAG)` callback later sets local `Humanoid.Health = 0`, resizes/disables collision on root, and sets `SimulationRadius`. The same large module separately contains normal RegisterAttack/RegisterHit combat code; those are not called by its KillAura callback.
- `arnit-dev/redz-blox-fruits-71b43d8` — `Utils/BloxFruits/Module.luau`, same tag-to-local-health-zero pattern as the Red module.
- `HOSTI1315/Opensurs` — `MainModules.lua`, same tag event and local `Humanoid.Health = 0` pattern.
- `ScXtray/BF` — `Games/BloxFruits.luau`: the section explicitly labelled Kill Aura (credited in comment to newredzv3) sets local `hum.Health = 0` plus physics/collision changes and `SimulationRadius`. A separate feature named Super Clique sends RegisterAttack/RegisterHit requests, which is a distinct attack-based implementation rather than a no-damage kill.
- `BASKATI/bloxfruits-script` — `bloxfruits_ultimate_gui.lua`: its Kill Aura teleports near each enemy and simulates mouse button down/up through VirtualUser; this is automated conventional attacking, not instant-death without attacking.

Conclusion:
- The popular script implementations found under the KillAura label mostly simulate instant death by changing local NPC state. They do not prove that Blox Fruits' server records NPC deaths or awards Raid Fragments.
- The other observed route is automated normal attacks (simulated clicks or RegisterAttack/RegisterHit), which still deals damage and is not the requested no-attack instant kill.
- No verified server-side instant-kill remote or valid no-damage kill mechanic was found. Do not copy local Health=0 / SimulationRadius tricks into the new Raid module.
- Roblox Creator Hub documents Humanoid.Health as Not Replicated. Network ownership can grant clients authority over physics for owned assemblies, but Roblox warns that clients can manipulate physics and servers must validate gameplay-critical events. This does not make local Humanoid.Health writes authoritative.

Verification: static source review only; no scripts executed. Server kill credit / Raid Fragment rewards were NOT RUN.
