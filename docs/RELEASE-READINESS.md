# Release readiness — 2026-12-19

This is not a release sign-off. The source includes phases 01–11; phases 12 and 13 remain open. See `state/TESTS.md` for the detailed evidence and `state/TASKS.md` for per-phase limitations.

## Current verification

- Node suite: 302 passed, 0 failed on the inherited task 5 head. These include JavaScript mirrors and source contracts, not execution of all Luau.
- The built place opened in a separate Studio instance and solo Play started. A character, Custom camera, SpitUi, SpitHud and ChaseHud were present. Server log history showed the expected unpublished-place DataStore failure and read-only profile warning; no other warnings or errors were observed at that snapshot. This is a smoke test, not a complete game run.
- Three-second idle solo Studio MicroProfiler sample: 67 frames, mean 46.1 ms, p95 97.8 ms, 21.7 presented FPS. Render Present and GPU wait dominated the recorded spikes. The capture combines edit, server and client in one Studio process; this is not representative-device or eight-player performance evidence. A simultaneous Stats memory reading was approximately 3422 MB, without a baseline or growth measurement. Network usage was not measured.
- An eight-client Studio start timed out after the server and four clients were detected; teardown was confirmed. No eight-player run was measured.
- Prior work records real-module Studio specs and two-client trade/gift tests in T-024 through T-027. Those results were not rerun in this session.

## Before release

- Complete the art, audio, animation and effects pass, including replacing identified placeholders and checking asset rights. The generated creature manifest is not a complete license audit for every sound and asset.
- Profile eight simultaneous active runs on representative devices, measure frame time, memory growth and network traffic; exercise repeat runs and respawns, camera recovery, low graphics and muted audio. Tune travel/risk against measured play.
- Regress all zones, inventory, save failures and rejoin, eight-player play, and supported inputs. Real-input onboarding, all button activation and overlays were previously waived for phase 07 only (see `state/DECISIONS.md`); this is not evidence that those interactions passed.
- Verify published-service DataStore, OrderedDataStore, MessagingService and clock rollover in an owner-approved environment. The current unpublished place is read-only after DataStore load fails.
- Complete the Store go-live checklist and platform-rules review with the owner; all products remain disabled and have no IDs. No purchases or publishing were performed.
- Verify clean setup, all required deliverables and licensing, reconcile every acceptance check, and save a source-aligned final place. Publishing requires explicit owner approval.
