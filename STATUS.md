# ASK-47 · PR #16 Progression: treadmill, spit platform, 3-lane economy, WalkSpeed soft cap, Zone 12 rebirth

Task for agent_reco on `agent-office-ask-47-spit-a-brainrot-pr-16-progression-and`, branched from origin/main bda25ee (PR #14 merged).
Phase 1 (read-only audit and proposed config) was reported to Pam. Pam relayed agent_reco's approval of Phase 2 and Phase 3 with this plan:

1. Models: Treadmill System 138368737963225 (geometry only) and spit platform 88287668295893 (agent_reco's own) exported with
   tools/rbxm_to_rbxmx.py into assets/training/. No pack scripts. Wired in default.project.json and tools/build_place.py.
2. Config: Config.WalkCap (20 / knee 60 / 120), Config.Training, Config.Treadmill and Config.SpitPlatform (20 tier rows each,
   cost x3.2 from $1,000, gains x1.13), Progression.RebirthZone = 12, training multiplier 0.25 per rebirth, Data.Version 8.
3. Shared maths: walk curve in LaunchMath/ChaseMath; ChaseService.onLaunch applies the same factor k to runner and wall, so the
   anti-cheat budget follows the capped WalkSpeed. Risk labels use the physical spare seconds.
4. Training: TrainingLogic (pure) and TrainingService. Server polls each player's position against their own station; no client claim.
   Treadmill speed per tick; platform power per hit graded on the server clock (charge multiplier + platform-only Super Perfect bonus).
   Tier purchases by id only, rate limits, range checks, caps 2,400 / 4,410, cleanup on respawn and leave.
5. Saves: migration 7 -> 8 adds treadmillTier and spitPlatformTier (highest tiers the save already qualifies for). Old shop levels kept.
6. Economy and shops: Power and Speed leave EconomyMath.kinds(); ShopClient sells Treadmill and Platform tiers plus the other upgrades.
7. Rebirth: Zone 12 catch + cash goal. Resets cash, Power, Speed, both tiers and creatures (exclusives kept); Index kept; blocked
   while a creature is locked by a trade/transfer. Keeps base level/pads, Luck, Offline, Storage, Mutation, Assist, Income,
   cosmetics and chests. Multiplier 1 + 0.25n on income and training. Confirmation UI warns about the creature reset.
8. Client TrainingFx: "+N" popups, Speed HUD, belt scroll, 4 looks x 5 grades FX, run animation 913376220; graphics level, reduced motion.
9. Placement (WorldBuilder): one treadmill and one platform per base, outside chest/pad/spawn footprints. Camp chests untouched.
10. Tests: Node mirror (walk curve, tiers, pacing sim, migration, rebirth sim, KINDS); Studio Economy/Progression/Chase specs,
    new Training.spec and a station-overlap spec.
11. Phase 3: npm test, all Studio specs, eight gameplay specs, per-camp chest spec; DataStore/script safety; bad-input remote checks;
    two-player session; save/rejoin; screenshots; play-test checklist; READY_FOR_REVIEW; PR after the office review.

## Done
- (this commit) STATUS started.

## In progress / next step
- Step 1: audit and export the two models in an isolated baseplate Studio.

## Open decisions
- None yet beyond the approved plan.

## How to test
npm test; python3 tools/build_place.py; launch the built place in a separate Studio (see state/TESTS.md).
