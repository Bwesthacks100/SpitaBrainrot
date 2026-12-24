# ASK-53 — Clean up overlapping creature/brainrot overhead labels

Task (agent_reco, ad hoc): creature BillboardGuis stack over each other and hide the camp signs ("COLLECT ALL",
"OFFLINE CHEST"). Abbreviate creature cash (K/M/B/T) with a shared helper plus specs; compact Scale-sized billboard
(MaxDistance ~30, AlwaysOnTop false), rarity-coloured bold $/s, full details (name, rarity, stored $) within ~12
studs or on hover; dark rounded pill (UICorner + UIStroke, BackgroundTransparency ~0.35); camp signs stay clear.
Checkpoint: formatter + mockup go to Pam (tell_pam) and wait for approval before rolling out to every creature.
Stay out of Nia's (treadmill tiers, PR #17) and Rex's (alley widen, PR #18) code. PR title "PR #19: ...".
Branched from origin/main 7025ada.

## Done
- Formatter: `EconomyText.abbrev` (src/shared/EconomyText.luau), node mirror `abbrevN` + example table
  (tests/node/run.js "Creature labels (ASK-53)"), same table in tests/studio/Economy.spec.luau. npm test 365/0;
  the spec table run through the real Luau CLI: 0 failures.

- 447e9e8: checkpoint draft + mockup screenshots, sent to Pam. Approved by agent_reco with Pam's picks:
  Q1 = nearest pad within 12 studs + hovered pad expands; Q2 = grey "Locked" pill.
- 219e137: rollout. Pad data as attributes (EconomyService), client `CreatureLabels` (nearest/hover loop) using shared
  `CreatureLabelView`, ChaseService carry tag in the same pill (no AlwaysOnTop), `abbrev` in ShopClient (pad lines,
  sell price, "Sold for"), SocialClient trade lines, ChaseHud catch income. Node checks.
- Final commit: `CreatureLabels.padAt` (hover hit test, testable), client spec tests/studio/CreatureLabels.spec.luau
  (65 checks pass), after screenshots, state/TESTS T-072, DECISIONS, CURRENT.
- Verification on build/SpitABrainrot.rbxlx (SHA-256 5b5e2b24...): npm test 371/0; client spec 65 checks; Economy,
  Chase, Launch, Interface, Progression, Social, Events, Store, Training specs 0 failures; no runtime errors.

- Review (Xan): two-client multiplayer run recorded in state/TESTS.md T-072: each client sees both bases' labels with
  the same text, rate change / removal / placement / leave reach both, expansion is per client. No errors.

- Xan's re-check passed. Opened [PR #19](https://github.com/Bwesthacks100/SpitaBrainrot/pull/19) against main, titled "PR #19: compact creature labels (short cash,
  stud-sized pills, camp signs clear) (ASK-53)".

## In progress
- Nothing.

## Next step
- agent_reco reviews and merges [PR #19](https://github.com/Bwesthacks100/SpitaBrainrot/pull/19). No publishing.

## Open decisions
- None. Not checked: real-mouse hover (Studio mouse outside the viewport), the carry tag in a live chase, phones.

## How to test
- `npm test`
- Studio: `python3 tools/build_place.py`, launch a managed copy (lesson 20/57). Before Play, add
  tests/studio/CreatureLabels.spec.luau as ReplicatedStorage.CreatureLabelsSpec (lesson 60). In Play, the client
  `require` it inside task.spawn -> check count; on the server, `require(game.ServerScriptService.EconomySpec)()` -> failures.
