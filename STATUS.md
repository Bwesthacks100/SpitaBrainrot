# ASK-45 · Infinity Realm: Neon Dimension skybox as a box (follow-up to PR #12)

Task for agent_reco on `agent-office-ask-45-neon-dimension-skybox-as-a-box-follow`, branched from origin/main cfd2ea4 (PR #12 merged). Only the Infinity Realm zone (`Config.Zones[12]`, theme `Infinity Realm`, z -1088 to -1188). No publication, purchase, upload or access changes.

Requested:
1. Remove the client sky swap (`src/client/ZoneSky.luau`, its Bootstrap hook-up, its spec): the real sky never changes in any zone.
2. Build a box from Neon Dimension Skybox 122988610792524's six faces inside the walkway: flush with the walls and zone ends, ceiling at about the wall top or a little above, floor face just above the real floor; unlit glowing SurfaceGui/ImageLabel faces on inward-facing parts; both ends open; the zone sign readable.
3. CanCollide/CanTouch/CanQuery off; keep the spit-pass check.
4. Zoomed-out camera as in Crystal Caves; fade the ceiling locally while the camera is above it.
5. Keep PR #12's fade walls/floor and Golden Of The Void centrepiece; report which wins where the box overlaps them. Collision unchanged.

## Done
- (nothing yet)

## In progress / next step
- Remove the sky swap (step 1).

## Open decisions
- (none yet)

## How to test
npm test; python3 tools/build_place.py; Studio specs as in the ASK-44 notes (state/TESTS.md T-065).
