# Current handoff

ASK-47 (PR #16), progression: treadmill, spit platform, 3-lane economy, WalkSpeed soft cap and the Zone 12 rebirth. Every base has a treadmill (Treadmill System 138368737963225, geometry only) and a spit platform (88287668295893, agent_reco's own) on a slab behind its back fence. The server polls who stands on their own station: the treadmill adds speed every second, and a hold released on the platform is graded on the server clock and adds power. Twenty tiers per track are bought with cash after training reaches each requirement. Power and Speed left the cash shop. The chase WalkSpeed is capped (20 to 120) with the wall scaled by the same factor. A rebirth needs a Zone 12 catch and the higher of the cash curve or 120 seconds of potential income, and resets cash, stats, tiers and creatures (exclusives kept).

Tuning: `Config.WalkCap`, `Config.Training`, `Config.Treadmill`, `Config.SpitPlatform`, `Config.Progression`. Code: `src/shared/TrainingMath.luau`, `src/server/TrainingLogic.luau`, `src/server/TrainingService.luau`, `src/client/TrainingFx.luau`, `WorldBuilder.buildTraining`, `ChaseMath.runPlan`, `LaunchMath.walkSpeed`. Save v8 (`treadmillTier`, `spitPlatformTier`). Rights unverified. No publication, upload or access changes.

Evidence: `state/TESTS.md` T-068 and T-068a, `docs/screenshots/ask-47`, audit ASK-47, `STATUS.md`.

Next action is agent_reco’s merge review of the pacing update on GitHub PR #15.
