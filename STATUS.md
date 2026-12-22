# ASK-41 · Black Hole zone · PR #9

Task for agent_reco on agent-office-ask-41-black-hole-added-to-alley-hallway-zone from main 155bc95. Only the Black Hole zone: `Config.Zones[10]` is `Cosmic`, theme `Black Hole` (sign "Black Hole | Gravity Wall", z -948 to -1018). ZoneDressing is keyed by theme, so the entry is `Config.ZoneDressing["Black Hole"]`. No publication, purchase, upload or access changes.

Requested: black hole 118326031 flat in the dead centre of the walkway, swirling (slow client spin, off with reduced motion), non-colliding; a grey see-through pillar of the same diameter straight up from it to the sky; walls and floor untouched; visual only.

## Done
- 9f44b90 Inspected 118326031 in an isolated Studio baseplate: a SpawnLocation (9 × 0.2 × 9, Transparency inf) with one Decal 43997508 on top. The cleaner drops SpawnLocation, so the decal moved onto a plain Part before export; cleaned with tools/rbxm_to_rbxmx.py. Decal image preview hit the Security-setting permission error twice; reported to Pam, no setting changed.
- 7579ed7 Server placement (`src/server/ZoneAssetParts.luau`): disc 12 studs across, underside y 1.1, at x 0 and the zone's middle; Cylinder pillar 1,500 studs up, grey, Neon, Transparency 0.85. Client (`src/client/ZoneEffects.luau`): disc spin 8 / 16 / 28 deg/s by graphics level, stopped by reduced motion and beyond 220 studs; faint rising motes (2 / 6 / 12 per second), same gates. Config: `Config.ZoneDressing["Black Hole"]`, `Config.ZoneBlackHole`.
- cc046d6, 4f13637, 6008cdc, 74f58f1 Specs (ZoneAssetParts Black Hole section with overlap queries and rays; ZoneEffects spin/flow checks), the motes' round texture, spec fixes.
- Docs commit: audit (docs/ZONE-ASSET-AUDIT.md ASK-41), state/TESTS.md T-062, state/CURRENT.md, four Play captures in docs/screenshots/ask-41.
- All passed: npm test 325/325; ZoneAssetParts 3973, ShopModels 55952, eight gameplay specs 0 failures on the built file; WorldBoundary, WorldVisuals and the nine client specs on a scratch copy from the same sources.

## Review and next step
- Tov's review: all requirements met; one finding (state/CURRENT.md was over 200 words and stale) fixed by overwriting it with a short ASK-41 handoff. Waiting for the office re-check. After it passes: open the PR against main (end with the Created by line), then report to Pam with the PR link, the build path and the SHA-256 below.

## Open decisions
- Diameter: agent_reco gave none, so the disc is 12 studs (published 9), the pillar the same. `BlackHoleDiameter` in Config changes both.
- Pillar look: Neon, Transparency 0.85. A lower value is more visible; a higher one fainter.
- The router skill (gamedev-skills) is not installed in this project and the house rule against installing packages without asking won out, so it was not installed.

## How to test
npm test; python3 tools/build_place.py; open build/SpitABrainrot.rbxlx in a separate Studio, check `require(game.ReplicatedStorage.Shared.Config).ZoneBlackHole` exists (Studio can open a stale copy), Play, require ZoneAssetPartsSpec and ShopModelsSpec on the server, then require and call the eight gameplay specs; WorldBoundary, WorldVisuals and the nine client specs from a scratch build. Walk to z about -983 (the Black Hole zone) and look at the middle of the walkway and straight up.

## Verified build
`/home/bbs/git/worktrees/SpitaBrainrot/agent-office-ask-41-black-hole-added-to-alley-hallway-zone/build/SpitABrainrot.rbxlx`

SHA-256 `bfbb0662b410b45e411db2b5750e7b347a44551aa9420641fcefe538fe300846` (6,835,423 bytes)
