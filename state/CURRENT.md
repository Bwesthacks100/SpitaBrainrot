# Current handoff

ASK-62 rarity auras (branch agent-office-ask-62-rarity-aura-system-for-creature-models, based on main 55f26ea with PR #25 merged).

Built: `Config.RarityAura` (one row per rarity: Enabled, Color from RarityStyle, Intensity, Brightness, Range, Rate, Size, Speed, Highlight, Outline) and `Config.RarityAuraTuning` (12 nearest within 90 studs, graphics and reduced-motion scales). `src/client/RarityAuras.luau` puts a PointLight, sparkles and an outline-only Highlight on a hidden part inside any Model with `CreatureId`, sized to its bounding box; creature parts are never written. ON: Godly, Divine, Cosmic, Eternal, Transcendent.

Evidence: `state/TESTS.md` T-078 (npm 429, RarityAuras spec 209, 16 server specs incl. AlleyMaterials 17,288), `docs/screenshots/ask-62`.

Next: office review of the commit, then open the PR against main (do not merge). After that, agent_reco checks the look and decides on Secret and the lower tiers. When the real 3D models arrive, check they carry `CreatureId` and `Rarity` attributes. Offers stay Enabled = false.
