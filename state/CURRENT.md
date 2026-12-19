# Current handoff

Active file: 07-Interface.md (next; mission task #4). 05-Economy and 06-World implemented; `npm test` 154/154; Studio runtime verified (T-014): specs 0 failures, world, economy loop, late-game win, 2 clients. Persistence wiring verified through an injected JSON backend (T-016); still pending: a published-place rejoin, GUI click/touch/gamepad, spit-style/wall/carry visuals, sound.
Next action: leftovers are GUI click/touch/gamepad activation, rejoin persistence (needs a published test place), chase visuals (spit styles, walls, carry) and sound; then build the full interface on `EconomySync` snapshots and `EconomyRequest` actions, replacing `src/client/ShopClient.luau` (minimal).
Economy API: server `EconomyLogic` (pure) / `EconomyService`; shared `EconomyMath`; profile v3 (placements, padCash, baseLevel, upgrades, offline). All nine upgrades have consumers (luck and mutation at the Reveal roll, assist in the meter, storage at run start).
World: `WorldData` (roster, zones, spit styles, `localDistance`), `CreatureModel`, `WorldBuilder` (plaza, 8 bases, shops, stations, zones). Roster/manifest: `npm run manifest` after editing Config.Creatures.
Build/run: `npm run build:place` writes build/SpitABrainrot.rbxlx (no Rojo); do not touch the owner's place. Unpublished places have no DataStore (read-only session).
Notes: keep tests/node/mirror.js in sync with EconomyMath/EconomyLogic/WorldData/ChaseMath/RunLogic. Test MoveTo targets must pass z=12.
