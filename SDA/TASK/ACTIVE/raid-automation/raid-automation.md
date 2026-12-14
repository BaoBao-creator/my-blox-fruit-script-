# Raid tab rebuild

Status: ACTIVE

## Current scope: Normal Raid chip preparation only

The active `src/Raid.lua` supports automatic purchase preparation for Normal Raid chips. Advanced Raid chips are intentionally excluded from automation and must be purchased manually in-game.

- Normal Raid dropdown reads `ReplicatedStorage.Raids.raids`, filters out every entry in `advancedRaids`, and falls back to Flame, Ice, Quake, Light, Dark, Spider, Magma, Buddha, and Sand.
- A second guard validates the selected raid against the filtered Normal list immediately before any `RaidsNpc / Select` request. An Advanced or unknown raid name is rejected.
- Preferred trade-fruit dropdown is multi-select, populated from `CommF_:InvokeServer("GetFruits", false)` and sorted by server price. Each option toggles independently; Select all, Clear selection, and Done are provided. Every listed physical fruit is eligible for a Normal chip; there is no Advanced 1,000,000-value filter.
- Auto Buy first uses a selected fruit already in Backpack/Character. If none is carried, it tries selected stored fruits in the order the user selected them and loads one at a time. If the server accepts a LoadFruit request but the Tool does not replicate, it stops rather than issuing another load request.
- Auto Load defaults ON: if the selected fruit is not carried and exists in storage, use the shared `LoadStoredFruit` helper. The active Fruit module's quantity-change listener protects intentional load-outs from Auto Store.
- Before purchase, if no selected fruit is already carried, try storing a carried fruit that is not selected with shared `StoreFruitTool`. Verify that it disappears from Backpack/Character before proceeding.
- If storage is full, stop by default. Allow Maxed Trade defaults OFF. When ON, another listed carried fruit can be traded instead.
- Auto Buy defaults OFF. It checks for an existing chip, waits while a Raid is active, calls `RaidsNpc / Check`, then calls `RaidsNpc / Select` for the selected Normal Raid. It stops when one Special Microchip appears in Backpack or Character; after an accepted request it waits and will not intentionally retry without confirming the first.
- Without an eligible carried fruit, the Normal chip purchase uses the 100,000 Beli currency path. The server remains authoritative for payment, cooldown, and the resulting item.
- The module does not force-equip fruit Tools; the purchase flow remains `LoadFruit` followed by `RaidsNpc / Select`.
- All controls are session-only. Fruit selection order is retained for the current session. Auto Load defaults ON; Maxed Trade and Auto Buy default OFF.

## Verified project contracts

- Active Fruit module: `Context.FruitStorage.GetCarriedFruits`, `GetStoredFruitCounts`, `StoreFruitTool`, `LoadStoredFruit`, plus `StorageReady` / `StorageError`.
- Raid NPC access: `CommF:InvokeServer("RaidsNpc", "Check")`, followed by `CommF:InvokeServer("RaidsNpc", "Select", raidName)`.
- The purchase guard permits names from the filtered Normal list only, even if another caller changes the selected value.
- The server still decides whether it accepts the request and which payment is charged.

## Explicitly out of scope

- Automatic purchase of Advanced chips (Phoenix, Dough, or any entry in `advancedRaids`); buy them manually in-game.
- Summon ClickDetector activation.
- AutoRaid toggle and movement through Islands 1–5.
- Default Instant Kill during active Raid waves, target tracking, wave transitions, or Fragment reward detection.
- Restoring old Raid combat hooks to FastAttack/AutoFarm.

## Verification

- PASS (static): active dropdown is populated only from the filtered Normal list.
- PASS (static): purchase function checks membership in the Normal list before calling `RaidsNpc / Select`.
- PASS (static): Advanced unlock checks and Advanced fruit-price threshold logic are removed from the active module.
- PASS (static): Raid fruit catalogue invokes `GetFruits` with the explicit second argument `false`.
- PASS (static): fruit dropdown supports multiple simultaneous selections and remains open while individual rows are toggled.
- PASS (static): Auto Buy prefers selected carried fruit, then tries selected stored fruits one at a time in selection order.
- PASS (static): Normal chip currency status uses 100,000 Beli; no Advanced/Fragment purchasing path remains.
- PASS (static): `SDA/STRUCTURE.json` parses.
- NOT RUN: Luau compiler, live executor, actual StoreFruit/LoadFruit transaction, server payment selection, and confirmation that exactly one Normal chip is produced.

## Historical context

The complete former Raid controller and pre-extraction shared-file snapshots remain in `archive/raid-legacy/`; they are reference-only. The user asked to retain automatic chip purchasing for Normal Raids only; Advanced purchases are manual.
