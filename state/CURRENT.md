# Current handoff

Main now holds the shops (ASK-33/34, PR #2): Creator Store buildings and workers in `assets/shop-models`, workers pacing per client (`ShopWorkerIdle`) and stopping with reduced motion, in the `ShopWorkers` collision group. The Speed building's creator asks users not to re-upload it.

This branch (ASK-35, PR #3) adds Frozen Wasteland (giant and walk-through Snow trees, crystals, 3D Ice Wall pieces, floor snow and drifts, 12/24/48 snow) and Golden Kingdom (moving gold walls, walk-through coin piles, client-spun stars). Tuning: `Config.ZoneDressing`, `Config.ZoneSnow`, `Config.ZoneStars`. Crystal Caves still shows a ~600-stud Realistic snow sheet (template bug).

Evidence: TESTS.md ASK-33, ASK-34, T-054 to T-056. Audit: docs/ZONE-ASSET-AUDIT.md (all rights unverified).

Next action: get PR #3 reviewed and merged; decide on the Speed building's re-upload request before any release. Not done: published DataStore rejoin, durable trade recovery, device checks; no publishing, purchases or access changes without approval.
