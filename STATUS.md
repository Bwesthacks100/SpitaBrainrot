# ASK-39 · Candy Valley restyle · PR #7

Task for agent_reco on agent-office-ask-39-candy-valley-zone-restyle-pr-7 from main 050b2ba. Only Candy Valley. No publication, purchase, upload or access changes.

## Done
- f9578c2 Inspected all six IDs in an isolated Studio baseplate (no permission errors, no scripts, no emitters). Exported five models through tools/rbxm_to_rbxmx.py. Config.ZoneDressing["Candy Valley"] plus runtime placement in src/server/ZoneAssetParts.luau: 2 stands, wall-top pads, brick floor, sprinkle wall skins, 3 candy clouds, sky canopy. npm test 323 passed.

## In progress
- Studio spec for Candy Valley (overlap query, lane rays, spit arc, flags, bounds, counts), Node test, audit entry, Play screenshots.

## Next step
Run `python3 tools/build_place.py`, launch build/SpitABrainrot.rbxlx in a separate managed Studio, Play, check `require(Config).ZoneDressing["Candy Valley"]` exists, then look at the zone and run the specs.

## Decisions
- 142465452 is a Sky object (one image, 140877448, on all six faces), not a model. A Sky would change every zone's sky, so it is drawn as a zone-only canopy 150 studs up (above the 120-stud spit apex cap). agent_reco can ask for a real sky swap instead.
- 14450337905 is a hat accessory (FileMesh on a 1-stud handle). The handle was moved into a plain Model before export; the published mesh size (2.544 × 3.788 × 2.317) is in Config.
- 1262979664 is a flat 512 × 0.4 × 512 plate with one decal, so the wall skins keep its 0.4 thickness; the decal becomes a 14-stud tiled Texture so the sprinkles aren't squashed.
- None of the assets has particles, so no emitters were added.

## How to test
Run npm test and python3 tools/build_place.py. Launch build/SpitABrainrot.rbxlx in a separate managed Studio. Play, require ZoneAssetPartsSpec and ShopModelsSpec on server, then require and call Chase, Launch, Economy, Interface, Progression, Social, Events and Store specs. Run ZoneEffects, WaterMotion, ShopIdle and TunnelBreachFx client specs. Check the Candy Valley entrance, interior, end and sky.
