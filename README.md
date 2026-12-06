# Blox Fruits — Simple Tools

Lightweight Roblox executor scripts with separate loadstrings.

## 1. Fast Attack

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/main/main.lua"))()
```

- Fast Attack starts OFF.
- Perform one normal M1 attack to capture the current session's hit ID.
- Adjust Attack interval (default 0.12 s) and Attack range (default 60 studs).

Source: [main.lua](main.lua)

## 2. Remote Inspector / Logger

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/main/logger.lua"))()
```

- Captures client-side `RemoteEvent:FireServer`, `UnreliableRemoteEvent:FireServer`, and `RemoteFunction:InvokeServer` calls.
- Records `InvokeServer` return values.
- Groups repeated calls by remote path, method, and caller; different argument patterns remain visible within each group.
- Includes search, pause/resume, clear, and copy-all controls.
- Rerunning the logger replaces the UI and reuses its existing hook instead of stacking another hook.

Source: [logger.lua](logger.lua)

## Logger scope

This is a Roblox client-side Remote API inspector, **not** a raw network packet sniffer. It does not expose Roblox's internal transport packets, server-side processing, property/physics replication, HTTP traffic, or unsolicited server-to-client RemoteEvent payloads. A RemoteFunction return is visible because `InvokeServer` returns a value to the client; a RemoteEvent has no corresponding return value.

## Requirements and notes

- Requires executor support for `hookmetamethod`, `getnamecallmethod`, and `newcclosure`; caller labels use `checkcaller` / `getcallingscript` when available.
- The logger observes calls made by client scripts and the executor that pass through Roblox's remote API methods. It cannot prove that the server accepted or acted on a request.
- Server-side validation and actual game behavior remain controlled by Blox Fruits.
- Use at your own risk and follow Roblox and game rules.
