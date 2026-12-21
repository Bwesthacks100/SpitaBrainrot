# Release test plan

Record build commit and dirty diff, place hash, date, environment, device model/OS, viewport, tester, input, observed result, logs and evidence links for every case. Mark not run or blocked explicitly. A Studio emulator or in-memory backend is not evidence of physical-device or published-service behavior. Do not publish or buy without owner approval.

## Setup and source alignment

1. On a clean checkout of the candidate, run `npm test`, then `npm run build:place`. Record Node/Python versions, commit, any diff and SHA-256 of `build/SpitABrainrot.rbxlx`. Open that exact file in a separate Studio instance and confirm its path and place identity. Save the final place after verifying source alignment; repeat the hash if it changes. Configure max players as eight before any approved publication.
2. Run the eight server specs in the generated place (Launch, Chase, Economy, Interface, Progression, Social, Events, Store); record each result and inspect Studio Output on server and clients. Run `tests/studio/RebirthEffects.spec.luau` in a live client.

## Active runs and performance

1. On desktop, phone, tablet and console with real inputs, complete onboarding, place a creature, collect and upgrade; exercise win, capture, retry, reset/death during flight, countdown and chase. Repeat at least ten runs and ten respawns. Check camera type/subject, controls, wall, carry models, sounds and transient effects after each cleanup. Record elapsed time from RUN to safe line or capture, distance, upgrade levels and predicted risk; compare measured times with the design targets in `requirements/balance.md`.
2. With eight active players simultaneously running, capture MicroProfiler frame-time distribution (mean, p95, worst), memory before, during and after repeated runs, object/particle/connection trends where measurable, and network send/receive rates. Repeat on representative devices at normal and low graphics, and note thermal/network conditions. Compare with an idle baseline and check for sustained growth after cleanup. Do not use combined Studio-process totals as individual device results.
3. Test reduced motion, shake off, low graphics, music and effects independently muted, then restored; observe visual output and listen. Test world events and seasonal visuals entering, changing and ending. Follow `docs/DEVICE-CHECKS.md` for controls and overlays.

## Data, social and store (approved published test environment)

1. Fresh profile: idle empty for two minutes, confirm $0/s and no passive wallet increase; hold a creature only in inventory, then place it and verify accrual, collect, remove and verify it stops. Leave/rejoin and confirm money, placements and inventory, including pre-existing unclaimed pad/offline cash. Repeat with a save failure and confirm a read-only session cannot overwrite saved data.
2. With two real accounts, test trade accept, changed offer, cancel, disconnect/rejoin during transfer, mailbox gift and duplicate claim. Verify no loss/duplication; exercise leaderboard and cross-server announcements, real clock rollover and event payout across rejoin. Investigate the transfer recovery limitation in `state/DECISIONS.md` before release.
3. Keep products disabled until the owner verifies current platform rules and creates real IDs. Test any Roblox-side purchase only after explicit approval; check cancellation, failure, retry, duplicate receipt and entitlement after rejoin.

## Release decision

Reconcile each row in `state/TASKS.md`, unresolved placeholders in `docs/ASSET-INVENTORY.md`, the Store checklist and all failures. Required checks must pass and the final Luau/source and saved place must match before signing off. A PR or a test plan is not release approval.
