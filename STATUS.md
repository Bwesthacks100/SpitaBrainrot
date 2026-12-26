# ASK-67 - Lighting.Technology = Voxel

Branch agent-office-ask-67-lighting-technology-set-explicitly-to, based on origin/main c25aded. DECIDED: agent_reco chose A (drop). PR https://github.com/Bwesthacks100/SpitaBrainrot/pull/29 closed unmerged; branch kept for evidence only; no publish. Store, products, IDs, DataService and the alley guard are untouched.

## Done
- 3194737: tools/build_place.py writes Technology = 1 (Voxel) on Lighting (the only way: scripts cannot read or set it); tests/node/run.js regex updated and a new test builds the place and checks the Lighting item. npm test 448 pass.
- Verified in separate managed Studios (T-081): main vs Voxel, 17 fixed cameras, all 12 zones, plaza, auras, treadmill, SB_Bricks/SB_Grass.

## Finding (needs agent_reco)
Voxel alone is NOT look-neutral. With no Technology in the file, Studio's migration adds Lighting children ColorGrading (Retro tonemapper) and Bloom (Intensity 0). With Technology = 1 it does not, so: AlleyMaterialsSpec fails (6630 lines vs 6632, exactly those two children) and the look changes (outdoors darker; Uncommon, Rare, Epic much brighter).
Option B (also write ColorGrading Retro and Bloom 0 into the place Lighting): AlleyMaterialsSpec passes unedited (17,288), plaza, SB walls and Uncommon match main, but Rare and Epic stay brighter. Investigated (T-081): the migration attributes, Technology = 5 and forcing the original-technology marker do not reproduce main's Rare/Epic look; only a file with no Technology does, so no in-scope file change can keep the look and still set Voxel. Recommendation: A (drop), or B with the Rare/Epic change accepted.

## Next
agent_reco picks: A drop it, B ship option B (needs sign-off for the two Lighting children and the Rare/Epic change), C investigate Rare/Epic first. Then rerun npm test, rebuild, all Studio specs and a solo playtest, and open the PR against main after review.
Test: `npm test`; `python3 tools/build_place.py`; launch in a separate managed Studio; solo playtest; require(ServerScriptService.AlleyMaterialsSpec).
Migration dialog: observed on main, absent on this branch (T-081). Not checked: phone, console, 8 players, framerate.

--- Previous status ---

# ASK-66 - Income 3 Hours (mission "Spit shop build, part one", task 3 of 3)

Branch agent-office-ask-66-income-3-hours, based on the ASK-65 branch. Pushed; mission PR opened (https://github.com/Bwesthacks100/SpitaBrainrot/pull/28), not merged. No publish, no Robux, no IDs. Alley and guard hashes unedited; RulesVerified 0.

## Done
- Config: income_3h 199 (Timer income, 10800 s, disabled, no Id); income_hour has Timer income.
- StoreLogic: timerOf, one shared timer and cap, income/speed multiply once per timer, snapshot by timer, clean folds old timed.income_hour.
- Tests: Node 440 pass; Studio specs 0 failures on the rebuilt file (T-080). Docs: SPIT-SHOP-PLAN 9.1, STORE-GO-LIVE rows.

## Next
Wait for the re-check; the PR stays unmerged.
QuantumShops now passes (main 18, treadmill 18); all 37 spec files verified.
Not checked: no screenshot or Store-panel run.

--- Previous status ---

# ASK-65 - Starter Pack and Value Bundle (mission "Spit shop build, part one", task 2 of 3)

Branch agent-office-ask-65-starter-pack-and-value-bundle-mission, based on the ASK-64 branch. No push, no PR, no publish, no Robux.
Alley / DataService / every ID untouched; alley guard hashes unedited; RulesVerified 0.

## Done
- Config.Products: starter_pack 329, value_bundle 999, value_upgrade 749 (Enabled=false, Id=nil); TargetPrice on the 12 singles; optional `Needs` / `Unless` fields.
- StoreLogic.canPrompt hides a bundle whose Includes are all owned, applies Needs / Unless; snapshot `parts` {key, name, owned}. StoreService returns `not_needed`. StoreClient shows "includes: ... (owned)" and hides rows that do not fit.
- Review fix: StoreRow.luau (pure row text and visibility), direct pack owners no longer see the pack, part labels kept with owned and disabled status, rendered-row test.
- Tests: Node 438 pass; Studio StoreSpec and EconomySpec 0 failures (managed copy). docs/STORE-GO-LIVE.md 5.1c; state/TESTS.md T-079.

## Next
Task 3 (Income 3 Hours) builds on this branch.
Not checked: no Store-panel screenshot (client UI not run); Income Hour is once per pack (two hours with Rookie Kit plus Starter Pack).

--- Previous status ---

# ASK-64 — Trail styles and Rookie Kit (mission "Spit shop build, part one", task 1 of 3)

Branch agent-office-ask-64-trail-styles-and-rookie-kit-mission, based on main. No push, no PR, no publish, no Robux.
Alley / WorldBuilder / ZoneAssetParts / DataService save-timeout untouched; alley guard hashes unedited.

## Done
- WorldData: `paid` flag, 4 rows appended after cosmic (neon_sunset, pixel_pulse, cherry_blossom, candy_pop).
- EconomyLogic: paid styles are entitlement-only (locked at bestDistance = math.huge), snapshot sends `store = true` and no zone.
- SpitStyle.LOOKS: comet, pixel, petals, candy (existing Low / reduced-motion scaling). ShopClient: "(Store)" label.
- Config.Products: rookie_kit 49, neon_sunset 99, pixel_pulse 99, cherry_blossom 149, trail_set 249 (all Enabled=false, Id=nil; RulesVerified 0). Config.Store wording relaxed (bundle discounts allowed, no "% off" text).
- StoreLogic: `store.granted` (flag "<pass>/<grant>"), bundles (Styles / Includes / Grants), once-only grants, refund revoke (kept if another owned pass or the calendar covers it; equipped revoked style falls back to basic). Types.store.granted added; `clean` backfills it, so no data version bump.
- docs/STORE-GO-LIVE.md: section 5.1b and ID table rows.
- Review fix: shaped sprites for pixel / petals / candy (no art ids), long comet Trail, verified in the managed Studio copy; state/TESTS.md T-078, TASKS.md row and CURRENT.md updated.
- Tests: Node 430 pass (store.test.js, run.js, mirrors). Studio StoreSpec and EconomySpec: 0 failures in a separate managed Studio copy (empty Baseplate, modules imported; not agent_reco's place).

## Next
Task 2 (Starter Pack, Value Bundle) builds on `Includes`, which StoreLogic already supports and tests (no product row uses it yet).
Not checked: no Studio screenshot of the Spit shop list or the trails (no client UI run); simulate_mouse_input unusable in Play.

--- Previous status ---

# ASK-62 — Rarity aura system for creatures

Base: origin/main 55f26ea (PR #25 merged). Branch agent-office-ask-62-rarity-aura-system-for-creature-models. Do not merge; no publish, no Robux, offers stay disabled.
Out of scope, untouched: spit alley/hallway (AlleyMaterialsSpec 17,288 unchanged), store, Quantum, products, DataService. No server file changed.

## Done
- 86a7817 Config.RarityAura + Config.RarityAuraTuning, src/client/RarityAuras.luau, Bootstrap wiring.
- a0d4265 tests/node/auras.js (7 tests), tests/studio/RarityAuras.spec.luau.
- b2a86cc fix: a destroyed creature's aura was pooled and then destroyed (deferred untrack).
- 0706444 strength tuned in a playtest (local light, clear outline, slower sparkles).
- a1c9d72 distance from a cached root part (no CFrame per creature per check); 53b7f01 spec allocation check.
- Records: state/TESTS.md T-078, DECISIONS, TASKS, CURRENT; screenshots docs/screenshots/ask-62.
- 36335e8 merged origin/main (PR #26, docs only).
- 11b9651 review (Hana): Secret on; late CreatureId picked up; aura rebuilt when the root changes; spec 251 checks; T-078a incl. a 2-client multiplayer check.

## Next
PR opened: [PR #27](https://github.com/Bwesthacks100/SpitaBrainrot/pull/27) against main, not merged; re-check requested. Open decision for agent_reco: the Secret aura is on but faint (dark purple); Common..Mythic off; each is one Enabled flag.

How to test: `npm test` (429); `python3 tools/build_place.py`; open build/SpitABrainrot.rbxlx in a separate managed Studio, solo Play, run the 16 embedded server specs. Client spec: build a copy with tests/studio/RarityAuras.spec.luau as a ModuleScript (or wrap it in eval_client_runtime) and run it on the client (251 checks). To see auras: put a Godly/Divine creature on a pad (EconomyLogic.place + EconomyService.refresh on the server).
Not checked: the real 3D monster models (not imported yet); phone/tablet/console; 3 to 8 players (2 clients checked); framerate profile.

--- Previous status ---

# ASK-61 — Spit path shop plan (docs only)

Base: main 55f26ea. Branch agent-office-ask-61-spit-path-shop-design-mission-spit-path. Do not merge; no code, no product IDs, no publish, no Robux; every offer stays disabled.

## Done
- docs/SPIT-SHOP-PLAN.md: first purchase (Rookie Kit 49), Starter Pack 329, Value Bundle 999 / upgrade 749, cosmetic trails (99/99/149, set 249), Second Wind revive (29 / 69, 3 a day for everyone, free route via first spit + playtime p5/p15), Income 3 Hours (shared timer), online-only durable gift credits, daily double and streak saver (both rejected), season pass outline, ranked build order, Creator Dashboard table (8 passes, 8 developer products), alley "parts touched" line for every item (none of the alley).
- npm test: 422 passed, alley guard hashes untouched.
- Review fix (Bo): Power/Calm Wall/Luck hours, speed hour in Starter, paid daily double, streak saver and paid season cash rejected; Second Wind gets 1 free revive a day; durable two-step gift credit; entitlement-only unlock for paid styles; season is a tab in the Events panel; revive buttons sit in ChaseHud.captured.

- Review fix 2 (Bo): free route to all 3 revives, durable online-only gift credit state machine, shared income timer to avoid 4x, STATUS values.

- Review fix 3 (Bo): gift recovery keeps the reservation on unknown/failed reads, (superseded by fix 4), adds timeout/late-write test cases.

- Review fix 4 (Sol): gift recovery is roll-forward only (no cross-profile abort fence); release only after a 24 h quiescence plus durable read; DataService changes named; late-write tests kept.

- Review fix 5 (Sol): no automatic gift release at all; credit stays bound to its friend until delivery is proven; recovery tests updated.

## Next
PR opened: [PR #26](https://github.com/Bwesthacks100/SpitaBrainrot/pull/26) against main, titled "Spit path shop plan". Content review passed at 9d58db0. Not merged by me; waiting for agent_reco.
Not checked: Roblox rules re-read in a signed-in Hub; revive gap and prices are not simulated or market-tested.

--- Previous status ---

# ASK-60 (PR #25) — Make every reward claim work (Events panel)

Base: origin/main a85a188 (PR #23 and #24 merged). Branch agent-office-ask-60-fixing-spitabrainrot-reward-claiming-pr. Do not merge; no publish, no Robux, offers stay disabled.
Out of scope, untouched: spit alley, store/Quantum code, DataService save/lease/receipt save-timeout code, product IDs.

## Root cause (reproduced in a managed Studio copy)
Studio/unpublished place: the DataStore load fails, so the profile is read-only. EventsService refused every claim with `no_profile`, but the snapshot came from the temporary default profile, so the buttons were green. The only feedback was the HUD banner under the open Events panel.

## Done
- 5c42b9d STATUS with the repro.
- fec54df DataService Studio session store + mode(); EventsService replies/resync/snapshot mode; EventsLogic one chest rule; EventsClient buttonState, pending, status line, mode banner; SocialService.checkAchievements returns/exposed; Node mirrors + 13 specs.
- 0e3f03e tests/studio/Rewards.spec.luau (embedded RewardsSpec), tests/studio/EventsPanel.spec.luau (client), Menus.badgesChanged, screenshots.
- 4a9f9fa rate limit before validation (junk requests limited too).
- Records: state/TESTS.md T-077, DECISIONS, TASKS, CURRENT.

- ad1832a review fix (Nia): at most one "rate" reply per player per window; flood tests; T-077a (live flood 1000 requests -> 13 replies; all 16 specs pass on Ask60e).

## Next
PR opened: [PR #25](https://github.com/Bwesthacks100/SpitaBrainrot/pull/25) against main. Not merged by me; waiting for the re-check and agent_reco's review.

How to test: `npm test` (422); `python3 tools/build_place.py build/X.rbxlx`; open it in a separate Studio, solo Play; client spec first (tests/studio/EventsPanel.spec.luau via eval_client_runtime), then `require(game.ServerScriptService.RewardsSpec)()` and the other specs (QuantumSpec leaves the player unloaded).
Not checked: real mouse/touch/gamepad click on the buttons; a published place / real DataStore; real-clock rollover; multi-player server.

--- Previous status ---

# ASK-59 (PR #24) — Material upgrade from Creator Store asset 8222649062

Base: origin/main a742650 (PR #23 merged). Branch agent-office-ask-59-pr-24-spitabrainrot-roblox-material. Do not merge; no publish, no Robux, offers stay disabled.
Hard rule kept: the spit alley (Workspace.Alley incl. zones, SafeLine, Lobby.LaunchPad) and Lighting are unchanged.

## Done
- Asset inspected in a throwaway Studio: 8 MaterialVariants, 0 scripts, IsPublicDomain = true, creator nootnootMM, price 0. Texture sizes unreadable (no permission, anonymous download 401).
- Kept SB_Grass (boundary ground) and SB_Bricks (four boundary walls). SB_Wood/SB_WoodPlanks tried and dropped: too dark (docs/screenshots/ask-58/rejected-wood-*.png).
- Config.MaterialUpgrade, src/shared/MaterialUpgrade.luau, WorldBuilder.applyMaterialUpgrade, src/client/MaterialQuality.luau (graphics 1 clears the names).
- tests/studio/AlleyMaterials.spec.luau (embedded), tests/studio/MaterialQuality.spec.luau (client), tests/node/materials.js. npm test 409 passed.
- Final build build/SpitABrainrot.rbxlx: 8,244,328 bytes, sha256 1041bc3980f77c076a8526fa6398a1ee34cc75a0c95893f6f074afb0cb9fa558 (all server specs rerun on it). Studio run in state/TESTS.md T-076.
- Docs: docs/ASSET-INVENTORY.md and docs/ZONE-ASSET-AUDIT.md (ASK-58), state/DECISIONS.md, state/CURRENT.md.

## Next
PR opened: [PR #24](https://github.com/Bwesthacks100/SpitaBrainrot/pull/24) against main. Review passed for 43b2499. Not merged by me; waiting for agent_reco's review and the open decision on plaza/lobby floors.

How to test: `npm test`; `python3 tools/build_place.py`; open build/SpitABrainrot.rbxlx in a separate Studio, solo Play, `require(game.ServerScriptService.AlleyMaterialsSpec)` (17,288 checks).
Not checked: phone, tablet, console, a real 8-player server; framerate; texture dimensions; texture provenance beyond the public-domain flag; plaza/lobby floors (left plain).

--- Previous status ---

# ASK-57 — Store go-live prep, task 2 of 2: real-money test plan

Doc only: docs/ROBUX-TEST-PLAN.md (builds on docs/STORE-GO-LIVE.md, left unchanged). No code, tests, purchase or publish.
Done: prerequisites/budget (21 purchases), 16-entry cases (P/T/H/C), failure cases (F), DataStore checks (D),
switch-on steps with RulesVerified=1 last, 37-row pass/fail table, sign-off, Not checked.
Next: re-review fixes (F-02, rebirth access 4.2a, F-07 optional) then ONE mission PR against main (titled "Store go-live prep") describing task 1 and task 2.
PR opened: [the PR](https://github.com/Bwesthacks100/SpitaBrainrot/pull/22) "Store go-live prep" against main. Review passed for cd4a7fc.
Not checked: markdown not rendered in a browser (no renderer installed), nothing run against Roblox.

--- Previous status ---

# ASK-57 — Store go-live review (task 1 of 2)

Base: ask-56 branch (8e9a599; PR #22 not merged). Doc only: docs/STORE-GO-LIVE.md. No code, push or PR.
Done: review of 16 products, creature-feature analysis, must-change list (M1 Cash Pack -> Mutation Machine is paid
random; needs PolicyService gate or leave off), owner checklist, ID table. Next: task #2 real-money test plan.
Not checked: live Creator Hub, signed-in Roblox rules text, any purchase.

--- Previous status ---

# ASK-56 — Quantum Treadmill and Robux tier skips

Base: origin/main 92a4b482032d47ecc9f21041c04ea03610a1e401, fetched successfully 2026-12-26 UTC.
PR #21 is merged. No stack. Do not merge; stop at READY_FOR_REVIEW, then wait for office approval before final push/PR.

## Done
- Approved router skill installation; loaded economy/DataStore skills.
- Implemented disabled catalog, level-only multiplier, paid tier grants and pending overflow,
  serialized saves and rebirth persistence guard, both shop offers, actual-price lookup and confirmation.
- Imported audited static Quantum geometry, preserved collision footprint, added neon/nameplate/rotating preview.
- Catalog list attempted: missing Open Cloud key (game-pass:read, developer-product:read).
- Model metadata and isolated InsertService import succeeded; 1 mesh / 0 scripts.
- Setup and evidence: docs/ask-56/SETUP.md.

## Verification so far
- `npm test`: 391 passed, 0 failed (stale product/station count asserts updated for the 4 new products).
- Build `build/Ask56.rbxlx` (8,222,493 bytes, sha256 0d250563d47093bf651c0cdc67bb4806c9f35800ea3cab1167018e7c65ec4c9a)
  in isolated managed Studio solo play: QuantumSpec, StoreSpec, TrainingSpec, ProgressionSpec all 0 failures.
- Fixed neon rails (they ran across the belt); rebuilt and re-ran specs on that build.

## Visual fix (verified in isolated Studio solo play, Ask56.rbxlx)
- The imported marketplace mesh rendered only a seat and console, so it was removed (asset, Config.Quantum, build entry).
- Quantum now recolours the existing treadmill Visual (dark body, cyan neon) with rails taken from the Conveyor's
  size and CFrame (11 studs, on the belt edges); restore() returns the original colours and materials.
- Fixed `Vector3.zero()` call in the shop preview; the preview now frames the model from its bounding box.
- Verified in isolated Studio solo play (scripts patched in place from this branch): QuantumSpec incl. new rail and restore
  checks, StoreSpec, TrainingSpec, ProgressionSpec, EconomySpec, InterfaceSpec all 0 failures; TrainingStationsSpec,
  ShopModelsSpec, StationChestsSpec pass (no FAIL lines). Preview renders.
- Not run: both shop panels with offers (all offers disabled, so no price rows), the final 0.75 preview camera distance.

## Open decisions / blockers
Real pass/product IDs and experience-owner verification unavailable; all offers disabled.
No real spend. No live DataStore or Marketplace test authorized.

## How to test
npm test; python3 tools/build_place.py build/Ask56.rbxlx; isolated Studio QuantumSpec + existing specs.

--- Previous status ---

# ASK-54 — PR #21 — Spit a Brainrot upgrades batch

[PR #21](https://github.com/Bwesthacks100/SpitaBrainrot/pull/21) is open against main.

Rebased on `origin/main` at `93d85f1`, including [PR #20](https://github.com/Bwesthacks100/SpitaBrainrot/pull/20).
The duplicate countdown commit and its local revert were dropped. The Events station opens the existing
panel and `WorldEventScenes.start()` still runs. PR #20 owns the countdown and both event scenes.

## Completed

- **1 and 3** — Training upgrades are sold only at the Speed and Spit counters. The nine-step guide follows
  the first run and collection with treadmill, trainer (HOLD hint), Speed shop and Spit shop.
- **2 and 11** — Cheeks follow the player's face colour. Launch and training releases are 20% quieter above Power 400.
- **4** — Equip best appears beside “No space available” after a run and in Items. Weaker creatures return to storage,
  their cash is banked, and trade reservations stay intact.
- **5** — Normal walking is 21.6. The owner kept the chase minimum at 20.
- **6** — Top 100 with Longest spit, Rebirths, Lifetime money and Income/s first. The plaza board cycles through these
  four and adjusts its scroll speed to reach rank 100. The player list shows Longest Spit and Rebirths.
- **7** — The flight camera stays on the alley axis through the turn toward home.
- **8** — Four-second unlock notice and style list in the Spit shop. Bonuses remain off (`SpitBonusEnabled = 0`).
- **9** — A 28 × 12 pad follows the alley width with a two-stud clearance on each side. The Grassland idols and
  torches now start past its far edge. Launch X is clamped to the pad.
- **10** — PR #20 covers the countdown, Volcano and Alien Visit. Catchable monsters remain separate work.
- **12** — All 12 plaza stations have an Open prompt routed to the corresponding panel or tab.

## Verification

Run `npm test` and `python3 tools/build_place.py build/Ask54Final.rbxlx`.
See T-073 in `state/TESTS.md` and the screenshots under `docs/screenshots/ask-54`.

---

# ASK-55 — PR #20 (merged) — Volcano and Alien world events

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
  shared AlienPath + server-owned prompts, quota persisted, rate limited). Approved for a separate PR. See Open decisions below.

- 5c2146d: the ship leaves from where it is when the event ends mid-arrival (was a jump to the landing spot); spec case.
- Final build build/Ask55final.rbxlx (SHA-256 0aca474246c1...): client spec 39 checks, 9 server specs 0 failures.

- c9408fe (review, Xan): shake rechecks reduced motion and the shake setting every frame of a pulse; spec toggles both
  mid-pulse. Client spec 43 checks; two-client multiplayer run (mid-event join, server-driven start/end) recorded in T-074.

- Office review (Xan) passed for ebabcf6. Opened [the PR](https://github.com/Bwesthacks100/SpitaBrainrot/pull/20) against main, titled "PR #21: ..."; GitHub numbered it #20 (Eve's PR was not open yet), so agent_reco chose to retitle
  it "PR #20: visible Volcano and Alien Visit world events (+ Events countdown fix) (ASK-55)". Eve's becomes "PR #21: ...".

## In progress
- Nothing.

## Next step
- PR #20 merged at 93d85f1. Plan part b after #21 merges.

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
