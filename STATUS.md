# ASK-42 · Celestial Realm zone · PR #10

Task for agent_reco on agent-office-ask-42-restyle-celestial-realm-zone-in-spit-a from main fb218b3. Only the Celestial Realm zone: `Config.Zones[9]` is `Divine`, theme `Celestial Realm`, wall `Celestial Wave` (sign "Celestial Realm | Celestial Wave", z -878 to -948). ZoneDressing is keyed by theme, so the entry is `Config.ZoneDressing["Celestial Realm"]`. No publication, purchase, upload or access changes.

Requested: (1) Light (wall) 1211457946 on the whole walking floor and both faces of every wall, full height and grounded, bright white but not blinding; (2) 3 Celestial Circles 137388531247424 flat about 1 stud over the walkway, slow client spin stopped by reduced motion, non-colliding; (3) flying stars recreated from Celestial Body 10208390271's emitters, between head height and the wall top, scaled by graphics, calm with reduced motion, budget reported. Visual only.

## Done
- 001446c status start. 590fa66 cleaned models `assets/zone-models/1211457946.rbxmx` and `137388531247424.rbxmx` (isolated Studio baseplate, tools/rbxm_to_rbxmx.py; no permission error).
- e7aec99 code: Light floor + 2 faces + cap per wall and 3 circles (`src/server/ZoneAssetParts.luau`), zone base look white (`src/server/WorldBuilder.luau`), circle spin and 4/8/12 flying stars (`src/client/ZoneEffects.luau`), `Config.ZoneDressing["Celestial Realm"]`, `Config.ZoneCelestial`, Node test.
- c5fbe45 specs (ZoneAssetParts Celestial section, ZoneEffects Celestial section). 17417c7 Neon retuned under the normal sky (walls 130, floor 124) and Play captures in `docs/screenshots/ask-42`.
- Docs commit: spec threshold fix, audit (docs/ZONE-ASSET-AUDIT.md ASK-42), state/TESTS.md T-063, state/CURRENT.md.
- All passed: npm test 326/326; on the final build ZoneAssetParts 3985, ShopModels 55952, eight gameplay specs 0 failures; WorldBoundary, WorldVisuals and nine client specs on a scratch copy from the same sources.
- Particle budget: at most 12 / 60 / 135 live star particles at graphics 1 / 2 / 3; none moving under reduced motion.

- Review round 1 (Rex): star lane range, bob-rate range and update cadence moved from client code into `Config.ZoneCelestial` (`Lane`, `BobRate`, `UpdateHz`) with a Node check; same seeded paths. Re-ran npm test 326/326, all Studio specs and the eight gameplay specs: pass.

## In progress / next step
- Printed READY_FOR_REVIEW after review round 1; waiting for the office re-check. After it passes: open the PR against main (end with the Created by line), then report to Pam with the PR link, the build path and the SHA-256 below.

## Open decisions
- Neon tint (walls 130, floor 124 of 255): the published 237 clipped to flat white. Raise toward 136 for brighter (clips there), lower toward 120 for greyer. World events that tint the screen make the zone a little darker.
- Stars tinted blue (110, 140, 255): white stars vanish against white walls. `Config.ZoneCelestial.Color`/`BallColor`.
- Circle diameter 20 (none given; published 50 is wider than the 24-stud walkway). `CircleDiameter`.
- The zone's base look (rims, outside pillars) is now white too, so nothing lilac shows at the edges.
- The earlier small outside copies of the Light and circle, and the zone's two outside emitter boxes, are removed (replaced by this work).
- The router skill (gamedev-skills) is not installed; the house rule against installing packages without asking won out.

## How to test
npm test; python3 tools/build_place.py; open build/SpitABrainrot.rbxlx in a separate Studio, check `require(game.ReplicatedStorage.Shared.Config).ZoneCelestial` exists (Studio can open a stale copy), Play, require ZoneAssetPartsSpec and ShopModelsSpec on the server, then the eight gameplay specs; WorldBoundary, WorldVisuals and the nine client specs from a scratch build. Walk to z about -913 (the Celestial Realm zone).

## Verified build
`/home/bbs/git/worktrees/SpitaBrainrot/agent-office-ask-42-restyle-celestial-realm-zone-in-spit-a/build/SpitABrainrot.rbxlx`

SHA-256 `56c99765567db5f27b17102f8b14d74cb8a9d8fe6f8c524b36cde8a8911e5b65` (6,866,131 bytes); all specs ran on this exact build (server) or a scratch copy from the same sources (client and world).
