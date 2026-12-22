# ASK-35 status (2026-12-21)

Task: restyle the Frozen Wasteland ("Avalanche") zone of the alley with Creator Store models, for agent_reco.
Requested: 3 one-third-size copies of tree 15508125361, Ice Crystals 132757970707421 outside the chase path, zone-only snow recreated from 243533538 (cheap, graphics-scaled, off with reduced motion), wall look from 5533397292 without changing the walls, floor from 11687409605 (plus snow mounds only if the listed snow names were inside that asset).

Worktree: /home/bbs/git/worktrees/SpitaBrainrot/agent-office-ask-35-restyle-frozen-wasteland-zone-with
Branch: agent-office-ask-35-restyle-frozen-wasteland-zone-with (from main; no shop code touched, so no conflict with PR #2)
PR: https://github.com/Bwesthacks100/SpitaBrainrot/pull/3 (open, reported to Pam)

## Done (commits)
- e247a76 Four cleaned models in `assets/zone-models/` (15508125361, 132757970707421, 5533397292, 11687409605), exported from an isolated Studio copy through `tools/rbxm_to_rbxmx.py`.
- 50da438 / dd55bdf `src/server/ZoneAssetParts.luau`: three 30-stud Snow trees, four grounded Ice Crystals, ice-wall skins on the six chase walls (collision walls unchanged), Ice Wall floor overlay, Realistic snow kept at its intended 12x12 in this zone. `src/client/ZoneEffects.luau`: one zone-only snow emitter. Specs updated.
- 2fd4a31 Audit (`docs/ZONE-ASSET-AUDIT.md` T-054), `state/TESTS.md` T-054, `state/CURRENT.md`.
- 3515a0d / f68b094 Review fixes: snow spreads only across the alley (SpreadAngle (0, 50), no acceleration/drag/wind) so it cannot drift into the next zone, with Node and Studio regressions; tuning moved to `Config.ZoneDressing` and `Config.ZoneSnow`; CURRENT.md condensed.
- f6a4a6e Config standing entries one `Key = value,` per line.
- 32fc079 agent_reco Play-test fixes: skins on both faces of each wall, floating recipe copies removed, Ice props grounded, small crystals and snow lining inside outside a 16-stud centre lane; spec checks lane, heights, rays, skins (290 parts).
- 39e0a65 Golden Kingdom: moving gold shells over both chase walls (floor's source part 3049278531, texture on both faces), WaterMotion scrolls them; specs extended (298 parts).
- 618abf8 Snow rate tripled to 12/24/48 per second by graphics level; ZoneEffects spec and Node test updated.
- e41f092 Four 120-stud giant trees outside (2 per side, Overhang), middle hallway tree at x = -6.5; spec checks giant height and trunk distance.
- c6af15c Outside Snow trees at the asset's own size (42.7 tall), three walk-through trees at 1/4 size in the hallway path, Realistic snow layer over the walking floor; spec checks sizes, floor snow and an overlap query of the lane.
- 4e6bb8c 3D ice-wall relief: pieces keep the source depth/height ratio, back plane on the far wall face, ~2.3 studs proud each side, outside the lane; inside crystals at x = +/-9.7; spec checks ratio, back plane, height, lane.
- 75764fd / 2ef3794 Snow follow-up (agent_reco via Pam): cleaned 16164235601, 15353654638, 16069327423; mounds outside the walls, ground patches and drifts, flat patches/drifts on the chase floor edges (Height); old flat recipe copies removed; spec checks flatness in the path (277 parts).

## Findings to know
- The "giant tree" was a PBR template in `assets/zone-pbr/ZonePbrModels.rbxmx` with no InitialSize (rendered ~1000 studs tall). Trees now come from the cleaned `.rbxmx`, 30 studs tall (a literal third of the giant would be 300+ studs).
- The snow names agent_reco listed are separate assets (16069327423, 15508125361, 16164235601, 15353654638), not in 11687409605. At agent_reco's follow-up the three snow assets were added on top of the floor and outside the walls.

## In progress
- Golden Kingdom coins (25638529) and stars (13600935004): BLOCKED. Neither inserts nor previews: "Requester does not have permission for Asset. To load public Creator Store assets that you do not own, enable "Allow Loading Third Party Assets" in Game Settings > Security." Reported to Pam with options (agent_reco exports .rbxm files, enables the setting themselves, or picks other assets). Waiting for the answer. Plan once usable: coins as a seeded scatter (~40) across the floor via Config, walk-through and low, spec with an overlap query of the lane; stars (~20) created and spun client-side in ZoneEffects above the walls, off with reduced motion.
- Waiting for PR #2 (shops) to merge; main is still 8921102. Trial merge conflicts in docs/ZONE-ASSET-AUDIT.md, state/CURRENT.md, state/TESTS.md and tests/node/run.js (append-at-end).

## Exact next step
- After PR #2 merges, as agreed with Pam: `git fetch origin && git merge origin/main` into this branch (no force push). Keep both sides in the four conflicted files and write a fresh <200-word CURRENT.md handoff covering both. Re-run `npm test` and the Studio specs (both the zone and shop specs), rebuild `build/SpitABrainrot.rbxlx`, push, and report the new path and SHA-256 to Pam.

## Open decisions (agent_reco)
- Tree size: giant outside trees 120 studs, hallway trees 10.675; change `Size` in `Config.ZoneDressing` if wanted. A cone-shaped tree cannot roof the hallway without filling it at running height; the giants frame the sky instead.
- Crystal Caves still shows the ~600-stud Realistic snow sheet (same template bug); left alone as out of scope.
- Ground around the zone is grass apart from the snow patches; a full snow ground would be new work.

## How to test
- `npm test` (expect 311 passed).
- `python3 tools/build_place.py`, open `build/SpitABrainrot.rbxlx` in a separate Studio copy, start Play. Server: `require(game.ServerScriptService.ZoneAssetPartsSpec)` -> 290; `require(game.ServerScriptService.<Chase|Launch|Economy|Interface|Progression|Social|Events|Store>Spec)()` -> 0 each. Client: paste `tests/studio/ZoneEffects.spec.luau` into eval_client_runtime.
- Latest place SHA-256: 4da3649b7953595d46ab64b45614e56a54757a47c9ce6dca7d43e9cb368395f6.
- Gotcha: if a Studio launch of build/SpitABrainrot.rbxlx shows old code (no Config.ZoneDressing), Studio opened a recovered autosave; build to another name (`python3 tools/build_place.py build/Check.rbxlx`) and launch that.
- Nothing published, uploaded or bought; no access changes.
