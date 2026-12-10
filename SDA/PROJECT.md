# My Blox Fruit Script

## Purpose
A modular collection of client-side Roblox executor scripts for Blox Fruits:
- \`main.lua\` loads Auto Farm Level, Fast Attack, Auto Stat, Shop, Fruit Gacha, and their shared UI/configuration modules.
- \`logger.lua\` is a separate Remote Inspector for client-visible Remote API calls.

## Architecture
- \`main.lua\` loads modules from \`src/\`, builds one shared context, initializes common services, then starts feature modules.
- \`src/Config.lua\` initializes shared configuration/runtime state, migrates settings versions 1 and 2 to version 3, persists user settings, advances the generation counter, preserves NPC-freeze restoration data, and manages UI connection cleanup.
- \`src/UI.lua\` creates the shared resizable window with Farm, Attack, Misc, Shop, Fruit, and Settings tabs. Each page clips and vertically scrolls its content; the bottom-right grip resizes the window, and minimize becomes a 48×48 rounded BF restore button.
- \`src/EnemyUtils.lua\` maintains a per-name NPC index from `Enemies.ChildAdded` / `ChildRemoved`, captures each model's first stable root position as an immutable `SpawnOrigin` retained in shared runtime state across reloads, and maintains an `EnemySpawns` index from `DescendantAdded` / `DescendantRemoving`. Health/root state remains live.
- `src/QuestData.lua` resolves quest tiers and quest givers from live `ReplicatedStorage.Quests`, `GuideModule.Data.NPCList`, and a DialoguesList fallback. It preserves distinct quest-giver Instances even when NPC names match, then selects the nearest giver across quests tied at the highest eligible level (for example, the Pirate and Marine starter quests). It marks explicit boss tiers and uses the count-one single-objective rule as the researched fallback.
- `src/Movement.lua` owns cancellable full-3D physics travel and hover. Travel uses mass-scaled `LinearVelocity` updated in `PreSimulation`, with a 160-stud/s Auto Farm cap, softer acceleration/braking, and `PostSimulation` backwards-correction detection. Travel-only noclip disables character-part `CanCollide` and restores each captured value on every exit path; `CanTouch` remains enabled for portal triggers. Vector3 targets preserve facing, explicit CFrame targets use soft `AlignOrientation`, and hover uses non-rigid `AlignPosition`. The measured source-aware Sky routes are unchanged.
- `src/Bring.lua` leaves the anchor as an attack target and distributes up to nine same-name NPCs across angular sectors in the geometric intersection of each NPC's own spawn sphere and the player's current Attack Range sphere. It solves the nearest feasible radial point per sector (with minimum spacing to avoid stacking), caches each model's spawn-origin floor in a weak-key cache, and caps destination-floor probes at three per NPC. After ground snapping it rechecks the exact full 3D destination against both sphere radii; water, cross-floor checks, four moves per 0.4-second pass, step limits, and server-correction verification/cooldowns remain.
- `src/FastAttack.lua` sends one grouped hit request for up to 10 targets inside the player's configured attack sphere, preserves an independent manual toggle, exposes Auto Farm control APIs, and provides reversible local LOCK. Its sliders are limited to 0.12–0.14 seconds (default 0.12) and 55–60 studs (default 60); values above the known-good defaults are not exposed.
- \`src/AutoFarm.lua\` selects the highest eligible regular quest, chooses a dense same-name NPC cluster with travel-distance weighting, accepts/tracks the quest, equips the configured weapon, and preserves hover altitude through target death, quest completion, and spawn waits.
- `src/Settings.lua` exposes the farm weapon category, Bring Distance, and Auto Haki toggle; Fast Attack timing/range controls live on the Attack page.
- \`src/Shop.lua\` builds reusable collapsible shop groups; the Haki group sends \`CommF_:InvokeServer("BuyHaki", itemName)\` requests for Geppo, Buso, and Soru.
- \`src/Fruit.lua\` uses the observed \`RF/GachaNetworkRF\` Check/Purchase payloads for Zioles Gacha; Auto Random Fruit waits two hours between automatic attempts and leaves eligibility/payment decisions to the server.
- \`src/AutoHaki.lua\` checks the active character's \`HasBuso\` marker and rate-limits \`CommF_:InvokeServer("Buso")\` activation requests.
- \`src/AutoStat.lua\` handles stat batch sizing, priority selection, and allocation.
- \`logger.lua\` remains standalone. It observes client-visible Remote API calls; it is not a raw packet capture.

## Settings persistence
- \`MyBloxFruitScript_Settings.json\` stores AttackSpeed, AttackRange, FreezeTargets, AutoStatAmount, AutoStatPriority, FarmWeapon, FarmBringDistance, AutoHakiEnabled, and AutoFarmBringEnabled.
- Settings version 4 reads versions 1, 2, and 3; Walk on Water defaults OFF when no saved preference exists. A legacy 300-stud default migrates to 200 while other custom distances remain unchanged; Bring defaults ON when no saved preference exists.
- The executor must expose both \`readfile\` and \`writefile\`; without them, features continue with in-memory/default settings.
- Fast Attack, Auto Stat, and Auto Farm are session-only and start OFF. Bring ON/OFF and Auto Haki are saved preferences; both default ON when no preference exists.
- The user's LOCK preference persists. Auto Farm's LOCK is a temporary override and must not mutate \`Config.FreezeTargets\`.
- Manual Fast Attack state and Auto Farm's temporary attack state are independent. Auto Farm filters hits to the active quest mob only.

## Auto Farm behavior and constraints
- Quest selection uses runtime game modules rather than a hardcoded level/coordinate table.
- Boss quests are skipped. Explicit tier flags take precedence; the count-one single-objective rule is a fallback classifier based on the inspected public quest data and must be rechecked if game data changes.
- Bring Distance defaults to 200 studs and is only the radius of each candidate NPC's own spawn-centered 3D sphere. The assigned destination must also be inside the player's current Attack Range sphere. Auto Farm's initial same-name cluster search remains a separate fixed 200-stud radius.
- The 200-stud default spawn sphere reflects the user's observation that NPCs are pulled back at roughly 200 studs or farther from spawn. Bring uses the full configured radius with no hidden spawn margin. Its geometry planner keeps a 2-stud buffer inside Attack Range, solves radial distance within up to nine angular sectors, and preserves a minimum formation radius of half the smaller projected sphere cross-section. The final ground-snapped 3D destination is checked against both full configured radii. Spawn-floor results are cached per NPC; failed spawn-floor lookups retry after 3 seconds. Each pass raycasts the player's floor once and probes at most three destination floors per NPC, rather than raycasting 24 fixed slots. Bring processes at most four candidates and moves at most four NPCs per 0.4-second pass, caps each step at 55 studs horizontally / 8 vertically, verifies after 0.4 seconds, and pauses server-corrected targets for 8 seconds.
- Bring remains client-side best effort. Position checks and successful \`PivotTo\` calls are only client-visible evidence, not proof of server acceptance or reward registration.
- The active project must not add a fake Kill Aura that writes enemy \`Humanoid.Health = 0\` locally. Roblox documents \`Humanoid.Health\` as \`Not Replicated\`; such a visual/local death is not proof of a server-credited kill. The current \`FastAttack.lua\` instead sends \`RE/RegisterAttack\` and \`RE/RegisterHit\`, and the active Auto Farm/Bring files do not write enemy health or force \`SimulationRadius\`.
- Auto Farm recalibrates hover height to the newly selected anchor's root Y + 22 studs; while the same anchor remains active, it raises the target if that NPC moves higher. Mob/spawn travel uses the physics movement controller at 160 studs/s with travel-only noclip and switches to soft `AlignPosition` hover before returning to the farm loop. Quest completion and mob-empty waits preserve hover.
- The previous forced hidden \`SimulationRadius\` increase was removed; the client does not have a reliable API to force server ownership of an NPC.
- Movement uses cancellable `LinearVelocity` travel updated in `PreSimulation`, with mass-scaled force, acceleration-limited velocity, distance-based braking, and `PostSimulation` backwards-correction detection. It never writes HRP CFrame; Vector3 targets preserve facing and explicit CFrame targets use a soft `AlignOrientation`. Hover uses a non-rigid, mass-scaled `AlignPosition` updated in `PreSimulation`; the controller no longer overwrites vertical velocity every frame. Route cost remains source-aware: `distance(current, Source) + distance(Arrival, target)` for physical/action gates, versus `distance(Arrival, target)` for direct Remote shortcuts. Sky 1 -> Sky 2 is a Melee cloud-clearing gate; Sky 2 -> Sky 1 remains a physical portal. Other direct Remote candidates remain configured. Remote and portal transitions validate actual root displacement and landing position; failed routes or backwards corrections stop travel rather than repeatedly fighting the correction. Live game acceptance, timing, and smoothness remain pending verification.
- QuestUpdate event data is received from the first event argument; the controller metadata argument is also captured for completion context.

## Runtime requirements and verification
- The executor must support \`game:HttpGet\` and \`loadstring\` to load modules.
- Persistence additionally requires \`readfile\` and \`writefile\`.
- Fast Attack, LOCK, Bring, quest acceptance/progress, tool equip, and movement must be tested in a live game session.
- Static GitHub review does not establish that the current server accepts grouped hit requests, StartQuest responses, local NPC movement, tool category metadata, or Zioles Gacha purchases.
- No repository-local compiler/test command is currently defined. Record static checks separately from live executor verification.
- Keep module paths and filenames aligned with \`main.lua\`; update this document and \`STRUCTURE.json\` when module responsibilities or paths change.

- Normal Zioles Gacha automation is session-only, requires level 50+, spends Beli, and locally waits two hours between attempts; the server remains authoritative for the actual cooldown and purchase result.
