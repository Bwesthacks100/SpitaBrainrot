# ASK-37 status (2026-12-21)

Task (plus Pam's additions: spits pass through the roof and blow a healing hole in it; Ice wall 5533397292 as the floor surface through the tunnel): restyle the Crystal Caves zone of the alley for agent_reco (PR #5). Duplicate Ice Cave Entrance 108938727946471 and overlap the copies along the whole Crystal Caves walking zone, so the hallway becomes one continuous ice cave tunnel: walls and roof enclosed, only the walkway open. Walkway unobstructed, every decorative part non-interactive, collision walls unchanged. Check the camera, sign, lighting and performance. Report the oversized snow sheet to Pam instead of changing it (later: agent_reco decided to remove it). One zone only.

Worktree: /home/bbs/git/worktrees/SpitaBrainrot/agent-office-ask-37-crystal-caves-ice-tunnel-restyle-pr
Branch: agent-office-ask-37-crystal-caves-ice-tunnel-restyle-pr (from main 8ddf95a)
PR: not opened yet (waiting for the office's review pass)

## Done (commits)
- 1db96c6 Tunnel code: `Config.ZoneDressing["Crystal Caves"]` (TunnelModel ...), the `IceTunnel` builder in `src/server/ZoneAssetParts.luau`; the two outside copies (`fullModels`) removed; the Node test knows `TunnelModel`.
- 8dc63f7 Copies spaced on the stretch the walls and roof share (corner-exact for wedges); inset 0; `TunnelHidesWalls`.
- 5f9231f Studio spec section (coverage rays against a queryable copy, walkway bounds and rays, live overlap query, unchanged walls, sign); part count 1402.
- 0105bc7 `docs/screenshots/ask-37/` 1-entrance-sign, 2-inside-tunnel, 3-zone-end, 4-overview, 5-snow-sheet-hidden-locally.
- ce2a2bc Audit T-058, TESTS T-058, CURRENT.md, this file.
- (self-review) Walls are hidden only after the tunnel is built (a missing model can't leave invisible walls); Node test for the tunnel config and the hide step; place rebuilt and retested (ZoneAssetParts 1402, ShopModels 55952, eight gameplay specs 0).

## Findings to know
- Model: 68 parts and 3,308 triangles. CaveFloor, CavernBack and EntranceIceRubble are dropped, leaving 60 parts and 3,152 triangles per copy. 11 copies make 660 parts and about 34.7k triangles.
- Scale 3.478 (the flush inner wall face, 3.45 source studs, lands at |x| = 12). Overlap is 21 % of the shared wall/roof length. The tunnel runs from 1.5 studs behind the sign to 1.5 studs before the zone end.
- The lofts' rendered inner faces slope back to |x| ≈ 13.9, but their Hull collision is flat, so raycasts don't see the slope. Opaque walls showed as purple panels, so the walls now have Transparency 1 only.
- Camera: fine at normal zooms, and the roof never pushes the camera in. Zoomed far out (camera above about 25 studs) it shows the roof top instead of the player.
- The pale floor with dark blotches inside the tunnel is the Realistic snow sheet 16164235601 (recipe copies at x = ±30, mesh without InitialSize). Removed on agent_reco's decision (5f2dd04).

- fd4c743 Addition from agent_reco (via Pam): Ice wall 5533397292 floor tiles through the tunnel (4 tiles, 0.3-stud relief, non-colliding, 28 wide); spec, Node test and screenshots 6-8; place rebuilt and retested.

- 5f2dd04 agent_reco's decision (via Pam): Realistic snow 16164235601 removed from Crystal Caves' recipe list; spec 1404; screenshots 9-10; place rebuilt and retested.

- cddcaad, 57ad47d agent_reco (via Pam): spits pass through the roof unchanged (spec and Node proof), and a spit crossing the roof blows a hole: server/TunnelBreach (crossing, 9-stud hole, 12 s heal, max 4), client/TunnelBreachFx (Explosion 10248927232 rebuilt: 15/42/72 particles, reduced 11, no shake), Config.TunnelBreach, remote TunnelBreach; screenshots 11-14; place rebuilt and retested.

- 32701a8 Review round 1 (Tov): walls and roof cover the zone end to end (TunnelOverrun 0.3 into the gates, end copies trimmed), endpoint coverage spec; all four client specs run verbatim; two-client multiplayer check of holes, healing and per-client settings; screenshots 15-16.

## In progress
- Review round 1 answered; waiting for Tov's re-check, then open PR #5.

## Exact next step
- After the review passes: open PR #5 against main, print the URL, and report it to Pam with the built file's path and checksum.

## Open decisions (agent_reco)
- Invisible collision walls (`TunnelHidesWalls = true`, the default). Alternatives: show them (purple panels between the ice), or push the ice up to 1.9 studs into the walkway.
- Zoomed-out camera above the roof: accept it, or add a follow-up (fade the roof for the local camera, or cap zoom in this zone).
- The snow sheet: decided, removed (5f2dd04).

## How to test
- `npm test` (320 passed).
- `python3 tools/build_place.py`, open a copy of `build/SpitABrainrot.rbxlx` in a separate Studio, Play. Server: `require(game.ServerScriptService.ZoneAssetPartsSpec)` -> 1404; `ShopModelsSpec` -> 55952; `require(game.ServerScriptService.<Chase|Launch|Economy|Interface|Progression|Social|Events|Store>Spec)()` -> 0 each. Client: paste `tests/studio/ZoneEffects.spec.luau`, `WaterMotion.spec.luau`, `ShopIdle.spec.luau` and `TunnelBreachFx.spec.luau` into eval_client_runtime. Roof breach by hand: `require(game.ServerScriptService.Server.TunnelBreach).breach(Vector3.new(2, 30.3, -368))`.
- Place SHA-256: 8ae8f768ba9df2a70fd7cf06569e60e853bcd47d2544c997a8c2be26de9e5b31 (`build/SpitABrainrot.rbxlx`).
- Nothing published, uploaded or bought; no access changes.
