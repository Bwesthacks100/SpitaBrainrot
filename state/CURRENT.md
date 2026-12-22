# Current handoff

Main holds the shops (PR #2) and Frozen Wasteland / Golden Kingdom (PR #3). This branch (ASK-36, PR #4) restyles Lava Canyon only: Lava Wall floor, rock wall 3108354047 rows enclosing both faces of each chase wall (non-colliding, collision walls unchanged), eight walk-through Lava Trees, and zone-only fire rebuilt from three assets (sky columns, a dense layer over the walkway, faint floor flames and embers), rated per graphics level and off with reduced motion. Tuning: `Config.ZoneDressing["Lava Canyon"]`, `Config.ZoneFire`.

Evidence: TESTS.md T-057. Audit: docs/ZONE-ASSET-AUDIT.md T-057 (all rights unverified; no creator re-upload notes).

Next action: get PR #4 reviewed and merged, then ask agent_reco which zone is next. Not done: published DataStore rejoin, durable trade recovery, device checks; no publishing, purchases or access changes without approval.
