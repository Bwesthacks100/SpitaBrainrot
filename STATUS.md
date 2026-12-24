# ASK-52 — Widen the spit alley from 24 to 32 studs

Task (agent_reco, ad hoc): widen the chase hallway from 24 to 32 studs without breaking any zone or making it look worse.
Every zone's effects must fill the wider hallway; express effect widths relative to AlleyWidth so a future widen is one
setting. Stay out of treadmill code (Nia, PR #17, now merged). PR title: "PR #18: ...". Branched from origin/main 7371e7e.

## Approach
- `Config.World.AlleyWidth = 32`; a `local HALF = Config.World.AlleyWidth / 2` right after `Config.World`.
- Widths across the alley are written as `HALF * share`, `HALF +- offset` or `Config.World.AlleyWidth +- n` (plain
  arithmetic, no commas). `tests/node/mirror.js` exports `NUM` (regex source) and `value()` (evaluator); every Node
  `num()` helper reads through them.
- Retuned: Chase.WallWidth, stars/celestial/glitch half-widths, glitch NoiseX, fire OverFire/FloorFire/FloorEmbers
  widths, LaneHalfWidth (HALF - 4, the decor band along the walls stays 4 deep), TreeLaneHalfWidth, lava tree Gap
  (HALF * 0.4 in from the wall, proportional), Grassland GrassFloorTile/TikiInner/TorchInner/palm Inner, Candy
  StandInner, Crystal FloorTileWidth, Celestial CircleDiameter, Black Hole diameter, Rift PanelInner/PanelReach.

## Done
- (this commit) Config + mirror + run.js: npm test 362/0.

## Next step
Update Studio specs that hardcode 12/13/14/11/24 (ZoneAssetParts, ZoneEffects, WorldVisuals...), add a Node sync
check, rebuild the place (tools/build_place.py), run specs in a managed Studio, screenshot every zone at 32 (and 24 on
main for comparison).

## How to test
- `npm test`
- `python3 tools/build_place.py build/ASK52.rbxlx`, launch a managed Studio on it, run the embedded specs.
