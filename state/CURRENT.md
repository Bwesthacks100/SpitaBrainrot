# Current handoff

Active file: 05-Economy.md (next; mission task #3). 03-Chase and 04-Banking implemented; Studio loop demonstrated (T-008).
Status: `npm test` 97/97. Studio (separate instance from a generated place, owner's place untouched): ChaseSpec/LaunchSpec pass, solo loop win/capture/retry/placement/reset-in-Reveal, 2-player independent runs, disconnect cleanup all verified.
Next action: finish P-014 (HUD/arrow/sound/shake/panel screenshots), death during Escape, controls re-enable; then read docs/ARCHITECTURE.md (Chase flow) and build Economy on `profile.inventory` items (id, creature, rarity, distance, acquired, placed) and `Config.Income`. `PlaceCreature` -> `RunLogic.place` only sets `item.placed`; Economy gives it meaning.
Changed files: src/shared/{Config,ChaseMath,Remotes,Types}, src/server/{RunLogic,ChaseService,ShotService,ShotLogic,DataService,WorldBuilder}, src/client/{ChaseClient,ChaseHud,WallVisual,CameraRig,ClientState,FlightController,Bootstrap.client}, tests/, docs/, state/.
Tests: npm test (JS mirrors) plus T-008 Studio evidence.
Blockers: logical distances beyond Config.World.AlleyLength (1200) have no physical alley; World task must add compressed travel. Unpublished places have no DataStore (read-only session). One unexplained capture in a first win attempt; repeat to rule out flakiness.
Notes: keep tests/node/mirror.js in sync with ChaseMath/RunLogic. Wall = record, no server Part. To rerun Studio: generate an .rbxlx from src/ (Rojo not installed) and launch it as its own instance.
