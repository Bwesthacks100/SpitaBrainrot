# ASK-47 · Phase 1 audit and proposed config (written up for review)

**Provenance.** The original Phase 1 report, sent to Pam at 23:26:27Z on 2026-12-23 before any branch existed, is in `docs/ask-47-phase1/PHASE1-REPORT.md` as a byte-for-byte copy. `docs/ask-47-phase1/GATE-EVIDENCE.md` holds the timeline and agent_reco's approval messages verbatim. This document is a longer write-up made during the office review, from the same sources:
- the Treadmill System re-inspected in a throwaway baseplate Studio (InsertService:LoadAsset into ServerStorage, every script disabled before reading, nothing ran, the baseplate closed unsaved);
- the spit platform from the same kind of inspection;
- the pre-change game read from `origin/main` at bda25ee.

Its numbers are the shipped ones (costs ×3.2 from $1,000, gains ×1.13, the 20/60/120 curve, 0.25 per rebirth), so its tables differ slightly from the original report's Phase 1 model.

## 1. Treadmill System, Creator Store asset 138368737963225 (SleeplessDev, created 2026-08-28)

Inserted without a permission error, so nothing was retried and no Security setting was touched.

**Inventory:** Script 2, LocalScript 1, ModuleScript 1, RemoteEvent 1, RemoteFunction 2, ScreenGui 1, BillboardGui 5, Part 105, Model 21, Folder 7, ParticleEmitter 6, Beam 4, Attachment 8, SurfaceLight 1, Decal 2, ImageLabel 5, TextLabel 22, Frame 10, plus layout objects (UIListLayout 12, UIStroke 22, UIGradient 18, UIAspectRatioConstraint 5) and 1 Camera.

| Script | Class | Enabled / RunContext on insert | What it does |
|---|---|---|---|
| `INFO/READ ME!` | Script | Enabled, Legacy | A comment block only: thanks, setup steps ("place each model into the folder that matches its name", "make sure Data Stores are ENABLED"), and links to the creator's Roblox profile, YouTube and Discord. No executable code. |
| `Setup/ServerScriptService/Main` | Script | Enabled, Legacy | The server. `DataStoreService:GetDataStore("PlayerData4")`, `GetAsync(UserId)` on join (default `{Speed = 0}`; on a read error it **kicks** the player), `SetAsync(UserId, data)` on leave and on BindToClose (skipped in Studio). Sets `Humanoid.WalkSpeed = 16 + Speed` on every spawn and every tick. `TreadmillAction` (RemoteFunction) lets the **client** say it entered treadmill N; the server checks the requirement, then every `Cooldown` (1 s) re-checks the HumanoidRootPart is inside that treadmill's Hitbox and adds `Speed` to the stat, then fires `SpeedAdded`. `GetData` returns the whole data table to any caller. Writes the billboard texts. |
| `Setup/StarterPlayerScripts/Client` | LocalScript | Enabled, Legacy | The client. Polls its own position against every Hitbox every 0.2 s; on entry it invokes `TreadmillAction(true, name)`, **disables the character's Animate script**, stops all tracks and plays animation 913376220 at speed 1.5; on exit it invokes `TreadmillAction(false)` and re-enables Animate. Shows "Speed: N" in `TreadmillUI.Currency` and tweens a `Popup` clone ("+N", 1 s) into `PopupArea`. Calls `GetData` once at start. |
| `Setup/ReplicatedStorage/Modules/TreadmillConfig` | ModuleScript | (module) | `Cooldown = 1`, `PopupTime = 1`, `RunningAnimation = 913376220`, four treadmills: Requirement 0 / 20 / 50 / 100, Speed per tick 1 / 3 / 12 / 30. |

**Remotes:** `ReplicatedStorage/Remotes/SpeedAdded` (RemoteEvent, server → client: total, added), `GetData` (RemoteFunction, returns the player's data), `TreadmillAction` (RemoteFunction, client → server: enter/leave + treadmill name).

**DataStore:** one store `PlayerData4`, keys = the raw `UserId` number, value `{Speed = n}`, GetAsync/SetAsync (no UpdateAsync, no session lock, no retries).

**leaderstats:** none (no script creates or reads `leaderstats`).

**GUI:**
- `StarterGui/TreadmillUI` (ScreenGui, ResetOnSpawn false):
  - `Currency` (Frame at 0.5 / 0.9, 0.3 × 0.07), whose `Title` TextLabel reads "SPEED: 99" and has a gradient `Color` copy and UIStrokes.
  - `PopupArea` (full-screen Frame).
- `ReplicatedStorage/Elements/Popup`: ImageLabel (image 108310445322478) with a "+10" Title, a gradient copy and an aspect constraint.
- Each treadmill has a `Billboard` part holding a BillboardGui `Title`. Its `Main` frame has an icon and "X2 SPEED"; its `Requirement` frame has "Requirement: 99".

**World:** `Workspace/Treadmills/1..4`. Each is 12.8 × 7.85 × 8 and holds:
- the frame (`Build`);
- `Conveyor` (11 × 0.5 × 5.5, with a Beam using texture 4733841640 at speed 2, or 4 on look 4);
- a console `Screen` (Neon);
- an invisible `Hitbox` (11.5 × 3.5 × 5.5);
- the `Billboard` part.

Looks 2-4 add a `VFX` part with emitters: look 2 uses 16664715772; look 3 uses 1851669703 and 1075864321; look 4 uses 1075864321, 10598374841 and 9986395843. Treadmill 1 has a SurfaceLight.

**Flags:**

| Check | Result |
|---|---|
| Backdoor (remote code execution, admin, hidden require) | None found |
| Obfuscation (string.char / escaped bytes / packed code) | None |
| loadstring | None |
| require by asset id | None |
| getfenv / setfenv | None |
| HttpService | None (the READ ME has links only in a comment) |
| MarketplaceService / purchase prompts | None |
| Runs automatically on insert | Nothing while it sits in `INFO`/`Setup` folders under a Model; once the Setup items are moved into their services, Main and Client run at start. |

**Collisions with our game (origin/main bda25ee):**

| Pack name | Ours | Clash |
|---|---|---|
| `ReplicatedStorage/Remotes` (Folder) | `ReplicatedStorage/Remotes` (our Remotes.init folder) | **Yes, same folder name**: moving the pack in would merge or replace our remotes folder. |
| `ReplicatedStorage/Modules`, `Elements` | none | no |
| DataStore `PlayerData4`, key = UserId | `SpitBrainrotProfiles` (`_Dev` in Studio), key `player_<UserId>`; `SpitBrainrotBoards` (OrderedDataStore) | no key clash, but **a second save** of the speed stat |
| `TreadmillUI` | `SpitHud`, the UiKit canvas, `SpitTraining` (new) | no |
| leaderstats | none in our game either | no |
| `Workspace/Treadmills` | none | no |
| `WalkSpeed = 16 + Speed` | ChaseService owns WalkSpeed during a run (runner speed × compression) and restores the saved value / 16 | **Yes**: the pack would give every player a permanent speed boost outside the chase and fight the chase's restore. |
| Disabling `Animate` | none | conflicts with our SpitAnimator / CameraRig expectations on respawn |

**Risk table**

| Risk | Severity | Mitigation used in Phase 2 |
|---|---|---|
| Second DataStore (`PlayerData4`, SetAsync without locking) beside our locked profiles | High | Not used. Only `DataService` saves; `treadmillTier` and `spitPlatformTier` added to save v8. Node test: no `PlayerData4` or other pack names anywhere in `src`. |
| Client-trusted treadmill entry (`TreadmillAction`) and `GetData` exposing data | Medium | Not used. The server polls the player's position against their own base's hitbox; remotes take an action and a track name only, rate limited. |
| Kick on DataStore read error | Medium | Not used (our failed load is read-only, never kicks). |
| `WalkSpeed = 16 + Speed` | High (breaks the chase and anti-cheat) | Not used. Speed is a logical level; the chase WalkSpeed is the capped run plan. |
| Remotes folder name clash | Medium | Not used (no pack instances in services). |
| Animate script disabled by the client | Low | Our client plays the run track at Action priority without touching Animate. |
| Unknown asset rights | Unknown | Recorded as unverified (docs/ZONE-ASSET-AUDIT.md). |
| Emitter and beam assets dropped by the cleaner | Low | Rebuilt on the client from `Config.Training.Looks`, by graphics level and reduced motion. |

## 2. Spit platform, asset 88287668295893 (VitalSpacefun = agent_reco's own, created 2026-12-23)

One MeshPart `body_geom` (1.83 × 1.54 × 6 studs, mesh 130582367320699, texture 119498279830581, Plastic, CanCollide on, unanchored in the source) inside seven nested Models (`spit_platform_basic`, `MeshGen2`, `body`, ...). No scripts, remotes, RemoteFunctions, DataStore use, GUI, leaderstats, sounds, emitters or lights.

The look is a dark lane with blue panels and coloured stripes, a seat console at one end and a bullseye board at the other. **As a station:**
- Scaled to 16 studs long (×2.67, about 4.9 × 4.1 × 16).
- The player stands on the lane (an invisible Deck collider 0.6 studs up) and holds and releases the spit input aimed at the board.
- The hit is graded like a shot on the server clock and adds power.
- Its four "looks" are a glow-trim colour, because there is one model.

## 3. The game before ASK-47 (origin/main bda25ee)

| What | Where | Value / behaviour |
|---|---|---|
| Spit power | `profile.power`; `Config.Balance.StartPower` 10; bought with `Config.Upgrades.Power` (Base 50, Growth 1.1, MaxLevel 200, Step 2) plus `Economy.PowerCurve` 0.1 × level² (`EconomyMath.powerFor`, max 4,410) | `EconomyLogic.buyUpgrade` added the level delta to `profile.power` |
| Speed level | `profile.speedLevel`; `Config.Upgrades.Speed` (Base 50, Growth 1.12, MaxLevel 150, Step 1) plus `SpeedCurve` 0.1 × level² (`speedFor`, max 2,400) | same |
| Distance | `LaunchMath.distance` = 40 × (P/10)^1.15 × charge; charge tiers Weak 0.70 … SuperPerfect 1.35 (`Config.Tiers`) | unchanged |
| Runner speed | `LaunchMath.runnerSpeed` = 20 + 2 × level | unchanged (logical) |
| Chase WalkSpeed | `ChaseService.onLaunch`: `runnerSpeed(level) × scale` (scale = landing / logical); `unfreeze(rec, runnerSpeed)` sets `Humanoid.WalkSpeed`; restored to the saved value or `Config.Chase.DefaultWalkSpeed` 16 | uncapped: up to 4,820 studs/s inside the 1:1 zones |
| Wall | `wallSpeed(logical) × scale`, `wallStart(logical) × scale`; spare seconds = logical | |
| Anti-cheat budget | `ChaseMath.acceptStep`: refills at WalkSpeed × `SpeedTolerance` 1.0; bank cap = `ProgressSlack` 4 + speed × `MaxStallSeconds` 1; region ±60 x, y ≤ 60 | follows `rec.runnerSpeed` |
| Risk label | `LaunchMath.spareSeconds` on logical distance (ShotService, ChargeMeter predict) | |
| Costs | `Config.Upgrades` (all kinds); `EconomyMath.upgradeCost` / `plan` (bulk +1/+5/+10/+25/MAX) | |
| Shops / UI | Lobby Power and Speed shops → `ShopClient` panel with bulk buttons; base manager lists Base, Income, Offline, Storage, Luck, Mutation, Assist | |
| Save | `DataService`: store `SpitBrainrotProfiles` (+`_Dev` in Studio / unpublished), key `player_<UserId>`, UpdateAsync with a session lock (`LockSeconds` 120) and commit stamps, `Data.Version` 7, ordered migrations; leaderboards in `SpitBrainrotBoards` (OrderedDataStore) | |
| leaderstats | none (boards are our own GUI) | |
| Rebirth | `ProgressionLogic`: cash goal (500k × 6^n, floor 900 s of potential income) + a creature of `RebirthRarityGoals[n]`; reset cash, pad cash, offline pending, power, speed; creatures kept; income × (1 + 0.25n) | |

**What depends on these:**
- **Chase fairness:** `ChaseService` scales runner and wall by the same compression; the Node test "late-game mapping … keeps every time in seconds" pins it.
- **Anti-cheat:** `acceptStep` with `rec.runnerSpeed`; the Node "SUSTAINED 1.25x speed is not funded" test.
- **Tests that bought Power/Speed:** Node "MAX never overspends", "Speed and Power upgrades change what the shot and chase read", "a migrated v2 profile keeps its baseline", "late game is reachable"; Studio Economy and Progression specs.
- **Other readers of the Power level:** the tutorial's last step (a Power/Speed purchase) and `SpitAudio` (sound picked by the Power level).
- **Rebirth tests:** rarity goals and the retained-income simulation.

## 4. Proposed (and approved) centralized config

**Module choice: extend `src/shared/Config.luau`, with a pure helper module `src/shared/TrainingMath.luau`.**
- `Config.luau` is already the single tuning file every server and client module requires.
- `tests/node/mirror.js` parses it, so the Node suite checks the same numbers the game runs, and drift between the game and the tests is caught.
- A separate config module would need its own mirror parsing, and would split tuning across two files.

TrainingMath holds only functions over those tables (row lookup, gains, purchase check, migration tier), shared by the server and the shop UI.

The schema as implemented (all 20 rows written out in `Config.luau`):

```lua
Config.WalkCap = { WalkMin = 20, WalkKnee = 60, WalkMax = 120 }
-- walk(v) = WalkMin if v <= WalkMin; v up to WalkKnee; else 60 + 60 * (1 - exp(-(v - 60) / 60))  (< 120, slope 1 at the knee)

Config.Training = {
	TrainTickSeconds = 1, TrainPollSeconds = 0.2, HitCooldownSeconds = 0.5, HitMaxHoldSeconds = 10,
	SuperPerfectBonus = 1.5, MaxSpeedLevel = 2400, MaxPower = 4410, TrainRange = 30, TrainRateCount = 12, TrainRateWindow = 2,
	PopupSeconds = 1, RunAnimation = 913376220, AnimationSpeed = 1.5, FxDistance = 80,
	BackGap = 4, SlabDepth = 24, TreadmillX = -14, PlatformX = 14, TreadmillLength = 12.8, PlatformLength = 16,
	PlatformYaw = 0, PlatformDeck = 0.6, HitboxHeight = 7,
	BeltTexture = "rbxassetid://4733841640", BeltSpeed = 2,
	Looks = { { Name = "Basic", Glow = ..., Emitters = {} }, { Name = "Frost", ... }, { Name = "Aura", ... }, { Name = "Blaze", ... } },
}
Config.Treadmill = { Source = "138368737963225", Tiers = { { Tier, CashCost, MinSpeedRequirement, SpeedGainPerTick, Look, Grade }, ... x20 } }
Config.SpitPlatform = { Source = "88287668295893", Tiers = { { Tier, CashCost, MinPowerRequirement, PowerGainPerHit, SuperWindow, Look, Grade }, ... x20 } }
Config.Progression.TrainingPerRebirth = 0.25 -- training x (1 + 0.25 n)
Config.Progression.RebirthZone = 12
Config.Progression.RebirthPaceSeconds = 120
Config.Data.Version = 8 -- treadmillTier, spitPlatformTier
```

Zone compression is untouched: `Config.World.AlleyLength` 1,200, `Config.Zones` local lengths 100/150/250 (1:1 up to 500 logical) then 90/80/80/70/70/70/70/70/100, `Config.Rarity` bounds up to 50,000 and beyond (to 100,000 logical by `Shot.MaxDistance`), `WorldData.localDistance` unchanged.

**WalkSpeed fairness:**
- v = runner(level) × compression. The cap factor k = walk(v) / v multiplies the runner AND the wall speed; the wall start stays put.
- Both arrival times divide by k, so physical spare = logical spare / k: same sign, the same winner, and only the seconds change.
- Risk labels use the physical spare (`LaunchMath.physicalSpare`).
- The anti-cheat budget already refills at the runner's WalkSpeed, so it follows the capped value. A client running too fast gains at most the one-stall bank (4 studs + one second at the capped speed).

**Power curve:** stats are trained, not bought, so a tier purchase never jumps a zone. The largest single hit is 20.4 × 1.35 × 1.5 ≈ 41 power at tier 20 (×1.25 per rebirth), far below any zone's power gap; the pacing simulation checks that no single gain crosses more than one zone.

### First five tiers

Treadmill (speed level per 1 s tick):

| Tier | CashCost | MinSpeedRequirement | SpeedGainPerTick | Look / Grade |
|---|---|---|---|---|
| 1 | $0 | 0 | 1.0 | 1 / 1 |
| 2 | $1,000 | 1 | 1.1 | 1 / 2 |
| 3 | $3,200 | 6 | 1.3 | 1 / 3 |
| 4 | $10,240 | 17 | 1.4 | 1 / 4 |
| 5 | $32,768 | 34 | 1.6 | 1 / 5 |

Spit platform (power per hit, times the charge multiplier; Super Perfect also ×1.5 and the window widened by SuperWindow):

| Tier | CashCost | MinPowerRequirement | PowerGainPerHit | SuperWindow | Look / Grade |
|---|---|---|---|---|---|
| 1 | $0 | 0 | 2.0 | 0 | 1 / 1 |
| 2 | $1,000 | 12 | 2.3 | 0.0015 | 1 / 2 |
| 3 | $3,200 | 21 | 2.6 | 0.003 | 1 / 3 |
| 4 | $10,240 | 41 | 2.9 | 0.0045 | 1 / 4 |
| 5 | $32,768 | 73 | 3.3 | 0.006 | 1 / 5 |

Model/FX reference: Look 1-4 = `Treadmill1..4` in `assets/training/138368737963225.rbxmx` (platform: one model, `Looks[n].Glow` trim); Grade scales the look's emitters (rate × Grade / 5) and the screen/trim brightness.

### Pacing (tests/node/run.js `runPacing`, Run 1)

**Player model:**
- Trains whichever stat the next zone needs, catches two creatures in each new zone, and buys a tier the moment it is affordable and allowed.
- Earns from the best eight creatures.
- Timings: a catch takes 30 s, a platform hit 2 s (Great and Perfect alternate), a treadmill tick 1 s, and switching activity 10 s.
- A zone counts as open when a Perfect shot (Super Perfect for Zone 12) lands 8% inside it and the logical spare is at least 1.5 s.

| Zone | Opens at | Power | Speed | Tiers (T/P) | Income $/s | Income × vs previous zone |
|---|---|---|---|---|---|---|
| 1 Grassland | 0 | 10 | 0 | 1/1 | 0 | |
| 2 Candy Valley | 2.5 min | 43 | 30 | 1/1 | 2 | |
| 3 Crystal Caves | 4.3 min | 76 | 30 | 1/1 | 12 | ×6.0 |
| 4 Lava Canyon | 6.2 min | 114 | 30 | 2/2 | 62 | ×5.2 |
| 5 Golden Kingdom | 8.7 min | 157 | 72 | 4/4 | 312 | ×5.0 |
| 6 Frozen Wasteland | 12.2 min | 313 | 126 | 6/5 | 1,560 | ×5.0 |
| 7 Cloud Kingdom | 15.7 min | 505 | 189 | 7/7 | 7,800 | ×5.0 |
| 8 Outer Space | 21.0 min | 884 | 342 | 9/9 | 39,000 | ×5.0 |
| 9 Celestial Realm | 27.8 min | 1,444 | 624 | 11/10 | 195,000 | ×5.0 |
| 10 Black Hole | 34.5 min | 2,131 | 954 | 12/12 | 975,000 | ×5.0 |
| 11 Dimensional Rift | 44.3 min | 3,358 | 1,635 | 14/13 | 4,875,000 | ×5.0 |
| 12 Infinity Realm | 51.5 min | 4,187 | 2,259 | 15/15 | 24,375,000 | ×5.0 |
| Rebirth available | 53.7 min | | | | | |

The cash goal is the larger of $500,000 × 6ⁿ and 120 seconds of potential income from the best creatures that fit on the pads. Cash already earned counts. There is no timer after the catch. The simulated first rebirth moves from 66.7 to 53.7 minutes, with no change to when Zone 12 opens.

With unlimited cash for tiers, 0.99 s Super Perfect holds, cooldowns and no travel, `retrainSeconds` estimates 12.3 minutes of training at zero rebirths, 6.2 at four and 4.1 at eight. These estimates use the same distance and spare time targets as Run 1. They exclude the catch itself.

**Scaling, with units:**
- Cost is **×3.2 per tier**; 1.27 tiers are bought per zone on average, so about ×4.4 per zone.
- The training gain is **×1.13 per tier**.
- Creature income is **×5 per zone**; this is `Config.Income`, unchanged and not part of this task. Measured per tier purchase across Run 1, income grows by a geometric mean of **×2.8 per tier** ($37/s at T2 to $24.4M/s at T15).

The brief's target of income ×1.6–2.0 can therefore not hold per tier while zone income stays ×5. Per zone, cost (×4.4) stays just under income (×5), and the time per zone still grows because training needs (roughly ×1.6–2 per zone in power and speed) outgrow the ×1.13 gain per tier.

**This deviation was approved before Phase 2.** The original report's decision 5 recommended accepting it, because income ×1.6–2.0 per tier would push Run 1 past 60 minutes. agent_reco answered through Pam at 23:28:56Z: "Pacing accepted: cost x3.2 per tier, income about x2.5 per tier / x5 per zone, a ~57 min Run 1." See `docs/ask-47-phase1/GATE-EVIDENCE.md`.

The per-tier figure measured here (×2.8) is higher than the Phase 1 estimate (×2.5) only because the final rows buy fewer tiers per zone (1.27 against 1.8). `Config.Income` is the same ×5 per zone, and Run 1 opens Zone 12 at 51.5 min.

## 5. Decisions approved by agent_reco

1. **Old Power/Speed shops: retire or keep?** Recommended and approved: retire them. Stats come only from training; the lobby shop counters sell treadmill and platform tiers; old levels stay readable in saves.
2. **Rebirth reset scope.** Recommended and approved: reset cash, Power, Speed, both tiers and non-exclusive creatures. Keep the Index, base level and pads, Luck, Offline, Storage, Mutation, Assist, Income, cosmetics and chests. Advanced prestige keeps its old contract: creatures stay.
3. **Rebirth multiplier.** Recommended and approved: 1 + 0.25n on income (existing) and on training (new).
4. **Migration of existing saves.** Approved: keep the stats and grant the highest tiers they already meet. The alternative is tier 1 for everyone.
5. **Rebirth pacing floor.** Set `RebirthPaceSeconds` to 120 on PR #15. The panel reads the duration from Config.
6. **Slow-runner floor.** Keep `WalkMin` at 20.
7. **Platform looks.** Keep one model with four glow-trim colours.
