# ASK-42 · Celestial Realm zone · PR #10

Task for agent_reco on agent-office-ask-42-restyle-celestial-realm-zone-in-spit-a from main fb218b3. Only the Celestial Realm zone: `Config.Zones[9]` is `Divine`, theme `Celestial Realm` (sign "Celestial Realm | Celestial Wave"). ZoneDressing is keyed by theme, so the entry is `Config.ZoneDressing["Celestial Realm"]`. No publication, purchase, upload or access changes.

Requested: (1) Light (wall) 1211457946 on the whole walking floor and on both faces of every wall, full height and grounded, everything bright white but not blinding (check exposure/bloom in Play); (2) 3 Celestial Circles 137388531247424 flat about 1 stud over the walkway, spread along it, slow client spin stopped by reduced motion, non-colliding; (3) flying stars recreated from Celestial Body 10208390271's emitter settings (its parts are invisible carriers), between head height and the wall top, scaled by graphics level, off/calm with reduced motion, particle budget reported. Visual only.

## Done
- (nothing committed yet)

## In progress
- Reading the code; next: isolated Studio copy, insert 1211457946, 137388531247424, 10208390271; read the emitters; export and clean the first two with tools/rbxm_to_rbxmx.py.

## Open decisions
- (none yet)

## How to test
npm test; python3 tools/build_place.py; open build/SpitABrainrot.rbxlx in a separate Studio, Play, run the server specs and the eight gameplay specs; walk to the Celestial Realm zone.
