# My Blox Fruit Script

The current root runtime is intentionally minimal. It has two tabs and one active gameplay feature.

## Launch

Run this in a Roblox executor:

~~~lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/main/main.lua?load=" .. tostring(os.clock())))()
~~~

The loader normally resolves the latest main commit to an immutable SHA, downloads and compiles every required module from that same commit, and only then replaces an existing runtime. If GitHub's API cannot resolve the SHA, it falls back to raw main-branch URLs; during that fallback, files are not guaranteed to come from one immutable snapshot.

## UI

| Tab | Section | Control |
|---|---|---|
| Setting | Farm Setting | Fast Attack toggle |
| Misc | Script | Reload button |
| Misc | Script | Close button |

The root runtime does not load the archived Auto Farm, Bring, Raid, movement, shop, fruit, or stat modules. Its UI framework comes from the preserved references/rebuild-optimized snapshot.

## Fast Attack

- Starts **OFF** on every load and is session-only; it is not written to a settings file.
- OFF means there is no Fast Attack worker, no idle polling loop, and no scheduled attack cycle.
- Turning it ON creates one tracked worker. Turning it OFF cancels that worker and removes its handle from the runtime registry.
- Repeated ON calls do not create duplicates. A worker-generation token prevents an old worker from operating after a rapid OFF → ON transition.
- The controller uses a 40-stud range, a 0.3-second cycle interval, and one selected target per cycle. The server remains authoritative for whether hit requests are accepted.

## Reload and Close

- **Reload** is a local function in `main.lua`, passed directly to `MiscUI`. It fetches the latest `main` source, compiles it, then lets the new entry point preflight modules before replacing the current runtime.
- **Close** is also local to `main.lua`. It calls `State:Shutdown("close")`, which stops Fast Attack, cancels tracked tasks, disconnects registered connections, destroys the UI, and clears runtime references.
- No public script-wide API is created in `getgenv()` or `_G`. The two actions are available only through the Misc buttons and the current runtime's internal context.
- Close is a full shutdown, not a UI hide. Use the Window's minimize control to hide the UI while leaving the script running.

## Verification

Run the Fast Attack worker lifecycle regression test in an executor:

~~~lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/main/tests/Features/FastAttackLifecycleTest.lua?test=" .. tostring(os.clock())))()
~~~

This test verifies worker creation/cancellation and stale-worker isolation without firing game remotes. Live Fast Attack behavior and the Reload/Close UI actions still need verification in a live executor.
