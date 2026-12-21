# ASK-31 / task #6 status (2026-12-20)

Worktree: /home/bbs/git/worktrees/spit-a-brainrot/agent-office-ask-31-polishing-roblox-game-title-fix
Branch: agent-office-ask-31-polishing-roblox-game-title-fix (the office's mission branch for task #6).
It contains the title fix (T-051) and the merged agent-office-ask-31-polish-release work (b422378).

## Done
- Title: "Spit a Brainrot" on the project and both plaza sign faces, including older plazas (T-051).
- Converter `tools/rbxm_to_rbxmx.py` and cleaned models in `assets/zone-models` (T-052).
- Build embeds them as ReplicatedStorage.Assets.ZoneModels and hoists their SharedStrings to the root.
- `ZoneAssetParts` places Ice Cave Entrance (Crystal Caves), Golden Of The Void (Outer Space) and
  Glitch Effect (Dimensional Rift) outside the chase walls; ZoneAssetPartsSpec PASS (254 parts).
- Moving water verified in Studio, including the reduced-motion stop (T-050).
- Screenshots of the three changed zones shared; place rebuilt (SHA-256 0c0554fc23c9b79c563f111a8c3a03a98bc8caa52eb71d81c44277f3e3f0fa50).

## Not done / obstacles
- Celestial Body: only invisible emitter carriers, so nothing static to place.
- Neon Dimension Skybox: one Sky per client; no faithful zone-local form.
- The eight gameplay specs pass in edit but 8 income/leaderboard/event checks fail on a live Play server;
  not yet checked whether that predates this work.
- Long-return replay (T-037) not repeated. Scary Wall unplaced. No publishing, uploads, purchases or access changes.
