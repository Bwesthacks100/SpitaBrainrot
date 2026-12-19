# Current handoff

Active file: 07-Interface.md (next; mission task #4). 05-Economy and 06-World implemented; `npm test` 144/144 (review round 1 fixes applied); Studio runtime checks P-020..P-026 pending (no Studio instance was connected).
Next action: connect Studio (own instance from `npm run build:place`), run EconomySpec/ChaseSpec/LaunchSpec, then P-021..P-025 in state/TESTS.md. Then build the full interface on `EconomySync` snapshots (EconomyLogic.snapshot) and `EconomyRequest` actions; replace `src/client/ShopClient.luau` (minimal).
Economy API: server `EconomyLogic` (pure) / `EconomyService`; shared `EconomyMath`; profile v3 (placements, padCash, baseLevel, upgrades, offline). Luck/mutation/assist/storage/offline upgrades are bought but their effects are applied by later tasks (see DECISIONS).
World: `WorldData` (roster, zones, spit styles, `localDistance`), `CreatureModel`, `WorldBuilder` (plaza, 8 bases, shops, stations, zones). Roster/manifest: `npm run manifest` after editing Config.Creatures.
Build/run: `npm run build:place` writes build/SpitABrainrot.rbxlx (no Rojo); do not touch the owner's place. Unpublished places have no DataStore (read-only session).
Notes: keep tests/node/mirror.js in sync with EconomyMath/EconomyLogic/WorldData/ChaseMath/RunLogic. Test MoveTo targets must pass z=12.
