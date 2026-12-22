# ASK-40 · First zone restyle (Common / Grassland) · PR #8

Task for agent_reco on agent-office-ask-40-restyle-first-alley-zone-common from main bc2985c. Only the first alley zone: Config.Zones[1] is `Common`, theme `Grassland` (z 12 to -88; its gate sits on the safe line). ZoneDressing is keyed by theme, so the entry is `Config.ZoneDressing["Grassland"]`. No publication, purchase, upload or access changes.

Requested: Big Palm Tree 94670173895645 (4-5 per side outside the walls, sky open), Palm Trees 99808919561383 (mixed in, some in front of the entrance), Tiki Face 134817609305868 (2 inside at the front), Tiki Torch 660798597 (lining both walls behind the faces, our own fire), Vine Walls 92105242 (both faces of every wall), floor 90969435372168 (whole walking floor).

## Done
- (none yet)

## In progress
- Inspecting the six assets in an isolated Studio baseplate.

## Next step
- Export each asset, convert with tools/rbxm_to_rbxmx.py into assets/zone-models, then add Config and placement.

## Open decisions
- none

## How to test
npm test; python3 tools/build_place.py; open build/SpitABrainrot.rbxlx in a separate Studio, Play, require ZoneAssetPartsSpec on the server plus the eight gameplay specs.
