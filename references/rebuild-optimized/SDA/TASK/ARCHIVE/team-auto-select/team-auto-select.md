# Auto Select Team on Server Entry

Status: **PAUSED**

## Goal
Add persistent Misc controls for choosing the preferred faction, automatically selecting it on server entry, and manually switching factions.

## Decisions
- Add a `Preferred Team` dropdown with `Marines` and `Pirates`; default to Marines and persist per Roblox UserId.
- Keep the `Auto Select Team` toggle ON by default and persist it separately.
- Add `Join Marines` and `Join Pirates` buttons for immediate manual team changes.
- Use the Remote Inspector-confirmed calls: `CommF_:InvokeServer("SetTeam2", "Marines")` and `CommF_:InvokeServer("SetTeam2", "Pirates")`.
- Automatic selection runs on script initialization, including destination-server initialization through Auto Load After Server Change, and only requests a team while `LocalPlayer.Team == nil`.
- Manual Join buttons send their selected faction even when the player currently belongs to the other team. They do not change the saved Preferred Team.
- Keep selection in its own tracked controller; disabling the automatic toggle invalidates an in-progress automatic worker.

## Implementation
- [x] Add the `AutoSelectTeamEnabled` preference with default ON and schema-version migration.
- [x] Add the persistent `AutoSelectTeam` preference with Marines as the default.
- [x] Add the standalone `src/TeamSelection.lua` controller and initialize it from `main.lua`.
- [x] Add the Preferred Team dropdown, Auto Select Team toggle and both manual Join buttons to Misc.
- [x] Manual Join actions can switch either faction; the dropdown preference remains independent.
- [x] Add Settings and TeamSelection smoke tests for both factions and manual switching.
- [x] Update README and project knowledge.
- [x] Preserve Auto Load After Server Change's default-ON behavior when the per-user settings file has not been created yet.

## Verification
- Static review: PASS for both exact RemoteFunction arguments, saved preferred faction, default-ON automatic behavior, tracked-worker lifecycle, assigned-team guard for automatic selection, and manual switching independent of the toggle.
- Mocked test source covers automatic Marines/Pirates selection, disabled state, existing-team guard, manual switching to either faction, and immediate application of a changed preference while unassigned.
- Luau compilation and execution in Roblox: NOT RUN (no Roblox executor connected).

## Remaining work
1. Run `tests/Features/SettingsSmokeTest.lua`.
2. Run `tests/Features/TeamSelectionSmokeTest.lua`.
3. Verify in a fresh Blox Fruits server that the selected Preferred Team is applied when unassigned.
4. Verify Join Marines and Join Pirates switch factions immediately and do not change the Preferred Team value.

## Reload consistency
- The old Reload Script resolved a moving branch URL for the bootstrap and independently resolved module URLs. This could produce stale or mixed revisions when an executor/CDN reused cached source.
- Reload now requests the current branch head through the GitHub API, URL-encodes the branch ref, and loads `main.lua` plus all modules from the immutable commit SHA.
- The README bootstrap follows the same one-commit-per-runtime process. The executor console prints the loaded SHA prefix.
- Existing already-running instances still contain their previously compiled reload callback; execute the updated README bootstrap once to replace that callback.
- Roblox executor/network verification remains NOT RUN.
