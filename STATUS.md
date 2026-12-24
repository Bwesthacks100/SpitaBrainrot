# ASK-52 — Widen the spit alley from 24 to 32 studs

Task (agent_reco, ad hoc): widen the chase hallway from 24 to 32 studs without breaking any zone or making it look worse.
Every zone's effects must fill the wider hallway; express effect widths relative to AlleyWidth so a future widen is one
setting. Stay out of treadmill code (Nia, PR #17, now merged). PR title: "PR #18: ...". Branched from origin/main 7371e7e.

## Approach
- `Config.World.AlleyWidth = 32`; a `local HALF = Config.World.AlleyWidth / 2` right after `Config.World`.
- Widths across the alley are written as `HALF * share`, `HALF +- offset` or `Config.World.AlleyWidth +- n` (plain
  arithmetic, no commas). `tests/node/mirror.js` exports `NUM` (regex source) and `value()` (evaluator); every Node
  `num()` helper reads through them. At AlleyWidth 24 every derived value equals the old literal (Node test).
- Full list of what was retuned: state/DECISIONS.md "ASK-52".

## Done
- fd4aefd: Config + mirror + run.js.
- 99adda2: Studio specs measure from HW = AlleyWidth / 2; Node check that derived widths equal the old tuning at 24.
- 50e505a: gate sign and front palms scale with the alley; circles stay 20 (zone length); spec fixes from the
  first Studio run (pillar probe above marker strips, part count 3932); screenshots docs/screenshots/ask-52.
- Final verification on build/ASK52-b.rbxlx (SHA-256 55fa4d29...): npm test 363/0; 15 server/world specs pass
  (ZoneAssetParts 3,932); client ZoneEffects, ZoneSkybox, WaterMotion, TunnelBreachFx pass; live chase wall 32 wide
  catches a runner at x -15. Details: state/TESTS.md T-071. Managed Studio closed.
- d9057cf: docs: DECISIONS, TESTS T-071, CURRENT, ARCHITECTURE, ZONE-ASSET-AUDIT, STATUS.
- 61d5caa: review (Mo): two-client run on build/ASK52-b.rbxlx recorded in T-071: both clients see the 32-wide world
  and both 32-wide chase walls during simultaneous runs; both edge runners captured; no game-script errors.
- Office review (Mo, Ada): implementation clean. Opened [PR #18](https://github.com/Bwesthacks100/SpitaBrainrot/pull/18) against main
  with the retuned-value tables, test results and 24 vs 32 screenshots.

## Next step
agent_reco reviews and merges [PR #18](https://github.com/Bwesthacks100/SpitaBrainrot/pull/18). No publishing.

## Open decisions
- Candy clouds (CloudX +-3) left as they were: high over the walkway, they still read as centred. Can spread them if wanted.

## How to test
- `npm test`
- Scratch build with world + client specs (lesson 36), e.g. a script that execs tools/build_place.py and adds
  tests/studio/{WorldBoundary,WorldVisuals}.spec.luau to ServerScriptService and the client zone specs to
  ReplicatedStorage.ClientSpecs; launch a managed Studio on it, Play, run the specs.
