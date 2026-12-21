# Zone asset inspection

2026-12-20. Creator Store metadata and isolated Studio preview; IDs and creators are provenance, not a license or proof of access in the eventual experience. Preview scans hierarchy, not third-party rights. All assets remain unverified for release.

| ID | Store name | Creator | Preview script count | Notes |
| --- | --- | --- | --- | --- |
| 10383034781 | fire | Bunsworkreal | 0 |  |
| 6888930318 | fire effect | mantaholic | 0 |  |
| 8615444063 | Realistic Fire | 1LT_Hunter | 0 |  |
| 96144751629641 | Dimensional Eye | sansheq | 0 |  |
| 122988610792524 | Neon Dimension Skybox (by Liquse) | Liquse | 0 | third-party skybox; not installed globally |
| 13435646872 | Glitch Particles | Lynxcatman70 | 0 |  |
| 10947935377 | Glitch Effect | akanx76 | 0 |  |
| 13233898728 | ERROR_GLITCH | unit34ww | 0 |  |
| 10208390271 | Celestial Body | wu3so | 0 |  |
| 137388531247424 | Celestial Circle | kasperp8 | 0 |  |
| 1211457946 | Light (wall) | Leamir | 0 |  |
| 12833834270 | Cloud/Fog (Texture not mine) | IROP_Gamer | 0 | texture explicitly not creator's |
| 11399290832 | Golden Of The Void | Rby8479 | 11 | scripts excluded |
| 8306030089 | lightning part (particle) | Phex_dev | 0 |  |
| 16138018021 | Lightning Particles | PurpleTraker | 0 |  |
| 3049278531 | moving water | sluglord | 0 |  |
| 8654579793 | Gold Wall | velvetcrim | 0 |  |
| 132757970707421 | Ice Crystal | cube3D | 0 |  |
| 108938727946471 | Ice Cave Entrance | cube3D | 3 | scripts excluded |
| 15353654638 | smooth mountain of snow | seG1as | 0 |  |
| 16164235601 | Realistic snow | Maksum1111yo | 0 |  |
| 15508125361 | Snow tree | Lilycamp84 | 0 |  |
| 16069327423 | Snow | freKdkr | 0 |  |
| 243533538 | Snow Particles (Realistic) | jbjgang2 | 0 |  |
| 105836608538550 | Black Fade Wall Big | Markolo5G | 0 |  |
| 101651862787665 | Black Brick Wall | JujuMoi11 | 0 |  |
| 9371680959 | Scary Wall | RainerSembir5 | 0 | Scary Wall: no earlier zone assignment |
| 5533397292 | ice wall | EnzoHorizon | 0 |  |
| 12656184355 | Rock wall | Sashathepolicedog | 0 |  |
| 3108354047 | rock wall | charmandercool361 | 0 |  |
| 11687409605 | Ice Wall | Dev_Bloxeys | 0 |  |
| 11687389472 | Rock wall | Dev_Bloxeys | 0 |  |
| 11687402067 | Lava Wall | Dev_Bloxeys | 0 |  |

The Lua world uses built-in material/color appearances based on 11687402067, 11687409605 and 101651862787665. Local capped particle reinterpretations use texture dependencies observed inside 6888930318 (2683896539), 243533538 (99851851), 8306030089 (569507523), 13435646872 (5352896021) and 96144751629641 (11620040569); they are not full copies of the source models. Particle defaults observed in source were much higher, including 1000/s snow and nine 1000/s glitch emitters. Runtime caps, distance gating and reduced-motion/graphics controls replace those defaults. No scripts, remotes, audio, constraints or global skyboxes were imported. Other listed assets were inspected but not incorporated. Exact zone mapping is based on the names supplied by agent_reco, not ID order. Two different Rock wall names may be ambiguous. Dependencies, provenance, rights and access for all assets and textures remain unverified.

## T-049 per-zone checklist (2026-12-20)

Status "integrated" below means the specifically described **portion** is present, not that the complete original model or behavior is reproduced. Static copies are reconstructed from allowlisted captured visual properties in `assets/zone-safe-parts.json` and `src/server/ZoneAssetParts.luau`; mesh parts are rendered with their source mesh as a SpecialMesh, using a color map as its texture when present. SurfaceAppearance normal/roughness/metalness maps, dynamic behavior, original emitters, sound, lights, scripts and constraints are not retained. Wall copies are scaled decorations outside the chase walls; floor copies are resized noninteractive overlays. Every source and dependency remains unverified for rights and eventual experience access.

- **Lava Canyon:** Rock wall textures  - **ambiguous**: no supplied store item has that exact name; three independently named Rock wall assets below were used, but which one is intended as the texture is not established. Rock wall 11687389472, 12656184355 and 3108354047  - **integrated**: static part geometry/material/color, scaled and repeated. Lava Wall 11687402067  - **integrated**: resized static floor part. fire 10383034781, fire effect 6888930318, Realistic Fire 8615444063  - **integrated, partial**: bounded local emitters using one texture from each; no original complete effect, audio or light.
- **Crystal Caves:** Ice Wall 11687409605  - **integrated**: static part. ice wall 5533397292  - **integrated, partial**: source mesh on a noninteractive SpecialMesh. Snow 16069327423 and Realistic snow 16164235601  - **integrated, partial**: source meshes; the latter loses PBR maps other than color. Ice Cave Entrance 108938727946471  - **unavailable for faithful source reconstruction**: Studio inserted it but it contains 44 UnionOperations and 24 wedges; the local recipe exporter cannot serialize union geometry, so it was not replaced by incomplete wedges. Three embedded ModuleScripts were stripped during inspection.
- **Frozen Wasteland:** Ice Wall 11687409605, ice wall 5533397292, Snow 16069327423, Realistic snow 16164235601  - **integrated** as described for Crystal Caves. Ice Crystal 132757970707421  - **integrated, partial**: source mesh and texture. Snow tree 15508125361  - **integrated, partial**: source mesh and color map, without other PBR maps. smooth mountain of snow 15353654638  - **integrated, partial**: source mesh. Snow Particles (Realistic) 243533538  - **integrated, partial**: capped local emitter using its source texture rather than its 1000/s original.
- **Black Hole:** Black Brick Wall 101651862787665  - **integrated**: static source part geometry/material/color, scaled as outside scenery.
- **Outer Space:** Black Fade Wall Big 105836608538550  - **integrated**: seven static parts, scaled as outside scenery, without its light. Golden Of The Void 11399290832  - **integrated, partial**: one bounded source flame texture only. The full model is **unsafe to copy wholesale**: it contained 11 scripts, humanoid/body movers, oversized meshes and other active objects; safe reconstruction of its recognizable full form remains undone.
- **Golden Kingdom:** Gold Wall 8654579793  - **integrated**: static part and six source decals, scaled as outside scenery. moving water 3049278531  - **integrated, partial**: resized, softened static floor and source texture; no moving beam, emitter or light. It is not claimed to animate.
- **Cloud Kingdom:** lightning part 8306030089 and Lightning Particles 16138018021  - **integrated, partial**: one capped texture-derived emitter from each. Cloud/Fog 12833834270  - **integrated, partial**: one capped texture-derived emitter, not the complete source effect; source explicitly says  "Texture not mine, " so permission is especially unresolved.
- **Celestial Realm:** Light 1211457946  - **integrated, partial**: static wall part, without its light. Celestial Circle 137388531247424  - **integrated, partial**: source mesh rendered as SpecialMesh. Celestial Body 10208390271  - **integrated, partial**: one source particle texture only; original constrained moving assembly is not copied.
- **Dimensional Rift:** ERROR_GLITCH 13233898728, Glitch Effect 10947935377 and Glitch Particles 13435646872  - **integrated, partial**: one bounded source texture-derived emitter per item. The Glitch Effect's animated bodies, audio, 18 motors and 36 original emitters were not copied; the complete model is not integrated.
- **Infinity Realm:** Dimensional Eye 96144751629641  - **integrated, partial**: bounded emitter using its source texture. Neon Dimension Skybox 122988610792524  - **unsafe as a global sky replacement / not integrated**: a Sky changes every zone and user requested zone-local appearance; the current source builder has no vetted zone-local skybox representation. Its third-party rights also remain unverified.
- **Unassigned:** Scary Wall 9371680959  - **ambiguous**: no zone assignment supplied; left unplaced as instructed.

All 32 assigned IDs inserted successfully into an isolated Studio copy for inspection; this does not establish that their dependencies will be accessible in a published universe. The versioned allowlist retains no executable scripts, remotes, constraints, sound, body movers or arbitrary behaviors. Some assets are only represented by extracted textures and therefore **the complete requested model work remains open**. The Ice Cave union geometry and safe reconstruction of the large active models need an explicit source-compatible model serialization pipeline and visual review; replacing those with generic parts would not meet the request.

## T-052 complete models (2026-12-20)

`tools/rbxm_to_rbxmx.py` converts a binary Studio export into `assets/zone-models/<id>.rbxmx`: only Model, Folder, Part, WedgePart, CornerWedgePart, MeshPart, UnionOperation, SpecialMesh, BlockMesh, CylinderMesh, Decal, Texture and SurfaceAppearance survive (ProceduralModel/GeneratedFolder become Model/Folder with container properties only); every other class is dropped with its descendants; tags, attributes, UniqueId and HistoryId are removed; parts are forced Anchored with CanCollide/CanTouch/CanQuery off; union geometry is kept as SharedStrings. Each file starts with a provenance comment listing what was dropped. `ZoneAssetParts` repeats the allowlist and flags at runtime and removes fully invisible parts that only the removed scripts could have shown.

- **Ice Cave Entrance 108938727946471 (Crystal Caves): integrated, complete static geometry.** All 44 UnionOperations and 24 wedges, round-trip identical in Studio; 3 embedded scripts removed at insert. Supersedes the T-049 "unavailable" note.
- **Golden Of The Void 11399290832 (Outer Space): integrated, static form.** The orb and spiky halo; dropped Humanoid, BodyGyro, 2 BodyPosition, NumberValue, 4 emitters (11 scripts removed at insert) and invisible laser helpers. Its separate `Sky` part, an inverted cloud sphere at mesh scale -2104, is excluded: it acts as a sky dome over the alley and neighbouring zones. The T-049 partial recipe is replaced; the bounded flame emitter remains.
- **Glitch Effect 10947935377 (Dimensional Rift): integrated, static only.** The three glitch-textured bodies (18 MeshParts, 72 Textures); its 6 animations, 3 AnimationControllers, 18 Motor6D, 36 emitters, 9 lights and 3 sounds are dropped, so it does not animate or glow. The T-049 partial recipe is replaced; the bounded emitter remains.
- **Celestial Body 10208390271 (Celestial Realm): not integrated.** All 10 parts are fully transparent carriers for its 10 emitters, 2 CylindricalConstraints and welds; with those dropped nothing visible remains. The bounded texture-derived emitter from T-049 remains its only representation.
- **Neon Dimension Skybox 122988610792524: not integrated.** Roblox renders one Sky per client from Lighting, so a skybox cannot be zone-local; textured panels would show seams and parallax and would not represent it faithfully.
- **Scary Wall 9371680959:** still unplaced.

Rights, dependencies and access in an eventual published experience remain unverified for every source.

## T-054 Frozen Wasteland restyle (ASK-35, 2026-12-21)

Inserted into a separately launched baseplate Studio copy (closed afterwards); the insert sanitizer reported 0 scripts and 0 package links for each. None of the five store descriptions carries a "don't re-upload" or similar creator note (two are empty, 243533538 says only "Achieved with the new ROBLOX Particle Emitter", 132757970707421 is a generated item description). Rights, dependencies and access in a published experience remain **unverified** for all of them.

| ID | Store name (creator) | Contents | Dropped by the converter | Used for |
| --- | --- | --- | --- | --- |
| 15508125361 | Snow tree (Lilycamp84) | one MeshPart "Snow tree (Free)", mesh 8020307961, SurfaceAppearance colour map 8020312901 only, 30.1 x 42.7 x 26.9 | nothing (CustomPhysicalProperties not serialized) | three 30-stud trees, alternating sides, 30 studs beyond the alley edge |
| 132757970707421 | Ice Crystal (cube3D) | Model > Model > Model > Model > MeshPart "body_geom", mesh 118623500033302, texture 123342689584210, 1.0 x 2 x 0.76 | nothing | four crystals (20 and 16 studs) standing on the ground 15 studs beyond the alley edge |
| 243533538 | Snow Particles (Realistic) (jbjgang2) | one invisible 470 x 1 x 571 Part with a ParticleEmitter: texture 99851851, Rate 1000, Lifetime 5-10, Speed 30, SpreadAngle 50, Size 0.33/0.40/0.33, Transparency 0 -> 0.044 -> 1, white, LightEmission 0.5, Box/Volume, EmissionDirection Top on a part flipped upside down | not exported (only an emitter) | our own emitter in `ZoneEffects`: same texture, size, fade, colour, light emission, spread and lifetime, one 64 x 30 x 80 volume over this zone only, Rate 4/8/16 by graphics level, off and cleared with reduced motion, distance-gated at 180 studs. Speed 2-4 instead of 30, so flakes drift and stay in the zone for their 5-10 s life rather than falling 150-300 studs |
| 5533397292 | ice wall (EnzoHorizon) | one MeshPart, mesh 5533245667, no texture, Ice material, colour (4, 175, 236); only its -Y face is modelled, with a jagged top edge | nothing | a noninteractive skin on each of the zone's six chase walls (`WallSkins`), modelled face to the alley. The collision walls keep their size, position, material and collision; the skins are anchored with CanCollide/CanTouch/CanQuery off, so rays and runners still hit the original walls |
| 11687409605 | Ice Wall (Dev_Bloxeys) | one plain Part "Part", 19 x 12 x 2, Ice material, colour (128, 187, 219); no mesh, texture or children | nothing | the zone's `SuppliedFloor` overlay (24 x 0.04 x 80, noninteractive) |
| 16164235601 | Realistic snow (Maksum1111yo) | one MeshPart "MeshPart", mesh 8886220386, SurfaceAppearance colour 8885870218, normal 8885892507, roughness 8885891274, 100 x 2 x 100 | nothing | three 20-stud snow ground patches under the trees, and three 7-stud patches flattened to 0.15 studs on the chase floor along its edges |
| 15353654638 | smooth mountain of snow (seG1as) | Model "snow" > MeshPart "Mesh", mesh 15353635174, Glacier material, 16 x 3.5 x 16 | nothing | five 14-stud mounds (about 3 studs tall) against the outside of the chase walls |
| 16069327423 | Snow (freKdkr) | Model "snow" > two MeshParts "Snow", mesh 2668491300, Snow material, 5.7 x 0.25 x 7.8 and 8.4 x 0.78 x 7.8 | nothing | two 10-stud drifts outside the walls, and three 6-stud drifts flattened to 0.25 studs on the chase floor edges |

**The names "Snow, Snow tree, Realistic snow, smooth mountain of snow" are not in 11687409605**: it is the single ice-coloured Part above. They match four other assets that were already in this zone since T-049: Snow 16069327423 (freKdkr), Snow tree 15508125361 (Lilycamp84), Realistic snow 16164235601 (Maksum1111yo) and smooth mountain of snow 15353654638 (seG1as). The floor surface itself uses 11687409605 only. Following agent_reco's follow-up (via Pam), those three snow assets were then added on top of it as cleaned models: mounds at the edges outside the walls, patches and drifts along the floor edges and outside the walls. Anything inside the chase path is flattened (at most 0.4 studs above the floor) and, like every decoration, anchored with CanCollide, CanTouch and CanQuery off. Their old flat recipe copies outside the walls were replaced. The two inserted models are both named "snow"; they were renamed only to tell them apart during export, and the original name was restored in the `.rbxmx`.

**Why the tree was "giant":** the native MeshPart templates in `assets/zone-pbr/ZonePbrModels.rbxmx` (meshes 8020307961 and 8886220386) have no InitialSize, so a copy resized at runtime renders at Size times its mesh units. The 20-stud Snow tree recipe drew about 1000 studs tall, and the 12-stud Realistic snow recipe drew a sheet about 600 x 600 studs whose bumps showed through the chase floor. The trees and all three snow assets now come from the cleaned `.rbxmx` files, which keep InitialSize, so they render at their set size. Side effect: without the accidental 600-stud sheet, the ground around this zone is the world's grass apart from the snow patches. **Crystal Caves still has the same 600-stud Realistic snow sheet**; it was left alone as out of scope.

Removed from this zone: the recipe copies of the Snow tree, the two 2-stud Ice Crystals that floated at y = 23, the flat recipe copies of Snow, Realistic snow and smooth mountain of snow, and Frozen's two generic snow emitters (replaced by the one above). The floating recipe copies of 11687409605 and 5533397292 beside the zone are unchanged.

**After agent_reco's Play test (2026-12-21):** the ice wall mesh only models its -Y face, so from outside the walls looked plain; each chase wall now carries two pieces of the 3D model, one facing the alley and one facing out. At agent_reco's request they keep the model's relief: each keeps the source part's depth-to-height ratio (about 4.3 studs deep at the 14.4-stud wall height) with its back plane on the far face of the collision wall, so the ice stands about 2.3 studs proud of each face, from below the ground to above the wall top. They are non-colliding, the collision wall is unchanged, and the inner relief stays outside the centre lane. The "floating slabs" were the old recipe copies of 11687409605 and 5533397292 at y = 23 (removed; those assets now serve as the floor and the wall skins) and the zone's Ice scenery props, raised 9 studs like every zone's props (now 23-stud shards standing on the ground). The brown walls in agent_reco's screenshot belong to Golden Kingdom, the zone before the Frozen sign. Two of the large Ice Crystals moved inside the hallway as four 4.5-stud crystals at the foot of the walls (x = +/-9.7), with six flattened Snow drifts and six small Realistic snow patches lining both walls; everything inside stays outside a 16-stud clear centre lane (`Config.ZoneDressing` `LaneHalfWidth = 8`) and is anchored with CanCollide, CanTouch and CanQuery off.

**Trees and floor snow (agent_reco, 2026-12-21):** the Snow tree's intended size is taken from the asset itself: its published MeshPart is 30.1 x 42.7 x 26.9 studs (mesh 33.9 x 51.2 x 30.2), so the three outside trees are 42.7 studs tall, moved to 36 studs beyond the alley edge with 28-stud snow patches under them. Three walk-through copies at a quarter of that (10.7 studs) stand in the hallway path at x = -5, 0 and 5. Three Realistic snow (16164235601) tiles cover the whole walking floor (24 x 0.4 x 26.7 studs each); the six small inside patches they replace are removed and the inside Snow drifts rise to 0.6 studs. All of it is anchored with CanCollide, CanTouch and CanQuery off. The game has no pathfinding, and its only gameplay raycast (the tutorial's ground probe) cannot hit CanQuery-off parts, so movement, the chase and the camera are unaffected.
