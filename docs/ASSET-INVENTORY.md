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
