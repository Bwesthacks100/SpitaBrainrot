# ASK-47 / PR #16 · Phase 1 report: audit and proposed config (read-only)

For agent_reco, sent through Pam. Nothing in the repo, the assets or any place file was changed. Both assets were inserted only into a throwaway baseplate Studio (`instance:0k4-3lt`, PlaceId 0), under ServerStorage, where no script runs. The user's own Studio was not touched. Repo base: origin/main `bda25ee`, the PR #14 merge.

Screenshot of both assets in the isolated copy: `/home/bbs/.agent-office/notes/ASK-47/asset-audit-view.jpg`

---

## 1. Treadmill System (asset 138368737963225, by @SleeplessDev, verified creator)

Facts: a paid Creator Store item ($2.99, Gameplay > Mechanics), revision 1, created 2026-08-28. `InsertService:LoadAsset` worked, so the signed-in account owns it. It contains 262 instances: 105 Parts and no MeshParts (about 1,048 triangles), 4 treadmill models, 6 ParticleEmitters, 4 Beams, 5 BillboardGuis, 1 ScreenGui and 4 scripts. The Studio insert tool's sanitizer removed all 4 scripts from its copy. I read their source from a second copy loaded with InsertService, with every script disabled, in ServerStorage.

Layout: one folder, "Treadmill System", holding `INFO` (a 10x10 sign with 2 Decals 74331795791568, a SurfaceLight and the READ ME script) and `Setup`. Setup holds Models named after services, and the buyer is meant to drag their contents into those services:

| Setup model | Contents |
|---|---|
| Workspace | Folder `Treadmills` with Models `1`-`4`. Each has Build (frame parts), Screen (console, Neon screen), `Conveyor` (11x0.5x5.5, collidable, with a Beam that scrolls texture 4733841640 at TextureSpeed 2, or 4 on treadmill 4), `Hitbox` (11.5x3.5x5.5, invisible, CanCollide off) and `Billboard` (BillboardGui "Title": icon, "+N SPEED" and "Requirement: N", MaxDistance 75). Bounding box 12.8 x 7.85 x 8 each, spaced 14 studs apart. Also a Part `Title` with a "TREADMILL SYSTEM" BillboardGui. |
| StarterPlayerScripts | LocalScript `Client` (164 lines) |
| StarterGui | ScreenGui `TreadmillUI` (ResetOnSpawn false, DisplayOrder 0). Frame `Currency` holds TextLabel `Title` ("SPEED: 99") and a child label `Color` (gradient and stroke, GothamSSm). Frame `PopupArea` covers the full screen. |
| ReplicatedStorage | Folder `Remotes`: RemoteEvent `SpeedAdded`, RemoteFunctions `GetData` and `TreadmillAction`. Folder `Elements`: ImageLabel `Popup` with Title and Color labels. Folder `Modules`: ModuleScript `TreadmillConfig` (29 lines). |
| ServerScriptService | Script `Main` (194 lines) |

Tier looks: treadmills 1-3 look the same (blue screen, light frame) apart from their icons (108310445322478, 135849159338121, 133797891495371). Treadmill 2 adds a cyan sparkle emitter (16664715772). Treadmill 3 adds two glow emitters (1851669703, 1075864321). Treadmill 4 is the "gold" tier, with 44 parts, a gold flame and sparks (10598374841, 9986395843, 1075864321) and a faster belt. That makes 4 distinct looks, not 20.

### Scripts

| Script | Class / RunContext | What it does |
|---|---|---|
| `INFO.READ ME!` | Script, Legacy, Enabled | Only a comment block: setup steps ("make sure Data Stores are ENABLED"), the author's profile, a YouTube channel and a Discord invite (discord.gg/QSp5dH7kqc). No code. |
| `TreadmillConfig` | ModuleScript | `Cooldown = 1` s per gain tick, `PopupTime = 1`, `RunningAnimation = 913376220` (Roblox's default R15 run animation), and `Treadmills[1..4] = {Requirement = 0/20/50/100, Speed = 1/3/12/30}`. |
| `Main` | Script, Legacy, Enabled | `DataStoreService:GetDataStore("PlayerData4")`. It loads with `GetAsync(player.UserId)` (the key is the raw UserId) and saves with `SetAsync` on PlayerRemoving and BindToClose (in Studio, BindToClose only waits 2 s). There is no session lock, no retry and no versioning, and it **kicks the player** ("Data error") if GetAsync fails. On every CharacterAdded and every gain tick it sets `Humanoid.WalkSpeed = 16 + data.Speed`, which is **unbounded**. `TreadmillAction` (RemoteFunction) receives `(action:boolean, treadmillName)` from the client and checks the requirement, but at entry it does not check that the player is inside the hitbox (only the 1 s loop checks that, then drops them). `GetData` (RemoteFunction) returns the player's whole data table. Neither remote has a rate limit. It ends in a top-level `while true do task.wait(1)` loop that adds `Speed` and fires `SpeedAdded(total, added)`. It writes billboard texts at start. It needs `workspace.Treadmills` and `ReplicatedStorage.Modules/Remotes`, or it errors. |
| `Client` | LocalScript, Legacy | Polls the HumanoidRootPart against each Hitbox every 0.2 s. On entering it invokes `TreadmillAction(true, name)`. If the server agrees, it disables the character's `Animate` script, stops every track and plays animation 913376220 at 1.5x speed. On leaving it invokes `(false)`, stops the track and re-enables Animate. On `SpeedAdded` it updates "Speed: N" and tweens a "+N" popup to a random spot in PopupArea (Back easing, 0.2 s in, 0.25 s out after PopupTime). At start it calls `GetData:InvokeServer`. |

### Red-flag checklist

| Check | Result |
|---|---|
| Backdoors, obfuscation, `loadstring`, `require(<assetId>)`, `getfenv`/`setfenv` | **None.** All the source is readable, with no encoded strings. |
| HttpService | None |
| MarketplaceService prompts | None |
| leaderstats | None (ours has none either) |
| DataStore | `PlayerData4`, key `<UserId>`, GetAsync/SetAsync. Ours: `SpitBrainrotProfiles` (`_Dev` in Studio), key `player_<UserId>`, UpdateAsync with a session lock; also the OrderedDataStores `SpitBrainrotBoards[_Dev]_<id>`. **The keys don't collide, but it would be a second, unlocked save** of a Speed stat that we already store. |
| GUI name collisions | `TreadmillUI` vs our `SpitUi`, `SpitHud`, `ChaseHud`: no collision. |
| Remote/folder collisions | **Yes.** The pack uses `ReplicatedStorage.Remotes`, the same folder name as ours (`src/shared/Remotes.luau`), so two folders named "Remotes" would break `FindFirstChild`/`WaitForChild`. The `Modules`, `Elements`, `workspace.Treadmills` and `workspace.Title` names are generic. |
| Runs on insert? | Not in Edit mode. If the whole folder were dropped into Workspace and Play pressed, `Main` (a Legacy Script, which does run in Workspace) would error on line 5 (`ReplicatedStorage.Modules` missing) before it did anything. Placed as the READ ME says, it runs fully: the WalkSpeed writes, the DataStore and the kick. |
| WalkSpeed | **Conflicts** with ChaseService: `freeze()` saves and restores WalkSpeed, `unfreeze(rec.runnerSpeed)` sets the chase speed, and the anti-cheat budget assumes the server-set WalkSpeed. The pack would leave the lobby speed unbounded and would be restored after every run. |

**Verdict: not installable as is.** We keep the geometry (Build, Screen, Conveyor, Hitbox), the look ideas (scrolling belt beam, per-tier emitters, "+N" popup, Speed HUD, run animation 913376220) and the 4 tier looks. We rewrite the logic in our own modules: server-polled presence, no client remote for entering, our DataStore only, no WalkSpeed writes outside the chase. `tools/rbxm_to_rbxmx.py` already drops scripts, emitters, beams, BillboardGuis, remotes and lights, so the export holds only geometry and decals. The FX are rebuilt from Config, as with ZoneFire and StationChests.

## 2. Spit platform (asset 88287668295893)

Facts: `spit_platform_basic`, owner user **VitalSpacefun**, created 2026-12-23 23:07 UTC (today), **private** (not public domain, not for sale). The Creator Store API returns 404 because it isn't a store listing. LoadAsset worked, so the signed-in account can use it. I assume it is agent_reco's own upload; please confirm (decision 1).

| Item | Value |
|---|---|
| Instances | 9: seven nested Models (Model > Model > Model > `spit_platform_basic` > Model > Model > `MeshGen2` > `body`) and one MeshPart `body_geom` |
| Scripts, remotes, DataStore, GUI | **None** (the sanitizer removed 0 scripts; the LoadAsset copy has none either) |
| Part | MeshPart, mesh 130582367320699, texture 119498279830581, 1.83 x 1.54 x 6 studs (MeshSize equals Size, so `Model:ScaleTo` is safe), Plastic, **Anchored = false** (it would fall if placed as is), CanCollide/CanQuery/CanTouch on |
| Attributes | `RBX_AI_GENERATED = true`, `RBX_AI_GENERATION_TYPE = GenerateMesh`: Roblox's AI mesh generator made it |

Look (see the screenshot): a small launch lane. Dark frame with cyan and yellow trim, two padded grab bars and a little dashboard at the near end, a blue runway with coloured distance stripes, and a red, yellow and blue **bullseye target** at the far end, on a white base with a black splash decal. It is only 6 studs long, so it needs scaling of about x3 to x4 (about 18-24 studs long, 5.5-7 wide) to match a treadmill (11 x 5.5) and the 6-stud pad radius.

As a station: the player stands at the grab-bar end and charges a spit at the bullseye with our charge meter. The server grades each release with the same server-clock meter that ShotLogic uses (Weak x0.70 to SuperPerfect x1.35), and each hit adds `PowerGainPerHit x charge multiplier` to Spit Power. The texture is baked, so tier looks come from separate accent parts (a Neon rim and plinth) plus Config FX, not from recolouring the mesh. Export with `tools/rbxm_to_rbxmx.py`, which flattens the nesting, anchors the part and turns collision off; the server then adds an invisible collider and hitbox.

## 3. Our current systems: where speed, power and costs live

| What | Where | Notes |
|---|---|---|
| Distance | `LaunchMath.distance`: `40*(P/10)^1.15*charge`; `Config.Balance` | Charge tiers in `Config.Tiers` (Weak 0.70 to SuperPerfect 1.35, meter thresholds 0/0.55/0.78/0.90/0.96) |
| Wall / runner / lead / spare | `LaunchMath.wallSpeed` = 12+0.08D; `runnerSpeed` = 20+2·level; `lead` = max(25, 0.12D); `spareSeconds` | All in logical studs |
| Power stat | `EconomyMath.powerFor(l)` = 10 + 2l + 0.1l² (`Config.Upgrades.Power` Step 2, MaxLevel 200; `Config.Economy.PowerCurve 0.1`), giving 10-4,410 | `EconomyLogic.buyUpgrade` adds the level delta to `profile.power` |
| Speed level | `EconomyMath.speedFor(l)` = l + 0.1l² (`Upgrades.Speed` Step 1, MaxLevel 150; `SpeedCurve 0.1`), giving 0-2,400 | Same delta rule |
| Costs | `EconomyMath.upgradeCost` = floor(Base·Growth^level): Power 50·1.1^l, Speed 50·1.12^l (plus Luck, Offline, Storage, Base, Mutation, Assist, Income) | `EconomyMath.plan` does bulk 1/5/10/25/MAX |
| Paid multipliers | `StoreLogic.power`/`speed`: `double_power`, `double_speed`, `speed_hour` (all `Enabled = false`) | Multiply the stat at use sites (ShotService, ChaseService, ProfileSync) |
| Chase WalkSpeed | `ChaseService.onLaunch`: `scale = min(1, landing/logical)`; `runnerSpeed = runnerSpeed(level)·scale`, `wallSpeed·scale`, `wallStart·scale`, `wallTime = start/speed`. `enterPhase("Escape")` does `unfreeze(rec, rec.runnerSpeed)`. `freeze` saves walk and jump values; `unfreeze()` restores them or falls back to `Config.Chase.DefaultWalkSpeed = 16` | Lobby WalkSpeed is never set by us (Roblox default 16) |
| Anti-cheat | `ChaseMath.acceptStep(w, x, y, z, t, speed)` with `speed = rec.runnerSpeed`: the budget refills at WalkSpeed·`SpeedTolerance 1.0`, the bank is capped at `ProgressSlack 4 + speed·MaxStallSeconds 1.0`, plus a region check. It is seeded with `bucket = bankCap(rec.runnerSpeed)` (a Node test greps for that exact line) | The finish is decided from the server's own crossing time against `wallTime`, with ties going to the runner (`TieEpsilon`) |
| Save | `DataService`: store `SpitBrainrotProfiles` + `_Dev` in Studio or PlaceId 0, key `player_<UserId>`, UpdateAsync with a session lock and stamp, `Config.Data.Version = 7` with ordered migrations 1 to 7, a fill-missing pass in `migrate`, autosave every 60 s | Fields: `money, power, speedLevel, upgrades{}, baseLevel, inventory, placements, padCash, progression{rebirths, ...}, ...` |
| Other DataStores | `SocialService` OrderedDataStores `SpitBrainrotBoards[_Dev]_<id>`; MessagingService topic | No leaderstats anywhere |
| Upgrade UI | `ShopClient` Power/Speed panel (+1/+5/+10/+25/MAX) opened by `ShopOpen` from the two shop buildings (`Config.ShopModels`, workers); the other upgrades are in the base menu | Speed shop building 9405571711 has a "don't re-upload" request (local testing only) |
| Rebirth (already exists) | `ProgressionLogic.rebirth`: needs `500,000·6^n` cash **and** a creature of `RebirthRarityGoals[n+1]` (Epic, Legendary, ...). Resets money, padCash, offline pending, `upgrades.Power/Speed`, power and speed. Keeps creatures and pads, the index, cosmetics, passes, base and the other upgrades. Grants income ×(1+0.25n), +1 Luck level per rebirth, and shards | Preview and confirm UI exists (`ProgressionClient`, 60 s confirm window) |

What the tests rely on (they must be updated in step with any change):
- Node `tests/node/run.js` (565 tests) and `mirror.js`. These cover balance.md examples (runner 2 s at D=40, spare at D=250), `compressRun` (`scale = min(1, landing/logical)`, with a regex on ChaseService for `math.min(1, shot.landing / shot.logical)` and `* scale`), acceptStep and bankCap with speed 20, `powerFor`/`speedFor`/KINDS mirrors, the rebirth reset field list and the "simulated retained income" rebirth simulation.
- Studio `Chase.spec` (wall cross time 8.75 at D=250, acceptStep).
- `Economy.spec`: `buyUpgrade("Power"/"Speed")`, "max Power reaches Transcendent distances" (>4000 / >2000) and the migrated-baseline snapshot.
- `Progression.spec`: the rebirth resets Power and Speed.
- `StationChests.spec` (1157 checks): the chests are left alone.

## 4. Proposed centralized config

**Choice: extend `src/shared/Config.luau`.** Reasons: `docs/ARCHITECTURE.md` and the file header say "all tuning lives here, one `Key = value,` per line". `tests/node/mirror.js` parses this file to detect drift, and reviewers enforce it (the lesson from the review). A second module would need its own parser in mirror.js and would split the single source of truth. The zone compression table stays exactly where it is: `Config.Rarity` (logical bounds) plus `Config.Zones` (Local studs: 100/150/250/90/80/80/70/70/70/70/70/100, totalling 1,200) plus `WorldData.localDistance`. Nothing new duplicates it; new code references it.

### 4a. Zone compression (unchanged, restated)

| Zone | Theme | Logical range | Real studs | Real start to end |
|---|---|---|---|---|
| 1 | Grassland | 0-100 | 100 (1:1) | 0-100 |
| 2 | Candy Valley | 100-250 | 150 (1:1) | 100-250 |
| 3 | Crystal Caves | 250-500 | 250 (1:1) | 250-500 |
| 4 | Lava Canyon | 500-1,000 | 90 | 500-590 |
| 5 | Golden Kingdom | 1,000-2,000 | 80 | 590-670 |
| 6 | Frozen Wasteland | 2,000-4,000 | 80 | 670-750 |
| 7 | Cloud Kingdom | 4,000-7,500 | 70 | 750-820 |
| 8 | Outer Space | 7,500-12,500 | 70 | 820-890 |
| 9 | Celestial Realm | 12,500-20,000 | 70 | 890-960 |
| 10 | Black Hole | 20,000-35,000 | 70 | 960-1,030 |
| 11 | Dimensional Rift | 35,000-50,000 | 70 | 1,030-1,100 |
| 12 | Infinity Realm | 50,000-∞ (Shot.MaxDistance 100,000) | 100 (asymptotic: 100,000 maps to 1,150) | 1,100-1,200 |

### 4b. Physical WalkSpeed soft cap, and why the chase stays fair

Today the physical runner speed is `runnerSpeed(level) × scale`. Inside zones 1-3 the scale is 1, so a speed-level-1,000 player who spits into zone 3 would run at **2,020 studs/s**. That becomes common once Speed and Power are decoupled, because players can train Speed far ahead of Power. In compressed zones a slow runner can also crawl at about 4.7 studs/s (level 0 in zone 6).

Proposal: `raw = runnerSpeed(level) × scale`, `phys = WalkCurve(raw)`, `k = phys / raw`, and then
- runner WalkSpeed = `phys` (always 20-120)
- wall speed = `wallSpeed(logical) × scale × k`
- wall start = `wallStart(logical) × scale` (position unchanged)
- `wallTime = start / speed` (now multiplied by 1/k)

WalkCurve: the identity up to `Knee` (60), then `Max − (Max − Knee)·e^{−(raw − Knee)/(Max − Knee)}`. That is C¹-smooth, approaches 120 and never exceeds it. Below 20 it is clamped up to 20. Examples: raw 80 gives 77, 100 gives 89, 200 gives 114, 400 gives 119.8.

**Fairness (exact):** runner time = `landing/(V·scale·k)` = `(logical/V)/k`, and wall time = `(wallStart·scale)/(W·scale·k)` = `((logical+lead)/W)/k`. Both are divided by the same k, so **physical spare = logical spare / k, the sign is preserved, and every success or capture decision is identical to today's logical maths**. The logical Speed Level (0-2,400) still drives the outcome, the zone gates, the HUD level and the prediction. Only the clock dilates: a capped run is longer in seconds (at most about 1,150/120 ≈ 9.6 s over the whole hallway), and a floored run is shorter. On the expected path (power and speed trained together) phys stays at about 20-80, so the cap only bites when Speed runs far ahead of Power. Risk labels: I recommend computing them on the physical spare (`spare/k`) so "comfortable/close/dangerous" matches what the player feels (decision 6). `ChaseMath.suggestion` stays logical.

**Anti-cheat adapts automatically:** `acceptStep` already receives `rec.runnerSpeed`, which becomes the capped `phys`, so the budget refills at most at 120 studs/s and `bankCap` is at most 4 + 120·1 = 124 studs (today it can reach 4 + 4,820). `TieEpsilon` uses the dilated wall speed, which stays consistent. The Node regex on `math.min(1, shot.landing / shot.logical)` stays; the mirror gains `walkCurve` and `compressRun` returns k.

### 4c. Spit power curve and pacing

The stat range is unchanged: Power 10-4,410 and Speed 0-2,400. The difference is **how** they rise. Gates come from LaunchMath (Great charge, entering 2% inside the zone, spare ≥ 0):

| Zone | Power to enter (Great) | Speed level to survive |
|---|---|---|
| 2 | 23 | 0 |
| 3 | 50 | 5 |
| 4 | 91 | 14 |
| 5 | 167 | 32 |
| 6 | 305 | 69 |
| 7 | 558 | 142 |
| 8 | 964 | 269 |
| 9 | 1,503 | 451 |
| 10 | 2,262 | 724 |
| 11 | 3,679 | 1,271 |
| 12 | **4,281 at Perfect** (Great would need 4,931, more than the 4,410 maximum) | 1,817 |

So Zone 12 is skill-gated: max power plus a Perfect or better. Max power at SuperPerfect reaches 59,361 logical, which needs speed level 2,113 or more (inside 2,400).

**No leapfrogging:** cash buys **tiers, which raise the gain rate, never the stat**. The stat only rises per tick (treadmill, 1 s) or per hit (platform, about 1.6 s), by at most 10.2 speed or 15.3 × 1.35 = 20.7 power per event. The narrowest power band in the run is zone 2 (23 to 50 = 27 power, against 1.5-2.6 per hit), and late bands are 500-1,400 power wide. A single event can never cross a zone.

**Cost and income scaling, and the unit:** tier cost grows **×3.2 per tier** (in the 2.8-3.5 range). Income is fixed by `Config.Income` at ×5 per zone. With 20 tiers spread over 11 zone steps (about 1.8 tiers per zone), that is **about ×2.4-2.6 income per tier**, or ×5-6 realised per zone, which is not 1.6-2.0. Getting 1.6-2.0x income per tier would need either a flatter `Config.Income` (about ×3 per zone) or about 3 tiers per zone. With ×3.2 costs, either change would push Run 1 well past 60 minutes, because wait time compounds by cost/income per step: about ×1.75 per step would make the last zones take more than 20 minutes each. The proposal instead keeps the effective cost-to-income ratio at about ×1.2-1.3 per zone, which gives the 45-60 minute run. This is decision 5.

**Pacing simulation** (scratch script, not committed). The greedy player: buys the next tier as soon as it is affordable and the minimum is met; trains whichever stat is relatively further from its next gate; after each new zone, does runs to fill pads with the new creatures (12 + 1.5·zone s per run), then a run every 60 s; 8 pads; no other upgrades. Treadmill tick 1 s, platform hit every 1.6 s at Great.

| Zone unlocked | Minute | Step (min) | Treadmill tier | Platform tier | Income/s at unlock |
|---|---|---|---|---|---|
| 2 Candy Valley | 0.7 | 0.7 | 1 | 1 | 2 |
| 3 Crystal Caves | 1.8 | 1.1 | 1 | 1 | 12 |
| **4 Lava Canyon (zones 1-3 done)** | **3.4** | 1.6 | 3 | 2 | 87 |
| 5 Golden Kingdom | 6.0 | 2.6 | 5 | 4 | 700 |
| 6 Frozen Wasteland | 9.6 | 3.6 | 7 | 6 | 4,000 |
| 7 Cloud Kingdom | 14.6 | 5.0 | 8 | 8 | 22,500 |
| 8 Outer Space | 21.0 | 6.4 | 10 | 10 | 125,000 |
| 9 Celestial Realm | 28.4 | 7.4 | 12 | 11 | 625,000 |
| 10 Black Hole | 36.7 | 8.3 | 13 | 13 | 3.1 M |
| 11 Dimensional Rift | 49.5 | 12.8 | 15 | 15 | 15.6 M |
| **12 Infinity Realm (Rebirth unlocks)** | **56.8** | 7.3 | 16 | 16 | 78 M |

Sensitivity: a run every 30 s gives Zone 12 at 63 min; every 90 s gives 50 min. Zone 4 lands between 3.1 and 3.6 min in all cases. Tiers 17-20 are for the push from 4,281/1,817 to the 4,410/2,400 maxima and for later runs. The simulation ignores failed chases and other purchases, so a real Run 1 is probably 10-20% longer. agent_reco's play-test should confirm it.

### 4d-4f. Proposed Luau (additions to `src/shared/Config.luau`)

```lua
-- Physical chase WalkSpeed (ASK-47). The logical Speed Level decides every run; this curve only sets
-- the real WalkSpeed. raw = LaunchMath.runnerSpeed(level) * compression scale; WalkSpeed = walkCurve(raw),
-- k = WalkSpeed / raw scales the wall speed too, so spare seconds become spare / k (same sign).
Config.WalkCap = {
	Min = 20, -- studs/s floor (slow runners in compressed zones no longer crawl)
	Knee = 60, -- identity below this
	Max = 120, -- asymptote: about a 10 s run over the whole 1,200-stud hallway
	LobbyWalkSpeed = 16, -- outside the chase the Speed Level never changes WalkSpeed
}

-- Training stations (3-lane economy): Cash buys tiers, the Treadmill raises the Speed Level, the
-- Spit Platform raises Spit Power. A tier raises the gain rate only; stats rise per tick or hit.
Config.Training = {
	SpeedMax = 2400, -- Speed Level cap (EconomyMath.speedFor(150) today)
	PowerMax = 4410, -- Spit Power cap (EconomyMath.powerFor(200) today)
	TickSeconds = 1, -- treadmill gain interval (server-polled presence, no client claim)
	PresenceInterval = 0.25, -- server hitbox poll
	HitCooldown = 1.2, -- seconds between platform hits (the meter time adds to it)
	RateLimitCount = 8,
	RateLimitWindow = 2,
	StationRange = 14, -- studs from a station's hitbox centre for a buy or hit to count
	RebirthGainPerRebirth = 0.25, -- permanent training multiplier: 1 + this * rebirths
	PopupSeconds = 1, -- "+N" popup life (pack value); reduced motion: no tween, fade only
}

-- Treadmill track (visuals: the Treadmill System pack's 4 looks x 5 FX grades; FX from Config, by graphics level).
Config.Treadmill = {
	Model = "assets/training/138368737963225.rbxmx", -- geometry only (rbxm_to_rbxmx.py drops the pack's scripts)
	RunAnimation = 913376220, -- Roblox's R15 run animation, played locally while on the belt
	Tiers = {
		{ Tier = 1, CashCost = 0, MinSpeedRequirement = 0, SpeedGainPerTick = 1.0, Look = "Basic", Grade = 1 },
		{ Tier = 2, CashCost = 1000, MinSpeedRequirement = 0, SpeedGainPerTick = 1.1, Look = "Basic", Grade = 2 },
		{ Tier = 3, CashCost = 3200, MinSpeedRequirement = 0, SpeedGainPerTick = 1.3, Look = "Basic", Grade = 3 },
		{ Tier = 4, CashCost = 10000, MinSpeedRequirement = 0, SpeedGainPerTick = 1.4, Look = "Basic", Grade = 4 },
		{ Tier = 5, CashCost = 33000, MinSpeedRequirement = 5, SpeedGainPerTick = 1.6, Look = "Basic", Grade = 5 },
		-- 6-20 follow: CashCost = 1000 * 3.2^(t-2) (2 significant figures), SpeedGainPerTick = 1.13^(t-1),
		-- MinSpeedRequirement = the speed gate of the zone before the tier's zone (full table in the report)
	},
	Looks = { -- pack treadmill model per look; Grade 1-5 scales emitter rate/size and the belt speed
		Basic = { Source = "1", BeltSpeed = 2 },
		Swift = { Source = "2", BeltSpeed = 2.5 },
		Blaze = { Source = "3", BeltSpeed = 3 },
		Golden = { Source = "4", BeltSpeed = 4 },
	},
}

-- Spit Platform track (asset 88287668295893, scaled x3.5; accents and FX per Look/Grade from Config).
Config.SpitPlatform = {
	Model = "assets/training/88287668295893.rbxmx",
	Scale = 3.5,
	Tiers = {
		{ Tier = 1, CashCost = 0, MinPowerRequirement = 10, PowerGainPerHit = 1.5, SuperPerfectBonus = 0.000, Look = "Basic", Grade = 1 },
		{ Tier = 2, CashCost = 1000, MinPowerRequirement = 10, PowerGainPerHit = 1.7, SuperPerfectBonus = 0.002, Look = "Basic", Grade = 2 },
		{ Tier = 3, CashCost = 3200, MinPowerRequirement = 22, PowerGainPerHit = 1.9, SuperPerfectBonus = 0.004, Look = "Basic", Grade = 3 },
		{ Tier = 4, CashCost = 10000, MinPowerRequirement = 22, PowerGainPerHit = 2.2, SuperPerfectBonus = 0.006, Look = "Basic", Grade = 4 },
		{ Tier = 5, CashCost = 33000, MinPowerRequirement = 50, PowerGainPerHit = 2.4, SuperPerfectBonus = 0.008, Look = "Basic", Grade = 5 },
		-- 6-20: same cost curve, PowerGainPerHit = 1.5 * 1.13^(t-1), SuperPerfectBonus = 0.002 * (t-1)
		-- (lowers the SuperPerfect meter threshold 0.96 on the platform only; never below Perfect's 0.90)
	},
	-- A hit gives PowerGainPerHit * the charge multiplier (Weak 0.70 .. SuperPerfect 1.35), graded on the server clock.
}

-- Rebirth gate (replaces RebirthRarityGoals; the cash goal and its growth stay in Config.Progression).
Config.Progression.RebirthZone = 12 -- the player must have caught a creature in this zone (Infinity Realm)
```

Notes:
- **Full tier table:** costs, then minimum speed and minimum power for tiers 6-20:
  - Costs: 100k, 340k, 1.1M, 3.4M, 11M, 35M, 110M, 360M, 1.2B, 3.7B, 12B, 38B, 120B, 390B, 1.2T.
  - MinSpeed: 14, 14, 32, 32, 69, 142, 142, 269, 269, 451, 724, 724, 1,271, 1,271, 1,271.
  - MinPower: 91, 91, 167, 167, 305, 557, 557, 963, 963, 1,502, 2,261, 2,261, 3,679, 3,679, 3,679.
  - In Phase 2 these are written out as literal rows (one per line, as `Config.Rarity` is), and a Node test checks that they increase monotonically and reruns the pacing simulation.
- **Persisted:** `profile.treadmillTier` and `profile.spitPlatformTier`. Defaults to 1, and Data `Version` goes from 7 to 8 with migration 7.
- **The 20 visual tiers:** 4 pack looks × 5 grades (emitter rate and size, glow, belt speed). Everything is scaled by the graphics level, and with reduced motion there are no particles and no belt scroll.

### 4g. Rebirth (Zone 12)

- **Gate:** a creature caught in Zone 12 (Infinity Realm). It replaces the `RebirthRarityGoals` list and keeps the existing cash goal `RebirthMoneyBase·6^n`. In Run 1 the cash goal is trivial (about 1.6B in hand against a 500k goal), so Zone 12 is the real gate. In later rebirths the cash goal makes each run slightly longer than the last, as the skill's pacing guidance suggests, instead of shorter.
- **Resets:** Cash, Spit Power (back to 10), Speed Level (back to 0), pad cash and offline pending, as today.
- **Keeps:** the index, cosmetics and spit styles, passes, the station chests, shards, perks and titles, as today.
- **Multiplier formula:** `M(n) = 1 + 0.25·n`, applied to income (as today, `IncomePerRebirth`) **and** to training gains (new `RebirthGainPerRebirth`). Prestige stays multiplicative on income as now.
- **Open decisions for agent_reco:**
  - Do Treadmill and Platform tiers reset? I recommend **resetting to 1**: they are the Cash sink of a run and the multiplier makes the re-climb faster.
  - Do creatures and pads stay? Recommend **yes**, as today; they carry the income multiplier's meaning.
  - Does base level stay? Recommend yes.
  - Do Luck, Offline, Storage, Mutation, Assist and Income stay? Recommend yes, as today. If they stayed too, Run 2 income would be high, so if Run 2 proves too short, the fix is raising RebirthMoneyGrowth.

### 4h. 3-lane economy versus the current Power and Speed shops

Recommendation: **replace direct stat purchases.** Remove `Power` and `Speed` from `EconomyMath.kinds()`, so `buyUpgrade` refuses them. The two shop buildings and `ShopClient`'s panel become the **Spit Platform tier shop** and the **Treadmill tier shop**, and the base stations get the same "Upgrade to tier N for $X" prompt.

`Config.Upgrades.Power/Speed`, `PowerCurve` and `SpeedCurve` stay only for migration and reading old saves. They are no longer used for costs.

Existing saves keep their current `power` and `speedLevel`. They get the highest tier whose `Min*Requirement` they already meet, free, since they already paid for those stats (decision 8). The tests that buy Power/Speed (Economy.spec, the Progression reset list, mirror KINDS and the run.js rebirth simulation) change with this.

The alternative is keeping both: shop purchases and station training at once. That gives two stat sources, makes the pacing impossible to hold and lets cash leapfrog zones, so I advise against it.

---

## 5. Risk table

| # | Risk | Severity | Mitigation |
|---|---|---|---|
| R1 | The pack's `Main` writes `WalkSpeed = 16 + Speed` (unbounded) | High | Don't install. Our server is the only writer of WalkSpeed: the chase uses the soft cap, the lobby stays 16. |
| R2 | The pack's second DataStore (`PlayerData4`, SetAsync, no lock) and its kick on failure | High | Removed. Tiers go into our profile (v8 migration). No pack save code is kept. |
| R3 | `ReplicatedStorage.Remotes` folder name clash | High | The pack's remotes are not used. New messages go through our `Remotes.NAMES` (for example `TrainingRequest`/`TrainingSync`). |
| R4 | Client-claimed treadmill entry (RemoteFunction, no rate limit, no hitbox check on entry) | Medium | Presence is polled on the server from the HumanoidRootPart against the player's own station hitbox. Buy and hit requests carry only ids, with a rate limit and range check. |
| R5 | Decoupled Speed far ahead of Power gives 2,000+ studs/s physically today | High | WalkCap soft cap with k-dilation. Decisions are unchanged and the anti-cheat budget is at most 120 studs/s. |
| R6 | Paid `double_power` / `double_speed` (disabled) would leapfrog zones under the new pacing | Medium | They stay disabled. If ever enabled, they should multiply training gains, not the stat (decision 9). |
| R7 | The treadmill pack is a paid item, owned by the signed-in account; its icon and particle images belong to SleeplessDev | Low/Med | Use under the Creator Store licence inside the experience. Don't re-upload. Check the rights before publishing. |
| R8 | The spit platform is a private AI mesh by VitalSpacefun; its rights are unconfirmed | Low | agent_reco confirms it is their own account (decision 1). |
| R9 | The platform mesh is Anchored = false and only 6 studs | Low | The converter forces anchoring. Scale x3.5 with `Model:ScaleTo` (MeshSize equals Size). |
| R10 | The test suites (Economy.spec, Progression.spec, mirror.js, run.js rebirth simulation, Chase.spec regexes) assume shop Power and Speed | Medium | They are updated in the same commits. The balance.md examples (D=40 and D=250 at scale 1, raw below the knee) still hold exactly. |
| R11 | Where the stations go: bases are 66 wide and grow by rows; Spawn<slot> and the 4 chests are fixed (PR #14) | Medium | Place them in code outside the chest and spawn footprint, with a spec proving there is no overlap with the chests, pads or spawn (decision 3). The chests are untouched. |
| R12 | The pacing numbers come from a model | Medium | A Node simulation test locks them. agent_reco's play-test checklist covers it in Phase 3. |

## 6. Open decisions for agent_reco (each with my recommendation)

1. **Spit platform ownership:** is VitalSpacefun your account, or is the asset otherwise yours to use? Rec: confirm before Phase 2 imports it.
2. **Treadmill pack use:** keep only the geometry, decals and FX ideas, and rewrite all logic? Rec: **yes**; no pack script ships.
3. **Station placement:** one Treadmill and one Spit Platform per base (camp), in code, outside the chest and spawn footprint; or a shared row in the lobby near the old shops. Rec: **per base**, so there is no queueing, a player's tier looks belong to them, and cleanup is easy when they leave.
4. **Replace the Power and Speed shop purchases with tiers** (shops become tier shops). Rec: **replace** (4h).
5. **The scaling unit:** cost ×3.2 per tier against income ×5 per zone (about ×2.5 per tier). Rec: **accept**. Holding income to 1.6-2.0x per tier would need flattening `Config.Income` and would break the 45-60 minute target.
6. **Risk labels on physical spare** (`spare/k`) rather than logical. Rec: **physical**, so the label matches what the player experiences; outcomes are the same either way.
7. **Rebirth:**
   - (a) Gate = Zone 12 catch plus the existing cash goal. Rec: yes.
   - (b) Tiers reset to 1. Rec: yes.
   - (c) Creatures, pads, base level, Luck, Offline, Storage, Mutation, Assist and Income are kept. Rec: yes.
   - (d) `M(n) = 1 + 0.25n` on income and training. Rec: yes.
8. **Migrating existing saves:** keep their power and speed, and grant free the highest tier whose requirement they meet. Rec: yes. The alternative is tier 1 with a refund of what they spent on Power and Speed.
9. **Paid multipliers** (double power and speed, speed hour), if ever enabled, should multiply the training gain rather than the stat. Rec: yes. They stay disabled in this PR.
10. **Lobby WalkSpeed:** stays at 16 regardless of Speed Level. Rec: yes. The pack's "walk faster everywhere" is dropped for anti-cheat and plaza reasons.
11. **Super Perfect window bonus on the platform** (up to −0.038 on the 0.96 threshold, platform only). Rec: yes, as a skill reward. Real shots keep the normal thresholds.

## 7. Phase 2 outline (pending approval)

Branch off origin/main (bda25ee or newer):
- Export the two models with rbxm_to_rbxmx.py into `assets/training/`.
- Config additions (above).
- Pure `TrainingLogic` with a Node mirror.
- `TrainingService`: server presence poll, ticks, hits, buys, rate limits and cleanup on respawn and leave.
- Data v8 migration.
- ChaseService WalkCap with k (LaunchMath/ChaseMath helpers).
- Rebirth gate and reset changes.
- ShopClient tier panels.
- Client `TrainingFx` (popups, Speed HUD, belt beam, grade FX, run animation; graphics and reduced-motion aware).
- Specs, STATUS.md, and commit and push after each step.

Camp chests untouched.

---

## 8. Addendum: agent_reco's decisions received through Pam, and the conflicts found

Accepted:
- Replace the Cash Power/Speed purchases with training.
- The shop sells Treadmill tiers, Spit Platform tiers, Luck, Offline and Storage/Pad (Base) upgrades.
- Rebirth resets Cash, Speed, Power and both tiers.
- Rebirth keeps chests, cosmetics, base level and pads, Luck, Offline and the multiplier.
- Storage is kept: the audit found no reason to reset it, and capacity matters more once creatures are reset.

Conflicts with the current code, sent back to Pam before Phase 2:
- **C1. "Reset active creatures":** today's rebirth keeps every creature. Exclusive milestone creatures are granted *by* rebirth (`grantExclusives`), and traded or transferred items can be `reserved`. The rule could mean clearing the pads only (creatures go back to storage) or wiping caught creatures.
  - Rec: wipe every caught creature except exclusives. Keep Index discoveries. Block rebirth while any item is reserved by a trade or transfer.
  - The pacing supports the wipe: with Transcendent creatures kept on 8 pads, Run 2 earns about 390M/s from the first second and every tier is instantly affordable.
- **C2. Mutation, Assist and Income upgrades** are not mentioned, neither in the rebirth list nor in the shop list.
  - Rec: keep them, sell them in the same shop panel, and keep them through rebirth like Luck.
- **Migration** (asked to propose; no conflict):
  - Keep each save's `power` and `speedLevel` exactly as they are.
  - Set `treadmillTier`/`spitPlatformTier` to the highest tier whose MinSpeed/MinPower requirement the save already meets, free.
  - Keep `upgrades.Power/Speed` readable but no longer used.
  - Nobody loses progress. Data version 7 to 8.
