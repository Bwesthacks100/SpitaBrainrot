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

## In progress
- Mockup of the compact and expanded label for Pam (checkpoint).

## Next step
- Send formatter examples + mockup to Pam, wait for approval. Then: client `CreatureLabels` module, pad Info data
  as attributes, ChaseService carry label, `abbrev` in Shop/Social creature cash lines, Studio verification.

## Open decisions
- None yet.

## How to test
- `npm test`
- Studio: `python3 tools/build_place.py`, launch a managed copy (lesson 20/57), Play,
  `require(game.ServerScriptService.EconomySpec)()` returns the failure count.
