# Current handoff

Main holds the shops (PR #2), Frozen Wasteland / Golden Kingdom (PR #3) and Lava Canyon (PR #4). This branch (ASK-37, PR #5) restyles Crystal Caves only: 11 overlapping copies of Ice Cave Entrance 108938727946471 form one ice cave tunnel over the whole walkway, from behind the start sign to the zone end, over a flat Ice wall (5533397292) floor surface. The walkway is clear to 15 studs, every part is non-interactive, and the zone's collision walls render invisible with their collision unchanged (`TunnelHidesWalls`). Tuning: `Config.ZoneDressing["Crystal Caves"]`.

Evidence: TESTS.md T-058, screenshots in docs/screenshots/ask-37. Audit: docs/ZONE-ASSET-AUDIT.md T-058 (rights unverified). The oversized Realistic snow sheet is removed from Crystal Caves (agent_reco's decision).

Next action: get PR #5 reviewed and merged (agent_reco to confirm invisible collision walls), then ask agent_reco which zone is next. Not done: published DataStore rejoin, durable trade recovery, device checks. No publishing, purchases or access changes without approval.
