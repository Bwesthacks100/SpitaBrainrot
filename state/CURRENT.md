# Current handoff

ASK-46 (PR #14), camp station chests. In all 8 camps the four station boxes are now chests from Stud Chest Value Pack 104611776904932 (bought by agent_reco): Blaze (Sell), Emerald Idol (Collect All), Golden (Offline Chest), Glacier (Storage & Upgrades). Each is scaled to the old 6-stud width, faces the pads and stands on the old spot. The named parts stay as invisible colliders with their prompts and labels (labels raised above the open lid). Lids open locally while a station's prompt is shown. Effects are rebuilt from Config for the nearest camp, scaled by graphics and reduced motion. The Studs material is in MaterialService.

Tuning: `Config.StationChests`. Code: `src/server/WorldBuilder.luau` (`dressStation`), `src/client/StationChests.luau`. Assets: `assets/station-chests`, `assets/material-variants/Studs.rbxmx`. Rights unverified. No publication, upload or access changes.

Evidence: `state/TESTS.md` T-067 (per-camp pass 1157 checks; client 248), `docs/screenshots/ask-46`, audit ASK-46.

Next action: office review of PR #14, then agent_reco merges.
