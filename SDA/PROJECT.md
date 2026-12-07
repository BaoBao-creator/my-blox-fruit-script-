# My Blox Fruit Script

## Purpose
A modular collection of client-side Roblox executor scripts for Blox Fruits:
- `main.lua` loads Auto Farm Level, Fast Attack, Auto Stat, and their shared UI/configuration modules.
- `logger.lua` is a separate Remote Inspector for client-visible Remote API calls.

## Architecture
- `main.lua` loads modules from `src/`, builds one shared context, initializes common services, then starts feature modules.
- `src/Config.lua` initializes shared configuration/runtime state, migrates settings version 1 to version 2, persists user settings, advances the generation counter, preserves NPC-freeze restoration data, and manages UI connection cleanup.
- `src/UI.lua` creates the shared window with Farm, Attack, Stats, and Settings tabs.
- `src/EnemyUtils.lua` returns living NPC records, supports exact mob-name filters, and resolves all matching dynamic spawn markers.
- `src/QuestData.lua` resolves quest tiers and quest givers from live `ReplicatedStorage.Quests`, `GuideModule.Data.NPCList`, and a DialoguesList fallback. It marks explicit boss tiers and uses the count-one single-objective rule as the researched fallback.
- `src/Movement.lua` handles cancellable character tweens and an AlignPosition hover hold.
- `src/Bring.lua` performs paced client-side NPC grouping, delays movement of newly detected NPCs, checks whether attempted movement persists, and temporarily skips targets that appear to be corrected back.
- `src/FastAttack.lua` sends one grouped hit request for up to 10 targets, preserves an independent manual toggle, exposes Auto Farm control APIs, and provides reversible local LOCK.
- `src/AutoFarm.lua` selects the highest eligible regular quest, accepts/tracks it, equips the configured weapon category, approaches the target, and restricts farm-controlled attack/LOCK to the exact quest mob.
- `src/Settings.lua` exposes the farm weapon category, Bring Distance, and Auto Haki toggle.
- `src/AutoHaki.lua` checks the active character's `HasBuso` marker and rate-limits `CommF_:InvokeServer("Buso")` activation requests.
- `src/AutoStat.lua` handles stat batch sizing, priority selection, and allocation.
- `logger.lua` remains standalone. It observes client-visible Remote API calls; it is not a raw packet capture.

## Settings persistence
- `MyBloxFruitScript_Settings.json` stores AttackSpeed, AttackRange, FreezeTargets, AutoStatAmount, AutoStatPriority, FarmWeapon, FarmBringDistance, and AutoHakiEnabled.
- Settings version 2 reads version 1 files and preserves their existing values; new fields default to Melee, 300 studs, and Auto Haki ON.
- The executor must expose both `readfile` and `writefile`; without them, features continue with in-memory/default settings.
- Fast Attack, Auto Stat, Auto Farm, and Bring toggles are session-only and start OFF. Auto Haki is a saved preference and defaults ON.
- The user's LOCK preference persists. Auto Farm's LOCK is a temporary override and must not mutate `Config.FreezeTargets`.
- Manual Fast Attack state and Auto Farm's temporary attack state are independent. Auto Farm filters hits to the active quest mob only.

## Auto Farm behavior and constraints
- Quest selection uses runtime game modules rather than a hardcoded level/coordinate table.
- Boss quests are skipped. Explicit tier flags take precedence; the count-one single-objective rule is a fallback based on the inspected public quest data and must be rechecked if game data changes.
- Bring Distance defaults to 300 studs and is the maximum scan distance from the selected anchor, not a single-move distance.
- Bring moves at most four NPCs per 0.5-second pass, caps each individual movement step at 70 studs, waits 0.6 seconds after first detecting a new NPC, and checks progress after an attempted move. A target that does not appear to move toward the anchor is skipped for four seconds before another attempt.
- Bring remains client-side best effort. The position check is not proof of server acceptance or reward registration; server-owned NPC physics or game-side validation may still override local movement.
- The previous forced hidden `SimulationRadius` increase was removed; the client does not have a reliable API to force server ownership of an NPC.
- Movement uses a direct linear TweenService CFrame tween and AlignPosition hover. Smoothness, collision behavior, and replication require live testing.
- QuestUpdate event data is received from the first event argument; the controller metadata argument is also captured for completion context.

## Runtime requirements and verification
- The executor must support `game:HttpGet` and `loadstring` to load modules.
- Persistence additionally requires `readfile` and `writefile`.
- Fast Attack, LOCK, Bring, quest acceptance/progress, tool equip, and movement must be tested in a live game session.
- Static GitHub review does not establish that the current server accepts grouped hit requests, StartQuest responses, local NPC movement, or tool category metadata.
- No repository-local compiler/test command is currently defined. Record static checks separately from live executor verification.
- Keep module paths and filenames aligned with `main.lua`; update this document and `STRUCTURE.json` when module responsibilities or paths change.
