# ASK-55 — PR #21: show the Volcano and Alien world events

Task (agent_reco, ad hoc): world events volcano and alien only tint the screen and shower particles; nothing is
modelled. Part a (client-side, driven by the existing WorldEvent attributes): a volcano eruption at the plaza fountain
(lava/smoke, glow, light shake, sound) and an alien ship (asset 93095867317942) that flies in, lands with a beam, aliens
(asset 4709665913) idle near it, then it leaves. Mobile budget, full cleanup, assets in assets/world-events + manifest.
Part b (aliens carrying catchable monsters): proposal only, to Pam via tell_pam; wait for approval, do not build.
Eve works on PR #20 in parallel (leaderboard, station prompts, spit styles, speed, camera): stay out of those.
PR title "PR #21: ...". Branched from origin/main cb7b239.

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

## In progress
- Events countdown fix (Pam's assignment): EventsMath.upcoming skips the running event; startEvent/endEvent syncAll().
  Node tests pass; live check with a shortened schedule in a Studio copy.

## Next step
- PR title and body for review: docs/ASK-55-PR-DRAFT.md (post the body from there with `gh pr create --base main`).
- Commit the countdown fix, READY_FOR_REVIEW; after the office review passes open "PR #21: ..." against main.
- Then PR #22 (part b) from main once #21 is merged.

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
