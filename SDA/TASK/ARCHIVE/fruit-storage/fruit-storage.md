# Auto Store Fruit

Status: PAUSED

## Goal
Keep one Auto Store Fruit toggle. Automatically store newly acquired physical fruit, while leaving a fruit alone when the player intentionally loads it out of storage.

## Verified contracts
- Store: `CommF_:InvokeServer("StoreFruit", OriginalName, fruitTool)`; true means accepted, while the game's Store dialogue interprets a numeric response as storage full and the number as current capacity per fruit.
- Load helper: `CommF_:InvokeServer("LoadFruit", storageKey)`; the user observed a true response and confirmed Spin Fruit appeared in Backpack/Character.
- Inventory: read `KEYS.QUANTITY` through `ItemReplicationService:GetItems`, filter `PhysicalMoveset`, and resolve `StorageKey` through `ItemId.getDataFromId`. The user tested this flow and saw 17 fruit types including Spin-Spin (ItemID 1411, Quantity 1).
- Quantity replication: the decompiled current client service exposes `ConnectOnKeyChanged(KEYS.QUANTITY, callback)`; callback arguments are ItemId, NetworkedUID, new value, previous value, and a local flag.
- The quantity listener returns a cleanup function rather than an RBXScriptConnection; it is wrapped in a `Disconnect()` adapter so the loader's reload cleanup can unsubscribe it.
- The game inventory controller handles a fruit load with `CommF_:InvokeServer("LoadFruit", storageKey)`.

## Storage capacity
- Base capacity is one copy of each fruit. The repeatable `+1 Fruit Storage` product adds one slot for every fruit per purchase and can stack. Auto Store never buys it.
- A numeric `StoreFruit` result is the current capacity for each fruit. The worker learns that limit from a full response and skips copies at capacity.
- When quantity decreases, the worker refreshes its local count from the replicated inventory. This clears the stale-full state after a fruit is loaded out.

## Implementation
- Keep Zioles Gacha and Auto Random Fruit unchanged.
- Only the `Auto Store Fruit` ON/OFF toggle is exposed; inventory/store/load helpers remain in `Context.FruitStorage`.
- `Backpack.ChildAdded` and `Character.ChildAdded` observe new Tools. A short grace period lets the matching inventory quantity event arrive before the Tool is considered for storage.
- A decrease in a stored fruit's `KEYS.QUANTITY`, followed by a matching new physical fruit Tool, marks that Tool as intentionally loaded and prevents automatic re-storage while it remains the same Tool instance.
- Quantity-change events also refresh the local stored count. A 5-second carried-fruit scan remains as a fallback if an instance-added event or replication event is missed.
- Store requests remain serialized. Numeric responses mean capacity full; only `true` means stored.

## Verification
- PASS: user live-tested StoreFruit, LoadFruit, and the ItemReplicationService inventory read.
- PASS (static): source now registers Backpack/Character ChildAdded listeners, a Quantity key listener, load-out protection, stale-count refresh, and a 5-second fallback.
- NOT RUN: Luau compilation; live test of event order during LoadFruit, new-fruit pickup, and Auto Store processing. Static inspection cannot guarantee the quantity/tool replication events arrive within the grace window.

Loader build: 20261213-auto-store-fruit-68.

## Handoff
The event-driven implementation is committed in build 68. Static review passes, including quantity-change subscription cleanup for reload. Live test still pending: load one stored fruit and confirm it remains carried; receive a different new physical fruit and confirm Auto Store stores it. Resume this task after Raid work if live verification is needed.