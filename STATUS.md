# ASK-38 · Cloud Kingdom | Lightning · PR #6

Task for agent_reco on agent-office-ask-38-pr-6-restyle-cloud-kingdom-lightning from verified main aeb8c57. Only Cloud Kingdom. No publication, purchase, upload or access changes.

## Done
- d464698 Inspected all five IDs in an isolated Studio baseplate. Exported and converted both models, placed eight 0.3-stud panels and one uninterrupted floor, added server geometry and spit checks. npm test 320 passed.
- c475786 Client-only shared pulse and mist, contrast tint and graphics tests. 322 Node tests passed. First Studio run passed server, gameplay and zone client specs. Added a regression for rapid motion toggles after reproducing a replay, fixed by cancelling the pulse envelope.
- e2eb9fc Asset audit with source settings and budgets. Last intermediate push.
- fd986fb Final checks passed, 322 Node tests and all 21 Studio specs. Five Play images shared and confirmed in browser Preview. See state/TESTS.md T-059.
- No permission errors. Store titles for lightning reversed in brief, following numeric IDs. Fog explicitly uses someone else's texture. Rights unverified.

## In progress and next step
Awaiting office review. After approval push HEAD, open the Cloud Kingdom PR against main with the required office footer and report the URL, path and SHA-256 to Pam.

## Decisions
No pending decisions. Use IDs as supplied, reduced motion disables lightning and keeps static mist.

## How to test
Run npm test and python3 tools/build_place.py. Launch build/SpitABrainrot.rbxlx in a separate managed Studio. Play, require ZoneAssetPartsSpec and ShopModelsSpec on server, then require and call Chase, Launch, Economy, Interface, Progression, Social, Events and Store specs. Run ZoneEffects, WaterMotion, ShopIdle and TunnelBreachFx client specs verbatim. Check entrance, interior, sky, low graphics and reduced motion, share captures and inspect in browser.

## Verified build

`/home/bbs/git/worktrees/SpitaBrainrot/agent-office-ask-38-pr-6-restyle-cloud-kingdom-lightning/build/SpitABrainrot.rbxlx`

SHA-256 `0b35bcd6b75e70f6609ff55e40a28c4743a9ba9f6787fa17d7d84bbdcceaf035`
