# ASK-36 status (2026-12-21)

Task: restyle the Lava Canyon zone of the alley with Creator Store models, for agent_reco (PR #4). One zone only.
Requested: Lava Wall 11687402067 as the walking floor (animate only if it has a moving texture); rock wall 3108354047 as 3D rock on all Lava Canyon walls (both faces, model's own depth ratio, non-colliding, clear centre lane); fire 10383034781 as tall sky columns above the walls; Realistic Fire 8615444063 dense above the walkway; fire effect 6888930318 over the whole walkway at low opacity; 8 walk-through Lava Trees 144047304 either side of a clear centre lane. Fire recreated with our own zone-only emitters, scaled by graphics level, off with reduced motion.

Worktree: /home/bbs/git/worktrees/SpitaBrainrot/agent-office-ask-36-lava-canyon-zone-restyle-pr
Branch: agent-office-ask-36-lava-canyon-zone-restyle-pr (from main ef359d0)

## Done (commits)
- 07786ce Six assets exported from an isolated baseplate Studio copy (no permission errors). Cleaned `assets/zone-models/11687402067.rbxmx`, `3108354047.rbxmx`, `144047304.rbxmx`. The three fire assets were read in Studio; no `.rbxmx` for them (only invisible carriers or a burner plate would remain).
- cae2b41 `Config.ZoneDressing["Lava Canyon"]` (FloorModel, RockWallModel, 8 trees), `Config.ZoneFire` (5 emitters), `ZoneAssetParts` rock rows, `ZoneEffects` fire boxes; old Lava generic emitters, recipe floor and floating 3108354047 copies removed. Node fire test.
- 5728725 Studio specs (ZoneAssetParts Lava section, ZoneEffects Lava fire section).
- (final commit) Rock slabs grounded in source space before fitting; trees at x = +/-7.2; audit T-057, TESTS T-057, CURRENT.md, this file.

## Findings to know
- Lava Wall 11687402067 is a plain CrackedLava Part with no Texture: nothing scrolls, WaterMotion is not used.
- Rock wall rows: scale 0.996 (own depth ratio), stretched 0.93 along the row only, 2 per side, rock from y -0.5 to 14.2-17.5, |x| 9.18 to 16.82 (2.8 studs into the hallway, lane |x| < 8 clear).
- Fire budget: 63 / 164 / 316 particles/s at graphics 1/2/3; at most 151 / 438 / 816 alive. All off with reduced motion.
- Dropped by choice: Realistic Fire's black smoke and fire effect's grey smoke (would darken the zone / hide the path); all sounds and lights.

## In progress
- Waiting for the office review (READY_FOR_REVIEW printed). The PR is not open yet.

## Exact next step
- After the review passes: open the PR against main, report to Pam with the PR link, the place path and SHA-256.

## Open decisions (agent_reco)
- Floor flames are deliberately faint (at most 15 % opaque); raise by lowering `Transparency` of FloorFire in `Config.ZoneFire`.
- The floating recipe copies of the other two rock walls (11687389472, 12656184355) at y = 23 outside the walls were left in place; remove them if unwanted.

## How to test
- `npm test` (318 passed).
- `python3 tools/build_place.py`, open `build/SpitABrainrot.rbxlx` in a separate Studio copy, Play. Server: `require(game.ServerScriptService.ZoneAssetPartsSpec)` -> 878; `ShopModelsSpec` -> 55952; `require(game.ServerScriptService.<Chase|Launch|Economy|Interface|Progression|Social|Events|Store>Spec)()` -> 0 each. Client: paste `tests/studio/ZoneEffects.spec.luau`, `WaterMotion.spec.luau`, `ShopIdle.spec.luau` into eval_client_runtime (task.spawn, poll a _G result).
- Place SHA-256: d7fddadff5135396f26186c7750af7e5b65045c34efe0ac8f3ea35437a3311d2 (`build/SpitABrainrot.rbxlx`).
- Nothing published, uploaded or bought; no access changes.
