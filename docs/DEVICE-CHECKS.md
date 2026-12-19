# Device acceptance checks (phase 07 Interface) - for a human tester

These checks need real input and Roblox's own UI, which the Studio automation here cannot drive (it cannot press GUI buttons, tap, or capture CoreGui). Run them on a build of this branch, record results in `state/TESTS.md` as a new T-entry (device, input, pass/fail, notes, screenshot names), then update `state/TASKS.md` row 07.

Use a fresh profile (or Settings > "Replay the first-run guide"). Studio's Device Emulator is acceptable for the first pass; a physical device is needed for the final sign-off.

## 1. Onboarding, once per input path
Paths: (a) touch on a phone, (b) touch on a tablet, (c) mouse + keyboard, (d) gamepad (console or Studio with a controller).
Complete the guide end to end: walk to the pad (arrows from base) -> hold to charge and release (HOLD/Spit touch button on touch, mouse button, right trigger) -> run home past the safe line -> place the creature (Items menu or result panel) -> collect cash -> buy a Power or Speed upgrade. Confirm the panel text and arrows advance at each step, the short-shot explanation is readable, "Skip guide" works, and Settings > Replay restarts it.

## 2. Every visible control, per input path
For each rail button (Items, Index, Rebirth, Settings) and each station screen (Power/Speed shop, Mutation Machine, Fusion, Rebirth confirm):
- opens by tap / click / A button; first control is focused on gamepad; d-pad moves through every button in order;
- each button does what its label says (place, favourite, sell, swap -> "Move here", bulk sizes, equip, perks, titles, preview/confirm/cancel);
- closes with the X (tap/click/A on X), with B on gamepad and with Backspace on keyboard; after closing, gamepad focus is gone and the avatar/charge controls work again (walk, jump, hold-to-spit);
- no button is smaller than a finger on phone (about 44 px) and no text is hard to read.

## 3. Chat and system overlays (desktop, phone, tablet, console)
With the HUD visible and during a chase:
- open the Roblox chat window, then the player list, then the Roblox menu (Esc / hamburger): does any HUD element (stats, banner, guide panel, rails, charge meter, touch buttons) sit underneath, get covered or block them?
- on phone: top-left menu/chat buttons vs the stats strip and left rail; thumbstick and jump button vs rails; notch/rounded corners vs margins;
- on console: TV safe margin, and the on-screen keyboard when chatting;
- with a menu open, confirm chat/system UI still opens above it and closes cleanly.
Record each overlap as a screenshot with the device name.

## Known harness gaps (why these are manual)
Simulated clicks/taps/gamepad A do not activate GuiButtons in Studio automation; screenshots exclude CoreGui; sound audibility cannot be observed; a published place is needed for a DataStore rejoin check.
