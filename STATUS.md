# ASK-44 · Infinity Realm zone · PR #12

Task for agent_reco on agent-office-ask-44-pr-12-restyle-infinity-realm-zone-with from main be2994e. Only the Infinity Realm zone: `Config.Zones[12]` is `Transcendent`, theme `Infinity Realm`, wall `Dimensional Collapse` (sign "Infinity Realm | Dimensional Collapse", local 1100-1200, z -1088 to -1188, middle -1138, the last zone before the INFINITY gate). ZoneDressing is keyed by theme, so the entry is `Config.ZoneDressing["Infinity Realm"]`. No publication, purchase, upload or access changes.

Requested:
1. Neon Dimension Skybox (Liquse) 122988610792524: a client-side sky swap while the local player's character or camera is in this zone, with the normal sky back on leaving and a short smooth transition. Fall back to a six-face canopy over this zone only if the swap doesn't work.
2. Golden Of The Void 11399290832 (already in assets/zone-models; the Outer Space copies stay put): copies as floating centrepieces over the walkway, above players and the camera. Its sky-dome part stays excluded. Non-colliding.
3. Black Fade Wall Big 105836608538550 on both faces of every wall (full height, grounded, depth kept, centre lane clear) and across the whole walking floor (flat).

Visual only, decor anchored with CanCollide, CanTouch and CanQuery off, motion scaled by graphics and calm under reduced motion.

## Done
- (start) status.

## In progress / next step
- Inspect the Neon Dimension Sky in an isolated Studio copy (six face ids), then code.

## Open decisions
- (none yet)

## How to test
npm test; python3 tools/build_place.py; open build/SpitABrainrot.rbxlx in a separate Studio, Play, require ZoneAssetPartsSpec on the server, then the eight gameplay specs; walk to z about -1138 and back out.
