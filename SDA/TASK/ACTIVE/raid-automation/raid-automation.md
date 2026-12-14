# Raid tab rebuild

Status: ACTIVE

## Goal
Rebuild Raid automation incrementally. Implement only the function currently requested; do not restore the previous all-in-one Raid controller.

## Current scope: chip preparation
Implemented in active `src/Raid.lua`, loaded from `main.lua` after `FruitFactory(Context)` so the shared `Context.FruitStorage` API is available.

- Raid-type dropdown: reads normal/advanced raid names from `ReplicatedStorage.Raids`; archived fallbacks are Basic: Flame, Ice, Quake, Light, Dark, Spider, Magma, Buddha, Sand; Advanced: Phoenix, Dough.
- Preferred trade-fruit dropdown: populated from `CommF_:InvokeServer("GetFruits")`, sorted by server price. Advanced options require price `>= 1,000,000`.
- Auto Load defaults ON: if the selected fruit is not carried and exists in storage, use shared `LoadFruit` helper. Active Fruit module's quantity-change listener protects intentional load-outs from Auto Store.
- Before purchase, try storing any other carried physical fruit with shared `StoreFruitTool`. Verify that it disappears from Backpack/Character before proceeding.
- If storage is full, stop by default. Allow Maxed Trade defaults OFF. When ON, a different carried fruit that qualifies for the selected Raid may be traded instead; if it is below the Advanced threshold, leave it untouched and proceed with the server's currency option.
- Auto Buy defaults OFF. It checks for an existing chip, waits while a Raid is active, calls `RaidsNpc / Check`, validates Advanced unlocks, then calls `RaidsNpc / Select`. It stops when one Special Microchip appears in Backpack or Character; after an accepted request it waits and does not intentionally retry a second time without confirming the first.
- No eligible carried fruit means the server's currency choice is used: Basic 100,000 Beli; Advanced 1,000 Fragments. The server remains authoritative for payment, cooldown, and the resulting item.
- The module does not force-equip fruit Tools; the reviewed public pattern is `LoadFruit` followed by `RaidsNpc / Select`.
- All current controls are session-only; there is no settings schema change.

## Verified project contracts
- Archived controller: `CommF:InvokeServer("RaidsNpc", "Check")`, then `CommF:InvokeServer("RaidsNpc", "Select", raidName)`; reads `ReplicatedStorage.Raids` lists and checks for a carried Special Microchip.
- Active Fruit module: `Context.FruitStorage.GetCarriedFruits`, `GetStoredFruitCounts`, `StoreFruitTool`, `LoadStoredFruit`, plus `StorageReady` / `StorageError`.
- Public implementation research:
  - REDZ HUB V2 calls `RaidsNpc / Select` when no Special Microchip is found: https://github.com/BLOXFRUIT-SCRIPT/REDZ-HUB-V2/blob/main/REDZ%20HUB%20V2
  - CuttayAnDepZaiHub uses `LoadFruit` before `RaidsNpc / Select`: https://github.com/Iamkhnah/AndepzaiOpenSource/blob/main/CuttayAnDepZaiHub.lua
  - Blox Fruits Wiki references Basic chips at 100k Beli or any physical fruit, Advanced at 1,000 Fragments or a physical fruit worth 1m+, and a one-chip limit. Public dialogue descriptions distinguish fruit trade from currency purchase. Re-check server behavior if its UI changes.
- Basic and Advanced chip currency/fruit prices come from public game references; actual charge and purchase acceptance are server-controlled.

## Explicitly out of scope
- Summon ClickDetector activation.
- AutoRaid toggle and movement through Islands 1–5.
- Default Instant Kill during active Raid waves, target tracking, wave transitions, or Fragment reward detection.
- Restoring old Raid combat hooks to FastAttack/AutoFarm.

## Verification
- PASS (static): loader initializes `FruitFactory(Context)` before `RaidFactory(Context)`.
- PASS (static): current Raid module uses `GetFruits`, `RaidsNpc / Check`, `RaidsNpc / Select`, and the existing FruitStorage helpers.
- PASS (static): no summon ClickDetector, AutoRaid, enemy-kill, or Movement.MoveTo code in the current module.
- PASS (static): block delimiters balance; `SDA/STRUCTURE.json` parses.
- NOT RUN: Luau compiler, live executor, actual StoreFruit/LoadFruit transaction, server payment selection, unlock responses, and confirmation that exactly one chip is produced.
- Next step: live-test the three fruit paths (selected fruit already carried; selected fruit loaded from storage; other carried fruit stored/full-capacity branch) and verify the chip appears once before implementing summon.

## Historical context
- The complete former Raid controller and pre-extraction shared-file snapshots remain under `archive/raid-legacy/`; they are reference-only.
- Intended later design: Instant Kill is default during an active Raid; AutoRaid is a separate opt-in that handles movement through Islands 1–5. Neither is implemented in this stage.
- The user previously reported a single NPC led away from spawn and set to `Humanoid.Health = 0` returned to its spawn. Full Raid-wave handling and Fragment credit remain unverified.
