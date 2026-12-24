# ASK-50 Signage Upgrade verification

Base: fe30225 (merged PR #15), verified against remote main. Audit checkpoint: 4ec4624.

## Implementation
Sanitized PLAYER_DISPLAY and MAIN_ENTRANCE geometry is mapped by Rojo and the XML builder. Existing Sign/GuiOwner/Text/Total/Avatar and GuiTitle paths remain intact; EconomyService callers are unchanged. Campsite carriers are raised to Y18 and non-colliding. Only Zone01_Common.Gate is dressed; its Front and Back labels remain. Once a model dresses a sign, the old supports (camp SignPost-1/SignPost1, Zone 1 Post-1/Post1) go invisible and inert. If the template is missing, the original carrier and its supports stay visible; the Zone 1 gate beam keeps its resized SignGateSize either way.

TrainingShot is sent only after TrainingLogic accepts a release and includes server-selected origin, target and platform tier. Existing scoring, cooldowns, charge timing and saves are unchanged. The shot aims at SpitTarget, an invisible 1-stud marker that dressTraining moves onto the platform mesh's far-end bullseye (ShotTargetHeightShare 0.7, ShotTargetInset 0.5). Each client draws an inert ball over 0.4 seconds, expands it at impact and cleans it up. Training at the cap still emits the cosmetic event. Start is guarded against duplicate event connections. Audio reuses SpitAudio's existing five IDs, effects group and cleanup. Config.SpitAudio sets volume 0.7 (previous default 0.5) and starts playback at min(0.5 s, 0.4 x TimeLength). The offset applies to every SpitAudio.play caller (FlightController's chase launch and training). Lengths come from one probe Sound per id; an unknown length plays from 0, so no clip can be silenced. Measured in Studio on the final build:

| Id | TimeLength | Start offset |
|---|---|---|
| 1370363170 | 1.176 s | 0.470 s |
| 80823876684258 | 1.357 s | 0.500 s |
| 83972998563394 | 2.011 s | 0.500 s |
| 118643744751181 | 1.123 s | 0.449 s |
| 127286425610385 | 1.617 s | 0.500 s |

No clip is 0.5 s or shorter. Whether the offset lands on each clip's onset still needs a listening check.

## Config tuning
Signage sizes, heights, offsets and model ids are in Config.Signage; projectile timing, size, colour, arc, view distance, power mapping and aim point in Config.TrainingShot; Config.SpitAudio holds gain, offset and the offset cap. One key per line. A Node check requires each key once in Config, read through Config by its caller.

## Assets
- 6775243627 Fences, Dubious_20: public model, 70 Wood parts, no scripts. Inspected in isolated Play alongside camps. Darker, bulkier rails, same Wood material; no improvement selected. Existing perimeter retained.
- 127389812355991 PLAYER_DISPLAY, VitalSpacefun: model, one mesh; loads successfully despite catalog API 404. One PackageLink removed, zero scripts. Sanitized XML contains geometry only.
- 133655695525445 MAIN_ENTRANCE, VitalSpacefun: model, one mesh; loads successfully despite catalog API 404. No scripts/package links. Sanitized XML contains geometry only.
Private display rights remain unverified. Local loading is not proof of permission to distribute/publish. Nothing published.

## agent_reco play-test follow-up (2026-12-24)
Requests: move the camp sign's stats up and align them; move the sign just outside the fence and fill the gap under its legs with brown pillars; fill the empty space under the first gate's totems with a brown pillar.
- Measured on the mesh (raycasts with CanQuery on in the test session): camp legs at x +-10.2 (share 0.36 of 28.4), bottom Y8; inner panel about 21 x 7 centred near Y20; gate totems at x +-12 (share 0.365 of 32.9), bottom Y7 over a Y1 floor.
- Camp: with the model, the carrier becomes the inner panel (21 x 7, Y19.5) and moves SignCampOutset 9 studs outward; the model keeps Y8-28. Title, owner and rate share a left edge at 0.04 with the avatar on the right. Pillars 3.5 x 3.5, Y0 to 8.5, collide like the old posts. Gate pillars 5 x 5, Y0 to 7.5, never collide (the totems overhang the chase lane). Colour 105/64/38 Wood.
- Fallback: without the model, the camp sign is built at its original 26 x 8, Y14, with posts; the gate keeps its original beam (the resize now also waits for the model).
- On `build/ASK50-Signage-20261224-final.rbxlx`, all eight bases: visual back 4.55 vs front fence 5.5 in sign space (about 1 stud clear), both pillars from Y0 to Y8.5, legs at Y8, old posts hidden. A character MoveTo along the path from 10 studs outside to 10 studs inside reached its goal between the pillars. All 13 embedded specs pass (same counts as below). npm test 357/0.
- Screenshots replaced: campsite.jpg (owner name and avatar hidden in the capture client), alley.jpg.

## Final build checks (Ivo round 1)
Managed Studio on build/ASK50-Signage-20261223-round2.rbxlx; Config.SpitAudio.ReleaseOffsetMaxShare read back live (0.4), so not a stale autosave.
- npm test: 356 passed, 0 failed.
- Embedded specs: Chase, Launch, Economy, Progression, Social, Events, Store, Training, Interface 0 failures; TrainingStations 2,397 checks (was 2,373; +3 per base from SpitTarget), StationChests 1,157, ZoneAssetParts 4,085, ShopModels 55,952.
- Client specs: SpitAudio (mapping, effects routing, Config gain and offset cap) and TrainingShot pass. The old exact `Volume == 0.7` compare failed because Volume is float32; the spec now uses a 0.001 tolerance.
- All eight bases: SignVisual present, both SignPosts Transparency 1, SpitTarget Transparency 1 at ground-local (0, 2.87, 7.5) inside the 16-stud mesh. Zone 1 posts hidden, Zone 2 posts still visible.
- Live release on Base1 through TrainingRequest: uncharged hitRelease replied not_charging with no shot; hitBegin then hitRelease replied ok and sent one TrainingShot whose impact is SpitTarget, duration 0.4, power 10.
- Screenshots: campsite.jpg (posts gone, live title/owner/rate; owner name and avatar hidden in the capture client only), alley.jpg (neon posts gone under the totems), platform-target.jpg (a temporary green probe at SpitTarget sits on the bullseye).
- Missing-template fallback was not re-run after round 1; it is covered by the Node check that hideSupports runs only inside `if dressSign(...) then`.

## Earlier checks (0743 source, before round 1)
- Baseline npm test: 352 passed, zero failed.
- Isolated Studio: Training, Launch, Economy, Progression, Chase, Social, Events, Store specs: all returned zero failures.
- TrainingShot client spec: travel, inert collision flags, one emitter, impact and cleanup passed.
- Two-client session: an actual hitBegin/hitRelease generated one TrainingShot and one SpitSoundOrigin per client. Invalid/uncharged release and unknown action generated no additional shot. Calling TrainingFx.start twice did not duplicate playback on the next release.
- Eight campsite sign visuals: all inert, lower bounding-box edge >=7.9 studs; all named live fields present. Exactly one alley gate has SignVisual.
- Missing-template campsite fallback tested by temporarily removing Signage from ReplicatedStorage and building a disposable base: visible original carrier and live fields retained.
- Multiplayer log search for literal Error returned no entries (not an exhaustive warning audit).
- Screenshots: docs/screenshots/ask-50/campsite.jpg and alley.jpg; both shared. Player name/avatar hidden only in screenshot client. Visual tuning used isolated Studio, not browser.
- Self-review caught and fixed a duplicate startup connection before final build. Reviewed EconomyService field callers and both SpitAudio callers. No debug logging added.

## Artifact and scope
build/ASK50-Signage-20261224-final.rbxlx, 7,520,069 bytes (wc -c).
SHA256: 3888abc8ee6d5bca3e332d3dd9e7cf3cca0eb8fe844f081f2d25142ee70dcfcd. A fresh rebuild of the committed source gives the same hash; the client spec files are not embedded. Round 1 checks ran on the earlier round2 build; the follow-up touches only sign and gate geometry and the sign labels, and the embedded specs were rerun on this build.
User explicitly selected worktree-only delivery after the conflicting Windows destination instruction was raised. No Windows copy/access claim. PR title must be Signage Upgrade; open only after office review passes, then report actual number.

Not checked: listening to the release audio with the offset, SpitAudio/TrainingShot client specs on the follow-up build (code unchanged since round 1), full sign-stat lifecycle after claim/release/rejoin, missing-template fallback rerun after round 1, manual avatar walk-under, browser verification, Windows access, publishing rights. No PR yet; review gate pending.
