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
- Live-server spec failures: pre-existing on ask-30, caused by spec isolation; fixed (T-053).
- Screenshots of the three changed zones shared; place rebuilt (SHA-256 4e39cbc806436b39d8e147d6647e5455d9da1ffc1a87ea47e96ec8ec3bcaa29a).

## Not done / obstacles
- Celestial Body: only invisible emitter carriers, so nothing static to place.
- Neon Dimension Skybox: one Sky per client; no faithful zone-local form.
- Long-return replay (T-037) not repeated. Scary Wall unplaced. No publishing, uploads, purchases or access changes.
