# Quantum Treadmill and tier skips (ASK-56)

Base: freshly fetched origin/main `92a4b482032d47ecc9f21041c04ea03610a1e401` (PR #21 merged).
`git fetch origin main` succeeded 2026-12-26 UTC. No stacking required.

## Activation — owner action required

All four new Config.Products entries ship Enabled=false, Id=nil; RulesVerified remains 0.
No unrelated offer was enabled. TargetPrice is setup metadata, never a displayed price.
Create/verify these items for the intended experience in Creator Dashboard:

| Key | Type | Default Robux price |
| --- | --- | ---: |
| quantum | Permanent game pass | 1499 |
| tier_1 | Repeatable Developer Product | 149 |
| tier_3 | Repeatable Developer Product | 359 |
| tier_4 | Repeatable Developer Product | 449 |

Confirm the universe owner, item ownership, benefit descriptions and IDs, assign real IDs,
then enable only these four entries and set RulesVerified=1. Keep IDs stable after sales:
old unacknowledged receipts must still resolve. Do not reuse an ID for a different benefit.
The client retrieves actual regional prices via GetProductInfoAsync; missing price disables
buy UI. Best value appears only when +4 has the lowest actual unit price of all three.
https://create.roblox.com/docs/production/monetization/regional-pricing

Authorized catalog listing was attempted for both types through Studio MCP:
`missing_api_key`, required scopes `game-pass:read` and `developer-product:read`.
No credentials were read or changed. Connected places have PlaceId=0, so experience-owner
verification and all four IDs remain blocked. No product creation, live changes or spend.

## Asset evidence

108160179510508: “futuristic treadmill 3d model”, creator ZIGZAG_Quest (11344587613).
Creator Store metadata accessible; reports one MeshPart, zero scripts, 13,845 triangles.
InsertService.LoadAsset succeeded in isolated managed Studio `instance:xoi-5pr`.
Detached raw model contained zero scripts. Only the single MeshPart's geometry and transform
were retained in assets/training/Quantum.rbxmx; child objects, scripts, tags and attributes
are excluded. Mesh asset: 85641064724594. No runtime InsertService calls are added.
This verifies import access, not legal ownership by the game's owner; owner must verify usage rights.
Original invisible collision belt and training Hitbox are preserved under the decoration.

## Receipt semantics

StoreService alone grants developer products through ProcessReceipt. It records the grant
and receipt ID together, saves, then acknowledges. Saves, autosaves and release are serialized;
DataStore callbacks return copied snapshots under the existing session fence.
Rebirth is rejected while a receipt grant is awaiting a successful save. Duplicate receipts
retry persistence without granting again. A cancelled prompt grants nothing.
Applied tiers reset on rebirth. A delayed receipt adds to the current life. If it no longer
fits, excess stays in store.pendingTiers and is delivered after a subsequent rebirth reset;
no paid tier is silently clamped away. This policy is disclosed before the confirm button.
Pending credits are consumed at most once and roll back with a failed rebirth transaction.
Prompts exceeding tier 20 are hidden client-side and rejected server-side; receipts are never
rejected solely because the cap changed after payment. Free shop-only upgrades remain intact.
Quantum ownership survives resets; server pass checks refresh it at join and purchase completion.

## Verification

Run `npm test`, `python3 tools/build_place.py build/Ask56.rbxlx`.
In an isolated managed Studio run `require(game.ServerScriptService.QuantumSpec)()` and
existing Store/Training/Progression specs. Tests use fake IDs only inside isolated fixtures,
restore Config, and never call a purchase prompt. Live Roblox receipts/ownership need a
separate owner-approved test experience after IDs are supplied.
