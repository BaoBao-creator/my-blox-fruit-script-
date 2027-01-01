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

## Public lifecycle API

Other executor scripts can control the current runtime through getgenv():

~~~lua
local env = (type(getgenv) == "function" and getgenv()) or _G
local api = assert(env.BloxFruitScriptAPI, "Blox Fruit Script is not loaded")

print(api.GetStatus()) -- Running, Reloading, or Closed
api.Reload()            -- Fetches the latest source from the main branch
api.Close()             -- Stops the runtime and destroys its UI
~~~

The API contains only Reload, Close, and GetStatus. Internal modules receive the lifecycle controller through their shared context; they do not call global functions directly. The small API handle remains available after Close so another script can inspect status or call Reload later.

Reload returns false when a reload is already in progress. Otherwise it resolves the newest main commit, downloads the new entry point, and lets that entry point preflight all modules before shutting down the old runtime. If downloading or compiling fails before replacement, the current runtime is preserved.

Close is a full runtime shutdown, not a UI hide operation. It cancels tracked workers, runs cleanup callbacks, disconnects registered connections, destroys the UI, and clears runtime-owned global references. The window's built-in minimize control remains the way to hide the UI while leaving the script running.

## Verification

Run the Fast Attack worker lifecycle regression test in an executor:

~~~lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/main/tests/Features/FastAttackLifecycleTest.lua?test=" .. tostring(os.clock())))()
~~~

This test verifies worker creation/cancellation and stale-worker isolation without firing game remotes. Live Fast Attack behavior and the Reload/Close UI actions still need verification in a live executor.
