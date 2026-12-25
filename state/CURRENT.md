# Current handoff

ASK-55 Show the Volcano and Alien Visit world events, branch `agent-office-ask-55-pr-21-show-volcano-and-alien-world` (from main cb7b239), PR #20 (planned as #21).

Part a is done. `src/client/WorldEventScenes.luau` (tuning in `Config.WorldEventScenes`) draws each scene from the WorldEvent attribute:
- Volcano: a lava fountain at the plaza, a rising basalt cone, lava, smoke and embers, glow, rumble, and bursts with a light optional shake.
- Alien Visit: the ship (93095867317942) flies in and lands over a beam, aliens (4709665913) wander, then all of it leaves before the end.

Each scene is one folder, destroyed when the event ends. Models are cleaned (0 scripts) in `assets/world-events`, embedded as `ReplicatedStorage.Assets.WorldEvents` and listed in the manifest.

Tests: npm test; the client spec tests/studio/WorldEventScenes.spec.luau, 39 checks; server specs 0 failures (state/TESTS.md T-074). Screenshots in docs/screenshots/ask-55.

Also in #21: the Events > World countdown fix (EventsMath.upcoming skips the running event; EventsService re-syncs every panel on event start and end).

Part b (aliens carrying catchable monsters) is approved by agent_reco (all five recommendations) and will be PR #22 after #21 merges. It is not built.

PR open (office review by Xan passed): https://github.com/Bwesthacks100/SpitaBrainrot/pull/20 (retitled "PR #20: ..." to match GitHub; Eve's PR will be #21).

Next action: agent_reco reviews and merges it; then plan and build part b as the next PR.
