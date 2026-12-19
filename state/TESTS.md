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
