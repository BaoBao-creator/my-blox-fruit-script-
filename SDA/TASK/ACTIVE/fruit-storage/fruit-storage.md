# Fruit Storage UI

Status: ACTIVE

## Goal
Add manual controls to the existing Fruit tab to store a carried Blox Fruit in the player's storage and load a selected stored fruit back into Backpack, with a live inventory list.

## Verified contracts
- Store: CommF_:InvokeServer("StoreFruit", storageKey, fruitTool); the user observed both true and 1 responses during live tests.
- Load: CommF_:InvokeServer("LoadFruit", storageKey); the user observed a true response and confirmed Spin Fruit appeared in Backpack/Character.
- Inventory: require ReplicatedStorage.ItemReplicationService, ReplicatedStorage.ItemConfig, and ReplicatedStorage.Economy.ItemId. Read KEYS.QUANTITY through ItemReplicationService:GetItems, filter ItemConfig matches of PhysicalMoveset, and resolve StorageKey through ItemId.getDataFromId. The user tested this exact flow and saw 17 fruit types including Spin-Spin (ItemID 1411, Quantity 1).
- CommF_:InvokeServer("getInventoryFruits") returned nil in the user's live test and must not be used.

## Implementation
- Keep Zioles Gacha and Auto Random Fruit unchanged.
- Implemented manual carried-fruit selection for fruit Tools in Character/Backpack (visible fruit-name / Fruit child filter, OriginalName preferred with duplicated storage-key fallback), Store Selected, stored-fruit dropdown with quantity, Refresh, and Load Selected in src/Fruit.lua. Successful and failed Store/Load responses remain visible after the follow-up inventory refresh.
- Do not auto-store or auto-load fruits.
- Refresh both carried and stored lists after each operation.

## Verification
- PASS: user live-tested StoreFruit, LoadFruit, and the ItemReplicationService inventory read.
- PASS (static): Fruit.lua wires separate Store, Load, Refresh, and dropdown controls; store/load use the confirmed remote argument order; inventory reads filter PhysicalMoveset and resolve StorageKey; dropdown option connections are recreated with options and core UI connections are tracked; action status is preserved after refresh.
- NOT RUN: Luau compilation, integrated Fruit tab UI, dynamic option refresh, full fruit-name/tool mapping beyond Spin Fruit, and live multi-item store/load interaction.

Loader build: 20261213-fruit-storage-66.

## Next step
Test the integrated Fruit Storage UI in Roblox with at least two different fruit Tools, one stored fruit selection, and repeated refresh/load cycles. Correct any runtime incompatibility from executor output.
