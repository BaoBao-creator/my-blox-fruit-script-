# Auto Store Fruit

Status: ACTIVE

## Goal
Add one Auto Store Fruit toggle to the existing Fruit tab. Keep inventory read, manual StoreFruit, and LoadFruit operations as reusable helper functions without exposing separate manual controls.

## Verified contracts
- Store: CommF_:InvokeServer("StoreFruit", OriginalName, fruitTool); true means accepted, while the game's Store dialogue interprets a numeric response as storage full and the number as current capacity per fruit.
- Load helper: CommF_:InvokeServer("LoadFruit", storageKey); the user observed a true response and confirmed Spin Fruit appeared in Backpack/Character.
- Inventory: require ReplicatedStorage.ItemReplicationService, ReplicatedStorage.ItemConfig, and ReplicatedStorage.Economy.ItemId. Read KEYS.QUANTITY through ItemReplicationService:GetItems, filter ItemConfig matches of PhysicalMoveset, and resolve StorageKey through ItemId.getDataFromId. The user tested this exact flow and saw 17 fruit types including Spin-Spin (ItemID 1411, Quantity 1).
- CommF_:InvokeServer("getInventoryFruits") returned nil in the user's live test and must not be used.

## Storage capacity
- The base capacity is 1 copy of each fruit. The repeatable `+1 Fruit Storage` product adds one slot for every fruit per purchase and can stack. The Auto Store worker does not buy this product.
- The game’s Store dialogue treats a numeric `StoreFruit` result as the current capacity for each fruit. The worker learns this value on the first full response and skips later copies of that type while stored count is at capacity. Re-enabling the toggle clears the cached capacity and probes the server again, so newly purchased capacity can be detected.

## Implementation
- Keep Zioles Gacha and Auto Random Fruit unchanged.
- Removed manual Store/Load/Refresh buttons and both dropdowns from the visible UI. Added only the `Auto Store Fruit` ON/OFF toggle.
- Auto Store scans Backpack before Character, validates each Tool as a `PhysicalMoveset` using ItemId/ItemConfig, requires the exact `OriginalName`, and sends one store request at a time.
- Exposed `GetStoredFruits`, `GetStoredFruitCounts`, `GetCarriedFruits`, `StoreFruitTool`, and `LoadStoredFruit` via `Context.FruitStorage` for future features; only Auto Store is exposed in the UI.

## Verification
- PASS: user live-tested StoreFruit, LoadFruit, and the ItemReplicationService inventory read.
- PASS (static): only one Auto Store button remains visible; inventory reads filter PhysicalMoveset and resolve StorageKey; StoreFruit treats numeric result as capacity-full, true as success; duplicate counts are compared with the learned per-fruit capacity; manual LoadFruit and inventory helpers remain exposed through Context.FruitStorage.
- NOT RUN: Luau compilation, live Auto Store UI, multi-fruit processing, and server capacity behavior with/without +1 Fruit Storage product.

Loader build: 20261213-auto-store-fruit-67.

## Next step
Test Auto Store in Roblox with one fruit type already at default capacity, a different fruit type with an empty slot, and (if available) a duplicate-capacity product. Confirm it stores eligible fruits, skips full types, and resumes when the toggle is re-enabled.
