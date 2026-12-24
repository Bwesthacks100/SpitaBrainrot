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
- d6a8f5d: STATUS started.
- a102d18: models exported (assets/training: 4 treadmill looks, platform mesh; no scripts), Config (WalkCap, Training, 20-row tracks,
  RebirthZone, TrainingPerRebirth, Data.Version 8), LaunchMath walk curve / capFactor / physicalSpare, ChaseMath.runPlan,
  TrainingMath, save migration 7 -> 8, Power/Speed out of the cash shop.
- f21b61b: WorldBuilder stations behind each base's back fence, TrainingLogic + TrainingService, Zone 12 rebirth reset
  (creatures except exclusives, tiers), trade lock, Remotes.
- 1861468: client TrainingFx (popups, HUD, belt, look/grade FX, run animation), platform hits routed from the input,
  tier panel in ShopClient (lobby shops + station prompts), rebirth warning, tutorial step "Train at your base".
- 80c79c8: Node mirror + tests, 344/344. Platform requirements start from the starting power.
  Pacing sim (Run 1): Z3 4.3 min, Z12 51.5 min, rebirth 66.7 min (cash goal incl. the 900 s pacing floor).

## In progress / next step
- Studio specs: update Economy/Progression/Chase specs; add Training.spec and the station-overlap spec; embed in build_place.
- Then build, launch in a separate Studio, check placement/orientation of treadmill and platform (PlatformYaw, PlatformDeck),
  run all specs, two-player session, save/rejoin, screenshots.

## Open decisions
- RebirthPaceSeconds (900 s) keeps the rebirth ~15 min after the Zone 12 catch (66.7 min total). Lowering it to ~120 s would
  put the rebirth at ~53 min. Kept as approved ("existing cash goal"); flagged for agent_reco.
- Old Power/Speed shop levels stay in saves, unused; the lobby Power/Speed shops now sell platform/treadmill tiers.

## How to test
npm test; python3 tools/build_place.py; launch the built place in a separate Studio (see state/TESTS.md).
