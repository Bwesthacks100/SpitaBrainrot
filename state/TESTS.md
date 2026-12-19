# Evidence

Append one entry per check with ID, date, task, build, environment, command or steps, expected, actual, result and remaining defects.

## T-001 | 2026-12-18 | 01-Foundation + 02-Launch | commit on branch agent-office-ask-26-... | Node v22.22.1 (WSL)
Command: `npm test`
Expected: Rojo mapping valid, mapped files exist, each bootstrap guarded once, persistence guard rails, balance/rarity math, weak<normal<perfect at equal power, off-pad rejection, cancel handling.
Actual: 26 passed, 0 failed.
Result: PASSED for what it covers. Limits: JS mirror of Luau logic with constants parsed from Config.luau; source-text checks for bootstraps. No Luau was executed. Rojo, luau and selene are not installed, so Luau syntax/type checking has NOT been run.

## Pending (Studio) - not run, do not treat as passed
- P-001 Bootstrap runs exactly once on server and each client in a real place (Output shows one line each).
- P-002 Run `tests/studio/Launch.spec.luau` against the real Luau modules.
- P-003 Play Mode: hold/release with mouse, touch (device emulator) and gamepad; charge meter, animation, ball, trail, splash, counter, personal best.
- P-004 Camera recovery after reset mid-flight and after Reduced Motion toggle.
- P-005 Multiplayer (server + 2+ clients, 8-player cap): remote validation, off-pad rejection live.
- P-006 Output window inspection for errors/warnings; Luau type check.
- P-007 Save a .rbxlx and screenshots.
Why pending: the only connected Studio instance holds the owner's saved place `Spit_on_a Lucky_Wall.rbxl`; it was left untouched to avoid modifying existing user work.

## T-002 | 2026-12-18 | review fixes (Cy) | Node v22.22.1
Command: `npm test` -> 38 passed, 0 failed.
Covers: DataService lease mirror (idle renewal, takeover, stale save rejected, foreign-lock save/release fail, both UpdateAsync cancel-result variants), ProfileSync burst bound, source checks for Weld-based cheeks and flight-generation guarded camera recovery.
Limits: mirror + source checks only; no Luau executed.
- P-008 (pending, Studio) tests/studio/Animator.spec.luau: HumanoidRootPart stationary during charge.
- P-009 (pending, Studio) consecutive-shot camera test: second shot's camera not detached by first shot's watchdog.
- P-002 now also includes the lease cases in Launch.spec.luau.

## T-003 | 2026-12-18 | 03-Chase + 04-Banking | commit on branch agent-office-ask-27-... | Node v22.22.1 (WSL)
Command: `npm test` -> 79 passed, 0 failed (was 38).
Covers (JS mirror of ChaseMath/RunLogic/ShotLogic.clearCooldown/DataService.migrate, constants parsed from Config.luau): same distance -> same wall speed after a speed upgrade; longer shot -> faster wall; balance.md timelines; crossing-time interpolation; tie to runner; two independent runners (one wall passes the other runner harmlessly); win, loss, repeated finish events (x25), reset during reveal, disconnect in chase, stale run ID, finish before RUN, first-resolution-wins, each with inventory delta of exactly one or zero; capture removes only the pending reward; retry skips cooldown; migration keeps every existing field and an existing inventory; source checks for per-player records, server-set WalkSpeed, rate-limited claim, cleanup on death/reset/disconnect, dirty only on award, no inventory access outside RunLogic.
Limits: mirror + source checks only. No Luau executed or type-checked (rojo, luau, selene not installed). Client UI, camera, sound, arrow rotation sign and wall visuals were NOT seen running.
- P-010 (pending, Studio) tests/studio/Chase.spec.luau against real modules.
- P-011 (pending, Studio) Play Mode single player: shoot -> reveal -> 3,2,1,RUN! -> run home (win) and stand still (capture) -> immediate retry; Output clean.
- P-012 (pending, Studio, 2+ clients) two simultaneous runners: independent walls, one wall passing the other runner is harmless; disconnect mid-chase leaves no wall.
- P-013 (pending, Studio) reset/death during Flight, Reveal, Countdown, Escape: camera Custom, controls enabled, WalkSpeed restored, avatar unanchored (CameraRig.recover()).
- P-014 (pending, Studio) HUD: home arrow direction, proximity sound loudness, shake off with Reduced Motion, success panel (rarity, income, placement stub), capture squash and tip.
- Known risk to check in P-011: logical distance beyond AlleyLength (1200) has no floor; default power reaches only ~54 studs.

## T-004 | 2026-12-18 | review fixes (Rex) | Node v22.22.1
Command: `npm test` -> 92 passed, 0 failed.
Fixes covered: leaky movement budget against the last ACCEPTED position (`ChaseMath.acceptStep`, capped at ProgressSlack, region check) so idle-then-teleport, X=10000 / Y=10000 / NaN / Infinity finishes award nothing; one finish line = the visible SafeLine (`Config.World.SafeLineZ`, `ChaseMath.home()`) for runner and wall, no early-finish tolerance on the server; wall spawned on Reveal for every client and held until RUN; placement button wired to server remote `PlaceCreature` (rate-limited, validated, `RunLogic.place`); presentation data survives resolution (`rec.item`) so non-Common captures keep rarity and wall name; creature rolled on impact; avatar glides to impact on the server during Reveal.
New tests: service-level mirror of stepEscape (`stepEscapeMirror`), honest win finishing at z=12, stationary-then-teleport, banked-time cap, off-world positions, lag spike vs triple speed, full-loop mirror (win, captured retry, win -> inventory ids w1,w2), placement, source checks.
Limits: still JS mirrors and source checks; ChaseService itself and the complete Roblox loop have NOT run. The loop demonstration (P-011) is the blocking first action for the next worker with Studio access.

## T-005 | 2026-12-18 | review fixes round 3 (Rex) | Node v22.22.1
Command: `npm test` -> 94 passed, 0 failed.
Fixes: movement budget refills at exactly the authorised WalkSpeed (SpeedTolerance 1.0; start budget and bank cap = ProgressSlack 12, a one-off jitter allowance), so sustained 1.25x is not funded (landing 180 regression); Countdown and Escape entry call `placeAtImpact`, so a hitch that skips the Reveal glide cannot start the run at the pad (regression drives `advance` to 7.01 and checks the entry sequence ends at impact, plus source-order checks).
Limits unchanged: JS mirrors and source checks; the Roblox loop (P-011..P-014) has not run. Sustained-speed headroom is bounded by the 12-stud one-off allowance, which Studio must confirm does not reject honest runners under real replication.

## T-006 | 2026-12-18 | review fix round 4 (Rex) | Node v22.22.1
`npm test` passes (95 tests). ChaseService now seeds the walker with `bucket = Config.Chase.ProgressSlack` (was 0), matching mirror `newEscape` and T-005's description. New test: a 1.2-stud first sample after 0.05 s at speed 20 is accepted, and sustained 24 studs/s is eventually refused. Studio checks P-010..P-014 still pending.

## T-007 | 2026-12-18 | review fix round 5 (Ula) | Node v22.22.1
`npm test` -> 97 passed. `ChaseMath.acceptStep` now allows banked spare (<= ProgressSlack) PLUS the travel WalkSpeed authorises for the whole elapsed interval, then re-caps the bank, so an honest 20 studs in a 1 s sampling gap is accepted (was rolled back). Regressions: honest long gap, 30 studs/s refused, 10 s idle then one-frame teleport refused; earlier idle-teleport, off-world, sustained 1.25x/3x and startup-sample tests still pass. Still mirror-only; P-010..P-014 pending in Studio.

## T-008 | 2026-12-18 | Studio runtime evidence for 03/04 | commit b0dfa9b + DataService pcall fix | Roblox Studio (separate instances), Rojo NOT used
Environment: owner's open place untouched. A standalone place was generated from the branch sources (`gen.py` in the session scratchpad turned src/ and tests/studio/ into `SpitTest.rbxlx`: Shared, Server, Client folders, same layout as default.project.json) and opened as its own managed Studio instance. Unpublished place => DataStore unavailable => profiles are read-only defaults (inventory works in memory, nothing saved).
- P-010 PASSED: `ChaseSpec` and `LaunchSpec` run against the real modules in edit mode: ChaseSpec 0 failures, LaunchSpec 0 failures ("ALL PASS"). This also proves every module parses and requires.
- P-011 PASSED (solo Play Mode, server+client): shot -> flight -> Reveal (server glide z 0 -> -36 over ~1 s, anchored, WalkSpeed 0, CarriedCreature attached) -> Countdown (client HUD 3,2,1) -> Escape (unanchored, WalkSpeed 20) -> 
  * capture (stood still): captured ~1 s after RUN, runner frozen then returned to the pad (z=0), WalkSpeed back to 16, inventory 0.
  * win (MoveTo home): crossed the safe line (z~12), inventory 1 (Waffle Walrus, Common, distance 48), WalkSpeed 16, unanchored, wall gone.
  * retry after capture needed no cooldown wait (ShotRejected stayed nil).
  * wall present at Reveal (z -63 = front -61 + half thickness) and HELD through 3,2,1, moving only after RUN! (z -63 -> -59.2 -> -40); camera Scriptable through the countdown, Custom after RUN; wall removed on capture.
- Placement: valid id -> `true` once and `placed=true`; duplicate, unknown and numeric ids -> `false`; inventory unchanged (1).
- P-013 PARTIAL: reset (`LoadCharacter`) during Reveal: avatar unfrozen, WalkSpeed 16, no carry, inventory unchanged, camera Custom (Humanoid subject), no wall left. Death during Escape and control re-enable NOT exercised.
- P-012 PASSED for the core cases (multiplayer, 2 clients): two simultaneous runs with different shots (landing 48 and 40) had independent timelines; Player1 ran and banked (inv 1) while Player2's own wall ran and captured Player2 (inv 0); Player2's wall passed Player1's lane without effect. Player1 then left mid-chase: server log `run 2 cleaned up (reset)` and `(disconnect)`; client-2's copy of Player1's wall was removed.
- Output: only expected warning (`DataStore unavailable ... session is read-only`) and a Roblox ChatScript SetCore error from Studio's own CoreScripts. No errors from this project's scripts after the fix below.
- DEFECT FOUND AND FIXED: `DataStoreService:GetDataStore` threw in an unpublished place and was not pcall'd, so no profile existed. `DataService.realBackend` now pcalls it and returns a failing backend (read-only session). `npm test` 97/97.
- One unexplained observation: in the first win attempt (solo) the runner was captured although it had issued MoveTo; the next, instrumented attempt won. Not reproduced; the attempt before it also had the avatar on the pad. Treat the exact timing of client MoveTo vs. the escape start as a flakiness risk until repeated.
- NOT verified: HUD/arrow/proximity sound/shake appearance (no screenshots taken), reveal burst and wall visual look, success panel and capture squash appearance, Reduced Motion shake suppression, mobile/gamepad, death during Escape, controls re-enable, tie behaviour in the real engine, 8-player load, saved place for this implementation (generated file only, not published). P-014 stays pending.

## T-009 | 2026-12-18 | review round 6 (Dee) fixes + Studio re-verification | Node v22.22.1, Studio (separate instance)
`npm test` -> 102 passed. Fixes: (1) movement bank cap = `ProgressSlack(4) + WalkSpeed * MaxStallSeconds(1.0)` so an honest runner survives a replication stall where the server keeps sampling a stale position (mirror regressions: 60 stale samples at 60 Hz then a 20-stud catch-up accepted; a 5 s stall cannot fund 60 studs; idle-teleport, off-world, sustained 1.25x/3x still refused); (2) `placeLimiter` is module level and forgotten on PlayerRemoving; (3) ChaseHud is responsive: readouts and progress bar stack in a `UIListLayout` at the top (clear of the bottom touch controls), widths are scale-based with `UISizeConstraint` caps; (4) TASKS.md ledger restored from the foundation commit and updated; (5) found in Studio: `CameraRig.cinematic()` recovered an active flight camera and re-enabled the controls that Reveal had just disabled; Reveal now disables controls after `cinematic()`.
Studio (build generated by `npm run build:place` -> `build/SpitABrainrot.rbxlx`, git-ignored, opened as its own instance; owner's place untouched):
- ChaseSpec and LaunchSpec: 0 failures against the real modules.
- HUD bounds at iPhone 7 landscape (666x374) and portrait (374x666): rows 1-4 stacked with no overlap, all inside the viewport; success/capture panel inside both.
- P-013 completed: `PlayerModule` `controlsEnabled` is false during Reveal, true at Escape and after death during Escape; death during Escape: inventory unchanged (0 -> 0), new character unanchored, WalkSpeed 16, no carry, no walls, camera Custom with Humanoid subject, runCamera false.
- P-014 partly: screenshots reviewed of the Reveal banner ("Common! / Banana Bandito"), the Escape HUD (distance, red wall gap, arrow, progress bar, RUN!) and the success panel (SAFE! Toasty Toado, rarity colour, Income $1 / sec, Place on your base). Not captured: capture squash panel, wall mesh in frame, burst particles, proximity sound audibility, shake, Reduced Motion on, gamepad/console.
- The earlier unexplained capture is explained: those attempts' `MoveTo` target stopped before the safe line (z=9 < 12), so they could not finish. Runs with a target beyond z=12 won.
- Saved place: `build/SpitABrainrot.rbxlx` (reproducible via `npm run build:place`; not committed because build/ is git-ignored; not published).

## T-010 | 2026-12-18 | remaining P-014 observations (review round 7) | Studio, build/SpitABrainrot.rbxlx (commit f127886), separate instance
Method: client-side observer polling every 0.05-0.1 s plus screenshots; no code changes in this round.
- Gamepad input path: `simulate_keyboard_input` with `ButtonR2` (the key `InputController` binds through ContextActionService for hold/release) started and released a shot with no remote called by hand: Reveal, wall, escape and capture all followed.
- Rarity effect at impact: at Reveal a burst Part appeared at the impact point (z=-36, y=7) with a ParticleEmitter (lifetime 0.8-1.6 s) and a PointLight, plus the flight-landing splash (z=-36, y=1). Banner "Common! / <creature>" screenshot in T-009.
- Proximity sound: `WallProximity` Sound `IsLoaded=true`, `IsPlaying=true`; as the wall closed (wall z -55 -> -39 against the runner at -36) Volume rose 1.07 -> 1.48 and PlaybackSpeed 1.65 -> 1.99. Audibility itself cannot be observed with these tools; the sound is the placeholder `rbxasset://sounds/electronicpingshort.wav`.
- Shake: Humanoid.CameraOffset was non-zero and grew as the gap shrank (0.05 -> 0.33); with `reducedMotion=true` the maximum offset over a whole chase was 0.000. `ChaseHud.update` with gap 100 gives zero.
- Arrow direction at changed headings (home toward +Z): look +Z -> 0 deg, look +X (home on the right) -> +90, look -X -> -90, look away -> 180.
- Success on a winning run: the wall dissolved (Transparency 0.15 -> 0.97 and height 29.5 -> 4.7 over ~1 s) then was destroyed; a celebration burst with a PointLight appeared at the runner (z=18, y=8). Success panel screenshot in T-009.
- Capture: screenshot shows "SPLAT! / Angry Slime caught you / The creature got away. Try again! / Tip: a shorter shot gives you a slower wall." with the splat disc (cylinder, growing from 0.3 x 1 x 1 to ~9 wide) under the avatar; inventory delta 0; immediate retry as in T-008.
- Reduced Motion (ClientState.reducedMotion=true): banner first visible at full width 520 (no pop-in tween), capture panel first visible at its final 380x250 (no squash tween), max CameraOffset 0.
- Placement: server `RunLogic.place` -> `PlaceResult` -> the HUD button changes to "Placed! (income starts with Economy)" and becomes inactive (verified by firing it from the server for the awarded item). Remote-level placement was verified in T-008.
- LIMITS (not verified): simulated mouse clicks and a `ButtonA` press on a selected GuiButton did NOT activate any button, including the pre-existing Reduced Motion button, so GUI click/gamepad-A activation of "Place on your base" could not be exercised end to end here (the handler is `placeButton.Activated` -> `PlaceCreature`; tested in two halves above). No physical gamepad, console or tablet device was used; touch was only checked as layout bounds (T-009). Sound audibility is not observable. The 6 s result-panel timeout was temporarily raised in the client for one test (runtime only, not committed).

## T-011 | 2026-12-18 | 05-Economy + 06-World | Node v22.22.1 (WSL), branch agent-office-ask-28-...
Command: `npm test` -> 134 passed, 0 failed (102 before; 32 new).
Covers (JS mirror of EconomyMath/EconomyLogic/WorldData with constants parsed from Config.luau, plus source checks): income = rarity x mutation and base total over occupied pads; slots 8/12/16/24/32/48/64; 24 h away at $10/s = $108,000 exactly once (re-account, re-claim and re-join paths all pay nothing more); 12 h cap, bad clocks; geometric costs; +1/+5/+10/+25 exact sums and all-or-nothing; MAX swept over 4000 random (kind, level, money) cases never overspends and stops at the first unaffordable level; no-income player reaches both first upgrades in ~50 s (starter floor); place/swap/collect/collect-all/unplace/sell/favorite incl. stored cash, protected favorites, invalid ids/pads; place-collect-sell-rejoin through a JSON round trip; v1/v2 -> v3 migration keeps all fields and gives placed items pads; remote handlers rate limited, validated, proximity-checked, no amounts from the client; roster 108 unique creatures over 12 tiers, 108 distinct recipes = manifest (assets/manifest.json); 12 spit styles; 12 zones contiguous (logical and local), boundary inclusive rule; compressed travel monotonic, 1:1 to 500, always < AlleyLength; late-game (30000 -> Cosmic segment) round trip keeps wall/runner seconds and the capture decision; base grid rows follow config; WorldBuilder contains the fountain, 8 bases, shops with keepers, stations, zone gates and beacons.
Limits: no Luau was executed (no luau/rojo/selene). Bracket balance of every .luau file was checked with a throwaway script only. Studio was NOT connected in this session (`get_connected_instances` returned nothing), so nothing below ran.

## Pending (Studio) - not run, do not treat as passed
Build: `npm run build:place` -> build/SpitABrainrot.rbxlx, open as its own instance (owner's place untouched).
- P-020 `require(game.ServerScriptService.EconomySpec)()` returns 0 (real EconomyMath/EconomyLogic/DataService.migrate/WorldData/CreatureModel); also re-run ChaseSpec and LaunchSpec (ChaseService/ShotService changed).
- P-021 The place builds without Output errors: plaza fountain, 8 bases (sign, 64 pads, sell station, collect all, chest, storage), Power/Speed stands with animated keepers, 12 station markers, 12 zone segments with gates, walls and beacons. Count parts/instances (budget) and confirm scenery is non-colliding.
- P-022 Solo loop: shoot, win, press "Place on your base" -> a model appears on pad 1 with name/income/stored cash, sign total updates; walk over the pad collects; Collect All and Sell prompts; sell spare; favorite protection; leave and rejoin (needs a published place for DataStore; otherwise read-only session, so only the in-session part is possible).
- P-023 Shop stands: prompt opens the panel, +1/+5/+10/+25/MAX buy, affordability colours, "too far" feedback; Power raises shot distance and Speed raises WalkSpeed in the next chase. Offline claim message and Offline Chest (needs a stored `lastLogout`; can be faked by editing the profile in a server script).
- P-024 Walk every station; check zone boundaries by shooting past 500, 1000, 4000 and 50000 logical studs: the avatar lands on floor inside the matching segment and the chase is winnable at a normal speed upgrade level; with two players the runs and bases stay independent.
- P-025 Count distinct finished models in the roster by instantiating every `CreatureModel.build` (108 distinct geometry fingerprints) and compare with assets/manifest.json; screenshots of the plaza, a base with creatures, a shop, three zones; gamepad/touch use of the shop panel (+MAX buttons) and prompt activation on phone layouts.

## T-012 | 2026-12-18 | review round 1 (Rex) fixes | Node v22.22.1
Command: `npm test` -> 144 passed, 0 failed (10 new). New regressions: offline pending kept after the base is emptied; migrated v2 power 14 / speed 2 then buying +1 each never lowers them; MAX Power + MAX Speed from $1e12, SuperPerfect shot > 50,000 logical studs (Transcendent), winnable physical race at 200/1500/8000/30000/49999/max, full run -> award -> place -> accrue -> collect -> sell loop at 30000, un-upgraded runner loses at 30000; +1 affordable but +5/+10/+25 not (own price per button); UI flow sources (Manage prompt, place/favourite/sell/swap/unplace/upgrade/equipSpit requests, daily estimate in both panels); per-row floors; feet-level geometry for all 108 recipes; spit unlock/equip validation and consumers; 12 wall looks.
Limits: still JS mirrors and source checks; no Luau run, no Studio.
- P-026 (pending, Studio): Storage station prompt opens the manager and its buttons work with mouse/touch; rows reveal as Base levels are bought (floor tile, band, lamps, pads); displayed and carried creatures rest on the pad / above the head for several recipes (wheels, four legs, crown); spit styles visible in flight for at least basic, fire, rainbow, black hole; each wall look; late-game shot at max Power lands on floor and is winnable at max Speed.

## T-013 | 2026-12-18 | review round 2 (Rex) fixes | Node v22.22.1
Command: `npm test` -> 150 passed, 0 failed. New: Luck (exact chance sweep, cap, top tier), Mutation (weights, every mutation reachable, income factor, wall unchanged), Charge assist (same hold gives a higher tier, clamp, server and client both apply it), Storage enforcement (refuse, sell frees, upgrade adds room, rejection before canStart), catalog fields resolve for all 108 creatures and are in assets/manifest.json, snapshot baseline for a migrated profile equals the purchase result.
Limits: JS mirrors and source checks; no Luau, no Studio.
- P-027 (pending, Studio): Luck/Mutation/Assist observed in a real run (force high levels via the server), "LUCKY!" banner and mutation text, storage_full notice at 20 creatures, creature idle animation and reveal sound, viewport icons in the manager, EconomySpec still 0 failures.

