# My Blox Fruit Script

## Purpose
A modular collection of client-side Roblox executor scripts for Blox Fruits:
- \`main.lua\` loads Auto Farm Level, Fast Attack, Auto Stat, Shop, and their shared UI/configuration modules.
- \`logger.lua\` is a separate Remote Inspector for client-visible Remote API calls.

## Architecture
- \`main.lua\` loads modules from \`src/\`, builds one shared context, initializes common services, then starts feature modules.
- \`src/Config.lua\` initializes shared configuration/runtime state, migrates settings versions 1 and 2 to version 3, persists user settings, advances the generation counter, preserves NPC-freeze restoration data, and manages UI connection cleanup.
- \`src/UI.lua\` creates the shared resizable window with Farm, Attack, Misc, Shop, and Settings tabs. Each page clips and vertically scrolls its content; the bottom-right grip resizes the window, and minimize becomes a 48×48 rounded BF restore button.
- \`src/EnemyUtils.lua\` maintains a per-name NPC index from `Enemies.ChildAdded` / `ChildRemoved`, exposes living/name-filtered lookups, and maintains an `EnemySpawns` index from `DescendantAdded` / `DescendantRemoving`. NPC health/root state and spawn positions are read live; NPC model names are assumed stable during each spawn.
- `src/QuestData.lua` resolves quest tiers and quest givers from live `ReplicatedStorage.Quests`, `GuideModule.Data.NPCList`, and a DialoguesList fallback. It preserves distinct quest-giver Instances even when NPC names match, then selects the nearest giver across quests tied at the highest eligible level (for example, the Pirate and Marine starter quests). It marks explicit boss tiers and uses the count-one single-objective rule as the researched fallback.
- `src/Movement.lua` handles cancellable full-3D travel, persistent rigid AlignPosition hover, and source-aware shortest-route selection. Physical/action gates use `distance(current, Source) + distance(Arrival, target)`; remote-only shortcuts use `distance(Arrival, target)`. Sky 1 -> Sky 2 approaches the measured lower-Sky portal, equips Melee, sends simulated left mouse clicks through executor/VirtualInput APIs to clear the clouds, and waits for the measured Upper-Sky transition. Sky 2 -> Sky 1 approaches the measured physical portal and waits for the game-triggered transition. Other direct Remote shortcuts remain remote-only candidates. `src/WeaponUtils.lua` centralizes tool category detection/equipment and simulated left mouse input. Remote/portal arrivals validate actual root position; failures fall back to direct Tween. Unknown places do not call entrance remotes.
- \`src/Bring.lua\` fills a stable pack of up to nine non-anchor NPCs around one anchor (10 total, matching Fast Attack), obtains same-name candidates from the shared NPC index, prioritizes nearby candidates, raycasts each NPC's source floor and destination slot, rejects water/missing ground, source roots below the surface, and floors more than 12 studs from anchor elevation, moves at most four per pass (55 studs horizontal / 8 vertical), verifies movement, and keeps formation slots until a target dies or leaves the acquisition radius.
- \`src/FastAttack.lua\` sends one grouped hit request for up to 10 targets, preserves an independent manual toggle, exposes Auto Farm control APIs, and provides reversible local LOCK.
- \`src/AutoFarm.lua\` selects the highest eligible regular quest, chooses a dense same-name NPC cluster with travel-distance weighting, accepts/tracks the quest, equips the configured weapon, and preserves hover altitude through target death, quest completion, and spawn waits.
- \`src/Settings.lua\` exposes the farm weapon category, Bring Distance, and Auto Haki toggle.
- \`src/Shop.lua\` builds reusable collapsible shop groups; the Haki group sends \`CommF_:InvokeServer("BuyHaki", itemName)\` requests for Geppo, Buso, and Soru.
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
- Bring Distance defaults to 200 studs and is the maximum scan distance from the selected anchor, not a single-move distance.
- Bring uses a 200-stud default acquisition radius, one anchor plus up to nine stable NPC slots, at most four moves per 0.4-second pass, 55-stud horizontal / 8-stud vertical step limits, and a 12-stud floor-height tolerance. Raycast ignores NPC/player models, detects Terrain water, and refuses slots without a supporting collidable surface. Newly detected NPCs receive a 0.4-second grace period; each attempted move is checked after 0.4 seconds, with a 2.5-second retry cooldown when the server appears to correct it.
- Bring remains client-side best effort. Position checks and successful \`PivotTo\` calls are only client-visible evidence, not proof of server acceptance or reward registration.
- The active project must not add a fake Kill Aura that writes enemy \`Humanoid.Health = 0\` locally. Roblox documents \`Humanoid.Health\` as \`Not Replicated\`; such a visual/local death is not proof of a server-credited kill. The current \`FastAttack.lua\` instead sends \`RE/RegisterAttack\` and \`RE/RegisterHit\`, and the active Auto Farm/Bring files do not write enemy health or force \`SimulationRadius\`.
- Auto Farm recalibrates hover height to the newly selected anchor's root Y + 22 studs; while the same anchor remains active, it raises the target if that NPC moves higher. Mob/spawn tweens run at 180 studs/s and reapply \`AlignPosition\` before returning control to the farm loop, removing the post-tween gravity gap. Quest completion and mob-empty waits preserve hover; downward velocity is damped while holding.
- The previous forced hidden \`SimulationRadius\` increase was removed; the client does not have a reliable API to force server ownership of an NPC.
- Movement uses a cancellable linear TweenService CFrame tween and a rigid high-response AlignPosition hover maintained on Heartbeat. Route cost is source-aware: `distance(current, Source) + distance(Arrival, target)` for physical/action gates, versus `distance(Arrival, target)` for direct Remote shortcuts. Sky 1 -> Sky 2 is a Melee cloud-clearing gate: approach the measured Source, equip a Melee Tool, repeat native Tool activation like normal M1, and wait for actual teleport to the measured Arrival. Sky 2 -> Sky 1 is a physical portal: approach the measured Source and wait for actual teleport; no reverse Remote is assumed. `WeaponUtils.lua` shares tool categorization/equipment/activation between Auto Farm and the portal action. Other direct Remote candidates remain configured. Remote and portal transitions validate actual root displacement and landing position; failure/timeout falls back to direct Tween. Live game acceptance and timing remain pending verification.
- QuestUpdate event data is received from the first event argument; the controller metadata argument is also captured for completion context.

## Runtime requirements and verification
- The executor must support \`game:HttpGet\` and \`loadstring\` to load modules.
- Persistence additionally requires \`readfile\` and \`writefile\`.
- Fast Attack, LOCK, Bring, quest acceptance/progress, tool equip, and movement must be tested in a live game session.
- Static GitHub review does not establish that the current server accepts grouped hit requests, StartQuest responses, local NPC movement, or tool category metadata.
- No repository-local compiler/test command is currently defined. Record static checks separately from live executor verification.
- Keep module paths and filenames aligned with \`main.lua\`; update this document and \`STRUCTURE.json\` when module responsibilities or paths change.
