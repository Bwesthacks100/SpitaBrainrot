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
