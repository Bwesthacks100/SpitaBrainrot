# Current handoff

ASK-67 (Lighting.Technology = Voxel), branch agent-office-ask-67-lighting-technology-set-explicitly-to, based on origin/main c25aded. Pushed, PR open for review, DO NOT MERGE (needs an owner decision).

Done: `tools/build_place.py` writes Technology = 1 (Voxel) on Lighting; Node test builds the place and checks it (npm test 448 pass). Evidence: `state/TESTS.md` T-081.

Found: Voxel alone is not look-neutral. Studio's migration normally adds Lighting children ColorGrading (Retro) and Bloom (0); a file with Technology skips that, so the alley guard fails (6630 vs 6632 lines) and outdoors, Uncommon, Rare and Epic look different.

Next (agent_reco decides): A) drop the change; B) also write those two children (guard passes, plaza, walls and Uncommon match main, but Rare and Epic stay brighter, cause unknown); C) investigate Rare and Epic first. Do not edit the guard.

Not checked: the migration notice itself (not visible to the tools), phone, console, 8 players, framerate.
