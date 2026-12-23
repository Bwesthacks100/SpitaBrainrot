# ASK-46 · PR #14 Chest upgrades: camp station boxes become Stud Chest Value Pack chests

Task for agent_reco on `agent-office-ask-46-pr-14-chest-upgrades-inspection-and`, branched from origin/main 1c80801 (PR #13 merged). The inspection was reported to Pam first. Go-ahead from Pam: agent_reco approved the chests and owns the pack.

Approved:
- Chests from pack 104611776904932 (owned by agent_reco): SellStation = Inferno/Blaze Chest [Rare], CollectAll = Jungle/Emerald Idol Chest [Mythic], Chest = Treasure/Golden Chest [Epic], Storage = Frost/Glacier Chest [Epic].
- Chest fronts face the pads. Scale to the 6-stud footprint (the Storage width cap from Spawn<slot>).
- Lid animates. FX and lights rebuilt from Config, client side, near a camp only, scaled by graphics level and reduced motion.
- The "Studs" MaterialVariant in MaterialService. Labels raised above the open lid.
- Named BaseParts kept as invisible colliders with their prompts as direct children.
- Per-camp verification pass over all 8 bases before the PR.
- No publication, upload, purchase or access changes.

## Done
- 1640592: STATUS started.
- ec7bc5b: the implementation.
  - Assets: `assets/station-chests/104611776904932.rbxmx` (--rig export: 4 chests, hinge welds, attachments) and `assets/material-variants/Studs.rbxmx`.
  - Wiring: project and build_place (StationChests, MaterialService, StationChestsSpec).
  - Code: `Config.StationChests`, `WorldBuilder.dressStation`, client `src/client/StationChests.luau`.
  - Tests: `tests/studio/StationChests.spec.luau` (per-camp) and Node tests.
  - Tool: rbxm_to_rbxmx --rig note for exports without a Humanoid.
- Next commit: spec tolerances (chest pivot exact, collider within 0.25; ColorMap can't be read at runtime), the client spec `tests/studio/StationChestsFx.spec.luau`, screenshots `docs/screenshots/ask-46` 1-3, docs (audit ASK-46, TESTS T-067, DECISIONS, CURRENT), and an unused client field removed.
- Verified:
  - npm test 333/333.
  - Per-camp server spec 1157 checks over 8 camps; client spec 248 checks.
  - Live prompts at Base 1 reach their handlers.
  - ZoneAssetParts 4085, ShopModels 55952, eight gameplay specs 0 failures, WorldVisuals PASS.

## In progress / next step
- Office review passed. PR opened: https://github.com/Bwesthacks100/SpitaBrainrot/pull/14 . Reported to Pam with the PR link, build path and checksum. Next: wait for agent_reco to merge.

## Open decisions (judgement calls, in state/DECISIONS.md)
- The lid opens locally while the station's prompt is shown and shuts when hidden. Under reduced motion it stays shut; lights stay on.
- Graphics 1: no chest particles or lights. Graphics 2: half rates plus lights. Graphics 3: source rates.
- Only the nearest camp within 70 studs shows effects.
- The collider is the chest's bounding box (0.08 studs off the old box centre).

## How to test
npm test; python3 tools/build_place.py; launch build/SpitABrainrot.rbxlx in a separate Studio and check `require(game.ReplicatedStorage.Shared.Config).StationChests` exists. Play, then require StationChestsSpec (1157), ZoneAssetPartsSpec and ShopModelsSpec on the server, and call the eight gameplay specs. Run tests/studio/StationChestsFx.spec.luau with eval_client_runtime inside task.spawn, polling a _G result (about 15 s).

## Verified build
`/home/bbs/git/worktrees/SpitaBrainrot/agent-office-ask-46-pr-14-chest-upgrades-inspection-and/build/SpitABrainrot.rbxlx`, SHA-256 `22ea2a12fa40d6449917f0df4f9ddad86be06ac3dcd781a25b45c67891377e3e` (7,019,491 bytes). The specs ran on the build just before it (8c49c4bb…), which differs only by one unused client field.
