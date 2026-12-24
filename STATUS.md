# ASK-51 — Tiered treadmill looks and sign

Task (agent_reco, ad hoc): four treadmill looks that get better per tier (basic grey/white; icy blue + swirling wisps;
lavender + glowing outline + floating sparkles; gold + shine aura, light and decorated pad) and a floating sign with a
tier-coloured bolt, "X{n} SPEED" and "Requirement: N". Approved plan: extend the existing ASK-47 treadmill (one per base,
the model swaps on upgrade, confirmed by agent_reco), no new remotes, no economy changes. Branched from origin/main 4bf4ed2.

## Done
- e266fad: Config.Training.Looks full visual spec, GradeRate and Sign; TrainingMath.signText; WorldBuilder paints the treadmill
  per look, builds the look-4 pad and the TreadmillSign billboard; TrainingFx orbit wisps, Highlight (look 3), PointLight (look 4),
  graphics and near gating; Node tests.
- bc99dd5: tuned after the first Studio look (vivid outline, larger sparkles, sign Lift 1); TrainingStations and TrainingFx specs
  extended for each look's paint, pad, sign and effects, graphics 1 and reduced motion.
- Screenshots docs/screenshots/ask-51 (tiers 1, 6, 11, 16), shared with agent_reco.
- Docs: state/DECISIONS.md (ASK-51), state/TESTS.md T-070, state/CURRENT.md, state/TASKS.md, docs/ARCHITECTURE.md.
- Verified on build/ASK51-Treadmill-final.rbxlx (7,534,137 bytes, SHA-256 109981ef6df16039f6edd13e096d530e4068ba24809cd2522a8e0ad47a13e5e9):
  npm test 361/0; nine function specs 0 failures; TrainingStations 2,749, StationChests 1,157, ZoneAssetParts 4,085,
  ShopModels 55,952; TrainingFx client spec 23; live training and purchase gate. Managed Studio closed.

- 95ae9af (review, Dee): the spit platform keeps its ASK-47 look (Config.Training.PlatformLooks, PlatformGradeRate = Grade / 5,
  no spin); refreshStation at the end of dress so effects do not blink off after a purchase; Node and client-spec regressions.
- Review verification on build/ASK51-Treadmill-review.rbxlx (7,536,199 bytes, SHA-256 c077f7a4f2636db73fcae730ba816943c2bb94dccdd897acbdf391f6cf28080e):
  npm test 362/0; two-client Studio session: both players bought tiers (16 and 11) through the real remote, each client saw the
  other's replicated sign, paint and pad and built its own outline, light and wisps; 13 embedded specs pass (TrainingStations 2,855);
  TrainingFx client spec 43. Managed Studio closed.

- Office review (Dee) passed for 373a1c3. Opened [PR #17](https://github.com/Bwesthacks100/SpitaBrainrot/pull/17) against main.

## Next step
agent_reco play-tests and reviews PR #17, decides whether the sign should show the next tier's requirement, then merges. No publishing. After it passes: push and open "PR #17: ..." against Bwesthacks100/SpitaBrainrot main.

## Open decisions
- Real-device frame rate not measured (budget: at most 3 emitters, ~20 particles/s, 1 Highlight, 1 light per near station).
- The bolt is the glyph "ϟ" (renders in Studio through the font fallback); swap Config.Training.Sign.Bolt if a device lacks it.

## How to test
npm test; python3 tools/build_place.py build/<fresh>.rbxlx; launch a managed Studio copy; in Play require TrainingStationsSpec
(server); add tests/studio/TrainingFx.spec.luau as a ModuleScript in ReplicatedStorage in edit mode, then require it from the
client. Look at tiers with WorldBuilder.setTrainingTier(slot, "Treadmill", 1/6/11/16).

## Previous task handoff (ASK-50, inherited)


Task: signage replacements, training projectile and existing release audio; one PR after office review.

## Done
- 4ec4624: asset audit and scope checkpoint; base fe30225 includes merged #15.
- 2c423dc: sanitized two display assets, live GUI paths preserved, eight raised inert campsite displays, first alley gate only; server-confirmed training shot and existing launch SFX.
- 44f6e2a: signage and shot tuning in Config.Signage / Config.TrainingShot, one key per line.
- Ivo round 1: old camp SignPosts and Zone 1 neon gate Posts hidden only once a model dresses the sign (fallback keeps them); SpitTarget is an invisible aim point on the platform mesh's bullseye; release offset capped at 40% of each clip's TimeLength (0 while unknown); SpitAudio spec reads Config.
- Fence candidate compared visually; existing Wood perimeter kept.
- On the final build: npm test 357/0; all 13 embedded Studio specs pass; SpitAudio and TrainingShot client specs pass; live release check. Details: docs/ASK-50-VERIFICATION.md, state/TESTS.md T-069.
- Screenshots: docs/screenshots/ask-50 (campsite, alley, platform-target). Managed Studio closed; user's own session untouched.

## Artifact
build/ASK50-Signage-20261224-final.rbxlx (7,520,069 bytes).
SHA256 3888abc8ee6d5bca3e332d3dd9e7cf3cca0eb8fe844f081f2d25142ee70dcfcd (a fresh rebuild of HEAD source matches).
User selected worktree-only delivery; do not copy outside worktree.

- agent_reco's play-test follow-up (2026-12-24): the camp sign stands 9 studs outside the entrance edge (clear of the front fence) on two brown pillars from the ground to its legs; the live title, owner and $/sec are left-aligned inside the display's inner panel (carrier 21x7 at Y19.5; model still spans Y8-28). The first alley gate's totems stand on brown non-colliding pillars to the floor. Both only when the display model loads; the fallback builds the original sign and gate.
- Office review (Ivo) passed for e8f1968. Pushed to origin (SpitaBrainrot) and opened [PR #16 Signage Upgrade](https://github.com/Bwesthacks100/SpitaBrainrot/pull/16).

## Exact next step / open decisions
agent_reco play-tests the pillar follow-up on PR #16, then reviews and merges. No publishing.
Open: nobody has listened to the release audio with the offset; private VitalSpacefun display rights unverified.

## How to test
npm test; python3 tools/build_place.py build/<fresh-name>.rbxlx. Launch a managed Studio (manage_instance launch, local_file). Run the embedded specs, and the SpitAudio and TrainingShot client specs in the client. Charge/release on own base platform in two clients. Inspect all camp signs and only first alley gate.

## Previous task handoff (inherited)

# ASK-47 · PR #16 Progression: treadmill, spit platform, 3-lane economy, WalkSpeed soft cap, Zone 12 rebirth

Task for agent_reco on `agent-office-ask-47-spit-a-brainrot-pr-16-progression-and`, branched from origin/main bda25ee (PR #14 merged).
Phase 1 (read-only audit and proposed config) was reported to Pam at 23:26:27Z on 2026-12-23, and agent_reco's approval was relayed at 23:28:56Z,
both before this branch existed. The original report and the messages are in docs/ask-47-phase1/ (GATE-EVIDENCE.md has the timeline).
The approved plan:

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
   Prestige keeps its old scope for creatures (they and their pads stay); it resets cash, Power, Speed and both tiers.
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
  Pacing sim (Run 1): Z3 4.3 min, Z12 51.5 min, rebirth 66.7 min at the time (cash goal incl. the 900 s pacing floor; now 120 s, see below).
- 1ca7f33, 23c8ca4: Studio specs (Training, TrainingStations; Economy/Progression/Chase updated), HUD moved off the guide card.
- 9ac16ed + final commit: screenshots (docs/screenshots/ask-47), one-decimal popups, asset audit, TESTS T-068, DECISIONS, CURRENT.
- Verified (state/TESTS.md T-068): npm test 344/344; on the final build the eight gameplay specs and TrainingSpec 0 failures,
  TrainingStations 2373, StationChests 1157, ZoneAssetParts 4085, ShopModels 55952; WorldBoundary, WorldVisuals and the 11
  client specs on a scratch copy; live treadmill, platform, capped chase, two players, save/rejoin and rebirth.

- Review round (Wren): docs/ASK-47-PHASE1-AUDIT.md (treadmill inventory, current-system audit, module choice, scaling units,
  pacing table; written during review, not the original Phase 1 message). TrainingFx belt texture leak fixed, with a client
  spec (11 checks, failed on the old code). Prestige keeps creatures again (Node contract + Progression.spec check).
  npm test 345/345; final build specs all pass (state/TESTS.md T-068, review round).
- Re-check round (Wren): docs/ask-47-phase1/ holds the original Phase 1 report (byte-for-byte, with its screenshot) and
  GATE-EVIDENCE.md with the timeline and the approval messages verbatim. The income deviation (cost x3.2/tier, income x5/zone,
  about x2.5-2.8/tier) was approved by agent_reco as decision 5 before Phase 2. Docs only; no code changed.

- 23eeb1d added the Phase 1 evidence. bd6ceca recorded [PR #15](https://github.com/Bwesthacks100/SpitaBrainrot/pull/15).
- The PR follow-up lowers `RebirthPaceSeconds` from 900 to 120 and derives the panel text from Config.
  Run 1 opens Zone 12 at 51.5 min and reaches rebirth at 53.7 min. All 345 Node tests and 13 embedded Studio specs passed.
  See `state/TESTS.md` T-068a for the cash threshold, client display and retraining estimates.

## Ada review follow-up
- `c8b22bc` shipped the pacing change to PR #15. agent_reco resumed work after the pause.
- Rebirth now checks the non-exclusive IDs behind the preview count. An addition or replacement requires a fresh preview.
  Only offering your own creature, a reservation or a pending transfer blocks rebirth for trade reasons.
- Training preserves migrated values at or above either cap. Both speed hints direct players to the treadmill.
- `state/TESTS.md` T-068b records the regressions, two-player checks and final build. No implementation blockers.
  Studio texture warnings left platform appearance unverified.

Next step is Ada’s re-check of [PR #15](https://github.com/Bwesthacks100/SpitaBrainrot/pull/15).

## Decisions
No open decisions. Through Pam, agent_reco confirmed the two-minute cash floor, free qualifying tiers for veteran saves,
glow-trim platform colours, WalkMin 20 and the approved income scaling. Prestige keeps creatures. Rebirth resets non-exclusives.

## Play-test checklist
- Zones 1-3 onboarding: a new player reaches Zone 3 in about 4-5 minutes by alternating treadmill, platform and short spits.
- WalkSpeed cap: at high speed in early zones the run tops out near 120 studs/s and still feels controllable; the wall slows to match.
- Upgrade gating: tier buttons show "Train to N" until the stat is reached, then the price; lobby shops and station prompts both sell.
- Rebirth: needs a Zone 12 catch plus the cash goal; the warning lists the creature reset; only exclusives remain afterwards.
- Rejoin persistence: speed, power and both tiers come back after leaving (published place with DataStore access).

## How to test
Run `npm test` (352 tests) and `python3 tools/build_place.py build/SpitABrainrot-ASK47-Review.rbxlx`. Open the file in Studio and run the server specs in Play.
require(ServerScriptService.TrainingStationsSpec) (2373), StationChestsSpec (1157), ZoneAssetPartsSpec (4085), ShopModelsSpec (55952),
and require(...)() for TrainingSpec and the eight gameplay specs (0 failures). Stand on your treadmill / platform behind your base.

## Verified build
`/home/bbs/git/worktrees/SpitaBrainrot/agent-office-ask-47-spit-a-brainrot-pr-16-progression-and/build/SpitABrainrot-ASK47-Review.rbxlx`,
SHA-256 `7794ff6b959024849b686359426fb05b511fbb6b279ed4c0f16838908f248336` (7,435,651 bytes).
