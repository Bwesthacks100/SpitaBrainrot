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
| 9371680959 | Scary Wall | RainerSembir5 | 0 | Cloud Kingdom (ASK-38) |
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
- **Cloud Kingdom** uses Scary Wall, Black Brick Wall and three local effects. See ASK-38 below.
- **Celestial Realm:** Light 1211457946  - **integrated, partial**: static wall part, without its light. Celestial Circle 137388531247424  - **integrated, partial**: source mesh rendered as SpecialMesh. Celestial Body 10208390271  - **integrated, partial**: one source particle texture only; original constrained moving assembly is not copied.
- **Dimensional Rift:** ERROR_GLITCH 13233898728, Glitch Effect 10947935377 and Glitch Particles 13435646872  - **integrated, partial**: one bounded source texture-derived emitter per item. The Glitch Effect's animated bodies, audio, 18 motors and 36 original emitters were not copied; the complete model is not integrated.
- **Infinity Realm:** Dimensional Eye 96144751629641  - **integrated, partial**: bounded emitter using its source texture. Neon Dimension Skybox 122988610792524  - **unsafe as a global sky replacement / not integrated**: a Sky changes every zone and user requested zone-local appearance; the current source builder has no vetted zone-local skybox representation. Its third-party rights also remain unverified.

All 32 assigned IDs inserted successfully into an isolated Studio copy for inspection; this does not establish that their dependencies will be accessible in a published universe. The versioned allowlist retains no executable scripts, remotes, constraints, sound, body movers or arbitrary behaviors. Some assets are only represented by extracted textures and therefore **the complete requested model work remains open**. The Ice Cave union geometry and safe reconstruction of the large active models need an explicit source-compatible model serialization pipeline and visual review; replacing those with generic parts would not meet the request.

## T-052 complete models (2026-12-20)

`tools/rbxm_to_rbxmx.py` converts a binary Studio export into `assets/zone-models/<id>.rbxmx`: only Model, Folder, Part, WedgePart, CornerWedgePart, MeshPart, UnionOperation, SpecialMesh, BlockMesh, CylinderMesh, Decal, Texture and SurfaceAppearance survive (ProceduralModel/GeneratedFolder become Model/Folder with container properties only); every other class is dropped with its descendants; tags, attributes, UniqueId and HistoryId are removed; parts are forced Anchored with CanCollide/CanTouch/CanQuery off; union geometry is kept as SharedStrings. Each file starts with a provenance comment listing what was dropped. `ZoneAssetParts` repeats the allowlist and flags at runtime and removes fully invisible parts that only the removed scripts could have shown.

- **Ice Cave Entrance 108938727946471 (Crystal Caves): integrated, complete static geometry.** All 44 UnionOperations and 24 wedges, round-trip identical in Studio; 3 embedded scripts removed at insert. Supersedes the T-049 "unavailable" note.
- **Golden Of The Void 11399290832 (Outer Space): integrated, static form.** The orb and spiky halo; dropped Humanoid, BodyGyro, 2 BodyPosition, NumberValue, 4 emitters (11 scripts removed at insert) and invisible laser helpers. Its separate `Sky` part, an inverted cloud sphere at mesh scale -2104, is excluded: it acts as a sky dome over the alley and neighbouring zones. The T-049 partial recipe is replaced; the bounded flame emitter remains.
- **Glitch Effect 10947935377 (Dimensional Rift): integrated, static only.** The three glitch-textured bodies (18 MeshParts, 72 Textures); its 6 animations, 3 AnimationControllers, 18 Motor6D, 36 emitters, 9 lights and 3 sounds are dropped, so it does not animate or glow. The T-049 partial recipe is replaced; the bounded emitter remains.
- **Celestial Body 10208390271 (Celestial Realm): not integrated.** All 10 parts are fully transparent carriers for its 10 emitters, 2 CylindricalConstraints and welds; with those dropped nothing visible remains. The bounded texture-derived emitter from T-049 remains its only representation.
- **Neon Dimension Skybox 122988610792524: not integrated.** Roblox renders one Sky per client from Lighting, so a skybox cannot be zone-local; textured panels would show seams and parallax and would not represent it faithfully.

Rights, dependencies and access in an eventual published experience remain unverified for every source.

## T-054 Frozen Wasteland restyle (ASK-35, 2026-12-21)

Inserted into a separately launched baseplate Studio copy (closed afterwards); the insert sanitizer reported 0 scripts and 0 package links for each. None of the five store descriptions carries a "don't re-upload" or similar creator note (two are empty, 243533538 says only "Achieved with the new ROBLOX Particle Emitter", 132757970707421 is a generated item description). Rights, dependencies and access in a published experience remain **unverified** for all of them.

| ID | Store name (creator) | Contents | Dropped by the converter | Used for |
| --- | --- | --- | --- | --- |
| 15508125361 | Snow tree (Lilycamp84) | one MeshPart "Snow tree (Free)", mesh 8020307961, SurfaceAppearance colour map 8020312901 only, 30.1 x 42.7 x 26.9 | nothing (CustomPhysicalProperties not serialized) | three 30-stud trees, alternating sides, 30 studs beyond the alley edge |
| 132757970707421 | Ice Crystal (cube3D) | Model > Model > Model > Model > MeshPart "body_geom", mesh 118623500033302, texture 123342689584210, 1.0 x 2 x 0.76 | nothing | four crystals (20 and 16 studs) standing on the ground 15 studs beyond the alley edge |
| 243533538 | Snow Particles (Realistic) (jbjgang2) | one invisible 470 x 1 x 571 Part with a ParticleEmitter: texture 99851851, Rate 1000, Lifetime 5-10, Speed 30, SpreadAngle 50, Size 0.33/0.40/0.33, Transparency 0 -> 0.044 -> 1, white, LightEmission 0.5, Box/Volume, EmissionDirection Top on a part flipped upside down | not exported (only an emitter) | our own emitter in `ZoneEffects`: same texture, size, fade, colour, light emission, spread and lifetime, one 64 x 30 x 80 volume over this zone only, Rate 12/24/48 by graphics level (first 4/8/16, tripled at agent_reco's request), off and cleared with reduced motion, distance-gated at 180 studs. Speed 2-4 instead of 30, so flakes drift and stay in the zone for their 5-10 s life rather than falling 150-300 studs |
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

**Giant trees (agent_reco, 2026-12-21):** the three outside trees are replaced by four giant copies, 120 studs tall (2.8 x the asset's 42.7), two per side at a quarter and three quarters along the zone, on 40-stud snow patches. They are turned so their narrower side faces the hallway, with trunks 47.5 studs from the centre, so their widest, lowest branches stop at the front of the ice-wall relief (|x| = 9.7) and the canopies rise over the walls on both sides. The tree is a cone, widest at the bottom, so it cannot roof the hallway without filling it at running height and hiding the zone sign; the canopies frame the sky above the run instead. Along the alley each canopy reaches about 22 studs into the neighbouring zones. The middle walk-through hallway tree moved to x = -6.5 (left when running into the zone). Same mesh throughout (about 20k triangles each, 7 copies), all noninteractive.

## T-055 Golden Kingdom additions (ASK-35, 2026-12-21)

- **Moving gold walls:** each of the six chase walls gets a translucent shell of the moving floor's own source part, moving water 3049278531 (sluglord, already in the T-049 table), with its texture 698120463 on both long faces. Each shell is 0.2 studs larger than its wall and reaches from below the ground to above the top. `client/WaterMotion` scrolls the wall textures with the floor's, under the same rules: off with reduced motion, off below graphics level 2, off beyond 180 studs. The shells are anchored with CanCollide, CanTouch and CanQuery off; the collision walls are unchanged. No new asset.
- **Gold coins 25638529 ("gold coins", HyperExtensiveLove, 2010):** first refused with "Requester does not have permission for Asset … enable "Allow Loading Third Party Assets" in Game Settings > Security" (no setting was changed here). After agent_reco changed something on their side it inserted in a fresh isolated copy (also via InsertService:LoadAsset and GetObjects); 0 scripts. Contents: Model of 18 coin Parts (1 x 0.4 x 1) each with a SpecialMesh (mesh 19059116, texture 19059111); nothing dropped. Used as ten seeded piles, 6 studs across and about 1.7 tall, across the walking floor; WalkThrough, anchored, CanCollide/CanTouch/CanQuery off, half a pile clear of the zone ends and walls.
- **Gold star mesh 13600935004 (KingJackI2019, 2023):** same first refusal, then inserted the same way; 0 scripts. Contents: one Metal MeshPart (mesh 514528697, 2 x 0.25 x 2, reflectance 0.45) and a Weld (dropped). Used client-side (`client/ZoneEffects`, `Config.ZoneStars`): 20 copies, 3 studs, 20-28 studs above the ground over the walkway, each spinning about the vertical and rocking; frozen under reduced motion, below graphics level 2 or beyond 180 studs; anchored, CanCollide/CanTouch/CanQuery off, no shadow.
- No creator "don't re-upload" notes (both descriptions are empty). Rights and eventual-experience access remain unverified.

## ASK-33 shop buildings and workers (2026-12-21)

agent_reco asked for the two elf shops (T-044) to be replaced with four Creator Store models. Each was inserted with `insert_asset` into a throwaway folder of an isolated Studio copy, exported with `export_rbxm`, and cleaned by `tools/rbxm_to_rbxmx.py` into `assets/shop-models/<id>.rbxmx` (embedded as `ReplicatedStorage.Assets.ShopModels.<id>` by `tools/build_place.py` and `default.project.json`). Every file starts with a provenance comment. All four were free to take and inserted without error. **Rights, dependencies and access in a published experience are unverified for all four.** The creator of the Spit shop building describes the model as free to use; the creator of the Speed shop building asks users **not to re-upload** it, which a committed copy in this repository may conflict with: this needs a decision before any release.

| Role | ID, name, creator | Contained | Kept | Dropped |
| --- | --- | --- | --- | --- |
| Spit shop building | 113237302623779 "Noob shop", R3FA (group 35841186) | A wooden market stall (one Model inside a seated "Noob" figure model), 3D-text letters, a lantern, five money bags, a transparent ground "Shop gui" part with a decal. 0 scripts. | 10 Models, 164 Parts, 5 UnionOperations, 11 SpecialMeshes, 4 CylinderMeshes | The seated Noob (Humanoid, 2 Motor6D, Weld and its six body parts, dropped by `--drop-name`, because the worker replaces it), "Shop gui" ground decal, 2 PointLights, 1 ParticleEmitter, 3 Decals |
| Speed shop building | 9405571711 "Shop", 4PAINxd (user 1752309634) | A wooden stall with a striped awning, crates, shelves and a "Shop" sign made of 4 MeshPart letters. 0 scripts. | 35 Models, 171 Parts, 20 WedgeParts, 4 MeshParts | 1 PointLight |
| Spit shop worker | 7315192066 "Walking and talking NPC", Victional101 (user 1630559660) | An R6 character: 6 Motor6D joints, a Humanoid, Shirt, Pants, 5 CharacterMeshes, 2 Hats, a face Decal. 2 scripts (removed at insert). | Humanoid (neutralised), 6 Motor6D, 5 Weld, Shirt, Pants, 5 CharacterMesh, 2 Hat, 9 Parts, 3 SpecialMeshes, 2 Decals | 2 scripts, 1 Animator, 2 Cameras |
| Speed shop worker | 7907970704 "Walking NPC", Arisiche (user 1355699245) | An R15 character: 15 Motor6D, a Humanoid, Shirt, Pants, an Accessory (hair), 14 MeshParts, 47 Attachments. 2 scripts (removed at insert); the store listing counts 11 animations, none of which are present in the export. | Humanoid (neutralised), 15 Motor6D, 47 Attachment, Accessory, Shirt, Pants, 14 MeshParts, 3 Parts, 2 SpecialMeshes, 1 Weld, 1 Decal | 2 scripts, 12 Vector3Value (body scale), 14 WrapTarget |

**Allowlist.** The default allowlist is unchanged. `--rig` (used only for the two workers) also keeps Motor6D, Weld, Attachment, Accessory, Hat, Shirt, Pants, CharacterMesh and a Humanoid. The Humanoid is needed only because Shirt, Pants and CharacterMesh do not render without one (an exported rig without it showed bare skin-colour blocks); it keeps just its Name and RigType and is forced to no name tag, no health bar, no state machine, no auto-rotate and no auto-scaling. Animator, AnimationController, Camera, TouchTransmitter, WrapTarget, ValueBase objects, scripts, sounds, emitters, lights and constraints stay dropped. All parts are forced anchored with CanCollide, CanTouch and CanQuery off. `WorldBuilder` repeats the allowlist and the flags at runtime.

**Humanoid gotcha.** A Humanoid switches `CanCollide` back on for the torso parts after the rig enters the world, on the server and on every client, so the flag alone did not keep players out of the worker. The worker parts are in the collision group `ShopWorkers`, which never collides with `Default`, and a property-changed guard forces `CanCollide` off.

**Movement.** Both rigs have real Motor6D joints, so they can be animated. All parts are anchored, which means joints do not move limbs, so the idle is a pace of the whole rig: a slow back-and-forth along the counter (`Config.ShopWorker`: ±3 studs along it, ±0.5 studs toward it, a ±10° yaw toward the walking direction, 9 s per lap, the two shops half a lap apart) inside a small box behind the counter. It runs on each client in `src/client/ShopWorkerIdle.luau` (pure pose in `src/shared/ShopIdleMath.luau`), because reduced motion is a client setting (`ClientState.reducedMotion`) and the server would otherwise replicate about 40 moving parts per worker. The server keeps the rigs still; with reduced motion on, or when the shop is more than 140 studs from the camera, the worker returns to its standing spot and stays there. No limb animation is played.

**Placement.** The counter, its prompt and its `Kind` attribute are unchanged at x = ±34, z = 41; the building and the worker are visuals only. The Counter is an invisible, non-collidable part, so players can walk into the stall. If a model is missing from the library, `buildShops` falls back to the old procedural stand and elf keeper. A billboard above each building carries the shop title, since both buildings carry only a generic "Shop" sign.

## T-057 Lava Canyon restyle (ASK-36, 2026-12-21)

All six assets inserted into a separately launched baseplate Studio copy (closed afterwards) on the first try, with no "Requester does not have permission" error; the insert sanitizer reported 0 scripts and 0 package links for each. Creator notes: Realistic Fire 8615444063 says "This fire is quite realistic. It does not cause damage, just for visual effects."; Lava Tree says "The Great Lava Tree"; fire effect says "spicy"; the other three descriptions are empty. None asks users not to re-upload. Rights, dependencies and access in a published experience remain **unverified** for all six.

| ID | Store name (creator) | Contents | Dropped by the converter | Used for |
| --- | --- | --- | --- | --- |
| 11687402067 | Lava Wall (Dev_Bloxeys) | one plain Part, 19 x 12 x 2, CrackedLava material, colour (196, 40, 28); no mesh, texture or children | nothing | the zone's `SuppliedFloor` (24 x 0.04 x 90, noninteractive), now from the cleaned `.rbxmx` instead of the T-049 recipe. **It has no Texture, so nothing scrolls**: CrackedLava is a static material, and `WaterMotion` is not used for it |
| 3108354047 | rock wall (charmandercool361) | 12 Slate Parts, colour (163, 162, 165), a 48-stud row of overlapping slabs 3.9-5.9 wide, 14.6-17.6 tall and 6.6-7.3 deep, staggered in depth (five lean 2-7 degrees) | nothing | `RockWalls`: per side two copies, scaled evenly (x 0.996, so the depth-to-height ratio is the model's own) and stretched only along their length (x 0.93) to fill the 90-stud side end to end, centred on the collision walls. The slabs enclose each wall: rock from 0.5 studs below the ground to at least 0.2 above the wall top (tops 14.2-17.5 studs), standing 2-3 studs proud of the inner face (to \|x\| = 9.2) and of the outer face (to \|x\| = 16.8). Each slab is extended down to the common base (bottoms differed by up to 1.7 studs) so none floats. Anchored, CanCollide/CanTouch/CanQuery off; the six collision walls are unchanged |
| 144047304 | Lava Tree (Gunatic, 2014) | Model "Lava Tree": 47 Parts (31 brown trunk/branch cylinders with CylinderMesh and the lava decal 2022908, 16 leaf parts with SpecialMesh 1290033 and texture 2861779), 29.5 x 31.3 x 30 studs, about 11k triangles | nothing | eight walk-through trees in the hallway, 9.1 studs tall (largest dimension 10), centres at x = +/-7.2, alternating sides along the zone, every part at least 2.2 studs from the centre line (spec: `TreeLaneHalfWidth` 2), leaving a clear centre lane at least 4.4 studs wide; WalkThrough, anchored, CanCollide/CanTouch/CanQuery off |
| 10383034781 | fire (Bunsworkreal) | an invisible 1 x 1 x 1 Part with: ParticleEmitter "Particles" (texture 1038411245, Rate 70, Lifetime 0-1, Speed 5-7, Spread 20, flickering size 1.7-2.6 tapering to 0.1, colour (161, 94, 0) -> (63, 0, 0), LightEmission 0.86, Acceleration (0, 0, 2), Drag -0.1); ParticleEmitter "Smoke" (texture 624634365, Rate 50, Lifetime 5, Speed 5, Spread 10, size 1 -> 3, grey (111, 111, 111)); a looped Sound 5232307512; a PointLight (0.5, range 10); a Weld | the emitters, Sound, PointLight and Weld (the cleaned copy would hold only the invisible part, so no `.rbxmx` is kept) | `ZoneEffects` "SkyFire" and "SkySmoke": three columns over each side's walls (6 boxes, 3 x 1 x 3 at y = 17.5-18.5). Same textures, size shape (x4), flicker, colours and light emission; Lifetime 4-5 and Speed 36-44 instead of 0-1 and 5-7, so the columns climb about 145-220 studs; spread 8 (smoke 10) across the alley only; the along-alley acceleration and the negative drag are dropped. Smoke lightened (transparency starts at 0.4) and rises with the flames. No sound or light |
| 8615444063 | Realistic Fire (1LT_Hunter) | Model "Fire": an invisible Part with ParticleEmitter "Fire" (texture 248625108, Rate 70, Lifetime 0-3, Speed 3-5, Spread 28, size 3.3 tapering to 0.1, colour (255, 85, 0) -> (93, 0, 0), LightEmission 0.86, Acceleration (8, 6, 6)) and a PointLight (1, range 14); an invisible Part with ParticleEmitter "Smoke" (texture 133619974, black, same shape, Lifetime 0-6) | the emitters and PointLight (only invisible parts would remain; no `.rbxmx`) | `ZoneEffects` "OverFire": one 20 x 3 x 84 box at y = 26-29, 25 studs above the floor, over the walkway (players and the chase camera, about 13 studs up, stay below it). Same texture, colours, flicker and light emission, size x1.5, Lifetime 1-2.5, spread 28 across only, Acceleration (0, 6, 0). The black smoke is **not** recreated: it would darken the whole zone from above |
| 6888930318 | fire effect (mantaholic) | a visible 8 x 1 x 8 Slate plate (the burner base) with: ParticleEmitter (texture 2683896539, Rate 999, Lifetime 0.5, Speed 0-1, Spread 180, size 1 -> 3, transparency 1 -> 0.5 -> 1, white -> (255, 170, 127) -> (255, 85, 0), LightEmission 1, Acceleration (0, 50, 0), Drag 10, VelocityParallel, ZOffset 4); ParticleEmitter2 (smoke 5513499509, Rate 360); ParticleEmitter3 (embers 1233990104, Rate 200, Lifetime 1-2, Speed -10-10, Acceleration (0, 10, 0), Drag 1.5); a PointLight (30, range 10) | the emitters and PointLight; the plate itself is not used (no `.rbxmx`) | `ZoneEffects` "FloorFire" and "FloorEmbers": one 24 x 0.5 x 90 box on the walking floor each, exactly the floor's width and length (no inset), so the whole walking area is covered end to end; particles never move along the alley, so they stay in the zone (only a sprite's own edge, at most 2.5 studs, can show past the gate line). Flames: same texture, colours, rise, drag and orientation, size 1.7 -> 5, transparency 1 -> 0.85 -> 1 (at most 15 % opaque, so players and the path stay clear). Embers: same texture and motion. ZOffset 0 instead of 4, so no flame is drawn in front of a player. The grey smoke (ParticleEmitter2) is **not** recreated: it would hide the path |

**Particle budget (all fire, Config.ZoneFire, measured in Studio):** 63 / 164 / 316 particles per second at graphics level 1 / 2 / 3, at most 151 / 438 / 816 alive at once (rate x longest lifetime). The rates are per box:

| Emitter | Boxes | Graphics 1 / 2 / 3 (per box, per second) | Lifetime |
| --- | --- | --- | --- |
| SkyFire | 6 | 3 / 7 / 12 | 4-5 s |
| SkySmoke | 6 | 0 / 2 / 4 | 5 s |
| OverFire | 1 | 15 / 40 / 80 | 1-2.5 s |
| FloorFire | 1 | 30 / 60 / 120 | 0.5-0.8 s |
| FloorEmbers | 1 | 0 / 10 / 20 | 1-2 s |

Reduced motion turns every fire emitter off and clears its particles. The walkway effects run within 180 studs of their box, the sky columns within 320 studs, so they show from the neighbouring zones. Every box is unrotated with no spread or acceleration along the alley (on these boxes SpreadAngle.X is the world-Z spread), so particles keep the Z they spawned at and stay in Lava Canyon. All boxes are invisible, anchored, CanCollide/CanTouch/CanQuery off; nothing deals damage or reacts to touch.

Removed from this zone: the T-049 recipe floor (now the cleaned model), the two floating 12-stud recipe copies of 3108354047 at y = 23 (it is now the walls), and Lava Canyon's three generic texture-derived emitters (replaced by the five above). The floating recipe copies of the other two rock walls, 11687389472 and 12656184355, stay (with one fewer recipe they sit a few studs further apart along the zone), and the zone's basalt scenery props are unchanged.

**Review round 1 (Mo, 2026-12-21):** the floor flames and embers used to stop 3 studs short of each zone end (an 84-stud box); they now span the full 90 studs. The Studio spec checks the boxes against the floor's own bounds rather than the Config inset. Screenshots of the Play checks are committed in `docs/screenshots/ask-36/` (HUD hidden): `1-hallway.jpg`, `2-zone-end.jpg`, `3-sky-fire.jpg`, `4-overview.jpg`.

## T-058 Crystal Caves ice tunnel (ASK-37, 2026-12-21)

agent_reco asked for the Crystal Caves hallway to become one continuous ice cave tunnel built from Ice Cave Entrance 108938727946471. The cleaned `assets/zone-models/108938727946471.rbxmx` (T-052: 44 UnionOperations, 24 wedges, scripts removed) is reused unchanged; nothing was re-exported, inserted or uploaded. Rights, dependencies and access in a published experience remain **unverified**.

| ID | Store name (creator) | Contents | Not used | Used for |
| --- | --- | --- | --- | --- |
| 108938727946471 | Ice Cave Entrance (cube3D) | Model "Stylized Ice Cave Entrance", 13.4 x 10 x 10 source studs, entrance facing -Z: two glacier side walls (5 Ice lofts each plus 3 snow caps), a vaulted roof (24 wedges plus 3 snow lofts), 9 entrance icicles, two glass crystal clusters, a cave floor, a closed back wall (CavernBack) and floor rubble. 3,308 triangles (the unions' own TriangleCount, wedges 8 each) | CaveFloor, CavernBack and EntranceIceRubble are removed from every copy: the back wall would close the tunnel and the floor and rubble would lie in the walkway | `IceTunnel` (`Config.ZoneDressing["Crystal Caves"]`): 11 copies, each 60 parts and 3,152 triangles, turned so the entrance faces the start sign, scaled evenly x 3.478 from the zone floor up. Their walls and roof run from the zone start (its sign) to the zone end (since review round 1, below; originally 1.5 studs short of each end), every copy overlapping the next by about 19 % of the stretch the walls and the roof share (about 5.2 studs). The three inner lofts of each side wall are moved out flush (by up to 0.2 source studs) so their nearest face lands on the collision wall's inner face (\|x\| = 12): ice from there out to \|x\| ≈ 25.7, roof underside 20 studs up at the sides and 24-25 in the middle, icicle tips 17.3 studs up, roof top 31.6. Anchored, CanCollide/CanTouch/CanQuery off |

**Walls.** The lofts' rendered inner faces slope back from \|x\| = 12 to about 13.9 (their collision hulls are flat, so raycasts against the Hull lofts miss this). Opaque collision walls would therefore show as purple panels between the ice, and no flat placement can hide them without the ice standing up to 1.9 studs into the walkway. With `TunnelHidesWalls` the zone's 20 collision walls render invisible (Transparency 1). Their size, position, CanCollide, CanQuery and anchoring are unchanged, so players and the chase meet exactly the same walls. Side effects: a player who touches a wall can stop up to 1.9 studs short of the visible ice where it slopes back; a thin sliver of the grass ground can show at floor level in the same places; and the camera no longer pops in at these walls (Poppercam ignores parts above 25 % transparency), though it never had a reason to, since the ice behind is non-colliding and its inner faces are culled from behind. Set `TunnelHidesWalls = false` to show the walls again (purple panels between the ice).

**Walkway, camera and light.** Nothing is in the 24-stud walkway between the floor and 15 studs up (spec: part bounds, and rays against a queryable copy of the tunnel). Poppercam ignores non-colliding parts, so the roof never pushes the third-person camera in. In Play, the camera was checked at the default 12.5-stud zoom, 30 studs behind, sideways (inside the ice wall, which is culled from behind, so the player stays visible) and from 60 degrees above at 20 studs. All stayed inside the tunnel with the player in view. **Trade-off:** a player who zooms far out (camera height above about 25 studs, e.g. 40 studs at 60 degrees) sees the snow-capped roof from outside instead of their character. The roof was not raised, because a roof high enough for that would leave the hallway walls far below it. The interior stays bright: the low sun cannot reach the floor, and the ambient light keeps the ice walls light blue. No lights were added. The start sign ("Crystal Caves | Tsunami", y 16.5-21.5) stands in front of the cave mouth and reads clearly.

**Performance.** Tunnel: 660 parts and about 34,700 triangles (the two outside copies it replaces had 136 parts and 6,616 triangles). For scale, Frozen Wasteland's seven Snow trees are about 140,000 triangles. StreamingEnabled is off in this place, so model streaming and LOD settings would have no effect. No reduction was needed.

**Removed:** the two outside copies of the model (`Model_108938727946471_±1`, x = ±67).

**Reported to Pam, then removed on agent_reco's decision (below):** Crystal Caves had the T-049 recipe copies of Realistic snow 16164235601 at x = ±30. Their mesh 8886220386 has no InitialSize (office memory: renders about 50 times its part size), so each 12-stud copy draws a sheet hundreds of studs wide at y ≈ 1.1. That sheet covers the tunnel floor in pale snow with dark blotches where the purple floor shows through its dips (`docs/screenshots/ask-37/5-snow-sheet-hidden-locally.jpg` shows the floor with the sheet hidden in a test session). The zone's existing sparkle emitter (`Crystal CavesEffect`, x = -17, y = 20) now sits inside the west ice wall; it was left as it is.

Screenshots (HUD hidden): `docs/screenshots/ask-37/1-entrance-sign.png`, `2-inside-tunnel.png`, `3-zone-end.png`, `4-overview.png`, `5-snow-sheet-hidden-locally.jpg`.

**Ice wall floor (agent_reco via Pam, 2026-12-21).** Ice wall 5533397292 (EnzoHorizon; the cleaned `.rbxmx` already used for Frozen Wasteland's wall skins; one Ice MeshPart, mesh 5533245667, 50 x 6.1 x 23.9 mesh units, only its -Y face modelled, jagged edge at -Z; nothing re-exported) is now the walking floor surface through the whole Crystal Caves tunnel (`FloorTiles`, `FloorTileModel`). There are 4 tiles, each 62.5 x 28 studs, modelled face up, mesh X along the alley. They keep the mesh's own length-to-width ratio and are stretched only along the alley (x 1.07) so whole tiles cover the 250-stud floor end to end. They are 28 wide so the jagged edge tucks under the ice walls, outside the 24-stud walkway. The relief is squashed to 0.3 studs, from 0.005 above the zone floor (y 1.045 to 1.345), so it reads as flat, smooth ice. The tiles are anchored with CanCollide/CanTouch/CanQuery off; players walk on the unchanged, flat alley floor (y 1.0), and their feet sink at most about 0.35 studs into the ice. Side effects: the zone's distance marker strips (y 1.0-1.1) sit mostly under the ice and show only as faint lines in its dips (Frozen Wasteland's 0.4-stud snow layer already covers its markers the same way). The tiles also hide most of the oversized snow sheet inside the tunnel (removed afterwards, below). Measured render cost, camera inside the tunnel: the 4 tiles about 2,000 triangles and 1 draw call; the tunnel about 16,800 triangles and 57 draw calls of a 54,200-triangle, 98-draw-call frame. Screenshots: `6-ice-floor-inside.png`, `7-ice-floor-low-angle.jpg`, `8-ice-floor-entrance.png`.

**Snow sheet removed (agent_reco via Pam, 2026-12-21).** Realistic snow 16164235601 is dropped from Crystal Caves' recipe list (`assetIds["Crystal Caves"]` in `src/server/ZoneAssetParts.luau`), so its two 12-stud copies at x = ±30, each drawing a sheet hundreds of studs wide (mesh 8886220386 without InitialSize), are gone. The Ice Wall floor shows through the whole tunnel and the ground around the zone is the plain grass again. With one fewer recipe, the three remaining Crystal Caves recipe copies (Ice Wall 11687409605, ice wall 5533397292, Snow 16069327423, outside the walls) sit a few studs further apart along the zone. Frozen Wasteland's properly sized FloorSnow and patches from the cleaned `16164235601.rbxmx` are unchanged. Screenshots: `9-no-snow-sheet-inside.png`, `10-no-snow-sheet-overview.png`.

**Spits through the roof and the roof breach (agent_reco via Pam, 2026-12-21).**

*Spits pass through.* A spit's flight is computed, not simulated. The server works out distance, landing and flight time (`ShotLogic`, `LaunchMath`), and every client draws an anchored, non-colliding, non-queryable, non-touching ball along `LaunchMath.arcPoint`. Nothing on the spit path raycasts, uses Touched or runs spatial queries, and every cave part is CanCollide/CanQuery/CanTouch off. So the roof cannot stop, deflect or shorten a spit, and distance, landing and scoring are unchanged (`ShotLogic` and `LaunchMath` are untouched; `ShotService` only gains a hook after the result is sent).

*Effect asset.* Three candidates were inspected in a separate baseplate copy (insert sanitizer: 0, 0 and 1 scripts removed; no package links):

| ID | Name (creator) | Contents | Verdict |
| --- | --- | --- | --- |
| 10248927232 | Explosion (BuriedInASoupCan, 27 up / 3 down) | an invisible 1-stud Part with ParticleEmitters Blast (texture 275750829, yellow-orange, LightEmission 1, speed 100, life 0.75), ShockwaveBlast (275750829, orange ring, speed 200, life 0.25), Shockwave (688705835, grey ring, size 10), Smoke (688705835, dark grey, life 1-2), Shrapnel (7250560778, spinning debris) and a PointLight (10, range 60) | **chosen**: the only real, animated explosion of the three |
| 12849539195 | explosion effect (nndmmsjwjjwnsnns) | three translucent white cloud-dome meshes (mesh 20329976) welded into a static puff; no particles | static, reads as a cloud, not a blast |
| 36885457 | Explosion Mesh (ka24e, 2010) | one 45-stud orange blob mesh (1290033, texture 8988106) plus an invisible part; its animating script was removed at insert | static, dated, and far too big |

Like the Lava fire assets, the chosen one is only an invisible carrier with emitters (dropped by the converter), so no `.rbxmx` is kept. Its emitters are recreated in `Config.TunnelBreach` and `src/client/TunnelBreachFx.luau`, each bursting once with the source textures:
- Blast: speed scaled to 30-40 so the fireball stays about 15 studs across.
- Shockwave rings: kept.
- Smoke and the grey ring: recoloured pale ice dust, since dark smoke would darken the cave.
- Shrapnel: tinted as ice chunks that fall back into the tunnel.
- Light: a 0.35 s glow.

*The hole.* `src/server/TunnelBreach.luau` decides. When a shot is sent, it samples the same arc every 0.5 studs and narrows down where the arc first enters a roof piece. The roof is every tunnel piece above the walkway's 15-stud clear height: the vault, roof snow, icicles and wall snow caps, 462 pieces in all. A crossing takes about 2.4 ms on the server. When the spit gets there (`t × flightTime`), the pieces within 9 studs hide (Transparency 1; no runtime CSG), which leaves a jagged opening edged by the wedges and icicles. Every client then plays the burst through the display-only remote `TunnelBreach`. Hidden pieces replicate, so everyone sees the same hole, late joiners included.

*Timing and limits:*

| | Value |
| --- | --- |
| Crossing point | 0.89-0.94 of the flight, 3.55-3.74 s after release, for spits landing 300-510 studs out, about 33 studs before landing, at the roof top (y ≈ 30.5) |
| Spits that don't break the roof | under about 270 studs (they fly in through the open entrance), or past the zone (they pass over) |
| Hole size | 23-29 pieces hidden |
| Healing | after 12 s |
| Cap | at most 4 holes at once; a fifth heals the oldest early |
| Burst size | 15 / 42 / 72 particles at graphics 1 / 2 / 3; the light only from graphics 2 |
| Reduced motion | a quiet 11-particle puff of ice dust and slow-spinning chunks; no fire, shockwave or light |
| Other | no shake or sound; clients farther than 800 studs skip the burst; each burst is cleaned up within 2.5 s |

Purely visual: no damage, no physics push and no effect on players, the chase or any shot value. Screenshots: `11-roof-breach-burst.png`, `12-roof-hole-outside.png`, `13-roof-hole-inside.png`, `14-reduced-motion-puff.png`.

**Review round 1 (Tov, 2026-12-21).**

*End-to-end coverage.* The tunnel used to stop 1.5 studs short of each end (`TunnelGap`), with the roof starting about 4.7 studs in. Copies are now placed by the stretch their walls and roof share (shell), from the zone start to the zone end:
- The roof's edges taper by 0.1-0.2 studs, so both ends reach `TunnelOverrun` = 0.3 studs into the zone's gates. The gates are 2 studs deep, so this stays within their footprint.
- Any part of the first or last copy that would go further is trimmed. Pieces lined up with the alley (wall lofts, snow caps) are cut back to the boundary; turned pieces (wedges, icicles, crystal clusters) move back instead. Nothing is removed (still 60 parts per copy).
- Result: 11 copies, overlap 18.8 % of the shell.
- The coverage spec now checks the walls on both sides and the roof across the whole width at every stud from the exact zone start to the exact zone end, and that each end copy's walls and roof reach their end.
- Both signs stay readable (`15-entrance-end-to-end.png`, `16-zone-end-end-to-end.png`).

*Scope additions.* All came from agent_reco, relayed by Pam during ASK-37 (2026-12-21), after the original request:
1. Ice wall 5533397292 as the floor surface through the tunnel.
2. Removal of the Realistic snow sheet. Originally "report it to Pam rather than change it"; I reported it, and agent_reco then decided to remove it ("remove the snow sheet ... do it in PR #5"), with Pam confirming the go-ahead.
3. Spits pass through the roof unchanged, and a spit crossing it blows a healing hole with an explosion effect.

*Multiplayer.* Checked in a Studio server with two clients: overlapping holes look the same on every client and heal correctly, and each client's burst follows its own settings (`state/TESTS.md` T-058 review round 1).

## ASK-38 · Cloud Kingdom | Lightning

All five numeric IDs loaded in a separate, managed Studio baseplate on 2026-12-21. Zero scripts reported or removed, no permission errors. Rights, provenance, dependency access and permission for redistribution or publication remain unverified for all five and every texture. No purchase, upload, publication or Security change. The two lightning titles in the brief were reversed relative to the store. Placement follows the requested IDs.

| Creator Store asset | Creator and notes | Inspected contents and use |
|---|---|---|
| 9371680959 Scary Wall | RainerSembir5, no description | One 58.94 × 16.94 × 0.30 SmoothPlastic block. Texture 186398247 on all six sides, 4 × 4 studs per tile, front Rust 3077394377 and Dirty edge3 3077361528 decals. Two full-height copies per wall, front facing out on each side. Cool blue tint preserves the pattern in direct light. |
| 101651862787665 Black Brick Wall | JujuMoi11, “Black wall.” | Model containing one 1 × 10 × 10 Brick part, RGB 27/42/53, no images. Single 24 × 0.04 × 70 overlay. Existing Black Hole recipe unchanged. |
| 8306030089 lightning part (particle) | Phex_dev, no description | Invisible 0.5 cube, attachment and one white emitter. Texture 569507523, 20/s, 1 s, size 2 to 0, transparency 1 to 0 to 1, speed 0.1, spread 360/360, rotation ±360°, spin ±50°/s, emission 0. Rebuilt in five thin boxes (four wall faces and floor), size 3 to 0, stationary with source spin and softer blue fade. |
| 16138018021 Lightning Particles | PurpleTraker, no description | One 4 × 1 × 2 Part with two stationary emitters. Blue 0/89/255, 11492870634, Grid4x4 OneShot, 30/s, 0.75 s, size 2, brightness 5, emission 3, ZOffset 3, fades after 86%. Cyan glow 0/170/255, 243660373, 5/s, 2 s, size 8.125, transparency 0.9, brightness and emission 1. One of each at the bolt foot for 0.42 s, sizes 3.5 and 6, brightness 1, no Z offset. |
| 12833834270 Cloud/Fog (Texture not mine) | IROP_Gamer describes a simple cloud for fog and explicitly disclaims ownership of the texture | Invisible 40 × 10 × 20 box, one white emitter 6956634044, 100/s, 3 s, size 30, transparency 0.99, speed 1, acceleration (1,0,2), rotation ±10°, spin ±15°/s. Rebuilt as size-5 wisps with `Squash = -1.5` to compress their height with gentle X drift plus a static tiled veil across the full floor. |

The two geometry containers were exported as RBXM and cleaned with `tools/rbxm_to_rbxmx.py` into `assets/zone-models`. No effect source contained a Beam or segment settings. The converter discards emitters, so only the recorded textures and custom local effects are used. Each client reuses 48 single-segment beams (16 links from 68 studs up, two four-link forks, three eight-link surface traces). No added lights or screen effects.

| Graphics | Minimum gap + 0–0.25 s | Sparks per face × 5 | Impact + glow | Fog/s | Peak emissions in 1 s | Estimated peak alive |
|---|---|---|---|---|---|---|
| Low | 1.25 s | 3 × 5 | 2 | 4 | 21 | 29 |
| Medium | 0.85 s | 6 × 5 | 2 | 8 | 72 | 86 |
| High | 0.60 s | 10 × 5 | 2 | 12 | 116 | 138 |

One shared pulse, at most two in any second. No catch-up bursts. Peak alive uses one second of sparks, one impact pair and three seconds of mist at a steady level. Reduced motion or distance over 140 studs leaves only the static veil. All added parts are anchored with collision, touch and query disabled. These measures limit flashing and do not establish medical safety.

## ASK-39 · Candy Valley restyle (2026-12-22)

All six numeric IDs loaded in a separate, managed Studio baseplate on 2026-12-22, each into its own empty Model. No permission errors, zero scripts reported or removed, no particle emitters, no lights or sounds. Rights, provenance, dependency access and permission for redistribution or publication remain unverified for all six and every mesh, texture and decal they use. No purchase, upload, publication or Security change. `AssetService:CreateEditableMeshAsync` was refused ("no permission to load asset") for the stand's cone mesh and the cloud mesh, so their triangle counts come from the Creator Store summaries where one exists.

| Creator Store asset | Creator and notes | Inspected contents and use |
|---|---|---|
| 1912827351 COTTON CANDY STAND | visionpsyche7, "A simple cotton candy stand!" | 5.0 × 14.3 × 4.9 model: 22 Parts, 12 MeshParts (EnhancedCone 785967755, saved InitialSize), 2 unions (112 + 188 triangles), 9 Sphere meshes, 65 decals (1912245387, 1912246578 "COTTON CANDY" sign on four sides, 1912247354), three 0.6-transparent Ice panes. Two copies scaled to 26 studs tall, inner edge 23 studs from the centre and 2 studs past the gate, outside the walls, the pads and the 30-stud sign. |
| 5665068710 Cotton Candy Pads Obby Stage | fisxchlx, an obby stage of "pads designed to look like cotton candy", "Original model!" | Five 6.82 × 1.94 × 5.94 Head-mesh pads, pink 255/152/220 and blue 128/187/219, 4,230 triangles per the store summary (846 per pad). Scaled evenly by 1.8 (12.3 × 3.5 × 10.7), 11 per wall top in the source colour order, bottoms on the rim at y = 14.6, inner edge 2 studs over the walkway. |
| 423398288 Candy floor | tile127, "Colorful Candy Floor" | 600 Slate blocks (40 models), 70 × 2.2 × 54, five colours, 99.4 % coverage. Scaled evenly by 2, flattened to 0.04 at the 1.055 overlay level, two copies along the zone cut to the 24 × 150 floor: 206 bricks. |
| 1262979664 candy land with shop | birthday_dash, "come in there alot of things in here" (only the plate is in the asset) | One 512 × 0.4 × 512 pink Plastic plate (232/186/200), sprinkle decal 22598391 on Top. 24 skins, one per face of the 12 unchanged collision walls, 0.4 thick, full height from y = 0, decal re-applied as a 14-stud tiled Texture so the sprinkles stay round. Flat source, so no 3D depth to keep. |
| 14450337905 Candy cloud | Anafaburro, "candy" | Hat Accessory: a 1-stud Handle with FileMesh 8598110459 and texture 8598110514, mesh 2.544 × 3.788 × 2.317 when inserted, 5,582 triangles per the store summary. The Handle was moved into a plain Model before export (Accessory, Weld, Attachment and values dropped). Three copies 22 studs tall over the walkway, bottoms at y = 34 (12.5 studs above the sign). |
| 142465452 Cotton Candy Clouds Skybox/Backround | H3llXFIRE, "Yes, Cotton Candy Can Be In The Sky" | A Sky object with image 140877448 on all six faces, celestial bodies hidden, 3,000 stars. A Sky would change every zone's sky, so the image is a 180 × 150 canopy 150 studs above this zone only (above the 120-stud spit apex cap): an invisible part with the image stretched on its bottom and top faces. The image is not seamless, so it is not tiled. |

The five geometry containers were exported as RBXM and cleaned with `tools/rbxm_to_rbxmx.py` into `assets/zone-models`. The floor file is 1.5 MB (600 parts) and the stand 0.29 MB. Every added part is anchored with collision, touch and query off, and nothing enters the walkway between y = 1.1 and 14.5 except the floor bricks at y ≤ 1.075.

| Added in Candy Valley | Parts | Triangles |
|---|---|---|
| Floor bricks | 206 | 2,472 |
| Wall skins | 24 | 288 |
| Wall-top pads | 22 | about 18,600 (store summary) |
| Stands (2) | 72 | 1,128 for blocks and unions, plus 24 cone meshes and 18 sphere meshes not readable |
| Candy clouds (3) | 3 | 16,746 (store summary) |
| Sky canopy | 1 | 12 (part invisible; two decals) |
| Total | 328 (visual parts 1,413 → 1,741) | about 39,000 plus the stand meshes |

## ASK-40 · First zone (Common, theme Grassland) restyle (2026-12-22)

The first alley zone is `Config.Zones[1]`: name `Common`, theme `Grassland`, from the safe line (z = 12, where its gate stands) to z = -88. Dressing is keyed by theme, so the tuning is `Config.ZoneDressing["Grassland"]` and `Config.ZoneTorchFire`.

All six numeric IDs loaded in a separate, managed Studio baseplate on 2026-12-22, each into its own empty Model. No permission errors. The insert sanitizer removed scripts from three assets (Tiki Idol 3, Tiki Torch 1, Texture Pack 1); none were kept. Rights, provenance, dependency access and permission for redistribution or publication remain unverified for all six and every mesh, texture and decal they use. No purchase, upload, publication or Security change.

| Creator Store asset | Creator and notes | Inspected contents and use |
|---|---|---|
| 94670173895645 Palm Tree Nature Packisland Beach Tiki Coconut | MrNobody94 (verified), "V1 Version 1"; no licence text | One palm, 24 studs tall: 4 MeshParts (trunk and fronds 5812581092, canopy 5812582380, two coconut clusters 1242062042 / 1242059397) with SurfaceAppearance colour maps, saved InitialSize; 15,727 triangles per the store summary. Eight copies (4 per side), 54-62 studs tall, nearest point 13 studs from the centre (outside the walls, so no canopy reaches over the walkway and the sky above it stays open), each kept within the zone's length. |
| 99808919561383 🌴Realistic Palm Trees☀️ | 3DThunderbolt (verified), "This Model is Free to use and you can do what ever you want with it", asks for credit | A Folder of 10 palm models (791 parts, 630 MeshParts, 255,556 triangles per the store summary). Only three trees were kept before export, renamed by their order in the pack: "Palm tree 7" (65 parts, 39 studs), "Trimmed Palm Tree 8" (58, 38) and "Palm tree 3" (77, 54); every MeshPart keeps InitialSize. Six copies: four mixed in among the big palms (30-38 tall, nearest point 22 studs out) and two in front of the gate (16 tall, nearest point 17 studs out, outside the gate posts and the 30-stud sign, at least 2 studs past the safe line strip and short of both shops). Each tree stands on tall splayed roots, so it sinks a share of its height below the ground (`PalmRootSink`: 0.22, 0.23 and 0.16, measured in Studio against a ruler) and its roots are buried up to the trunk's flare (agent_reco, 2026-12-22). |
| 134817609305868 Tiki Idol | cube3D group (verified), "a stylized tiki idol"; 3 scripts removed on insert | A ProceduralModel (converted to Model): 23 Parts, 26 unions, 4 wedges, 6.96 × 3.68 × 3.74 studs, face toward -Z; 6,276 triangles per the store summary. Two copies, 6 studs tall, one against each wall 6 studs past the gate, turned to face the walkway; front at \|x\| = 8.2 (the clear lane is \|x\| < 8), back 11.4, nestled into the vines. |
| 660798597 Tiki Torch | Derpped777 (verified), no description; 1 script removed on insert | 14 Parts with Block/Cylinder meshes and 2 unions, 8.2 studs tall, plus an invisible flame carrier with two ParticleEmitters, a PointLight and a Sound (fire 31760113). The converter drops the emitters, light, sound and welds, and the runtime drops the invisible carrier. 740 triangles per the store summary. 18 copies, 7 studs tall, 9 per side from 13 to 95 studs past the gate (all behind the idols), \|x\| 8.6 to 9.9. |
| 92105242 Vine wall | EPICEPlCEPIC (verified, 2012), "It can be used for outdoor uses!" | 30 Parts: five wooden posts and a beam (Wood) with green Slate vine slats on the -X face, 1.8 × 15.2 × 9 studs, 360 triangles per the store summary. 48 panels: 3 per wall face on both faces of the 8 unchanged collision walls, scaled evenly × 0.921 to the 14-stud wall height from y = 0 (below the floor), so the trellis keeps its 1.66-stud depth, stretched × 1.005 along the wall so the panels meet end to end; vines face away from the wall. The inner panels stand from the wall face (\|x\| = 12) to \|x\| = 10.34. |
| 90969435372168 Texture Pack | AdPnL_ttu (verified), "Texture Pack"; 1 script removed on insert | A 512 × 20 × 512 baseplate (grass top 7198833394, dirt sides 9276821917) and four 5-stud sample blocks (grass, rock 150498677, leaves 4830872297, wood 368102424 / 6665667411). The four blocks were dropped at conversion (`--drop-name`). The baseplate becomes the walking floor overlay (24 × 0.04 × 100 at y = 1.055); its grass top is re-applied as a Texture tiled every 24 studs, the walkway's width, so the image's darker edges meet under the vine walls rather than down the middle; the dirt side images are dropped. agent_reco can pick another of the pack's textures instead. |

**Torch fire.** Read in Studio: "ParticleEmitter" (texture 290556384, rate 50, life 0.5-1 s, speed 3, no spread or acceleration, size 0.25-0.31-0, opaque, orange 255/170/0 to red, LightEmission 0.5, LightInfluence 0, spin 500°/s, facing the camera, box emitting up) and "smoke" (texture 290911066, rate 14, life 3 s, speed 3, size as the flame, transparency 0.7, black to grey 80, LightEmission 0.3, rotation 20°, spin 50°/s); PointLight range 7, brightness 5, colour 255/183/0, no shadows. `client/ZoneEffects` rebuilds them from `Config.ZoneTorchFire` on a small invisible, noninteractive box on each torch's bowl (the server's `FlameAt` attribute). Rates per torch at graphics 1/2/3: flame 12/24/35, smoke 0/3/6, so at most 216/594/954 particles alive across the 18 torches. Reduced motion keeps a calm flame (40 % of its rate, no spin) and stops the smoke. PointLights: none at graphics 1, 4 at graphics 2 and 6 at graphics 3 (every 4th or 3rd torch per side), range 7, brightness 2 (softened from 5 for daylight), shadows off; they stay with reduced motion since they do not move. Everything is distance-gated at 160 studs. No sound.

**Removed.** The zone's 12 placeholder Scenery parts (three grass-ball trees per side) are cleared, since the palms take their place (`ReplacesScenery`). No other zone changes.

Every added part is anchored with collision, touch and query off. Nothing decorative enters the centre lane (\|x\| < 8) at any height, nothing over the walkway rises above the 14-stud walls, the walls, floor, safe line, pad and gate are unchanged, and the spec proves all of it with bounds, an overlap query, lane rays, floor rays and spit arcs (state/TESTS.md T-061).

| Added in Grassland | Parts | Triangles |
|---|---|---|
| Vine panels (48) | 1,440 | 17,280 (store summary × 48) |
| Grass floor | 1 | 12 |
| Tiki idols (2) | 106 | 12,552 (store summary) |
| Tiki torches (18) | 270 | about 13,300 (store summary, includes the dropped carrier) |
| Big palms (8) | 32 | 125,816 (store summary) |
| Mixed palms (6) | 381 | not readable per tree; the pack averages about 25,600 per tree |
| Total | 2,230 (visual parts 1,741 → 3,971) | Measured in Play from the lobby looking down the zone: 207,700 more opaque triangles (640,098 against 432,434 with the zone's visuals hidden) and 41 more draw calls, after Roblox's mesh LOD |

The palms carry most of the cost. Fewer or smaller palms (for example 4 big palms per side but 2 mixed palms instead of 6) would cut it if agent_reco wants; StreamingEnabled is off in this place, so streaming settings would not help.

## ASK-41 · Black Hole zone (Config.Zones[10]: name `Cosmic`, theme `Black Hole`) · 2026-12-22

The zone's name is `Cosmic` and its theme `Black Hole` (its sign reads "Black Hole | Gravity Wall"; z -948 to -1018, middle at z -983). Dressing is keyed by theme, so the tuning is `Config.ZoneDressing["Black Hole"]` (disc and pillar) and `Config.ZoneBlackHole` (client spin and flow).

Asset 118326031 loaded in a separate, managed Studio baseplate on 2026-12-22, into an empty Model; the sanitizer removed nothing. One permission error: previewing the decal image 43997508 failed twice (the retry gave the same message) with "Asset is not trusted for this place ... enable Allow Loading Third Party Assets"; it was reported to Pam and no Security setting was changed. The image still loads at runtime (AssetFetchStatus.Success in the built place), and the published thumbnail shows the purple swirl. Rights, provenance and permission for redistribution or publication remain unverified, as do the decal image's.

| Creator Store asset | Creator and notes | Inspected contents and use |
|---|---|---|
| 118326031 Black hole spawn (copied) & (edited) | Were_Fox (verified), 2013, "I come from darkness which is me!"; no scripts | One SpawnLocation (9 × 0.2 × 9 studs, Transparency set to infinity, Neutral, Duration 5) carrying one Decal (rbxassetid://43997508, top face) and a PointLight; no mesh. The cleaner drops SpawnLocation, so in the isolated Studio copy the Decal moved onto a plain Part with the same size and Transparency 1 (published part size kept) before export. One copy, 12 studs across (scaled up from the published 9, as agent_reco gave no size), flat at the zone's centre. |

**Disc.** Centre x = 0 and z = the zone's middle, underside at y 1.1 (the zone's floor top is 1.04, the alley floor 1.0, marker strips up to 1.1), 0.2 studs thick, top face 1.3; the decal shows on its top. The client turns it slowly about the vertical (`Config.ZoneBlackHole.Spin`, 8 / 16 / 28 degrees per second at graphics 1 / 2 / 3; holds its angle under reduced motion; only within 220 studs of the player).

**Pillar.** Built here, not from a model: a Cylinder part 12 studs across and 1,500 high from the disc's top (y 1.3 to 1,501), centred over the disc, grey (150, 150, 158), Neon, Transparency 0.85, no shadow. A faint stream of round motes (texture 99851851 from Snow Particles (Realistic) 243533538) rises up it from the disc: at most 2 / 6 / 12 per second, life 8 s, speed 30 to 45, none under reduced motion or beyond 220 studs.

Every added part is anchored with collision, touch and query off. The walls, floor, gate, scenery and the earlier Black Brick Wall outside models are unchanged, and the spec proves it (state/TESTS.md T-062). The two new parts are visual only: nothing pulls, damages or touches a player, the chase or a spit.

| Added in Black Hole | Parts | Triangles |
|---|---|---|
| Disc (decal on a flat block) | 1 | 12 |
| Pillar (cylinder) | 1 | not measured (one primitive cylinder) |
| Total | 2 (visual parts 3,971 → 3,973) | negligible; the motes are capped at 12 a second |
