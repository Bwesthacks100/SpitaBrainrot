# Zone asset inspection

2026-12-20. Creator Store metadata and isolated Studio preview; IDs and creators are provenance, not a license or proof of access in the eventual experience. Preview scans hierarchy, not third-party rights. All assets remain unverified for release.

| ID | Store name | Creator | Preview script count | Notes |
| --- | --- | --- | --- | --- |
| 10383034781 | fire | Bunsworkreal | 0 |  |
| 6888930318 | fire effect | mantaholic | 0 |  |
| 8615444063 | Realistic Fire | 1LT_Hunter | 0 |  |
| 96144751629641 | Dimensional Eye | sansheq | 0 |  |
| 122988610792524 | Neon Dimension Skybox (by Liquse) | Liquse | 0 | third-party skybox; never in Lighting: its six face images line a box around the Infinity Realm walkway (ASK-45, replacing ASK-44's client sky swap) |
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
- **Celestial Realm:** Light 1211457946  - **integrated, partial**: static wall part, without its light. Celestial Circle 137388531247424  - **integrated, partial**: source mesh rendered as SpecialMesh. Celestial Body 10208390271  - **integrated, partial**: one source particle texture only; original constrained moving assembly is not copied. *(Superseded by ASK-42 below: the Light covers the floor and walls, three circles lie on the walkway, the Celestial Body is recreated as flying stars.)*
- **Dimensional Rift:** ERROR_GLITCH 13233898728, Glitch Effect 10947935377 and Glitch Particles 13435646872  - **integrated, partial**: one bounded source texture-derived emitter per item. The Glitch Effect's animated bodies, audio, 18 motors and 36 original emitters were not copied; the complete model is not integrated. *(Superseded by ASK-43 below: glitch skins on the walls and floor, slices and panels in the air, and all three recreated as in-zone emitters.)*
- **Infinity Realm:** Dimensional Eye 96144751629641  - **integrated, partial**: bounded emitter using its source texture. Neon Dimension Skybox 122988610792524  - **unsafe as a global sky replacement / not integrated**: a Sky changes every zone and user requested zone-local appearance; the current source builder has no vetted zone-local skybox representation. Its third-party rights also remain unverified. *(Superseded by ASK-44 below: swapped in on the client while the player is in the zone; Black Fade Wall Big skins the walls and floor and Golden Of The Void floats over the walkway.)*

All 32 assigned IDs inserted successfully into an isolated Studio copy for inspection; this does not establish that their dependencies will be accessible in a published universe. The versioned allowlist retains no executable scripts, remotes, constraints, sound, body movers or arbitrary behaviors. Some assets are only represented by extracted textures and therefore **the complete requested model work remains open**. The Ice Cave union geometry and safe reconstruction of the large active models need an explicit source-compatible model serialization pipeline and visual review; replacing those with generic parts would not meet the request.

## T-052 complete models (2026-12-20)

`tools/rbxm_to_rbxmx.py` converts a binary Studio export into `assets/zone-models/<id>.rbxmx`: only Model, Folder, Part, WedgePart, CornerWedgePart, MeshPart, UnionOperation, SpecialMesh, BlockMesh, CylinderMesh, Decal, Texture and SurfaceAppearance survive (ProceduralModel/GeneratedFolder become Model/Folder with container properties only); every other class is dropped with its descendants; tags, attributes, UniqueId and HistoryId are removed; parts are forced Anchored with CanCollide/CanTouch/CanQuery off; union geometry is kept as SharedStrings. Each file starts with a provenance comment listing what was dropped. `ZoneAssetParts` repeats the allowlist and flags at runtime and removes fully invisible parts that only the removed scripts could have shown.

- **Ice Cave Entrance 108938727946471 (Crystal Caves): integrated, complete static geometry.** All 44 UnionOperations and 24 wedges, round-trip identical in Studio; 3 embedded scripts removed at insert. Supersedes the T-049 "unavailable" note.
- **Golden Of The Void 11399290832 (Outer Space): integrated, static form.** The orb and spiky halo; dropped Humanoid, BodyGyro, 2 BodyPosition, NumberValue, 4 emitters (11 scripts removed at insert) and invisible laser helpers. Its separate `Sky` part, an inverted cloud sphere at mesh scale -2104, is excluded: it acts as a sky dome over the alley and neighbouring zones. The T-049 partial recipe is replaced; the bounded flame emitter remains.
- **Glitch Effect 10947935377 (Dimensional Rift): integrated, static only.** The three glitch-textured bodies (18 MeshParts, 72 Textures); its 6 animations, 3 AnimationControllers, 18 Motor6D, 36 emitters, 9 lights and 3 sounds are dropped, so it does not animate or glow. The T-049 partial recipe is replaced; the bounded emitter remains. *(ASK-43: the figures stay outside the walls; their pixel texture now skins the zone and the outside emitter boxes are replaced, below.)*
- **Celestial Body 10208390271 (Celestial Realm): not integrated.** All 10 parts are fully transparent carriers for its 10 emitters, 2 CylindricalConstraints and welds; with those dropped nothing visible remains. The bounded texture-derived emitter from T-049 remains its only representation. *(ASK-42: replaced by flying stars rebuilt from its emitter settings, below.)*
- **Neon Dimension Skybox 122988610792524: not integrated.** Roblox renders one Sky per client from Lighting, so a skybox cannot be zone-local; textured panels would show seams and parallax and would not represent it faithfully. *(ASK-44: integrated as a client-side swap while the player is in the Infinity Realm, below.)*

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

**Walkway, camera and light.** Nothing is in the walkway (24 studs then, AlleyWidth since ASK-52) between the floor and 15 studs up (spec: part bounds, and rays against a queryable copy of the tunnel). Poppercam ignores non-colliding parts, so the roof never pushes the third-person camera in. In Play, the camera was checked at the default 12.5-stud zoom, 30 studs behind, sideways (inside the ice wall, which is culled from behind, so the player stays visible) and from 60 degrees above at 20 studs. All stayed inside the tunnel with the player in view. **Trade-off:** a player who zooms far out (camera height above about 25 studs, e.g. 40 studs at 60 degrees) sees the snow-capped roof from outside instead of their character. The roof was not raised, because a roof high enough for that would leave the hallway walls far below it. The interior stays bright: the low sun cannot reach the floor, and the ambient light keeps the ice walls light blue. No lights were added. The start sign ("Crystal Caves | Tsunami", y 16.5-21.5) stands in front of the cave mouth and reads clearly.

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

## ASK-42 · Celestial Realm zone (Config.Zones[9]: name `Divine`, theme `Celestial Realm`) · 2026-12-22

The zone's name is `Divine` and its theme `Celestial Realm`; its wall is the Celestial Wave and its sign reads "Celestial Realm | Celestial Wave" (z -878 to -948, middle at z -913, 70 studs long, four 35-stud collision wall blocks). Dressing is keyed by theme, so the tuning is `Config.ZoneDressing["Celestial Realm"]` (Light skins and circles) and `Config.ZoneCelestial` (client spin and stars).

The three assets were loaded in a separate, managed Studio baseplate on 2026-12-22, each into an empty Model; the sanitizer removed nothing (no scripts in any of them). No permission error came up. Rights, provenance and permission for redistribution or publication remain unverified; Creator Store IDs and creators are provenance, not a licence.

| Creator Store asset | Creator and notes | Inspected contents and use |
|---|---|---|
| 1211457946 Light (wall) | Leamir (verified), 2017, no description, free; no scripts; 12 triangles | One Part 2.44 × 0.59 × 3.09, Neon, colour (237, 234, 234), with a PointLight (brightness 1, range 8). Exported and cleaned (`assets/zone-models/1211457946.rbxmx`; the PointLight is dropped). Used as unrotated blocks: one over the whole walking floor (24 × 0.04 × 70 at y 1.055, like the other zones' floor overlays) and, on each of the four chase walls, one on each face (the published 0.59 depth, the wall's full 14-stud height from its base at y 0 and its full length) and a cap over the top. Neon tinted to 124 (floor) and 130 (walls) of 255, see below. |
| 137388531247424 Celestial Circle | kasperp8 (verified), 2026, "Celestial Circle", free; no scripts; 13,764 triangles | One MeshPart (mesh 105397320202882, no texture, grey Plastic), published size 50.07 × 50.08 × 0.36 with its InitialSize saved, plus a thumbnail Camera (dropped). The drawing (a zodiac wheel with sun and moons) lies in the part's X-Y plane. Exported and cleaned (`assets/zone-models/137388531247424.rbxmx`). Three copies scaled evenly from the published size to 20 studs across (the walkway is 24 between the walls, 22.8 between the white skins), turned flat, centred across the walkway at 1/6, 1/2 and 5/6 of the zone's length, underside 1 stud over the Light floor's top (y 2.075). |
| 10208390271 Celestial Body | wu3so (verified), 2022, "hngh", free; no scripts; nothing visible to clone | A worn effect: an invisible torso with 4 invisible star carriers turned by 2 motor CylindricalConstraints (1.2 and 2.4 rad/s). Each carrier has a glow emitter (texture 10195338040, rate 25, life 0.25 s, speed 0, size 0 → 1.69, transparency 1 → 0.51 → 1, white, LightEmission 0, LightInfluence 1) and a sparkle trail (same texture, rate 5, life 1 s, speed 2, size 0.37 → 0, spread 360, rotation and spin 0-360); the torso has two halo-ring emitters (texture 7142136429, under the wearer's feet, not used). Not exported. Recreated in code as flying stars (below). |

**White floor and walls.** At the published colour the Neon clipped to flat white in Play (capture 0): the walls lost their edges against the floor and the stars vanished. Lighting has a Bloom at intensity 0 and the Retro tonemapper; the glare comes from Neon itself, so the fix is the Neon tint, not a global exposure or bloom change. Under the normal sky, about 136 and up clips and 120 turns light grey, so the walls are 130 (bright white, not clipped) and the floor 124, a shade lower so the path's edge shows. A world event that tints the screen (e.g. the Lightning Storm's colour correction) makes the zone a little darker while it runs. The zone's base look in `WorldBuilder` (floor, wall blocks, rims, the outside pillars) is white SmoothPlastic too, so no lilac shows at the edges. The collision walls and floor are unchanged in size, position and collision; every Light part is anchored with collision, touch and query off.

**Circles.** The client turns each circle about the vertical at 6 degrees per second, neighbours in opposite directions; reduced motion stops them, and they pause beyond 220 studs. Anchored, collision, touch and query off: players run through them and over them.

**Stars.** Each star is a small Neon ball (0.5 studs) carrying the two emitters above (sizes × 1.5, trail speed 1), tinted blue (110, 140, 255) and unlit, because white stars vanish against the white walls. Each flies a seeded closed oval over the walkway at 6-10 studs per second: across within 8 studs of the centre, along within 4 studs of the zone's ends, up and down between y 8.5 and 11.5. With the emitters' reach (1.28 studs) everything stays between y 7.22 and 12.78: above head height (7) and below the wall top (14). Graphics 1 / 2 / 3: 4 / 8 / 12 stars, glow 12 / 18 / 25 per second, trail 0 / 3 / 5 per second. **Particle budget: at most 12 / 60 / 135 live particles** (stars × (glow rate × 0.25 s + trail rate × 1 s)). Reduced motion: the stars hold still as static glowing balls, the emitters are off and cleared, and the circles stop. Beyond 220 studs everything pauses. They replace the two outside emitter boxes T-049 gave this zone.

The earlier small outside copies of the Light and the circle (y 23, x ±30) are removed. Everything added is visual only: nothing touches a player, the chase or a spit (state/TESTS.md T-063).

| Added in Celestial Realm | Parts | Triangles |
|---|---|---|
| Light floor, 4 × (2 faces + cap) | 13 | 156 (12 each) |
| Celestial Circles | 3 | 41,292 (13,764 each, before Roblox's mesh LOD) |
| Earlier outside copies removed (2 circles, 2 blocks) | -4 | -27,552 |
| Total server parts | 12 (visual parts 3,973 → 3,985) | about +13,900 net; not profiled in Play |
| Client stars (local only) | 12 balls, 24 emitters | at most 135 live particles |

## ASK-43 · Dimensional Rift zone (Config.Zones[11]: name `Eternal`, theme `Dimensional Rift`) · 2026-12-22

The zone's name is `Eternal` and its theme `Dimensional Rift`; its wall is the Reality Glitch and its sign reads "Dimensional Rift | Reality Glitch" (local 1030-1100, z -1018 to -1088, middle at z -1053, 70 studs long, four 35-stud collision wall blocks). Dressing is keyed by theme, so the tuning is `Config.ZoneDressing["Dimensional Rift"]` (skins, slices, panels) and `Config.ZoneGlitch` (client motion, particles, flash cap).

The three assets were loaded in a separate, managed Studio baseplate on 2026-12-22, each into an empty Model; the sanitizer removed nothing. ERROR_GLITCH and Glitch Particles were exported and run through tools/rbxm_to_rbxmx.py: the first keeps only an empty Model (its emitter is dropped), the second one fully transparent Part (9 emitters and the Attachment dropped), so neither is committed (the repo keeps no invisible carriers). Glitch Effect was already converted (`assets/zone-models/10947935377.rbxmx`). No permission error came up. Rights, provenance and permission for redistribution or publication remain unverified; Creator Store IDs and creators are provenance, not a licence.

| Creator Store asset | Creator and notes | Inspected contents | Used where, and why |
|---|---|---|---|
| 13233898728 ERROR_GLITCH | unit34ww (verified), 2023, "glitching out? used for slap battles custom", free; no scripts | One ParticleEmitter: texture 6214195404 (horizontal colour-split streaks on transparent), rate 1000, life 0.05 s, speed 5, spread 10, size 1, squash 0 → -0.11 → -3 (very wide), white, LightEmission 0, FacingCameraWorldUp, box volume, LockedToPart, rot speed ±360, drag 4, time scale 0.75. | **The streak layer.** Its texture tiles (14 studs, tinted lilac, 0.4 transparent) on both faces and the top of every wall skin, and fainter on the floor, scrolling. **Streak particles** in the air, rebuilt: the published 1000 per second at 0.05 s life is a strobe, so here 10 / 20 / 40 per second, life 0.4-0.8 s, fading in and out over a quarter of the life each, never under 0.35 transparent, size 4, squash 0 → -1, speed 0. Also the Neon slices' source attribute (the "offset slices" are its streaks made solid). |
| 10947935377 Glitch Effect | akanx76 (verified), 2022, "Glitch", free; no scripts; 18 MeshParts | Three glitch figures: 18 transparent MeshParts carrying 72 Textures of 10216168173 (dense coloured pixel blocks, 3-stud tiles, tinted black), 36 emitters (texture 10216044269 sparse pixel noise, rate 5-13.8, life 0.2-0.3 s, speed 0, size 2), 6 animations, 3 AnimationControllers, 18 Motor6D, 6 SpotLights and 3 PointLights (pink/red), 3 sounds. | **The pixel layer.** Its 10216168173 tile (6 studs, tinted violet, 0.25 transparent) is the main look of the wall skins, caps and floor (8 studs, 0.45), scrolling, and of the colour-split panels. **Noise particles** along both inner skins from its emitters (texture 10216044269, size 2, life 0.3-0.5 s, 2 / 4 / 6 per second per side, speed 0). The figures themselves **stay where they were since task #6, outside the walls** (x ±67): human figures inside would crowd the walkway and they are static without their animations. |
| 13435646872 Glitch Particles | Lynxcatman70 (verified), 2023, no description, free; no scripts | One invisible 6.5-stud Part with an Attachment and nine emitters, one colour each (cyan, orange, yellow, white, red, pink, green, blue, black): square texture 5352896021, rate 1000, life 0.2 s, speed 100, spread 180, size 0.2, LightEmission 0. | **Pixel bursts.** Seven of its colours (white dropped as the brightest flash, black because it vanishes on the dark zone), fired as bursts of 5 / 8 / 12 pixels (two colours each) 1 / 1.5 / 2 times a second at random points over the walkway; speed 6-10, life 0.35-0.6 s, drag 8, size 0.4, so each pixel stays within 2 studs of its burst. |

**Our own effects filling the gaps.** The skins: a dark (24, 16, 40) SmoothPlastic part 0.2 thick on each face of every collision wall, full height from the ground to 14, and a cap over the top, each carrying the pixel and streak layers on its outer face; a 24 × 0.04 × 70 floor overlay at y 1.055 with both layers. Tile sizes are set explicitly on every Texture, so a template with no saved size cannot change them. client/GlitchMotion scrolls the layers (pixels 1.2, streaks 2.5 the other way, floor 0.8 studs per second; the two walls opposite). **Slices**: 24 thin Neon bars (2-7 long, 0.15-0.5 tall) standing 0.08-0.6 studs proud of the inner skins between y 1.6 and 13.4, and 8 flat Neon strips (3-9 wide) lying on the floor overlay; they jitter (at most 1.5 along, 0.3 up, back and forth within the gap; floor strips 3 across), and 30 % of their changes are a short blink (off 0.08-0.2 s). **Colour-split panels**: 6 panels (4 × 1.6) facing along the alley, dark and see-through with the pixel layer in its own colours, each with a red and a cyan ghost: invisible parts carrying only the pixel layer in that colour, 0.25 to either side, which the client shifts within 0.25 of the panel every 0.3-0.9 s. A first version used solid Neon ghosts; up close they swung a large area from dark to cyan as they moved, so they were replaced by pixel-only ghosts. The panels sit between y 8.8 and 13.2 (above heads) and 5-10.6 studs from the centre, so the centre of the walkway and head height stay open. The zone's base look in `WorldBuilder` is dark too (floor (26, 18, 42), wall blocks and rims (44, 28, 72) / (30, 20, 52)).

**Photosensitivity.** Nothing is white or full-screen, and no large area changes brightness: the big surfaces only scroll (no flicker), at most 2.5 studs per second, with mid-tone tints at 0.25-0.55 transparency over the dark base. The only sudden bright changes are a slice coming back from a blink and a pixel burst; both go through one rolling-second limiter (`GlitchMotion.tryFlash`, `Config.ZoneGlitch.FlashCap = 3`), so the whole zone shows at most 3 a second (measured in Play: 12 in 4 s, never more than 3 in any second). Slices may fill only 2 of the 3 (`BurstReserve`) and a refused burst asks again next frame; before that fix the slices' retries kept the limiter full and starved the bursts. Streaks fade in and out over at least 0.1 s and stay translucent. **Reduced motion**: nothing scrolls, jitters, blinks or bursts, every particle is off and cleared, and every shown slice and ghost sits at its base place, a calm, static glitch look (capture 4). Beyond 220 studs everything pauses.

**Graphics levels 1 / 2 / 3.** Wall slices shown 8 / 16 / 24, floor slices 2 / 5 / 8, panels 2 / 4 / 6; streaks 10 / 20 / 40 per second, noise 2 / 4 / 6 per second per side, bursts 1 / 1.5 / 2 per second of 5 / 8 / 12 pixels. **Particle budget: at most 18 / 31 / 65 live particles at the peak** (ZoneEffects.glitchPeak, conservative): each continuous emitter keeps at most ⌈rate × longest life⌉ + 1 alive (streaks 9 / 17 / 33, each noise side 2 / 3 / 4), and bursts fire at least 1 / rate apart, so at most ⌊0.6 s × rate⌋ + 1 overlap, each a whole burst at once (5 / 8 / 24 pixels: at graphics 3 two bursts 0.5 s apart overlap for 0.1 s). The average-rate figure first reported here (13 / 27.2 / 52.4) undercounted those burst peaks (review, Wren). Measured in Play at graphics 3: 8 bursts in 4 s, at most 24 burst pixels alive at once.

**Bounds.** Every air effect stays between the floor (1.04) and the wall top (14) and inside the skins (|x| ≤ 11.8), particle reach included: streak boxes y 3.2-11.8 with 2 studs up and down (camera-facing with world up, so the squash only widens them) and 4 sideways; noise boxes y 3.2-11.8 at x ±10.4 with 1 stud of reach; bursts at y 3.5-11.5 within 8 of the centre with 2 studs of reach. Everything is anchored with collision, touch and query off; the collision walls and floor are unchanged. The zone's six outside emitter boxes from T-049 are replaced by these effects. Visual only: nothing touches a player, the chase or a spit (state/TESTS.md T-064).

| Added in Dimensional Rift | Parts | Triangles |
|---|---|---|
| Floor overlay, 4 × (2 faces + cap) | 13 | 156 (boxes) |
| Wall and floor slices | 32 | 384 (boxes) |
| Panels (panel + 2 ghosts) × 6 | 18 | 216 (boxes) |
| Total server parts | 63 (visual parts 3,985 → 4,048) | under 1,000; not profiled in Play |
| Client particles (local only) | 4 carriers, 10 emitters (6 outside boxes removed) | at most 18 / 31 / 65 live at the peak |

## ASK-44 · Infinity Realm zone (Config.Zones[12]: name `Transcendent`, theme `Infinity Realm`) · 2026-12-22

The zone's name is `Transcendent` and its theme `Infinity Realm`; its wall is the Dimensional Collapse and its sign reads "Infinity Realm | Dimensional Collapse" (local 1100-1200, z -1088 to -1188, middle at z -1138, 100 studs long, four 25-stud collision wall blocks a side; the INFINITY gate stands past its end). Dressing is keyed by theme: `Config.ZoneDressing["Infinity Realm"]` (fade walls and floor, centrepiece), `Config.ZoneVoid` (spin, gold rays) and `Config.ZoneSky` (the sky swap).

Neon Dimension Skybox and Black Fade Wall Big were loaded in a separate, managed Studio baseplate on 2026-12-22 (GetObjects, no scripts in either). Both were exported and run through tools/rbxm_to_rbxmx.py: the converter drops the `Sky` (not on its allowlist) and the wall's PointLight and keeps the wall's seven Parts, identical to the recipe already embedded in ZoneAssetParts, so no new file is committed. Golden Of The Void was already converted (`assets/zone-models/11399290832.rbxmx`, its sky dome excluded at export); it was loaded again in the baseplate only to read its dropped emitters. Mesh sizes were measured with AssetService:CreateMeshPartAsync. No permission error came up. Rights, provenance and permission for redistribution or publication remain unverified; Creator Store IDs and creators are provenance, not a licence.

| Creator Store asset | Creator and notes | Inspected contents | Used where, and why |
|---|---|---|---|
| 122988610792524 Neon Dimension Skybox | Liquse; no scripts | One `Sky`: six faces (Bk 95326668766504, Dn 71338459040195, Ft 100399867879564, Lf 80800073451994, Rt 114788781015895, Up 136071993579760, all loaded: AssetFetchStatus Success), StarCount 3000, CelestialBodiesShown false. Blue, cyan and green neon light grids on black. | **The zone's sky, swapped on the client** (`src/client/ZoneSky.luau`). Roblox draws one Sky per client, from Lighting. While this player's character or camera is in the zone (its length, 60 studs either side of the centre; leaving needs 2 studs past the edge), the client parents a Sky built from these ids to Lighting and holds the normal Sky aside (unparented locally); on leaving it puts the normal Sky back. A Sky cannot fade, so the cut happens at the bottom of a short brightness dip: an own ColorCorrectionEffect, 0.25 s down to -0.35, 0.35 s back. Reduced motion cuts instantly with no dip. The terrain Clouds draw in front of any sky, so they hide locally while the zone's sky is up. Nothing replicates: in a two-player test, player 1 in the zone saw this sky while player 2 in the lobby and the server kept the normal one. The swap looked right in Play, so the canopy fallback was not needed. |
| 105836608538550 Black Fade Wall Big | Markolo5G; no scripts | Seven black (17, 17, 17) Plastic slabs, 29.6 long × 48.75 tall × 1 thick, stacked about 4 studs deep, transparency 0, 0.2, 0.4, 0.6, 0.7, 0.85 and 0.9 from one end to the other; one PointLight (dropped). | **The walls and floor.** On both faces of each side's chase walls, the whole stack scaled evenly to the 14-stud wall height (so it keeps its depth, 1.15 studs) and stretched along the zone's full 100 studs. It stands from the walls' base on the ground to their top, with the opaque slab on the wall face and the fade running away from it (into the walkway, or outward); the inner fade ends at x ±10.85, outside the 8-stud centre lane. 28 slabs. The opaque slab's look also lies flat over the whole walking floor (24 × 100 at y 1.055), with Reflectance 0.25 so the black floor mirrors the neon sky. |
| 11399290832 Golden Of The Void | Rby8479; 11 scripts removed at insert (T-052) | Cleaned model: orb (sphere mesh 1185246, scale 289.8, drawn about 202 studs in source) and spiky halo (mesh 9982590, scale 120.8, drawn about 574 studs, 0.9 transparent), both FileMesh parts that draw at the mesh's own size × Scale, whatever the part size (104 studs). The dropped emitters (read in Studio): a black Flame (74697410) and three Rays_Thin (texture 1084961641, 2.5 a second each, life 0.5-3 s, 250 studs, yellow, LightEmission 1, spinning ±50 degrees a second, locked to the orb). | **The centrepiece.** One copy over the alley centre at the zone's middle, sized from its drawn bounds (measured native mesh sizes × Scale, so a part without a saved size cannot mislead it): 94 studs at its largest (the halo), the orb 28.6 across, the lowest drawn point 26 studs up (the wall top is 14, a chase camera about 16) and the whole halo inside the zone's length. The client turns it slowly (0 / 3 / 5 degrees a second at graphics 1 / 2 / 3; still under reduced motion and beyond 320 studs). **Its gold is rebuilt** from the Rays_Thin emitters: one emitter at the orb's centre, 56 studs (inside the halo, above its bottom), 2 / 4 / 7.5 a second, fading in over a quarter of its life rather than popping in, at most 24 alive; reduced motion keeps half the rate and stops the spin. The Outer Space copies stay where they were. |

**Our own changes.** The zone's base look in `WorldBuilder` is black (floor and wall blocks (17, 17, 17) / (12, 12, 14), rims to match), so the wall tops and rims match the fade. The six placeholder white Neon blocks outside the walls (WorldBuilder Scenery) glared against the neon sky and are cleared (ZoneDressing `ReplacesScenery`, as in Grassland). The zone's Dimensional Eye emitter (T-049), its gate, posts, sign and beacon are unchanged.

**Visual only.** Every new part is anchored with collision, touch and query off, and CastShadow off. The collision walls and floor are unchanged. Nothing touches a player, the chase or a spit (state/TESTS.md T-065).

| Added in Infinity Realm | Parts | Triangles |
|---|---|---|
| Fade slabs (7 × 2 faces × 2 sides) and floor | 29 | 348 (boxes) |
| Golden Of The Void (orb and halo) | 2 | two source meshes, not counted |
| Total server parts | 31 (visual parts 4,048 → 4,079) | not profiled in Play |
| Client (local only) | 1 ray emitter, the zone Sky, 1 ColorCorrectionEffect | at most 24 rays alive |

## ASK-45 · Infinity Realm: the Neon Dimension skybox as a box (follow-up to PR #12) · 2026-12-23

agent_reco asked for a different design for Neon Dimension Skybox 122988610792524 than ASK-44's client sky swap: the real sky never changes in any zone, and the skybox is shrunk and lowered into the zone's walkway as a box built from its six face images. Only this zone. Nothing was re-inspected, exported, inserted or uploaded: the six face ids are the ones read in Studio for ASK-44 (all loaded then; rights, provenance and permission remain unverified). The rest of PR #12 (Black Fade Wall Big on the walls and floor, the Golden Of The Void centrepiece with its rebuilt gold rays, the black base look, the cleared placeholder scenery) and the collision walls and floor are unchanged.

**Removed:** `src/client/ZoneSky.luau` (the swap, its brightness dip and the hidden clouds), its Bootstrap hook-up, `tests/studio/ZoneSky.spec.luau` and `Config.ZoneSky`'s swap fields. `Config.ZoneSkybox` keeps the face ids and the box's tuning. A Node test checks that no source but WorldBuilder (the one normal Sky and the Clouds) makes or edits a Sky or the Clouds; the client spec checks Lighting and the clouds stay the same with the character and camera in every zone.

**The box** (`src/server/ZoneAssetParts.luau`, folder `SkyboxBox` in the zone's ImportedStaticVisuals): six thin (0.05) opaque black parts, each with one SurfaceGui on its inward side (LightInfluence 0, so unlit; Brightness = `Glow[graphics]`, 1 / 1.5 / 2, set on the client) showing its face as an ImageLabel tiled in 15-stud squares, so a 100-stud wall shows the image about seven times instead of stretched.

| Face | Image | Where |
|---|---|---|
| SkyLf / SkyRt (Lf / Rt) | west / east side | inner face at x ∓10.85, just inside the inner end of the fade stacks; y 1.09 to 16; the whole zone (z -1088 to -1188) |
| SkyUp (Up) | ceiling | underside at y 16 (wall top 14 + `CeilingAbove` 2, under the sign's bottom at 16.5), side to side |
| SkyDn (Dn) | floor | top at y 1.09 (zone floor 1.04 + `FloorLift` 0.05): above the fade floor (1.075), under the distance marker strips (1.1), which still show |
| SkyBk / SkyFt (Bk / Ft) | the ends | inward faces on the zone's start and end, only from y 13.09 (`DoorHeight` 12 over the floor face) to the ceiling: both entrances are open the full width below that, as if the doorway were cut out of the face |

Ft is the face ahead (the alley runs toward -Z), Bk behind, Lf and Rt the runner's left and right. All six are anchored with CanCollide, CanTouch, CanQuery and CastShadow off, so players, spits and the camera pass through.

**Which wins where the box meets PR #12's look:**
- *Walls and floor: the box.* The sides stand in front of the inner fade stacks, and the floor face sits above the fade floor. Inside the walkway a runner sees the neon faces, not the fade.
- *Where the fade still shows:* on the outer faces of the walls, in the 1.15-stud strip between a side face and its wall (seen from above or from that gap), and at the wall tops.
- *The fade floor's reflectance* (0.25, for mirroring the old sky) is now under the floor face. It was kept as it is.
- *Why the faces are opaque:* invisible parts would leave their SurfaceGuis to the transparent pass. There the see-through fade slabs drew over the side faces from some angles, and the gold rays drew over the ceiling. Opaque black parts let depth sort it out.

**The centrepiece** stays floating high (lowest drawn point 26, ceiling 16). It is seen from outside the box: approaching the entrance (it floats above the gate), from the neighbouring zone and with a zoomed-out camera. From inside the box the ceiling hides it. This was a judgement call: an opening in the ceiling would show the normal blue sky through the box.

**Camera.** Checked as in the Crystal Caves tunnel:
- *Default camera:* stays inside the box behind the player, with the ceiling overhead.
- *Seen from behind, a face is a black panel*, because a SurfaceGui draws only on its front. So the client (`src/client/ZoneSkybox.luau`) hides each face locally while this player's camera is behind it, with 1 stud of slack before it counts as back inside, so it doesn't flicker on the plane:
  - *Ceiling (camera higher than y 16, e.g. zoomed out):* fades out over 0.3 s, at once under reduced motion or graphics 1, and fades back in when the camera comes down. The view then looks down into the box at the player on the neon floor.
  - *Side:* hides at once when the Custom camera, which Poppercam lets pass the non-colliding face, ends up between a side and its chase wall.
  - *End band:* hides at once when the camera is outside that end of the zone, so from outside the entrance is clear under the sign.
- Nothing replicates: other players and the server keep every face.

**Spits** fly through unchanged: the existing spit-arc rays and ball overlaps filtered to the zone's visuals (now including the box) find nothing.

| Added in Infinity Realm | Parts | Notes |
|---|---|---|
| Skybox faces | 6 (visual parts 4,079 → 4,085) | 6 SurfaceGuis, one ImageLabel each; at 20 pixels per stud the largest canvas is 2,000 × 434 |
| Removed (client) | the zone Sky, its ColorCorrectionEffect | the real sky and clouds are never touched |

Screenshots (HUD hidden), `docs/screenshots/ask-45`:
1. `1-approach-sign.jpg`: approaching from the Rift; the sign is readable, the centrepiece floats above and the entrance is open.
2. `2-walking-in.jpg`: walking in, frames.
3. `3-walking-out.jpg`: walking out into the Rift under the normal sky, frames.
4. `4-inside-box.jpg`: inside.
5. `5-zoomed-out-ceiling-faded.jpg`: zoomed out to 40 studs, ceiling faded.
6. `6-zoomed-out-without-fade-for-comparison.jpg`: the same view with the fade switched off locally (a black lid).
7. `7-camera-in-wall-gap.jpg`: the camera between the east face and its wall; only that face hides.


## ASK-46 · Camp station chests (PR #14) · 2026-12-23

agent_reco asked for an inspection first (reported to Pam), then approved four chests from Creator Store asset 104611776904932 "SALE Stud Chest Value Pack [120 Chest]" by handgun1514 (verified creator; paid item, bought by agent_reco). The pack was inserted with `insert_asset` into a throwaway folder of an isolated Studio copy (no permission error; sanitizer: 0 scripts, 0 package links). The four chests were moved to the origin, exported with `export_rbxm` and cleaned by `tools/rbxm_to_rbxmx.py --rig` into `assets/station-chests/104611776904932.rbxmx` (embedded as `ReplicatedStorage.Assets.StationChests.<id>.<Theme>.<Chest>`). The description states no reuse or re-upload restriction. **Rights for a public release remain unverified**, like the shop models.

**The pack, as inspected:** 24 theme folders × 5 rarities = 120 chest Models, 0 scripts. Every chest has two UnionOperations: `Base` (anchored, PrimaryPart) and `Lid` (unanchored, massless). A Weld `LidHinge` under Base joins them, with C0 at the rear top edge. Each chest also has 0-2 ParticleEmitters and 0-1 PointLight on Attachments, the attributes OpenAngle (100 on all), Rarity, RarityOrder, Theme, LootType and PartCount, and the tag "Chest". Every part has collision, touch and query off. There is also a MaterialVariant `Studs` in a `MoveToMaterialService` folder.

| Station | Chest (pack path) | Native size | In game (scale 0.577) | Effects rebuilt (Config.StationChests) |
|---|---|---|---|---|
| SellStation | Inferno / Blaze Chest [Rare] | 10.40 × 11.14 × 7.67 | 6.00 × 6.43 × 4.43 | Fire (fire_main, rate 10), orange light |
| CollectAll | Jungle / Emerald Idol Chest [Mythic] | 10.40 × 10.35 × 7.68 | 6.00 × 5.97 × 4.43 | FX1 + FX2 sparkles (rate 10 each), green light |
| Chest (Offline Chest) | Treasure / Golden Chest [Epic] | 10.40 × 8.70 × 7.67 | 6.00 × 5.02 × 4.43 | Sparkle (rate 8), gold light |
| Storage | Frost / Glacier Chest [Epic] | 10.40 × 9.79 × 7.67 | 6.00 × 5.65 × 4.43 | FX1 sparkles (rate 10), ice-blue light |

**Kept by the cleaner (--rig):** 8 UnionOperations, 4 LidHinge Welds and 9 Attachments, 30 items in all. **Dropped:** 5 ParticleEmitters and 4 PointLights (rebuilt on the client from values read in Studio), plus the attributes and the tag. The tool now writes "inert joints and attachments (no Humanoid)" in the header of a `--rig` export that has no Humanoid. The `Studs` MaterialVariant (Plastic, colour map 10509831729, normal map 10509831753, 1 stud per tile) is hand-written as `assets/material-variants/Studs.rbxmx` and placed in MaterialService, because the unions name it in MaterialVariant.

**In game (`WorldBuilder.dressStation`):**
- Each station's named part (SellStation, CollectAll, Chest, Storage) keeps its name, ProximityPrompt (direct child, same text and attributes) and label.
- The part becomes an invisible collider wrapping its chest, which is a child model `Visual`. The chest is scaled to the old box's 6-stud width (Storage cannot be wider: Spawn<slot> starts at its edge), stands on the floor top at the old box's spot, and has its front toward the pads.
- The label sits `LabelGap` (1.5) above the open lid.
- The hinge weld is read into the HingeC0/HingeC1 attributes (scaled) and removed; both halves are anchored.
- The client (`src/client/StationChests.luau`) swings a lid open over 0.35 s while that station's prompt is shown to the player and shuts it when the prompt hides.
- Effects run only for the camp nearest the player within 70 studs. Rates by graphics level are 0 / half / source, and lights show from graphics 2 (range scaled with the chest, no shadows). Reduced motion keeps the lids shut and the particles off; the lights stay.
- Peak live particles for one camp at graphics 3: 105 (budget 110, ceil(rate × longest life) + 1 per emitter). No flashing.

Screenshots (`docs/screenshots/ask-46`, HUD hidden, character hidden locally, owner name blanked):
1. `1-pad-side-offline-chest-open.jpg`: Base 1 from the pads; the Offline Chest's lid is open for its prompt and every label clears its lid.
2. `2-sell-and-collect-close.jpg`: Blaze and Emerald Idol up close, with fire on the Blaze knob.
3. `3-plaza-side-entrance.jpg`: walking in from the plaza (chest backs, labels over them).

## ASK-47 · Treadmill System and spit platform (PR #16) · 2026-12-23

agent_reco asked for a read-only audit first (Phase 1, reported to Pam), then approved Phase 2. Both assets were loaded with `InsertService:LoadAsset` into ServerStorage of a throwaway baseplate Studio (never the user's Studio); every script was disabled before its source was read, and nothing ran. Owners from `MarketplaceService:GetProductInfo`.

**Treadmill System 138368737963225** by SleeplessDev (created 2026-08-28). Rights and access unverified.
- Contents: 105 Parts in 21 Models (four treadmill looks `Treadmills/1..4`, each 12.8 × 7.85 × 8: frame, a `Conveyor` belt 11 × 0.5 × 5.5 with a scrolling Beam, a console `Screen`, an invisible `Hitbox` and a `Billboard`), 6 ParticleEmitters and 1 SurfaceLight (looks 2-4), a ScreenGui `TreadmillUI` (speed label and popup area), 1 RemoteEvent `SpeedAdded`, 2 RemoteFunctions `GetData` and `TreadmillAction`.
- Scripts: `INFO/READ ME!` (Script), `Setup/ServerScriptService/Main` (Script), `Setup/StarterPlayerScripts/Client` (LocalScript), `Setup/ReplicatedStorage/Modules/TreadmillConfig` (ModuleScript).
- Main uses its own DataStore `PlayerData4` (GetAsync / SetAsync keyed by UserId, kicks the player on a read error), sets `WalkSpeed = 16 + Speed` on every spawn, trusts the client's `TreadmillAction(true, name)` to enter a treadmill (then re-checks the hitbox each tick) and adds Speed every `Cooldown` (1 s). No backdoor, obfuscation, loadstring, require by asset id, getfenv/setfenv, HttpService or MarketplaceService. Nothing runs from the INFO folder; the Setup scripts run once moved into their services.
- Used in the game: **geometry only.** The four looks were exported (billboards removed, each re-pivoted to the origin) and cleaned by `tools/rbxm_to_rbxmx.py` into `assets/training/138368737963225.rbxmx` (17 Models, 99 Parts). Dropped: 8 Attachments, 4 Beams, 6 ParticleEmitters. No pack script, remote, GUI or DataStore is used; the game's own `DataService` profile is the only save. The belt image (4733841640), the emitters' textures and the run animation (913376220) are rebuilt from `Config.Training` on the client.

**spit_platform_basic 88287668295893** by VitalSpacefun (agent_reco's own, created 2026-12-23).
- Contents: 1 MeshPart `body_geom` (1.83 × 1.54 × 6, mesh 130582367320699, texture 119498279830581) inside 7 nested Models. No scripts, remotes, GUI, DataStore, sounds or emitters.
- Used in the game: cleaned into `assets/training/88287668295893.rbxmx` (the inner Model renamed `SpitPlatform`) and scaled to 16 studs long. In one Studio session the texture logged "No asset content representation found" but rendered in the next.

**In game (`WorldBuilder.buildTraining`):** a slab behind every base's back fence carries one treadmill (x -14) and one platform (x 14), clear of the pads, chests, sign, spawn and the base floor (`TrainingStations.spec`, 2373 checks over 8 bases). Visuals are anchored and inert; only the treadmill's belt and the platform's invisible Deck collide. The Hitbox (invisible, no collide/query/touch) carries the label and the "Upgrade" prompt. The tier picks the look (`Look` 1-4) and the effects (`Grade` 1-5).

Screenshots (`docs/screenshots/ask-47`): 1 treadmill training (popup and HUD), 2 platform charge, 3 platform hit popup, 4 tier panel after a purchase, 5 Treadmill T16 and Spit Platform T18, 6 the rebirth confirmation.

## ASK-55 · Alien Visit models (PR #20) · 2026-12-25

agent_reco supplied two Creator Store assets for the Alien Visit world event: alien 4709665913 "alien" by vegetanija2 (verified creator, free, 2020) and ship 93095867317942 "Alien Ship" by Tristanwitchboy (verified creator, free, 2024). Both were loaded with `InsertService:LoadAsset` into ServerStorage of a throwaway baseplate Studio, which does not sanitise, and every descendant was listed: **0 scripts in either** (get_asset_details and preview_asset also report 0). Each was cloned to the origin with its base on y = 0, exported with `export_rbxm` and cleaned by `tools/rbxm_to_rbxmx.py` (no `--rig`) into `assets/world-events/<id>.rbxmx`. They are embedded as `ReplicatedStorage.Assets.WorldEvents.<id>.<Alien|AlienShip>` and listed in `assets/manifest.json` (`worldEventModels`). **Rights for a public release remain unverified**, like the other Creator Store models.

| Asset | Contents as inspected | Kept | Dropped | Size |
|---|---|---|---|---|
| 4709665913 alien | 1 MeshPart (mesh 433242662, texture 433242681), 2 Neon eye Parts, 1 Weld | 1 MeshPart + 2 Parts | Weld | 1.9 × 6.9 × 2.0 (×1.5 in game) |
| 93095867317942 Alien Ship | 132 MeshParts, 32 Parts (Concrete / Neon / SmoothPlastic), 235 BTWelds, ~34k triangles | 164 parts | 235 Welds | 21.0 × 9.9 × 21.2 (×1.6 in game) |

The client (`src/client/WorldEventScenes.luau`) clones them only while the Alien Visit runs and moves them with `workspace:BulkMoveTo`. Every part is anchored, with collision, touch and query off. The ship is the bulk of the scene budget (`Config.WorldEventScenes.MaxParts` = 200): 164 + beam + 1-3 aliens × 3. The alien's front (its eyes) faces about 61° from -Z, so `AlienYaw` turns it to walk forward. Screenshots in `docs/screenshots/ask-55`.

## ASK-58 · Material upgrade, and the spit alley that must not change (PR #24) · 2026-12-26

Source and rights of the textures: `docs/ASSET-INVENTORY.md` ASK-58. This section is about where they may and may not go.

**The alley is frozen.** agent_reco's hard rule: nothing that affects the spit alley/hallway changes. In code that is everything under `Workspace.Alley` (the base `Floor`, the distance markers and all twelve zones' floors, chase walls, skins, props and in-lane dressing: 4,307 parts, 4,258 of them under `Zones`), plus `Workspace.SafeLine` and `Workspace.Lobby.LaunchPad` (the entrance), plus `Lighting`. The zones are inside `Workspace.Alley`, so their themes are untouched as well; the upgrade only reaches things outside it. `src/server/ZoneAssetParts.luau`, `WorldBuilder.buildZones` and the alley block of `WorldBuilder.build` are byte-identical to main (hashes asserted in `tests/node/materials.js`).

**Which base materials the alley uses (live count of the `Alley` folder, 4,307 parts):** Basalt 20, Brick 12, CrackedLava 2, DiamondPlate 2, Fabric 38, Glacier 5, Glass 64, Granite 276, Grass 17, Ground 6, Ice 389, Limestone 2, Metal 10, Neon 126, Plastic 855, Sand 77, Sandstone 25, Slate 1,484, SmoothPlastic 211, Snow 92, Wood 540, WoodPlanks 54. Only Cobblestone, of the asset's eight base materials, is unused there. So no variant may override a base material globally, and none does: every variant is `SB_`-named and applied per part.

**How it is applied** (`Config.MaterialUpgrade`, `src/shared/MaterialUpgrade.luau`, `WorldBuilder.applyMaterialUpgrade`): once, after the world is built, every part under `WorldBoundary`, `Bases`, `Shops` and `Lobby` whose own base material has an entry in `Variants` gets that variant name in `MaterialVariant`, a tag and an attribute. Nothing else is written: not Material, size, position, collision, colour or anything physical. `isFrozen` refuses anything in the alley, the safe line or the launch pad. `Enabled = 0` switches all of it off.

**What was upgraded:** 5 parts. `WorldBoundary.Grass` (`SB_Grass`) and `WestWall`, `EastWall`, `NorthWall`, `SouthWall` (`SB_Bricks`). Both already used the matching built-in material, so their collision, friction and footsteps are unchanged. The plaza, camps, shops and lobby have no Grass or Brick part, and their wood is the rejected case above.

**Not upgraded on purpose:** plaza, lobby and path floors (SmoothPlastic, colliding). The asset has no SmoothPlastic variant, so a texture would need a different base material (Cobblestone), which changes the default friction and the footstep material of a colliding floor. That is a gameplay-adjacent change left for agent_reco to decide. Training stations are built on demand and are not reached by the one-time pass.

**Low graphics.** `src/client/MaterialQuality.luau`: below `MinGraphics` (2) a client clears the variant names locally, so the plain built-in materials show and the textures are never requested; at 2 and 3 it shows them. The server value never changes.

**Texture memory.** 2 variants, 5 distinct textures (colour, normal and roughness for two materials, Brick and Grass share a roughness map), no metalness maps. Client `GraphicsTexture` after visiting the plaza, a camp, the shops, the boundary and two alley views: 84.2 MB on main, 86.6 MB with the upgrade (+2.3 MB). Texture dimensions could not be read, so a size cap or downscale was not possible; the budget is the number of textures.

**Guards.** `tests/studio/AlleyMaterials.spec.luau` (embedded as `AlleyMaterialsSpec`): digest of every alley part's path, class, Material, MaterialVariant, colour, size, CFrame, transparency, reflectance and collision flags plus the Lighting properties, against the value recorded from the unchanged main build; no alley part names a variant or carries the tag; no MaterialService variant is named like a built-in material or overrides Plastic; every tagged part sits outside the alley and wears the variant of its own material; and a second digest of the physical world (Lobby, Bases, Shops, WorldBoundary, minus the runtime-built Training and Display folders) that leaves MaterialVariant out, so it proves collision, size, position, material and colour are what main had, spawns included. `tests/node/materials.js` covers the files, the budget, the config, the write set of the server pass and the alley code hashes. `tests/studio/MaterialQuality.spec.luau` (client) covers the graphics fallback.
