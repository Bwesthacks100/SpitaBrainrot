# Current handoff

ASK-66 (mission "Spit shop build, part one", task 3 of 3), branch agent-office-ask-66-income-3-hours, based on the ASK-65 branch (which holds tasks 1 and 2). Review (Hana) asked for the non-embedded specs and the PR; both done, see T-080.

Done: income_3h 199 (Enabled = false, Id = nil, RulesVerified 0); income_hour and income_3h share Timer "income" (one store.timed.income, one 24 h cap, income x2 once); speed gets the same rule; snapshot timedLeft by timer; clean folds an old timed.income_hour in. Rebuilt and tested in a managed Studio: `state/TESTS.md` T-080. Plan updated: `docs/SPIT-SHOP-PLAN.md` 9.1.

Next: after review passes, push and open the mission PR "Spit shop build, part one" against main (do not merge). Not checked: no screenshot or Store-panel run.
PR: https://github.com/Bwesthacks100/SpitaBrainrot/pull/28 (open, not merged).

ASK-62 rarity auras (branch agent-office-ask-62-rarity-aura-system-for-creature-models, based on main 55f26ea with PR #25 merged).

Built: `Config.RarityAura` (one row per rarity: Enabled, Color from RarityStyle, Intensity, Brightness, Range, Rate, Size, Speed, Highlight, Outline) and `Config.RarityAuraTuning` (12 nearest within 90 studs, graphics and reduced-motion scales). `src/client/RarityAuras.luau` puts a PointLight, sparkles and an outline-only Highlight on a hidden part inside any Model with `CreatureId`, sized to its bounding box; creature parts are never written. ON: Godly, Secret, Divine, Cosmic, Eternal, Transcendent. Late CreatureId and root changes are handled (review).

Evidence: `state/TESTS.md` T-078 and T-078a (npm 429, RarityAuras spec 251, 16 server specs incl. AlleyMaterials 17,288, 2-client multiplayer), `docs/screenshots/ask-62`.

Opened as [PR #27](https://github.com/Bwesthacks100/SpitaBrainrot/pull/27) against main, not merged. Next: re-check, then agent_reco's review. agent_reco decides whether the faint Secret aura stays on. When the real 3D models arrive, check they carry `CreatureId` and `Rarity` attributes. Offers stay Enabled = false.
