# Current handoff

ASK-33 done on branch agent-office-ask-33-replace-spit-a-brainrot-shops-with: both shops use Creator Store models (buildings 113237302623779 and 9405571711, workers 7315192066 and 7907970704), cleaned by `tools/rbxm_to_rbxmx.py` (`--rig`, `--drop-name`) into `assets/shop-models`. Counter, prompt and Kind are unchanged; the procedural stand and elf keeper remain as the fallback. Workers pace in a small box per client (`src/client/ShopWorkerIdle.luau`, `src/shared/ShopIdleMath.luau`, tuning in `Config.ShopWorker` and `Config.ShopModels`) and stop with reduced motion; their parts sit in the `ShopWorkers` collision group because a Humanoid re-enables torso collision.

Evidence: state/TESTS.md ASK-33 (Node 316/316, Studio specs, two-client check). Asset contents and rights: docs/ZONE-ASSET-AUDIT.md. Rights are unverified; the Speed building's creator asks users not to re-upload it.

Next action: after review passes, push the branch and open the PR against main; then decide on the Speed building's re-upload request. Earlier task history (T-031 to T-053) is in state/TESTS.md and git history. Not yet done: published DataStore rejoin, durable trade recovery (docs/TRADE-RECOVERY-RISK.md), device checks; do not publish or purchase without approval.
