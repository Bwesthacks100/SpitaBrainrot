# ASK-36 status (2026-12-21)

Task: restyle the Lava Canyon zone of the alley with Creator Store models, for agent_reco (PR #4). One zone only.
Requested: Lava Wall 11687402067 as the walking floor (animate only if it has a moving texture); rock wall 3108354047 as 3D rock on all Lava Canyon walls (both faces, model's own depth ratio, non-colliding, clear centre lane); fire 10383034781 as tall sky columns above the walls; Realistic Fire 8615444063 dense above the walkway; fire effect 6888930318 over the whole walkway at low opacity; 8 walk-through Lava Trees 144047304 either side of a clear centre lane. Fire is recreated with our own zone-only emitters, scaled by graphics level, off with reduced motion.

Worktree: /home/bbs/git/worktrees/SpitaBrainrot/agent-office-ask-36-lava-canyon-zone-restyle-pr
Branch: agent-office-ask-36-lava-canyon-zone-restyle-pr (from main ef359d0)

## Done (commits)
- (step 1) Exported all six assets from an isolated baseplate Studio copy (no permission errors). Cleaned `assets/zone-models/11687402067.rbxmx` (1 CrackedLava Part), `3108354047.rbxmx` (12 Slate Parts), `144047304.rbxmx` (47 Parts, 31 CylinderMesh, 16 SpecialMesh, 17 Decal). The three fire assets were read in Studio; their emitters are recreated in code, no `.rbxmx` (the cleaned copies hold only invisible carriers or a burner plate).

## Findings to know
- Lava Wall 11687402067 is a plain 19x12x2 CrackedLava Part, colour c4281c, no Texture: nothing scrolls, so WaterMotion is not used for it.
- Rock wall 3108354047 is a 48-stud row of 12 overlapping Slate slabs, 14.6-17.6 tall, 6.6-7.3 deep, staggered in depth.

## In progress
- Code: ZoneAssetParts (rock walls, floor, trees), ZoneEffects + Config.ZoneFire (three fire sources), specs.

## Exact next step
- Implement Config.ZoneDressing["Lava Canyon"] and Config.ZoneFire, then the specs.

## How to test
- `npm test`; `python3 tools/build_place.py`, open the place in a separate Studio copy, Play; run the ZoneAssetParts / ZoneEffects specs and the eight gameplay specs (see the previous STATUS in git history for the exact commands).
- Nothing published, uploaded or bought; no access changes.
