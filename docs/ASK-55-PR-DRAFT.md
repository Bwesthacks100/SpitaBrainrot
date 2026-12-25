# ASK-55 PR draft

Title: **PR #20: visible Volcano and Alien Visit world events (+ Events countdown fix) (ASK-55)**

Base: `main`. Head: `agent-office-ask-55-pr-21-show-volcano-and-alien-world`. The body below is posted as written once the office review passes.

---

## What this adds

Visible scenes for two world events, which used to be only a tint, a particle shower and a banner. Each client draws them from the attributes the server already sets (`WorldEvent`, `WorldEventEnds`), and the server's world is untouched.

**Volcano.** The plaza's green spit fountain is the "volcano with a timer"; I confirmed this in Studio (screenshot 01). While the event runs:
- the fountain turns to lava and a stepped basalt cone rises around it;
- lava spray, embers and smoke come from the vent, with an orange glow and a rumble;
- every 9 s there is a burst with a boom and a light camera shake of at most 0.35 studs, fading with distance. The shake is off with reduced motion, with the Screen shake setting off, or while the chase owns the camera, and it stops on the next frame if either setting changes mid-burst.

When the event ends, the cone sinks, the emitters stop and the fountain gets its colours back.

**Alien Visit.**
- The ship (asset 93095867317942) flies in and hovers between the Trade and Mutation pads with a green beam.
- 1 to 3 aliens (asset 4709665913), depending on the graphics level, float down the beam and wander near it, facing the way they walk.
- 6.5 s before the end the aliens float back up, the beam turns off and the ship flies away.
- A player who joins mid-event sees the ship already landed; one who joins in the last seconds sees nothing.

**Clean-up and budget.** Each scene lives in one folder that is destroyed when the event ends. Every part is anchored and non-colliding, non-touchable and non-queryable, so nothing can reach a spit, a chase or a prompt. Parts are capped at 200 by `Config.WorldEventScenes.MaxParts`: the alien scene peaks at 174, or 168 at graphics 1. Particle rates scale with the graphics level. Sounds are only Roblox's built-in `rbxasset://sounds`, played through the Effects group.

**Assets.** I loaded both supplied models in a throwaway Studio without sanitising them; neither contains any scripts. The welds were stripped and only the geometry is kept, cleaned by `tools/rbxm_to_rbxmx.py` into `assets/world-events/*.rbxmx`. They are embedded as `ReplicatedStorage.Assets.WorldEvents` (`default.project.json`, `tools/build_place.py`) and listed in `assets/manifest.json` under `worldEventModels`. `externalAssets` stays empty because nothing is loaded by ID at runtime. The audit and the unverified rights are in `docs/ZONE-ASSET-AUDIT.md`.

## Additional scope (assigned by Pam, separate from the scenes)

**Events > World countdown fix.** The World tab's countdown froze at 0:00, and while an event ran, "Next" showed the running event.
- `EventsMath.upcoming` now returns the next event that hasn't started. The tick only calls it when no event is running, so the "starting soon" warning is unchanged.
- `EventsService.startEvent` and `endEvent` now call a new `syncAll()`, so every Events panel updates at once.
- This touches `src/shared/EventsMath.luau`, `src/server/EventsService.luau` and `tests/node/eventsmirror.js`. Please review it on its own.

## Files
- New: `src/client/WorldEventScenes.luau`, `tests/studio/WorldEventScenes.spec.luau`, `assets/world-events/`, `docs/screenshots/ask-55/`.
- Small edits:
  - `src/client/EventsClient.luau`: one require and one start call.
  - `src/shared/Config.luau`: one `Config.WorldEventScenes` block after `WorldEventLooks`.
  - `tools/build_place.py`, `default.project.json`, `tools/gen_manifest.js`, `assets/manifest.json`.
  - `tests/node/run.js` and `tests/node/events.test.js`: tests added.
  - docs and state files.
- I stayed out of Eve's areas (her PR, now titled PR #21, (leaderboard, station prompts, spit styles, speed, camera, `WorldBuilder`, `Bootstrap`)). We both edit `Config.luau`, `run.js` and `build_place.py`, in separate places, so whichever PR merges second rebases.

## Verification
- `npm test`: 376 passed, 0 failed. New checks cover:
  - the cleaned models: provenance, allowlisted classes, inert parts, no scripts;
  - the embedding and the manifest;
  - the `Config` rates, counts and budget;
  - the module's rules (no world queries, inert parts, optional shake, clean-up);
  - the countdown fix.
- Client Studio spec `tests/studio/WorldEventScenes.spec.luau`: 43 checks, 0 failures. It covers:
  - the volcano: start, rates per graphics level, cone rise, shake on and off, and stopping the shake when a setting changes mid-burst;
  - the end and restore, the alien arrival, landing, beam, aliens on the floor and the ship's hover height;
  - departure, ending mid-arrival with no jump, a mid-event join, a last-seconds join, and switching straight from volcano to alien.
- Server specs Events, Interface, Economy, Chase, Launch, Progression, Social, Store and Training: 0 failures.
- Multiplayer (Studio server and 2 clients), with both events started and ended from the server:
  - client 2 joined mid-event and saw the ship landed with 3 aliens;
  - both clients played the departure and cleaned up to 0 parts;
  - the volcano ran on both clients while the server's plaza stayed unchanged;
  - no errors.
- Countdown: on a shortened schedule in a Studio copy (period 90 s, duration 20 s), the panel updated in the same second the event started and the same second it ended.
- iPhone 11 device profile at graphics 1: both scenes checked.
- Screenshots: `docs/screenshots/ask-55/01`–`09` (before, volcano, alien arrival, landed, close-up, departure, phone).

Not checked: frame time on a real phone; the countdown on the real 30-minute schedule.

Part b (aliens carrying catchable monsters) was approved by agent_reco and will come as PR #22 after this one merges. It is not in this PR.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Created by [The Agent Office](https://www.theagentoffice.app)
