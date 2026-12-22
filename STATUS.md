# ASK-40 · First zone restyle (Common / Grassland) · PR #8

Task for agent_reco on agent-office-ask-40-restyle-first-alley-zone-common from main bc2985c. Only the first alley zone: `Config.Zones[1]` is `Common`, theme `Grassland` (z 12 to -88; its gate sits on the safe line). ZoneDressing is keyed by theme, so the entry is `Config.ZoneDressing["Grassland"]`. No publication, purchase, upload or access changes.

Requested: Big Palm Tree 94670173895645, Palm Trees 99808919561383, Tiki Face 134817609305868, Tiki Torch 660798597, Vine Walls 92105242, floor 90969435372168.

## Done
- 2fea7f5 Inspected all six IDs in an isolated Studio baseplate (no permission errors; the sanitizer removed 3 + 1 + 1 scripts). Exported and cleaned with tools/rbxm_to_rbxmx.py. Palm Trees is a 10-tree pack: three trees kept ("Palm tree 7", "Trimmed Palm Tree 8", "Palm tree 3"). Texture Pack: only its baseplate kept.
- 8374545 Placement in src/server/ZoneAssetParts.luau: 8 big palms (4 per side) and 6 mixed palms outside the walls (2 in front of the gate), 2 tiki idols at the front, 18 torches behind them, 48 vine panels on both faces of the 8 walls, grass floor; Scenery blob trees cleared. Torch flames, smoke and up to 6 PointLights in src/client/ZoneEffects.luau from Config.ZoneTorchFire.
- 4168480, f03e69b Studio specs (ZoneAssetParts Grassland section, ZoneEffects torches, WorldVisuals), Node test, grass tiled at the walkway width, palms clamped to the zone and off the safe line.
- Docs commit: audit (docs/ZONE-ASSET-AUDIT.md ASK-40), state/TESTS.md T-061, state/CURRENT.md, five Play captures in docs/screenshots/ask-40.
- All passed on the build of f03e69b: npm test 325/325; ZoneAssetParts 3971, ShopModels 55952, eight gameplay specs 0 failures, WorldBoundary, WorldVisuals and nine client specs.

- Roots: agent_reco asked for the Realistic Palm Trees' roots to go under the ground. Each kept tree now sinks `PalmRootSink` of its height (0.22 / 0.23 / 0.16). All 21 specs passed again on the new build (T-061a).

## Counts
- Parts 2,230 added (visual parts 1,741 → 3,971). Triangles: about 207,700 more rendered from the lobby (measured), mostly palms. Lights: 0 / 4 / 6 PointLights at graphics 1 / 2 / 3, no shadows. Torch particles at most 216 / 594 / 954 alive.

## Review and next step
- The office review (Mo) passed for b003bed. [PR #8](https://github.com/Bwesthacks100/SpitaBrainrot/pull/8) is open against main. Pam has the PR link, the build path and the SHA-256 below.
- The roots change is pushed to PR #8; the office re-checks it, then Pam gets the new checksum. No other work outstanding.

## Open decisions
- Floor: the Texture Pack holds several textures; its baseplate grass top was used. agent_reco can pick rock, leaves or wood instead.
- Performance: the palms cost the most triangles; fewer mixed palms would cut it.

## How to test
npm test; python3 tools/build_place.py; open build/SpitABrainrot.rbxlx in a separate Studio (or a copy under another name, lesson 28), Play, require ZoneAssetPartsSpec and ShopModelsSpec on the server, then require and call the eight gameplay specs; run WorldBoundary, WorldVisuals and the nine client specs. Look at the entrance from the lobby, the pad with the tutorial, and the sky above the walkway.

## Verified build
`/home/bbs/git/worktrees/SpitaBrainrot/agent-office-ask-40-restyle-first-alley-zone-common/build/SpitABrainrot.rbxlx`

SHA-256 `0e42ff1e3f2ddf18d5b2907dfcd73851aa710ad94628c73d21d8810379f52420` (6,814,969 bytes, identical to the tested copy build/Ask40Final2.rbxlx)
