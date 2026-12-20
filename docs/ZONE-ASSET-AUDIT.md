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
