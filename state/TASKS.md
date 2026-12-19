# Current handoff

Active file: 05-Economy.md (next; mission task #3). 03-Chase and 04-Banking implemented awaiting verification.
Status: `npm test` 97/97. No Luau executed (no rojo/luau/Studio here); Studio checks P-010..P-014 pending in TESTS.md.
Next action: the loop WAS demonstrated in Studio (T-008: win, capture, retry, placement, reset, 2-player, disconnect). Remaining: P-014 visuals/screenshots, death during Escape, controls re-enable. Then read docs/ARCHITECTURE.md (Chase flow) and build Economy on `profile.inventory` items (id, creature, rarity, distance, acquired) and `Config.Income`. Placement button sends `PlaceCreature` -> `RunLogic.place` sets `item.placed`; Economy must give it meaning (income, base slot).
Changed files: src/shared/{Config,ChaseMath,Remotes,Types}, src/server/{RunLogic,ChaseService,ShotService,ShotLogic,DataService,WorldBuilder}, src/client/{ChaseClient,ChaseHud,WallVisual,CameraRig,ClientState,FlightController,Bootstrap.client}, tests/, docs/, state/.
Tests: node mirror only (RunLogic/ChaseMath/migration). tests/studio/Chase.spec.luau not run.
Blockers: none for Studio (a generated place from src/ opens as a separate instance; owner's place untouched). logical distances beyond Config.World.AlleyLength (1200) have no physical alley; World task must add compressed travel. Profile version is now 2.
Notes: keep tests/node/mirror.js in sync with ChaseMath/RunLogic. Wall = record, no server Part.
