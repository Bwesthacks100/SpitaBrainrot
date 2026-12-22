# ASK-39 · Candy Valley restyle · PR #7

Task for agent_reco on agent-office-ask-39-candy-valley-zone-restyle-pr-7 from main 050b2ba. Only Candy Valley. No publication, purchase, upload or access changes.

## Done
- f9578c2 Inspected all six IDs in an isolated Studio baseplate (no permission errors, no scripts, no emitters). Exported five models through tools/rbxm_to_rbxmx.py. Config.ZoneDressing["Candy Valley"] plus runtime placement in src/server/ZoneAssetParts.luau: 2 stands, wall-top pads, brick floor, sprinkle wall skins, 3 candy clouds, sky canopy.
- 599c8d6 Sky image stretched once per face (tiling showed seams). Candy Valley Studio spec (bounds, overlap query, lane rays, floor rays, spit arcs, flags, counts) and Node test. npm test 324/324.
- Docs commit: all 21 Studio specs passed in Play on the build of 599c8d6 (ZoneAssetParts 1741, ShopModels 55952, eight gameplay specs 0 failures, two world and nine client specs). Five Play captures in docs/screenshots/ask-39, shared. Audit entry, state/TESTS.md T-060, state/CURRENT.md.

## Review and next step
- The office review passed for d9f0516. PR #7 opened against main; Pam gets the PR link, the build path and the SHA-256 below.
- Await merge or PR feedback. No implementation work outstanding.

## Decisions
- 142465452 is a Sky object (one image, 140877448, on all six faces), not a model. A Sky would change every zone's sky, so it is drawn as a zone-only canopy 150 studs up (above the 120-stud spit apex cap). agent_reco can ask for a real sky swap instead.
- 14450337905 is a hat accessory (FileMesh on a 1-stud handle). The handle was moved into a plain Model before export; the published mesh size (2.544 × 3.788 × 2.317) is in Config.
- 1262979664 is a flat 512 × 0.4 × 512 plate with one decal, so the wall skins keep its 0.4 thickness; the decal becomes a 14-stud tiled Texture so the sprinkles aren't squashed.
- None of the assets has particles, so no emitters were added.

## How to test
Run npm test and python3 tools/build_place.py. Launch build/SpitABrainrot.rbxlx in a separate managed Studio. Play, require ZoneAssetPartsSpec and ShopModelsSpec on server, then require and call Chase, Launch, Economy, Interface, Progression, Social, Events and Store specs. Run ZoneEffects, WaterMotion, ShopIdle and TunnelBreachFx client specs. Check the Candy Valley entrance, interior, end and sky.

## Verified build

`/home/bbs/git/worktrees/SpitaBrainrot/agent-office-ask-39-candy-valley-zone-restyle-pr-7/build/SpitABrainrot.rbxlx`

SHA-256 `8f8e26654c0d41f4066f765bb71fdc6f325dd7662a4352e928e6551ae5e259e6` (5,009,414 bytes, identical to the tested copy)
