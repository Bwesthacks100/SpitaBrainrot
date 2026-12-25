# ASK-55 — PR #20 (first planned as #21): show the Volcano and Alien world events

Task (agent_reco, ad hoc): world events volcano and alien only tint the screen and shower particles; nothing is
modelled. Part a (client-side, driven by the existing WorldEvent attributes): a volcano eruption at the plaza fountain
(lava/smoke, glow, light shake, sound) and an alien ship (asset 93095867317942) that flies in, lands with a beam, aliens
(asset 4709665913) idle near it, then it leaves. Mobile budget, full cleanup, assets in assets/world-events + manifest.
Part b (aliens carrying catchable monsters): proposal only, to Pam via tell_pam; wait for approval, do not build.
Eve works on her PR in parallel (now titled PR #21) (leaderboard, station prompts, spit styles, speed, camera): stay out of those.
PR title was "PR #21: ...", retitled "PR #20: ..." to match GitHub. Branched from origin/main cb7b239.

## Done
- Told Pam the file list (Config block after WorldEventLooks, EventsClient start call, build/project/manifest, new files).
- d21abbd: asset audit (raw InsertService load: 0 scripts in both), cleaned copies in assets/world-events,
  default.project.json + tools/build_place.py (Assets.WorldEvents), manifest `worldEventModels`.
- 844d3e3: Config.WorldEventScenes + src/client/WorldEventScenes.luau, started from EventsClient.start.
- f4cb992: stepped basalt cone, base-centred BulkMoveTo mover with alien yaw, elapsed from Config.Events.WorldDuration,
  client Studio spec tests/studio/WorldEventScenes.spec.luau, 4 node tests.
- a241f74: landing spot between the Trade and Mutation pads, hover 22, ship x1.6; screenshots docs/screenshots/ask-55.
- Docs: ZONE-ASSET-AUDIT (ASK-55 section), ASSET-INVENTORY, state/DECISIONS, TESTS T-074, CURRENT.
- Verified: npm test 375/0; client spec 39 checks; 9 server specs 0 failures; no runtime errors; phone profile.
- Part b proposal sent to Pam (per-player claims, zone-based creature, storage respected, 2 per event, deterministic
  shared AlienPath + server-owned prompts, quota persisted, rate limited). Waiting for approval; nothing built.

- 5c2146d: the ship leaves from where it is when the event ends mid-arrival (was a jump to the landing spot); spec case.
- Final build build/Ask55final.rbxlx (SHA-256 0aca474246c1...): client spec 39 checks, 9 server specs 0 failures.

- c9408fe (review, Xan): shake rechecks reduced motion and the shake setting every frame of a pulse; spec toggles both
  mid-pulse. Client spec 43 checks; two-client multiplayer run (mid-event join, server-driven start/end) recorded in T-074.

- Office review (Xan) passed for ebabcf6. Opened [the PR](https://github.com/Bwesthacks100/SpitaBrainrot/pull/20) against main, titled "PR #21: ..."; GitHub numbered it #20 (Eve's PR was not open yet), so agent_reco chose to retitle
  it "PR #20: visible Volcano and Alien Visit world events (+ Events countdown fix) (ASK-55)". Eve's becomes "PR #21: ...".

## In progress
- Nothing.

## Next step
- agent_reco reviews and merges PR #20. Then part b as the next PR from main; post the plan first.

## Open decisions
- None. Part b approved by agent_reco (all five recommendations: per-player claims, best zone + 1 rarity, no catch
  with full storage, 2 per event, separate PR #22 after #21 merges). Build it from main after #21 merges; post the plan first.

## How to test
- `npm test`
- Studio: `python3 tools/build_place.py build/Check.rbxlx`, launch a managed copy, check
  `require(Config).WorldEventScenes` exists (stale autosave trap). With Play stopped, add the spec file as
  ReplicatedStorage.WorldEventScenesSpec (execute_luau, Source = file text). Start Play; in the client
  `task.spawn(function() _G.R = require(game.ReplicatedStorage.WorldEventScenesSpec) end)` and poll `_G.R` (~30 s).
- Live look: on the server `workspace:SetAttribute("WorldEventEnds", os.time() + 300)` then
  `workspace:SetAttribute("WorldEvent", "volcano")` (or "alien"); set WorldEvent to nil to end it.

# ASK-54 — PR #20: Spit a Brainrot upgrades batch

Task (agent_reco, ad hoc): one batch PR titled "PR #20: ...", branched from a freshly fetched origin/main (cb7b239).
Parallel workers named in the brief: Nia (PR #17 treadmill tiers), Rex (PR #18 alley 24->32), Pia (PR #19 labels).
All three are already merged into main (7371e7e, 7025ada, cb7b239), so this branch builds on them.

BUILD: 1 no upgrade prompt on spit trainer/treadmill (shops only) · 2 face bubbles match skin colour · 3 tutorial order
spit -> collect -> treadmill -> spit trainer (HOLD hint on arrival) -> Speed shop -> Spit shop · 4 "Equip best" next to
"no space" · 5 base walk speed +35% · 7 camera straight down the hallway · 9 rectangle launch pad from AlleyWidth ·
11 spit sound -20% above spit level 400 · 12 plain prompt fixes for the plaza stations.
RESEARCH (sent to Pam, waiting for approval before building): 6 leaderboard · 8 spit style notice + bonuses ·
10 volcano / events · 12 explanation.

## Done
- Research report sent to Pam (6, 8, 10, 12).
- 3168ea8 #1 + #3: station prompts removed, buy only at the shop counter; 9-step guide, HOLD hint on the trainer.
- adc4ecd #2: cheeks use BodyColors.HeadColor3 (else head colour).
- b04397a #11: Config.SpitAudio QuietAbovePower 400 / QuietVolumeScale 0.8; shots carry `power`.
- 8f451b6 #7: CameraRig.flightEye on the alley axis (no reduced-motion side view); faceAlley on pad charge / hand-back.
- f03fd65 #5: Config.WalkCap.BaseWalkSpeed 21.6 (16 + 35%) via StarterPlayer + CharacterAdded; chase curve unchanged.
- 493e05a #9: LaunchMath.padSpec rectangle (AlleyWidth - 2 x PadWallGap by PadDepth 12); launch X clamped to the pad.
- 4b862f6 #12: every plaza station has an Open prompt; Store/Passes/VIP -> store, Trade/Mailbox/Rankings -> social tab,
  Events -> events.
- 975ebf6 #4: EconomyLogic.equipBest + "equipBest" action; button beside "No space available" (ChaseHud, Items).
- f3095f3 #7 follow-up: the reveal turn toward home used a CFrame lerp that swung through a side view; it now lifts
  over the top on the alley axis (sideways share 0.00 on every sampled frame). Items Equip best moved inside the panel.
- dc7ee17: faceAlley only when the charge starts on the launch pad; screenshots docs/screenshots/ask-54; TESTS T-073;
  DECISIONS.
- npm test 380/0. Studio: 9 gameplay specs 0 failures, TrainingStationsSpec 2733 checks, Animator + SpitAudio client
  specs PASS, live checks per T-073. Screenshots shared.

- Approved follow-ups from Pam: 3558728 #10(a) (EventsMath.nextAfter + re-sync on event start/end, server only);
  073d0bd #6 (top 100, headline boards first, plaza Rankings board, leaderstats, cached names); e821252 #8 (style
  notice, Spit shop style list, bonuses behind SpitBonusEnabled = 0); e37847d (board on posts, only filled rows
  scroll, notice waits out a chase). npm test 382/0; Studio specs all 0 failures (TESTS T-073).

- 03b393f: checked against the merged #17/#18 (origin/main still cb7b239 = branch base, no rebase needed). The pad
  was under the Grassland idols, first torches and vine panels: PadWallGap 2 (28 x 12), TikiAt 20, TorchFrom 27.
  All 13 embedded specs pass on build/Check54f; npm test 382/0.

## In progress
- Waiting for the office review of the final commit.

## Next step
- On review pass: open "PR #20: ..." against main listing every item and its status (#10 b/c are Bo's PR #21).

## Open decisions
- #5: decided by agent_reco: WalkMin stays 20 (no chase speed change); walking 21.6 outside the chase.
- #8 bonuses are off until the owner sets Config.SpitStyleBonus.SpitBonusEnabled = 1.

## How to test
- `npm test`
- Studio: `python3 tools/build_place.py build/<name>.rbxlx`, launch a managed copy (lessons 20/57); client specs per lesson 60.
