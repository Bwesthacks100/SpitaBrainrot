# ASK-43 · Dimensional Rift glitch zone · PR #11 (https://github.com/Bwesthacks100/SpitaBrainrot/pull/11)

Task for agent_reco on agent-office-ask-43-restyle-dimensional-rift-glitch-zone-in from main 99332db. Only the Dimensional Rift zone: `Config.Zones[11]` is `Eternal`, theme `Dimensional Rift`, wall `Reality Glitch` (sign "Dimensional Rift | Reality Glitch", local 1030-1100, z -1018 to -1088, middle -1053). ZoneDressing is keyed by theme, so the entry is `Config.ZoneDressing["Dimensional Rift"]`. No publication, purchase, upload or access changes.

Requested: walls and floor that look like they glitch, and the air over the walkway (floor to wall top) full of glitch effects, judged and combined from ERROR_GLITCH 13233898728, Glitch Effect 10947935377 (already in assets/zone-models, outside the walls) and Glitch Particles 13435646872, plus our own effects. Visual only; photosensitivity limits (at most about 3 bright flashes a second, no large strobing areas, reduced motion = calm static look); scaled by graphics level with a particle budget.

## Done
- a473a99 status start. Inspected the three assets in an isolated Studio baseplate; ERROR_GLITCH and Glitch Particles exported and converted by tools/rbxm_to_rbxmx.py: nothing visible survives (empty Model / one transparent part), so nothing committed. No permission error.
- 9bb4a65 code: glitch skins (pixel + streak layers) on both faces and the top of every wall and over the floor, 24 wall slices, 8 floor slices and 6 colour-split panels (`src/server/ZoneAssetParts.luau`); dark base look (`src/server/WorldBuilder.luau`); new `src/client/GlitchMotion.luau` (scroll, jitter, blink, shared flash limiter) started from Bootstrap; streak, noise and pixel-burst emitters in `src/client/ZoneEffects.luau` (the zone's 6 outside boxes removed); `Config.ZoneDressing["Dimensional Rift"]`, `Config.ZoneGlitch`.
- 00ee917 ghosts as pixel-texture-only parts (solid Neon ghosts swung a big area dark ↔ cyan up close); specs (ZoneAssetParts Rift section, part count 4048; ZoneEffects Rift section, LocalZoneEffects 41) and Node test.
- 44c5fe4 / 4173c49 denser air within bounds (streaks 4 studs, 10 / 20 / 40 a second), slices 0.05 inside the zone ends, float-safe spec checks, panel bounds check.
- Docs commit: audit (docs/ZONE-ASSET-AUDIT.md ASK-43, what each asset contains and where it is used), state/TESTS.md T-064, state/CURRENT.md, captures `docs/screenshots/ask-43` (1 hallway g3, 2 air, 3 graphics 1, 4 reduced motion).
- All passed: npm test 327/327; on the final build ZoneAssetParts 4048, ShopModels 55952, eight gameplay specs 0 failures; on a scratch copy from the same sources WorldBoundary, WorldVisuals and the nine client specs (ZoneEffects included).
- Particle budget: at most 18 / 31 / 65 live particles at the peak at graphics 1 / 2 / 3 (conservative: whole bursts, overlap and emission timing counted); none under reduced motion. Flash cap 3 per rolling second across the zone (measured 12 in 4 s, never more than 3 in a second).
- Review round 1 (Wren): 2f96e56 conservative peak `ZoneEffects.glitchPeak` with a live burst log check; motion ranges and particle looks moved into `Config.ZoneGlitch` with Node and Studio checks. 0038cfe the live check found the slices starving the bursts: slices leave `BurstReserve` of the flash cap, a refused burst retries next frame. Re-ran npm test 327/327, the nine client specs, WorldBoundary, WorldVisuals (scratch), ZoneAssetParts 4048, ShopModels 55952 and the eight gameplay specs (real build): pass. T-064a.

## In progress / next step
- Office review passed for 089708e (Wren). PR opened: https://github.com/Bwesthacks100/SpitaBrainrot/pull/11 . Reported to Pam with the PR link, build path and checksum. Next: wait for agent_reco to merge.

## Open decisions
- Glitch Effect figures stay outside the walls (x ±67) where task #6 put them; only their pixel texture moved in (as the skins). Moving the figures in would put human shapes in the walkway.
- White and black pixel colours from Glitch Particles are dropped (white = brightest flash, black invisible on the dark zone).
- Tints (`PixelTint`, `StreakTint`, `FloorTint`) and transparencies are mid-tone on a dark base; raise them for a louder look, but the large surfaces must stay non-flashing (they only scroll).
- Panels between y 8.8 and 13.2, 5-10.6 studs from the centre: the centre and head height stay open.
- The router skill (gamedev-skills) is not installed; the house rule against installing packages without asking won out (same as earlier zones).

## How to test
npm test; python3 tools/build_place.py; open build/SpitABrainrot.rbxlx in a separate Studio, check `require(game.ReplicatedStorage.Shared.Config).ZoneGlitch` exists (Studio can open a stale copy), Play, require ZoneAssetPartsSpec and ShopModelsSpec on the server, then the eight gameplay specs (`require(...)()`, each returns 0 failures); WorldBoundary, WorldVisuals and the nine client specs from a scratch build with those specs embedded. Walk to z about -1053 (the Dimensional Rift zone).

## Verified build
`/home/bbs/git/worktrees/SpitaBrainrot/agent-office-ask-43-restyle-dimensional-rift-glitch-zone-in/build/SpitABrainrot.rbxlx`

SHA-256 `31f44c3c369bf10983ada19b143c9b68e979c6c23ca282d9ea00d6ed59d728f9` (6,909,927 bytes), built from 0038cfe (the docs commit after it changes no source); server specs ran on this exact file, client and world specs on a scratch copy from the same sources.
