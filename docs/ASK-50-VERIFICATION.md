# ASK-50 Signage Upgrade verification

Base: fe30225 (merged PR #15), verified against remote main. Audit checkpoint: 4ec4624.

## Implementation
Sanitized PLAYER_DISPLAY and MAIN_ENTRANCE geometry is mapped by Rojo and the XML builder. Existing Sign/GuiOwner/Text/Total/Avatar and GuiTitle paths remain intact; EconomyService callers are unchanged. Campsite carriers are raised to Y18 and non-colliding. Only Zone01_Common.Gate is dressed; its Front and Back labels remain. Missing model templates keep the original carrier visible.

TrainingShot is sent only after TrainingLogic accepts a release and includes server-selected origin, target and platform tier. Existing scoring, cooldowns, charge timing and saves are unchanged. Each client draws an inert ball over 0.4 seconds, expands it at impact and cleans it up. Training at the cap still emits the cosmetic event. Start is guarded against duplicate event connections. Audio reuses SpitAudio's existing five IDs, effects group and cleanup. Config.SpitAudio sets volume 0.7 (previous default 0.5) and starts playback at 0.5 seconds. This offset is provisional: it implements the requested advance but no waveform/onset measurement proves that each clip has a 0.5-second lead-in. It may trim useful content and needs listening review.

## Config tuning (after the Studio checks)
Signage sizes, heights, offsets and model ids moved to Config.Signage; projectile timing, size, colour, arc, view distance and power mapping to Config.TrainingShot; Config.SpitAudio is one key per line. Values are unchanged. A Node check requires each key once in Config, read through Config by its caller. All changed Luau files compile with luau-compile 0 errors. The only connected Studio was the user's own session, so the embedded specs were not rerun on the recheck build.

## Assets
- 6775243627 Fences, Dubious_20: public model, 70 Wood parts, no scripts. Inspected in isolated Play alongside camps. Darker, bulkier rails, same Wood material; no improvement selected. Existing perimeter retained.
- 127389812355991 PLAYER_DISPLAY, VitalSpacefun: model, one mesh; loads successfully despite catalog API 404. One PackageLink removed, zero scripts. Sanitized XML contains geometry only.
- 133655695525445 MAIN_ENTRANCE, VitalSpacefun: model, one mesh; loads successfully despite catalog API 404. No scripts/package links. Sanitized XML contains geometry only.
Private display rights remain unverified. Local loading is not proof of permission to distribute/publish. Nothing published.

## Executed checks
- Baseline npm test: 352 passed, zero failed.
- Updated npm test: 355 passed, zero failed; inert template/build mappings and successful-release-only broadcast contracts added.
- Isolated Studio: Training, Launch, Economy, Progression, Chase, Social, Events, Store specs: all returned zero failures.
- TrainingShot client spec: travel, inert collision flags, one emitter, impact and cleanup passed.
- Two-client session: an actual hitBegin/hitRelease generated one TrainingShot and one SpitSoundOrigin per client. Invalid/uncharged release and unknown action generated no additional shot. Calling TrainingFx.start twice did not duplicate playback on the next release.
- Eight campsite sign visuals: all inert, lower bounding-box edge >=7.9 studs; all named live fields present. Exactly one alley gate has SignVisual.
- Missing-template campsite fallback tested by temporarily removing Signage from ReplicatedStorage and building a disposable base: visible original carrier and live fields retained.
- Multiplayer log search for literal Error returned no entries (not an exhaustive warning audit).
- Screenshots: docs/screenshots/ask-50/campsite.jpg and alley.jpg; both shared. Player name/avatar hidden only in screenshot client. Visual tuning used isolated Studio, not browser.
- Self-review caught and fixed a duplicate startup connection before final build. Reviewed EconomyService field callers and both SpitAudio callers. No debug logging added.

## Artifact and scope
build/ASK50-Signage-20261223-recheck.rbxlx, 7,515,410 bytes. It is the Studio-checked 0743 source plus the Config tuning move below; Studio was not rerun on it.
SHA256: 5868ffbe2206d29b027d4261221cd538d03d0a85d79bcb4085dfc3f89d981262.
Studio checks used the 0740 build with final TrainingFx source applied in edit mode, plus a temporary client test module. The 0743 artifact is a clean filesystem build without that test module.
User explicitly selected worktree-only delivery after the conflicting Windows destination instruction was raised. No Windows copy/access claim. PR title must be Signage Upgrade; open only after office review passes, then report actual number.

Not checked: audible alignment/clipping, measured 0.5-second sound lead-in, full dynamic-stat lifecycle after claim/release/rejoin, manual avatar walk-under, browser verification, Windows access, publishing rights, final artifact relaunch. No PR yet; review gate pending.
