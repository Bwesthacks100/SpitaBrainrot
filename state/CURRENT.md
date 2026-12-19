# Current handoff

Active file: 05-Economy.md (next; mission task #3). 03-Chase and 04-Banking implemented; Studio verified (T-008, T-009).
Status: `npm test` 102/102. Studio (T-008..T-010): specs, solo loop, 2-player, disconnect, death/reset, controls, phone layouts, reveal burst, proximity sound/shake/arrow, dissolve, capture squash, Reduced Motion observed.
Next action: leftovers are only physical-device checks (gamepad A on the placement button, sound audibility, console/tablet; T-010); then read docs/ARCHITECTURE.md (Chase flow) and build Economy on `profile.inventory` items (id, creature, rarity, distance, acquired, placed) and `Config.Income`. `PlaceCreature` only sets `item.placed`.
Build/run: `npm run build:place` writes build/SpitABrainrot.rbxlx (no Rojo); open it as its own Studio instance. Do not touch the owner's place.
Blockers: logical distance beyond AlleyLength (1200) has no floor (World task: compressed travel). Unpublished places have no DataStore (read-only session).
Notes: keep tests/node/mirror.js in sync with ChaseMath/RunLogic. Wall = record, no server Part. Test MoveTo targets must pass z=12.
