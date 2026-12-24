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

- Checkpoint draft: `src/client/CreatureLabels.luau` (build/apply only, NOT wired into Bootstrap yet) and
  `Config.CreatureLabel` tuning. Mockup built from it in a managed Studio Play session (labels made by hand from
  the server Info text): docs/screenshots/ask-53/{before-camp,mockup-compact,mockup-expanded,mockup-entrance}.png.
  Sent to Pam with tell_pam.

## In progress
- WAITING for Pam's approval of the formatter + mockup. Do not roll out before it.

## Next step
- After approval: client `CreatureLabels` module, pad Info data
  as attributes, ChaseService carry label, `abbrev` in Shop/Social creature cash lines, Studio verification.

## Open decisions (asked Pam)
- Expand every pad within 12 studs (as specified, up to ~9 cards) vs only the nearest pad + hovered one.
- Locked pads: keep a grey compact "Locked" pill (default) or show nothing.

## How to test
- `npm test`
- Studio: `python3 tools/build_place.py`, launch a managed copy (lesson 20/57), Play,
  `require(game.ServerScriptService.EconomySpec)()` returns the failure count.
