# Current handoff

ASK-62 rarity auras (branch agent-office-ask-62-rarity-aura-system-for-creature-models, based on main 55f26ea with PR #25 merged).

Built: `Config.RarityAura` (one row per rarity: Enabled, Color from RarityStyle, Intensity, Brightness, Range, Rate, Size, Speed, Highlight, Outline) and `Config.RarityAuraTuning` (12 nearest within 90 studs, graphics and reduced-motion scales). `src/client/RarityAuras.luau` puts a PointLight, sparkles and an outline-only Highlight on a hidden part inside any Model with `CreatureId`, sized to its bounding box; creature parts are never written. ON: Godly, Secret, Divine, Cosmic, Eternal, Transcendent. Late CreatureId and root changes are handled (review).

Evidence: `state/TESTS.md` T-078 and T-078a (npm 429, RarityAuras spec 251, 16 server specs incl. AlleyMaterials 17,288, 2-client multiplayer), `docs/screenshots/ask-62`.

Opened as [PR #27](https://github.com/Bwesthacks100/SpitaBrainrot/pull/27) against main, not merged. Next: re-check, then agent_reco's review. agent_reco decides whether the faint Secret aura stays on. When the real 3D models arrive, check they carry `CreatureId` and `Rarity` attributes. Offers stay Enabled = false.
