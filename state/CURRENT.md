# Current handoff

ASK-65 (mission "Spit shop build, part one", task 2 of 3), branch agent-office-ask-65-starter-pack-and-value-bundle-mission, based on the ASK-64 branch. No push, no PR.

Done: starter_pack 329, value_bundle 999, value_upgrade 749 (Enabled = false, Id = nil, RulesVerified 0); TargetPrice on the 12 singles; optional Config fields `Needs` / `Unless`; StoreLogic.canPrompt hides a bundle whose Includes are all owned and applies Needs / Unless; snapshot `parts`; StoreService reply `not_needed`; src/shared/StoreRow.luau holds the row text and visibility (StoreClient uses it). Evidence: `state/TESTS.md` T-079.

Next: task 3 Income 3 Hours builds on this branch (Starter Pack and Rookie Kit each grant their own one-time Income Hour via `store.granted`). Not checked: Store-panel screenshot (client UI not run).
