# My Blox Fruit Script

## Purpose
A modular collection of client-side Roblox executor scripts for Blox Fruits:
- \`main.lua\` loads Auto Farm Level, the Sea 2 unlock state machine, Fast Attack, Auto Stat, Shop, Fruit Gacha, and their shared UI/configuration modules.
- \`logger.lua\` is a separate Remote Inspector for client-visible Remote API calls.

## Architecture
- \`main.lua\` loads modules from \`src/\`, builds one shared context (including the executor environment), initializes common services, then starts feature modules.
- \`src/UI.lua\` creates the shared resizable window with Farm, Attack, Misc, Shop, Fruit, and Settings tabs. Each page clips and vertically scrolls its content; the bottom-right grip resizes the window, and minimize becomes a 48×48 rounded BF restore button.
- \`src/EnemyUtils.lua\` maintains a per-name NPC index from `Enemies.ChildAdded` / `ChildRemoved`, captures each model's first stable root position as an immutable `SpawnOrigin` retained in shared runtime state across reloads, and maintains an `EnemySpawns` index from `DescendantAdded` / `DescendantRemoving`. Health/root state remains live.
- `src/QuestData.lua` resolves quest tiers and quest givers from live `ReplicatedStorage.Quests`, `GuideModule.Data.NPCList`, and a DialoguesList fallback. It preserves distinct quest-giver Instances even when NPC names match, then selects the nearest giver across quests tied at the highest eligible level (for example, the Pirate and Marine starter quests). It marks explicit boss tiers and uses the count-one single-objective rule as the researched fallback.
- `src/Movement.lua` owns cancellable `TweenService` CFrame travel and hover. Auto Farm travel uses linear interpolation at 240 studs/s, matching the previous stable movement backend; it does not disable the Humanoid state machine, force `Physics`, or apply travel-wide noclip. This avoids the oscillation and unwanted Running/Swimming transitions reported with the physics controller, while accepting that the game server may correct client-side positions. Source-aware entrance routing and measured Sky routes remain intact. Hover uses the previous rigid `AlignPosition` hold, refreshed on `Heartbeat`.
- `src/Bring.lua` distributes same-name NPCs inside each NPC's spawn-sphere/AttackRange intersection, performs direct PivotTo, verifies position persistence, and applies a Bring-only retry cooldown. Its verification state never changes attack eligibility.
- `src/FastAttack.lua` runs automatically whenever `AutoFarmTargetName` is set, preserves manual standalone attack, and submits up to 10 nearest living in-range targets. It contains no NPC freeze functionality.
- \`src/AutoFarm.lua\` selects the highest eligible regular quest, chooses a dense same-name NPC cluster with travel-distance weighting, accepts/tracks the quest, equips the configured weapon, preserves hover altitude, and hands control to `SeaUnlock.lua` at Level 700+ in Sea 1.
- `src/SeaUnlock.lua` performs the Level 700+ First-to-Second-Sea flow using server `DressrosaQuestProgress` flags, NPC talk events, Key/UseKey, Ice Admiral combat through Fast Attack, the post-boss Detective report, and Experienced Captain / `TravelDressrosa`. It records a resume flag and uses `queue_on_teleport` when the executor exposes it.
- `src/Settings.lua` exposes the farm weapon category, Bring Distance, and Auto Haki toggle; Fast Attack timing/range controls live on the Attack page.
- \`src/Shop.lua\` builds reusable collapsible shop groups; the Haki group sends \`CommF_:InvokeServer("BuyHaki", itemName)\` requests for Geppo, Buso, and Soru.
- \`src/Fruit.lua\` uses the observed \`RF/GachaNetworkRF\` Check/Purchase payloads for Zioles Gacha; Auto Random Fruit waits two hours between automatic attempts and leaves eligibility/payment decisions to the server.
- \`src/AutoHaki.lua\` checks the active character's \`HasBuso\` marker and rate-limits \`CommF_:InvokeServer("Buso")\` activation requests.
- \`src/AutoStat.lua\` handles stat batch sizing, priority selection, and allocation.
- \`logger.lua\` remains standalone. It observes client-visible Remote API calls; it is not a raw packet capture.

## Settings persistence
- Settings version 5 reads versions 1–4; the retired NPC immobilization preference is ignored and omitted from new files. Legacy 300-stud defaults from pre-v4 files migrate to 200.
- The executor must expose both \`readfile\` and \`writefile\`; without them, features continue with in-memory/default settings.
- Fast Attack, Auto Stat, and Auto Farm are session-only and start OFF. Bring ON/OFF and Auto Haki are saved preferences; both default ON when no preference exists.
- When Auto Farm Level is enabled at Level 700+ in Sea 1, it suspends normal quest selection and enters SeaUnlock. It uses server `UsedKey` and `KilledIceBoss` flags as the primary progression state; door appearance is only a fallback. After the Captain transfer, the loader re-enables Auto Farm in Sea 2 when the executor queues/re-runs the loader and preserves `BloxFruitCoreState`.

## Auto Farm behavior and constraints
- Quest selection uses runtime game modules rather than a hardcoded level/coordinate table.
- Boss quests are skipped. Explicit tier flags take precedence; the count-one single-objective rule is a fallback classifier based on the inspected public quest data and must be rechecked if game data changes.
- Bring Distance defaults to 200 studs and is only the radius of each candidate NPC's own spawn-centered 3D sphere. The assigned destination must also be inside the player's current Attack Range sphere. Auto Farm's initial same-name cluster search remains a separate fixed 200-stud radius.
- The 200-stud default spawn sphere reflects the user's observation that NPCs are pulled back at roughly 200 studs or farther from spawn. Bring uses the full configured radius with no hidden spawn margin. Its geometry planner keeps a 2-stud buffer inside Attack Range, solves radial distance within up to nine angular sectors, and preserves a minimum formation radius of half the smaller projected sphere cross-section. The final ground-snapped 3D destination is checked against both full configured radii. Spawn-floor results are cached per NPC; failed spawn-floor lookups retry after 3 seconds. Each pass raycasts the player's floor once and probes at most three destination floors per NPC. Bring processes at most four candidates and attempts up to four direct moves per 0.25-second pass; each destination is verified after 0.65 seconds within 7 studs. Any failed move blocks only another Bring attempt for 1 second and never affects hover/anchor selection.
- Bring remains client-side best effort. Successful `PivotTo` calls do not prove server acceptance; post-move position persistence is the practical verification signal. Each destination is attempted directly and verified after 0.65 seconds. Failures cool down only future Bring attempts for 1 second; anchor/hover selection and attack eligibility are independent.
- The active project must not add a fake Kill Aura that writes enemy \`Humanoid.Health = 0\` locally. Roblox documents \`Humanoid.Health\` as \`Not Replicated\`; such a visual/local death is not proof of a server-credited kill. The current \`FastAttack.lua\` instead sends \`RE/RegisterAttack\` and \`RE/RegisterHit\`, and the active Auto Farm/Bring files do not write enemy health or force \`SimulationRadius\`.
- Auto Farm recalibrates hover height to the newly selected anchor's root Y + 22 studs; while the same anchor remains active, it raises the target if that NPC moves higher. Mob/spawn travel uses linear `TweenService` CFrame interpolation at 240 studs/s, then switches to rigid `AlignPosition` hover. Quest completion and mob-empty waits preserve hover.
- The previous forced hidden \`SimulationRadius\` increase was removed; the client does not have a reliable API to force server ownership of an NPC.
- Movement uses cancellable linear `TweenService` CFrame interpolation at 240 studs/s for Auto Farm travel. It no longer installs `LinearVelocity`, disables the Humanoid state machine, forces `Physics`, or creates a travel-wide noclip session. Server position correction remains possible and must be evaluated in live play. Hover uses a rigid `AlignPosition` hold. Route cost remains source-aware: `distance(current, Source) + distance(Arrival, target)` for physical/action gates, versus `distance(Arrival, target)` for direct Remote shortcuts. Sky 1 -> Sky 2 is a Melee cloud-clearing gate; Sky 2 -> Sky 1 remains a physical portal. Portal transitions retain their landing checks. Live game acceptance, timing, and smoothness remain pending verification.
- QuestUpdate event data is received from the first event argument; the controller metadata argument is also captured for completion context.

## Runtime requirements and verification
- The executor must support \`game:HttpGet\` and \`loadstring\` to load modules.
- Persistence additionally requires \`readfile\` and \`writefile\`.
- Fast Attack, Bring, quest acceptance/progress, tool equip, and movement must be tested in a live game session.
- Static GitHub review does not establish that the current server accepts grouped hit requests, StartQuest responses, local NPC movement, tool category metadata, Zioles Gacha purchases, the `UseKey` interaction, Ice Admiral kill credit, or `TravelDressrosa` transfers. The Remote Inspector's SEND OFF mode suppresses eligible Remote calls; it must be disabled or set to SEND ON during Sea 2 testing.
- No repository-local compiler/test command is currently defined. Record static checks separately from live executor verification.
- Keep module paths and filenames aligned with \`main.lua\`; update this document and \`STRUCTURE.json\` when module responsibilities or paths change.

- Normal Zioles Gacha automation is session-only, requires level 50+, spends Beli, and locally waits two hours between attempts; the server remains authoritative for the actual cooldown and purchase result.
