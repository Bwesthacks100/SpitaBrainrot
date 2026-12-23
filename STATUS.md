# ASK-45 · Infinity Realm: Neon Dimension skybox as a box (follow-up to PR #12)

Task for agent_reco on `agent-office-ask-45-neon-dimension-skybox-as-a-box-follow`, branched from origin/main cfd2ea4 (PR #12 merged). Only the Infinity Realm zone (`Config.Zones[12]`, theme `Infinity Realm`, z -1088 to -1188). No publication, purchase, upload or access changes.

Requested:
1. Remove the client sky swap (`src/client/ZoneSky.luau`, its Bootstrap hook-up, its spec): the real sky never changes in any zone.
2. Build a box from Neon Dimension Skybox 122988610792524's six faces inside the walkway: flush with the walls and zone ends, ceiling at about the wall top or a little above, floor face just above the real floor; unlit glowing SurfaceGui/ImageLabel faces on inward-facing parts; both ends open; the zone sign readable.
3. CanCollide/CanTouch/CanQuery off; keep the spit-pass check.
4. Zoomed-out camera as in Crystal Caves; fade the ceiling locally while the camera is above it.
5. Keep PR #12's fade walls/floor and Golden Of The Void centrepiece; report which wins where the box overlaps them. Collision unchanged.

## Done
- f65c5e9: swap removed (module, Bootstrap, spec, Config.ZoneSky → Config.ZoneSkybox); box built in `ZoneAssetParts` (`SkyboxBox`); client `src/client/ZoneSkybox.luau`; Node test.
- 53fb79b: faces opaque black (transparent-pass sorting let the fade slabs and gold rays draw over invisible faces); ceiling fade by camera height; floor face top 1.09 so the distance markers show.
- e5151fc: any face the camera is behind hides locally (the camera in the side-face/wall gap saw a black back); ZoneAssetParts spec box section (part count 4085); new client spec `tests/studio/ZoneSkybox.spec.luau`; captures.
- 69db198: spec timing fix (two frames for the instant checks); final captures `docs/screenshots/ask-45` 1-7.
- Docs: audit ASK-45, state/TESTS.md T-066, state/CURRENT.md, a Config comment fix (fade floor now under the box), in the commit after 69db198; the build and its server specs were redone on it.
- All passed: npm test 328/328; final `build/SpitABrainrot.rbxlx`: ZoneAssetParts 4085, ShopModels 55952, eight gameplay specs 0 failures; scratch copies from the same sources: ten client specs (ZoneSkybox included), WorldBoundary, WorldVisuals.

- a213117 review round 1 (Wren): box tuning moved into Config.ZoneSkybox (Thickness, Inset, PixelsPerStud; TileSize now multiplies gui.PixelsPerStud), spec and Node test read them; ASK-45 entry in state/DECISIONS.md. Rebuilt; ZoneAssetParts 4085, ShopModels 55952, eight gameplay specs 0 failures on the new file; npm test 328/328.

## In progress / next step
- Office review passed (Wren, round 1 fixed). PR opened: https://github.com/Bwesthacks100/SpitaBrainrot/pull/13 . Reported to Pam with the PR link, build path and checksum. Next: wait for agent_reco to merge. After it passes: push, open the PR against main, report to Pam with the PR link and the build path and checksum below.

## Open decisions (judgement calls, reported)
- Box vs. fade: the box wins on the walls and floor inside the walkway (sides just inside the fade stacks, floor face above the fade floor); the fade still shows outside the walls, at the wall tops and in the 1.15-stud strip between a side face and its wall.
- Centrepiece: stays floating high (bottom 26) above the 16-stud ceiling, so it is seen approaching, from the next zone and zoomed out, but not from inside the box. A ceiling opening would show the normal blue sky.
- Ends: Ft/Bk show only as a band from 13.09 to 16 over the full-width doorways (as if the doorway were cut from the face); from outside the band hides, so the entrance is clear under the sign.
- Tuning in `Config.ZoneSkybox`: CeilingAbove 2 (ceiling y 16, under the sign's 16.5), FloorLift 0.05, DoorHeight 12, TileSize 15, Glow 1/1.5/2, FadeTime 0.3, Margin 1.
- The router skill (gamedev-skills) is not installed; the house rule against installing packages without asking won out (as in earlier zones).

## How to test
npm test; python3 tools/build_place.py; launch build/SpitABrainrot.rbxlx in a separate Studio, check `require(game.ReplicatedStorage.Shared.Config).ZoneSkybox` exists, Play, require ZoneAssetPartsSpec (4085) and ShopModelsSpec on the server, then the eight gameplay specs; client and world specs from a scratch build (office memory: wrap each spec as a function, client specs in ReplicatedStorage.ClientSpecs). In Play walk from z -1062 to -1120 and back, and zoom out past y 16 to see the ceiling fade.

## Verified build
`/home/bbs/git/worktrees/SpitaBrainrot/agent-office-ask-45-neon-dimension-skybox-as-a-box-follow/build/SpitABrainrot.rbxlx`

SHA-256 `80fb63bad94fe2ace6e9d92262d257145c3190ae7b2cb601e975f09ccbcd5274` (6,950,037 bytes), built from a213117 (review round 1); server specs ran on this exact file; client and world specs on scratch copies before review round 1, which changed no client code and no tuning value.
