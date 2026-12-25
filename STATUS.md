# ASK-55 — PR #21: show the Volcano and Alien world events

Task (agent_reco, ad hoc): world events volcano and alien only tint the screen and shower particles; nothing is
modelled. Part a (client-side, driven by the existing WorldEvent attributes): a volcano eruption at the plaza fountain
(lava/smoke, glow, light shake, sound) and an alien ship (asset 93095867317942) that flies in, lands with a beam, aliens
(asset 4709665913) idle near it, then it leaves. Mobile budget, full cleanup, assets in assets/world-events + manifest.
Part b (aliens carrying catchable monsters): proposal only, to Pam via tell_pam; wait for approval, do not build.
Eve works on PR #20 in parallel (leaderboard, station prompts, spit styles, speed, camera): stay out of those.
PR title "PR #21: ...". Branched from origin/main cb7b239.

## Done
- Told Pam the file list (Config block after WorldEventLooks, EventsClient start call, build/project/manifest, new files).
- Asset audit (throwaway baseplate, raw InsertService:LoadAsset, nothing sanitised): both assets have 0 scripts.
  Alien 4709665913: 1 MeshPart + 2 Neon eye Parts + 1 Weld, 6.9 studs tall. Ship 93095867317942: 132 MeshParts + 32 Parts
  + 235 BTWelds, 21 x 9.9 x 21 studs, ~34k triangles. Pivoted to the origin (base on y = 0), exported, cleaned with
  tools/rbxm_to_rbxmx.py (welds dropped, parts anchored, no collide/touch/query) into assets/world-events.
- default.project.json + tools/build_place.py: ReplicatedStorage.Assets.WorldEvents. tools/gen_manifest.js writes a
  `worldEventModels` section (externalAssets stays [] because nothing is loaded by id at runtime).

## In progress
- Config.WorldEventScenes + src/client/WorldEventScenes.luau (volcano + alien scenes), node tests, Studio spec.

## Next step
- Write the client module, started from EventsClient.start.

## Open decisions
- None yet. Part b proposal not sent yet.

## How to test
- `npm test`
- Studio: `python3 tools/build_place.py`, launch a managed copy, solo_playtest, on the server set
  `workspace:SetAttribute("WorldEvent", "volcano")` (or "alien") plus WorldEventName/WorldEventEnds; clear to end.
