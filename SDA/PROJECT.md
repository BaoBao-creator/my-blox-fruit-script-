# My Blox Fruit Script

## Purpose
A modular collection of client-side Roblox executor scripts for Blox Fruits:
- \`main.lua\` loads Auto Farm Level, Fast Attack, Auto Stat, Shop, and their shared UI/configuration modules.
- \`logger.lua\` is a separate Remote Inspector for client-visible Remote API calls.

## Architecture
- \`main.lua\` loads modules from \`src/\`, builds one shared context, initializes common services, then starts feature modules.
- \`src/Config.lua\` initializes shared configuration/runtime state, migrates settings versions 1 and 2 to version 3, persists user settings, advances the generation counter, preserves NPC-freeze restoration data, and manages UI connection cleanup.
- \`src/UI.lua\` creates the shared resizable window with Farm, Attack, Misc, Shop, and Settings tabs. Each page clips and vertically scrolls its content; the bottom-right grip resizes the window, and minimize becomes a 48×48 rounded BF restore button.
- \`src/EnemyUtils.lua\` returns living NPC records, supports exact mob-name filters, and resolves all matching dynamic spawn markers.
- \`src/QuestData.lua\` resolves quest tiers and quest givers from live \`ReplicatedStorage.Quests\`, \`GuideModule.Data.NPCList\`, and a DialoguesList fallback. It marks explicit boss tiers and uses the count-one single-objective rule as the researched fallback.
- `src/Movement.lua` handles cancellable full-3D travel at the 180-stud/s Auto Farm speed, persistent rigid AlignPosition hover, and shortest-cost route selection across direct Tween and configured Sea entrances. Source-aware routes include travel to the measured source plus the remaining distance from the expected landing to the destination. Sea 1 Skylands -> Upper Skylands approaches the measured source (-4207.001, 1092.881, -372.310) before the user-tested `requestEntrance` call; the cloud barrier must already be cleared. The reverse Upper Skylands -> Skylands route approaches the measured physical portal source (-6023.423, 5469.574, 2214.820), waits for the game-triggered transition, and validates the stable landing (-4166.610, 1092.881, -347.162); no reverse Remote argument is assumed. Sea 1 also retains Whirlpool and Underwater City; Sea 2: Dock, Cafe, Ice Castle approach, Cursed Ship; Sea 3: Mansion, Castle on the Sea, Hydra Island. Underwater City/Whirlpool and both Sky endpoints are user-measured; other landing points remain provisional community coordinates. Remote and physical-portal routes validate the actual root position and fall back to direct Tween on failure. Unknown places do not call entrance remotes. Heartbeat continuously reapplies the hover target and damps vertical fall velocity, and mob/spawn travel restores hover synchronously when its tween completes.
- \`src/Bring.lua\` fills a stable pack of up to nine non-anchor NPCs around one anchor (10 total, matching Fast Attack), prioritizes nearby candidates, raycasts each NPC's source floor and destination slot, rejects water/missing ground, source roots below the surface, and floors more than 12 studs from anchor elevation, moves at most four per pass (55 studs horizontal / 8 vertical), verifies movement, and keeps formation slots until a target dies or leaves the acquisition radius.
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
- Movement uses a cancellable linear TweenService CFrame tween and a rigid, high-response AlignPosition hover maintained on Heartbeat. Source-aware routes compare `distance(current, Source) + distance(Arrival, target)` against direct Tween. Skylands -> Upper Skylands approaches the measured Sky 1 source before calling the known requestEntrance argument; the cloud barrier remains a server-side prerequisite. Upper Skylands -> Skylands approaches the measured portal trigger and waits for the game-triggered teleport, then checks the measured stable arrival; no reverse entrance Remote is called. Legacy routes without a measured source retain their previous shortest-remaining-distance selection. Remote and physical portal transitions validate actual root displacement and landing position and fall back to direct Tween on timeout/rejection. The user's Whirlpool, Underwater City, and Sky source/arrival coordinates are measured; other route endpoints remain provisional. Unknown places do not call entrance remotes. Server acceptance, collision behavior, smoothness, and replication still require live testing.
- QuestUpdate event data is received from the first event argument; the controller metadata argument is also captured for completion context.

## Runtime requirements and verification
- The executor must support \`game:HttpGet\` and \`loadstring\` to load modules.
- Persistence additionally requires \`readfile\` and \`writefile\`.
- Fast Attack, LOCK, Bring, quest acceptance/progress, tool equip, and movement must be tested in a live game session.
- Static GitHub review does not establish that the current server accepts grouped hit requests, StartQuest responses, local NPC movement, or tool category metadata.
- No repository-local compiler/test command is currently defined. Record static checks separately from live executor verification.
- Keep module paths and filenames aligned with \`main.lua\`; update this document and \`STRUCTURE.json\` when module responsibilities or paths change.
