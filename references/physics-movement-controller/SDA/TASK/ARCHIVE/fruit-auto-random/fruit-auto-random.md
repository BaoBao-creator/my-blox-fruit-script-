# Fruit Gacha automation

Status: COMPLETED

## Goal
Add a dedicated Fruit tab and a cooldown-aware Auto Random Fruit feature using the current Zioles Gacha RemoteFunction contract.

## Scope and decisions
- Add a sixth Fruit tab/page while preserving the existing Farm, Attack, Misc, Shop, and Settings tabs.
- Use only the observed `ReplicatedStorage.Modules.Net["RF/GachaNetworkRF"]` RemoteFunction.
- Check payload: `{BoxName = "ZiolesGacha", Context = "Check", SpokeNPC = "Blox Fruit Gacha"}`.
- Purchase payload: `{BoxName = "ZiolesGacha", Context = "Purchase"}`.
- Provide a one-shot button and an Auto Random toggle. The normal Zioles roll requires level 50+, costs Beli, and has a two-hour server cooldown. Auto mode makes one attempt, then waits two hours before the next attempt; a transport failure retries after one minute. The server remains authoritative.
- Keep auto mode session-only. Do not infer a successful fruit grant from a successful client-side InvokeServer call.

## Implementation and verification
- Pending implementation on `feature/physics-movement-controller`.
- Live RemoteFunction result shape is not established by the supplied inspector output; show the returned value and avoid claiming the roll succeeded.
- Luau compilation and live executor tests remain outstanding.

## Completion — 2026-12-10

- User confirmed the Random Fruit feature works in a live Blox Fruits session.
- The Fruit tab, manual roll, Auto Random toggle, observed GachaNetworkRF payloads, cooldown guard, and loader wiring are implemented.
- The implementation remains on the active PR branch; the module is unchanged in this movement follow-up.
