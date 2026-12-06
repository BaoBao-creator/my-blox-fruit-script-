# Blox Fruits — Simple Fast Attack

A lightweight Roblox executor script with a compact control panel.

## Loadstring

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/BaoBao-creator/my-blox-fruit-script-/main/main.lua"))()
```

## Usage

1. Execute the loadstring while in Blox Fruits.
2. Perform one normal M1 attack so the script can capture the game's hit ID.
3. Turn **Fast Attack** on in the UI.
4. Adjust **Attack interval** and **Attack range** with the sliders.

Default values: interval **0.12 s**, range **60 studs**. Fast Attack starts **OFF**.

## Notes

- Requires executor support for `hookmetamethod`, `getnamecallmethod`, `checkcaller`, and `newcclosure`.
- The script automates client-side M1 remote calls; server-side acceptance and actual attack rate remain controlled by the game.
- Use at your own risk and follow Roblox and game rules.
