# Asset inventory and rights review

Inventory of source references, 2026-12-19. This is an audit list, not a legal clearance or a claim that every asset is original. Repeat the scan after any asset changes: `rg -n 'rbxasset(id)?://|SoundId|Texture|MeshId|Image\s*=' src`.

| Asset or source | Use | Origin and outstanding action |
| --- | --- | --- |
| Procedural world, creature geometry, UI and effects in `src/` | Game visuals | Generated from project code; `assets/manifest.json` inventories creature recipes, not license evidence. Confirm project ownership and any incorporated third-party materials. |
| `rbxasset://sounds/electronicpingshort.wav` | Creature ping, UI purchase and chase proximity | Roblox built-in path; chase use is marked placeholder. Confirm availability and rights for distribution, and replace or approve for the audio pass. |
| `rbxasset://sounds/snap.mp3` | Creature snap, fusion | Roblox built-in path; confirm availability and rights. |
| `rbxasset://sounds/impact_water.mp3` | Creature splash | Roblox built-in path; confirm availability and rights. |
| `rbxasset://sounds/action_jump.mp3` | Creature jump, mutation | Roblox built-in path; confirm availability and rights. |
| `rbxasset://sounds/uuhhh.mp3` | Creature thud, denied action | Roblox built-in path; confirm availability and rights. |
| `rbxasset://sounds/clickfast.wav` | UI click | Roblox built-in path; confirm availability and rights. |
| `rbxasset://sounds/switch.wav` | Menu open/close | Roblox built-in path; confirm availability and rights. |
| `rbxasset://sounds/victory.wav` | Rebirth | Roblox built-in path; confirm availability and rights. |
| Roblox user thumbnails | Player avatars on bases | Fetched at runtime through Roblox; verify behavior for unavailable or moderated thumbnails. |
| Roblox engine materials, fonts and default particle texture | World, UI and particles | Platform-provided, not separately inventoried source files; verify intended use and visual results on target clients. |

Configured `rbxassetid://1837465295` is the background music ID supplied by agent_reco. The track loaded and looped in a local Studio Play test (T-039), but the earlier Creator Store preview reported it untrusted for that place. Neither test establishes the owner's license, usage rights or access for the eventual experience. Obtain and record creator/owner, license or permission, and target-experience access before release; independently listen on target clients. The remainder of the sound pass is pending. Check each built-in sound on actual clients, replace placeholders with assets with documented rights, and record owner, source, license and permission for any new asset. The anniversary dates in `Config.Seasons` are also marked placeholder and require the actual launch date.

T-044 world visuals use procedural Parts and built-in Roblox materials only; no additional external artwork, textures or audio IDs were introduced. The previously supplied music ID and its unresolved rights/access remain unchanged.

T-046 adds the five agent_reco-supplied spit sound IDs 1370363170, 80823876684258, 83972998563394, 118643744751181 and 127286425610385. Their local load test is T-045; usage rights and access in the eventual experience are unverified.

T-048 zone asset IDs, creators, preview script counts, five particle texture dependencies and unverified rights/access are documented in `docs/ZONE-ASSET-AUDIT.md`. Only limited asset-derived appearances and particles are integrated; most supplied models are not.

ASK-33 shop models: Creator Store assets 113237302623779 (R3FA), 9405571711 (4PAINxd, who asks users not to re-upload it), 7315192066 (Victional101) and 7907970704 (Arisiche) replace the T-044 procedural shop stands and elf keepers. Contents, what was dropped and the unverified rights/access are in `docs/ZONE-ASSET-AUDIT.md` ("ASK-33 shop buildings and workers"). Cleaned copies are in `assets/shop-models`.

ASK-55 world-event models: Creator Store alien 4709665913 (vegetanija2) and Alien Ship 93095867317942 (Tristanwitchboy), supplied by agent_reco for the Alien Visit scene. 0 scripts; welds dropped. Cleaned copies in `assets/world-events`, listed in `assets/manifest.json` `worldEventModels`. Audit and the unverified rights in `docs/ZONE-ASSET-AUDIT.md` ("ASK-55 Alien Visit models"). The volcano scene uses only built-in content (`rbxasset://` sounds and particle textures) plus the glow texture 243660373 that the spit arc already uses.

## ASK-58 · Realistic material textures (PR #24) · 2026-12-26

agent_reco asked for the look to be improved with Creator Store asset 8222649062 "Realist Material Textures(MaterialService)" by nootnootMM (user 1517238722, created 2021-12-11, description empty, category visual-effects / materials, sub-type MaterialPack). It was loaded with `InsertService:LoadAsset` into ServerStorage of a throwaway managed Studio (never agent_reco's place).

**Rights.** `MarketplaceService:GetProductInfo` returned `IsPublicDomain = true`, price 0, `IsForSale = false`; Studio's asset details report 0 scripts and a `MaterialPack` sub-type. That is the platform flag, not a legal clearance: nothing here verifies that the creator owned the textures, and the 17 image assets the variants point to belong to the same creator and were not inspected (anonymous download returns 401 and `AssetService:CreateEditableImageAsync` has no permission). Revisit before release together with the other rows of this file.

**Contents as inspected.** 1 Model with 8 `MaterialVariant`s, 0 scripts, 0 other instances. All use the Regular pattern; texture dimensions could not be read (see above).

| Variant in the asset | Base material | StudsPerTile | Colour / normal / roughness maps | Used here |
|---|---|---|---|---|
| Bricks | Brick | 10 | 7464037545 / 7464036458 / 7464121081 | yes, as `SB_Bricks` |
| Grass | Grass | 15 | 7464124577 / 7464122687 / 7464121081 | yes, as `SB_Grass` |
| Wood | Wood | 10 | 8215377644 / 8215399578 / 8215395194 | no: tried, rejected (see below) |
| WoodenPlanks | WoodPlanks | 10 | 7502703975 / 7502701698 / 7502699748 | no: tried, rejected |
| Cobblestone | Cobblestone | 10 | 7463961962 / 7463958255 / 7463954519 | no: no part outside the alley uses Cobblestone |
| Fabric | Fabric | 2.886 | 8215618977 / 8215618206 / 8215616836 | no: only the alley uses Fabric |
| GrassRocks | Slate | 20 | 8188050962 / 8188049866 / 8188049224 | no: only the alley uses Slate |
| Metal | DiamondPlate | 1.393 | 8215553923 / 8215562327 / 8215540950 | no: only the alley uses DiamondPlate |

Every variant also has a metalness map (7464038677, 7463964326, 8215619532, 7464126255, 8188051770, 8215559581, 8215403557, 7502705749). None is copied: none of these is a metal, and it saves a texture per material.

**What is copied.** Only `MaterialVariant` data, as hand-written `assets/material-variants/SB_Bricks.rbxmx` and `SB_Grass.rbxmx` (same format as `Studs.rbxmx`), each with a comment naming the source asset, creator and licence flag. No script, model or mesh enters the repo, and the files reference the creator's texture assets by id (nothing is re-hosted or re-uploaded).

**Why the SB_ prefix.** A MaterialVariant named like its base material (the asset's own "Grass", "Wood" and "Fabric" are) replaces that material for every part in the place. The spit alley uses Slate, Plastic, Wood, Granite, Ice, Sand, SmoothPlastic, Neon, WoodPlanks, Grass, Fabric, Brick and more, so the asset could not be dropped into MaterialService as it is. The two kept variants are renamed `SB_Bricks` and `SB_Grass` and only apply to parts that name them in `MaterialVariant`.

**Rejected after a look in Studio.** `Wood` and `WoodenPlanks` were applied to the camp fences, sign pillars, stalls and shops. The textures are dark maroon-brown; even tinted white they stay that dark (`docs/screenshots/ask-58/rejected-wood-camp.png`, `rejected-wood-shops.png`), which turned the cheerful warm wood near black. They were removed again.

**Where it is used.** `WorldBoundary.Grass` (the ground) and the four `WorldBoundary` walls (brick). Details, rules and tests: `docs/ZONE-ASSET-AUDIT.md` ASK-58.
