# ASK-43 · Dimensional Rift glitch zone · PR #11

Task for agent_reco on agent-office-ask-43-restyle-dimensional-rift-glitch-zone-in from main 99332db. Only the Dimensional Rift zone: `Config.Zones[11]` is `Eternal`, theme `Dimensional Rift`, wall `Reality Glitch` (sign "Dimensional Rift | Reality Glitch", local 1030-1100, z -1018 to -1088). ZoneDressing is keyed by theme, so the entry is `Config.ZoneDressing["Dimensional Rift"]`. No publication, purchase, upload or access changes.

Requested: walls and floor that look like they glitch, and the air over the walkway (floor to wall top) full of glitch effects, judged and combined from ERROR_GLITCH 13233898728, Glitch Effect 10947935377 (already in assets/zone-models, outside the walls) and Glitch Particles 13435646872, plus our own effects. Visual only; photosensitivity limits (at most about 3 bright flashes a second, no large strobing areas, reduced motion = calm static look); scaled by graphics level with a particle budget.

## Done
- Inspected the three assets in an isolated Studio baseplate (findings go to docs/ZONE-ASSET-AUDIT.md).

## In progress / next step
- Converter check of the two new assets, then code (ZoneAssetParts, ZoneEffects, Config, WorldBuilder palette).

## Open decisions
- (none yet)

## How to test
npm test; python3 tools/build_place.py; open the build in a separate Studio, Play, require ZoneAssetPartsSpec and ShopModelsSpec on the server, the eight gameplay specs, then WorldBoundary, WorldVisuals and the client specs from a scratch build. Walk to z about -1053 (the Dimensional Rift zone).
