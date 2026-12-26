# Spit path shop plan (ASK-61)

Design only. No code, tests, product IDs, publishing or Robux were touched. Every offer below stays
`Enabled = false`, `Id = nil` (and `Config.Store.RulesVerified = 0`) until the owner decides otherwise.
Prices are **proposals** for agent_reco to accept or change; `Config.Products` has no price field except the
documentation-only `TargetPrice` (never read at runtime, see `docs/STORE-GO-LIVE.md` 2.3), which is where each
accepted proposal would be recorded.

Code read for this plan (line numbers are as of this branch, based on main 55f26ea):
`src/server/ChaseService.luau`, `src/server/RunLogic.luau`, `src/server/StoreLogic.luau`, `src/server/StoreService.luau`,
`src/client/StoreClient.luau`, `src/client/SpitStyle.luau`, `src/shared/WorldData.luau` (`spitStyles`, line 237),
`src/server/EconomyLogic.luau` (`spitUnlocked`, 392), `src/server/EventsLogic.luau`, and in `src/shared/Config.luau`:
`Chase` (300), `LoginRewards` (2210), `PlaytimeRewards` (2220), `CalendarRewards` (2249), `Seasons` (2275),
`Store` (2404), `Products` (2414). Rules: `docs/STORE-GO-LIVE.md`.

## 0. What the game already gives us

- **The run.** A shot rolls the creature on landing (`ChaseService.luau:364`), then a 3 s countdown and an escape
  from a wall. Captured means the creature is lost; the shot cooldown is dropped and the runner is teleported back
  after `CaptureSeconds` 1.8 (`:305`, `:310`). **Tries are unlimited and free**, so "one extra try" has no value by
  itself. The only thing a player loses on a capture is the creature already rolled for that run. Any run product
  therefore sells *that creature*, not a try.
- **The shop.** 16 products, all disabled (10 passes, 6 developer products). The server already handles passes
  (`syncPass`, ownership re-read from Roblox), receipts (`processReceipt`, idempotent, saved before it answers) and
  timed boosts (`timedIncome`, `timedSpeed`, capped at 24 h by `Config.Store.TimedBoostMaxSeconds`).
- **Cosmetics.** `WorldData.spitStyles` holds 12 rows (`id, name, color, accent, trail, impact`). The client draws them
  in `SpitStyle.luau` (`LOOKS` per trail kind). A style is unlocked by distance (style *i* needs zone *i-1*) **or** by
  `profile.cosmetics[id]`, which the store (`galaxy_spit`) and the 21-day calendar (`bubblegum`, day 7) already set.
  `Config.SpitStyleBonus` is off, so all styles are purely visual.
- **Free rewards.** Login streak (7 days, resets on a missed day, `EventsLogic.luau:147`), playtime, chest, missions,
  calendar. `Config.Store` says nothing here is for sale; items 5.2 and 5.3 below change that, which is an owner decision.
- **Rules already settled** (`STORE-GO-LIVE.md`): no paid random items; **M1 keeps `cash_pack` out of every bundle**
  (cash buys the Mutation Machine, which is random); disclose resets and stacking in the Hub description; never
  disable a product that has sold; no prices in descriptions.

## 1. The alley hard rule

No offer in this plan changes how the spit alley looks or is built. The alley is `Workspace.Alley` (zones),
`SafeLine` and `Lobby.LaunchPad`, built by `WorldBuilder.buildZones` and `ZoneAssetParts`.

- **No item touches** `WorldBuilder`, `ZoneAssetParts`, `Config.Zones`, `Config.World`, `Workspace.Alley`, `SafeLine`
  or the launch pad. Every item below repeats this as a "Parts touched" line.
- The repo already guards this: `tests/node/materials.js` ("alley guard") hashes `WorldBuilder.buildZones`, the lobby/pad
  block and `ZoneAssetParts`, and `tests/studio/AlleyMaterials.spec.luau` holds digests of the built alley. Every build
  step in section 9 must keep `npm test` green **without editing those hashes**; if one has to change, the step broke
  this rule and must be redone.
- Things that look like world changes but are not: the aura particles and impact ring that `SpitStyle.luau` already
  parents to the ball and to `workspace` for about a second (`SpitStyle.impact`) are transient client effects, not part of
  the alley. `WorldData.luau` also builds the zone list, so new style rows must be **appended** to `spitStyles` only
  (inserting would shift every existing style's unlock zone) and must not touch the zone code.

## 2. Pricing basis

The existing non-Quantum passes have no price in the repo (owner decision, `STORE-GO-LIVE.md` 5). Bundle discounts
need a reference price for each part, so this plan uses the ladder below. If agent_reco picks different single prices,
recompute the "% off" before anything is shown, because the discount claim must be true.

| Item | Reference price (Robux) | Item | Reference price (Robux) |
|------|------|------|------|
| `double_money` | 399 | `storage` | 149 |
| `vip` | 249 | `base_slots` | 149 |
| `auto_collect` | 199 | `galaxy_spit` | 149 |
| `offline_boost` | 199 | `income_hour`, `speed_hour` | 79 each |

`double_power` and `double_speed` are deliberately **left out of every bundle**: they make you reach farther zones and
run faster, which is the pay-to-win edge. They stay single purchases.

## 3. Cheap first purchase, Starter Pack, Value Bundle

Roblox has no "bundle of passes" object. A bundle is its own game pass whose server-side entry lists what it includes.
A developer product cannot carry permanent items, because `syncPass` rewrites `store.owned[key]` from Roblox on every
join and would erase them.

### 3.1 Rookie Kit (the first purchase)

| | |
|---|---|
| **Price** | **49 Robux** (range 25 to 99; 49 is the anchor, go to 79 if the kit feels too generous) |
| **Type** | Game pass (permanent, re-read on join) |
| **What a buyer gets** | The exclusive spit style **Candy Pop** (only sold here and in no other bundle) plus a one-time Income Hour (2x pad income for 1 h, the existing `timedIncome` mechanism). |
| **Fields in `Config.Products`** | Existing: `Key="rookie_kit"`, `Name`, `Kind="pass"`, `Enabled=false`, `Id=nil`, `Effect`, `Desc`, `TargetPrice=49`. New: `Effect="bundle"`, `Styles={"candy_pop"}` and `Grants={ { Effect="timedIncome", Key="income_hour", Seconds=3600 } }`, a one-time grant recorded in a new `store.granted[key]` flag so a re-sync never repeats it. |
| **Balance** | One hour of 2x income, once per account. Smaller than any free daily reward chain. No effect on spits, creature odds or the wall. |
| **Roblox-rule risk** | **Low.** Fixed contents, no randomness, no price in the text. Say "one hour, once" in the Hub description. |
| **Appeal** | **High** for new players: cheap, visible in every shot, no commitment. |
| **Parts touched** | None of the alley. `WorldData.spitStyles` (one appended row), `SpitStyle.LOOKS` (one trail kind), `StoreLogic` (bundle and grant), `StoreClient` row. |

### 3.2 Starter Pack

| | |
|---|---|
| **Price** | **349 Robux** |
| **Type** | Game pass |
| **What a buyer gets** | `auto_collect` + `storage` (+25 creature slots) + one-time Income Hour + one-time Speed Hour. Reference value 199 + 149 + 79 + 79 = 506, so **31% off**. |
| **Fields** | `Key="starter_pack"`, `Kind="pass"`, `Effect="bundle"`, `Includes={"auto_collect","storage"}`, `Grants={income_hour, speed_hour}`, `TargetPrice=349`, `Enabled=false`, `Id=nil`. `StoreLogic`'s `pass(profile, effect)` lookup must also accept an included key. |
| **Balance** | Convenience only: no extra spit power, speed or luck. The two hours are one-time. Not pay-to-win. |
| **Roblox-rule risk** | **Low to medium.** The discount claim must be true against the live single prices (they are regional); do not print a "% off" number in the Hub text. Buying a bundle that overlaps with passes the player already owns is allowed but feels bad: the UI should show the owned parts and the Starter Pack should be hidden once the player owns both included passes. |
| **Appeal** | **Medium-high** for players past their first hour. |
| **Parts touched** | None of the alley. `StoreLogic`, `StoreClient`. |

### 3.3 Value Bundle (and its upgrade)

| | |
|---|---|
| **Price** | **999 Robux**; an **upgrade** version at **749** for owners of the Starter Pack |
| **Type** | Game pass each (two separate passes) |
| **What a buyer gets** | `double_money` + `vip` + `auto_collect` + `offline_boost` + `storage` + `base_slots` + `galaxy_spit`. Reference 399+249+199+199+149+149+149 = 1493, so **33% off**. The upgrade pass is the same set **minus** `auto_collect` and `storage` (1145 reference, 749 = 35% off). |
| **Fields** | `Key="value_bundle"` and `Key="value_upgrade"`, `Kind="pass"`, `Effect="bundle"`, `Includes={...}`, `TargetPrice`, `Enabled=false`, `Id=nil`. `cash_pack` is **never** in `Includes` (M1). |
| **Balance** | `double_money` doubles pad income, which is the main income lever. This is the biggest economic bundle and the only one with a strong income effect, but it adds no spit or wall advantage. Doubling income is already a design choice behind the existing pass. |
| **Roblox-rule risk** | **Low to medium**, same as 3.2. The upgrade pass exists only so Starter buyers do not pay twice; without it, the 999 bundle punishes the players who bought first. |
| **Appeal** | **Medium** (high price; the audience is the whale or the parent). |
| **Parts touched** | None of the alley. |

## 4. Cosmetic-only spit styles, singles and a bundle

Uses the cosmetic system exactly as `galaxy_spit` does: a pass with `Effect="cosmetic"` that `syncPass` turns into
`profile.cosmetics[id] = true`, then `EconomyLogic.spitUnlocked` and the Spit shop Equip button do the rest.

New style rows (colours are proposals; the look is a client particle recipe in `SpitStyle.LOOKS`):

| Style id | Name | Proposed look (`trail` kind) | Price |
|---|---|---|---|
| `neon_sunset` | Neon Sunset | orange-pink gradient, long comet streak (`comet`) | 99 |
| `pixel_pulse` | Pixel Pulse | square pixel blocks (`pixel`) | 99 |
| `cherry_blossom` | Cherry Blossom | drifting pink petals (`petals`) | 149 |
| `galaxy` (existing) | Galaxy Spit | stars (`stars`, already in the repo) | 149 (already a pass) |
| `candy_pop` | Candy Pop | pastel bubbles, Rookie Kit only | not sold singly |

Bundle: **Trail Set** (`neon_sunset` + `pixel_pulse` + `cherry_blossom`) at **249** against 347 reference (28% off).
Existing styles that are earned in game (Fire, Ice, Golden ...) are **not** sold: selling a style the player earns for
free by playing would devalue progression.

| | |
|---|---|
| **Type** | Game passes (permanent) |
| **Fields** | `Kind="pass"`, `Effect="cosmetic"`, `Value="neon_sunset"` etc., `Enabled=false`, `Id=nil`, `TargetPrice`. For the Trail Set, `Effect="cosmetic"` with `Value` as a list, or `Effect="bundle"` with `Styles={...}` (new). Data rows: `WorldData.spitStyles` (append). Client: `SpitStyle.LOOKS` (new trail kinds). UI: the Spit shop's styles list says "unlock by spitting into new zones" (`ShopClient.luau:145`, `:369`) and `EconomyLogic.snapshot` fills in a zone name from `zones[i-1]`; paid styles need a "Store" label instead. |
| **Balance** | **None.** No row is added to `Config.SpitStyleBonus` (it is off anyway), so these never change distance, wall, luck or mutation. A test that no paid style has a bonus row is cheap and should be added when building. |
| **Roblox-rule risk** | **Low.** Cosmetic, fixed, non-random. Two small things: a refund of a pass is picked up on join but `syncPass` does not remove `profile.cosmetics[id]`, so a refunded style stays (a revoke step is a small fix); and reduced-motion and Graphics Low must scale the new particles the way the existing ones do (`SpitStyle.decorate`). |
| **Appeal** | **High.** Trails are seen by everyone near the launch pad and are the cheapest thing for a child to want. |
| **Stretch (not in the build order)** | Separate **impact effects** (the `impact` field of a row is mostly unused; `SpitStyle.impact` draws one ring) sold apart from the trail would need a second equip slot (`profile.spitImpact`) and a data version bump. Not worth it before the single styles sell. |
| **Parts touched** | None of the alley. `WorldData.spitStyles` (append only), `SpitStyle.luau`, `ShopClient.luau` text, `Config.Products`. |

## 5. Run-based product: Second Wind (revive after the wall)

### 5.1 Design

When the wall catches the runner, the server holds the pending creature for a short window and offers **Second Wind**:
the runner stands up where they were caught and the wall is pushed back by a fixed gap. It is **not random**: the
creature was already rolled at the reveal (`ChaseService.luau:364`), so reviving keeps that exact creature and rolls
nothing new. If the runner is caught again, it is lost (a revive is once per run).

- **Price:** **29 Robux** for one (`revive_1`) and **69 Robux** for three (`revive_3`, 21% off). Developer products
  (consumable). A bought revive is stored as a token in `profile.store.revives` (new field) so a buyer is never
  forced to pay while frozen under a prompt; the capture panel offers "Use Second Wind (2 left)" or "Buy".
- **Caps:** at most **3 revives used per player per day** (server day from `EventsMath.dayOf`), at most 6 unused tokens
  held, at most 1 per run. Purchases beyond the held cap are refused before the prompt, like `tier_cap`.
- **Free comfort for balance:** a player keeps the free instant retry; nothing is taken away.

### 5.2 Fields

Existing: `Key`, `Name`, `Kind="product"`, `Enabled=false`, `Id=nil`, `Effect`, `Value`, `Desc`, `TargetPrice`.
New: `Effect="revive"`, `Value=1` or `3` (tokens), plus `Config.Chase.ReviveWindowSeconds` (about 8), `Config.Chase.ReviveGapSeconds`
(initial 2.0 s of wall travel, to be tuned) and `Config.Store.ReviveDailyCap = 3`, `ReviveHeldCap = 6`.

### 5.3 Balance

- It saves **one creature per use**. The creature's rarity is set by how far the player reached, so a revive on a high
  zone is worth far more than a revive on grassland. At a flat 29 Robux this is cheap for the top zones. Mitigations in
  order of preference: the daily cap of 3; a higher price tier for zones above Mythic (`revive_1_high` at 59, adds one
  Dashboard item); or limit revives to zones the player has already cleared once (`profile.bestDistance`).
- The gap is the tuning knob. It must **not** guarantee an escape: a runner who is slower than the wall (the
  `ChaseMath.suggestion` "speed" case) is caught again. The build must include a `ChaseMath` simulation in
  `tests/node` that reports the revive success rate by zone and speed level; aim for roughly 60 to 70% so it helps
  without being a purchase of the creature.
- Nothing changes in the free path, the wall's speed or the creature odds.

### 5.4 Roblox-rule risk

**Medium.** Not random and not hidden, so it is not a paid random item, but:
1. a developer product prompt during a run must not strand the player: the prompt is shown only after capture, the
   runner is already frozen, and the receipt is granted even if the window has passed (it becomes a token);
2. the receipt must be idempotent (existing `processReceipt` covers it) and a refunded token is a token (no revoke);
3. state clearly in the Hub text what it does and its daily cap, and that it keeps the same creature.

### 5.5 Appeal

**High**, the strongest hook in the alley: it sells relief at the exact moment of loss. It is also the item most open to
a pay-to-win complaint, so the caps matter.

### 5.6 Parts touched (alley code and world)

**None of the world or the alley.** The runner is moved by the same server code that already positions them
(`placeAtImpact`, `recoverFromCapture`, `ChaseService.luau:310`), and the wall is a record that clients draw
(`RunState` / `RunSync`, `WallVisual.luau`), so a different wall start in a new `RunState` is all it needs.
Code to change: `ChaseService.luau` (a revive call and a hold window before `recoverFromCapture`), `RunLogic.luau`
(a new legal edge `Resolved -> Escape` used only by revive; settle must not count the capture until the window ends, so
`SocialLogic.noteRun` and the listeners fire once), `StoreLogic.luau` and `StoreService.luau` (token, cap, product),
`ChaseHud.luau` (the capture panel), `tests/node/mirror.js` (RunLogic mirror), `Types.luau` (`RunState`). Data: the
`store` table gains fields; `StoreLogic.clean` fills defaults for missing keys, so a `Config.Data.Version` bump is
likely not needed (to be confirmed when building).

## 6. Longer boosts

The mechanism exists (`timedIncome`, `timedSpeed`, stacked up to 24 h). New rows reuse it.

| Key | Price | Effect | Notes |
|---|---|---|---|
| `power_hour` | **99** | spit power level x2 for 1 h (`timedPower`, new) | Does **not** stack with the `double_power` pass (use the larger of the two); the existing speed hour does multiply with its pass, so state the rule for each in the description. |
| `calm_wall_hour` | **79** | the chase wall is 10% slower for 1 h (`timedWallSlow`, new) | Reuses the wall-slow path that `ChaseService.luau:504` already applies for Ice styles. Deterministic. |
| `income_3h`, `speed_3h` | **199** each | 3 h of the existing Income or Speed hour (`Seconds=10800`) | 16% off 3 x 79. |
| `power_3h` | **249** | 3 h of `power_hour` | 16% off 3 x 99. |
| `luck_hour` | **do not build at launch** | +luck | See risk. |

- **Type:** developer products. **Fields:** existing `Kind="product"`, `Effect`, `Value`, `Seconds`, `Enabled=false`,
  `Id=nil`, `TargetPrice`; new effects `timedPower` and `timedWallSlow` (small additions to `applyProduct` and to
  `StoreLogic.power`, and to the wall-speed line in `ChaseService.onLaunch`).
- **Balance:** `power_hour` and `calm_wall_hour` are mild pay-to-win (they reach farther zones or survive more), but
  they are time-limited, capped at 24 h, and their free equivalents exist in play (Power upgrades, Ice style, world
  events). `luck_hour` is the one boost that **changes odds**. `STORE-GO-LIVE.md` 2.1 calls the current design "pay for
  advantage, not paid randomness" because no paid item touches the roll directly. A paid luck boost would, so it needs the
  odds disclosure and the PolicyService gate of M1 before it can be sold. Skip it.
- **Roblox-rule risk:** `power_hour`, `calm_wall_hour`, 3 h packs: **low** (same family as the existing hours; the
  description must say it counts down offline and stacks to 24 h). `luck_hour`: **medium-high**.
- **Appeal:** **medium** (repeat purchases from engaged players; the existing hours already cover income and speed).
- **Parts touched:** none of the alley. `Config.Products`, `StoreLogic`, one line in `ChaseService.onLaunch`
  (the wall-speed factor, the same line Ice already uses), `StoreClient` countdown row.

## 7. Gifting, double rewards, streak-saver

### 7.1 Gifting to friends

Roblox has no gift button for passes or developer products, so a gift is a developer product the buyer pays for and the
server grants **to someone else**. To stay simple and safe: **cosmetics only**, **friends in the same server only**.

| | |
|---|---|
| **Price** | Same as the single style: `gift_neon_sunset` 99, `gift_pixel_pulse` 99, `gift_cherry_blossom` 149, `gift_trail_set` 249 |
| **Type** | Developer products (a gift is consumable for the buyer) |
| **Fields** | `Kind="product"`, `Effect="giftCosmetic"`, `Value="neon_sunset"` (or a list), `Enabled=false`, `Id=nil`, `TargetPrice`. The server picks the recipient before the prompt (`Players:GetPlayerByUserId`, friend check), keeps the choice in memory keyed by the buyer, and `applyProduct` grants `cosmetics[id]` to the recipient's profile. |
| **Balance** | None (cosmetic). |
| **Roblox-rule risk** | **Medium.** The receipt is for the buyer, so the recipient must still be in the server when it arrives; if not, the product must fall back to granting the buyer (never `NotProcessedYet` forever). Do not allow gifting to non-friends (harassment and spam surface), and rate-limit prompts as `StoreService` does. Re-read the current developer-product policy before building; I could not check it from a signed-in Hub. |
| **Appeal** | **Medium-high.** Gifts spread the cosmetics, and friends who receive one often become buyers. |
| **Parts touched** | None of the alley. `StoreService`, `StoreLogic`, `StoreClient` (a "Gift" button next to Buy). |

### 7.2 Paid double rewards on the free daily rewards

**Daily Boost** pass at **199 Robux**: doubles the `Money` and `Seconds` parts of the **login, playtime and chest**
payouts (`EventsLogic.payout`, `EventsLogic.luau:96`). It does **not** double Shards (the rebirth currency), packs,
creatures, the exclusive creature or cosmetics. Fields: `Kind="pass"`, `Effect="dailyDouble"`, `Value=2`.
Balance: low (the largest login reward is 8000 cash on day 7). Roblox-rule risk: **low**. Appeal: **low to medium**.
Conflict: `Config.Store` currently says nothing here is for sale; agent_reco decides if daily rewards may be sold at all.
Parts touched: `EventsLogic` payout (server), `EventsClient` text. No alley.

### 7.3 Streak saver

Developer product at **39 Robux**, restores the streak after exactly one missed day (`EventsLogic.login` resets it when
`l.day ~= day - 1`). **Recommendation: do not build.** It sells fear of losing a streak to a young audience, the payout
it protects is small, and it needs a new state to track which day is forgiven. If the owner wants it anyway, give
every player one free save a week and make the paid version stack no further. Roblox-rule risk: **low** by the
written rules, **medium** for player trust. Appeal: **low to medium**. Parts touched: `EventsLogic`, `EventsClient`; no alley.

## 8. Season pass (outline only)

- **Shape.** An 8-week season, 30 levels. A free track and a premium track. Levels come from things players already do
  (spits taken, escapes, missions done), read from the same records as `Config.DailyMissions`. Rewards are fixed and
  visible in advance: exclusive spit styles and trails, titles, cash, Income/Speed hours, never a creature roll,
  never a "mystery" reward. No Robux level-skips.
- **Price.** **399 Robux** for the premium track, **a developer product** (`season_premium`) that sets a
  `profile.season.premium = "s1"` flag, so one product is reused every season (a game pass would need a new one each
  season). Alternative worth a look later: Roblox Subscriptions (not assessed here).
- **Fields (new).** `Kind="product"`, `Effect="season"`, `Season="s1"`, `Enabled=false`, `Id=nil`, `TargetPrice=399`; reward
  data in a new `Config.SpitSeason` table. **Do not use the name `Config.Seasons`**: it already holds the date-based
  holiday boosts (`Config.luau:2275`).
- **Balance.** Cosmetic and small cash; exclusive trails are the draw.
- **Roblox-rule risk.** **Medium.** Expiring rewards pressure children; offer a catch-up path (the missed
  season's trail returns later in the shop at a higher price) and publish what the premium track contains before buying.
- **Appeal.** **High** for engaged players, **but the largest build** and a content treadmill.
- **Parts touched.** None of the alley. A new HUD panel and `EventsLogic` progress hook.

## 9. Ranked build order

All steps ship disabled. Each step ends with `npm test` green **including the alley guard unedited**, and the Dashboard
work for it (section 10) waits until the owner decides to start `RulesVerified`.

| # | Build | Size | Why this order |
|---|---|---|---|
| 1 | **Trails and Rookie Kit** (section 4 and 3.1): 3 new styles + Candy Pop, passes, bundle and one-time grant support in `StoreLogic`, "Store" label in the Spit shop | **M** (about 3 to 5 days) | Zero pay-to-win, uses the path `galaxy_spit` already proves, and the 49 Robux first purchase is the best conversion item. Builds the `Includes`/`Grants`/`Styles` support that step 2 reuses. |
| 2 | **Starter Pack, Value Bundle, Value upgrade** (3.2, 3.3) | **S to M** (about 2 days after step 1) | Mostly config rows; makes the existing 10 passes sell as sets. |
| 3 | **Second Wind** (section 5) | **L** (about 1.5 to 2 weeks with the balance simulation) | Highest appeal and the only item inside the run, but touches the run state machine, so it needs the most tests and a balance review. |
| 4 | Boosts: Power Hour, Calm Wall Hour, 3-hour packs (section 6) | **S** (about 2 days) | Reuses timed boosts. |
| 5 | Gift cosmetics (7.1) | **M** (about 3 days) | Needs steps 1 and 4's patterns, plus the recipient edge cases. |
| 6 | Daily Boost (7.2) | **S** | Only if the owner agrees to sell on free rewards. |
| 7 | Season pass (section 8) | **XL** | Outline only; do after the shop has data. |

Not planned: streak saver, `luck_hour` (see 7.3 and 6).

## 10. Creator Dashboard items agent_reco would need to create

**Nothing was created.** Prices are proposals; names are short and descriptions must follow `STORE-GO-LIVE.md` section 5
rules (no price, no "chance"/"lucky"/"mystery", say what resets or stacks). Developer products need regional pricing
opt-in. Singles from `STORE-GO-LIVE.md` 5.1 and 5.2 (the 10 passes and the hours) must exist before the bundles that
include them.

| Build | Hub type | Name | Proposed price | `Config.Products` key |
|---|---|---|---|---|
| 1 | Game pass | Rookie Kit | 49 | `rookie_kit` |
| 1 | Game pass | Neon Sunset | 99 | `neon_sunset` |
| 1 | Game pass | Pixel Pulse | 99 | `pixel_pulse` |
| 1 | Game pass | Cherry Blossom | 149 | `cherry_blossom` |
| 1 | Game pass | Trail Set | 249 | `trail_set` |
| 2 | Game pass | Starter Pack | 349 | `starter_pack` |
| 2 | Game pass | Value Bundle | 999 | `value_bundle` |
| 2 | Game pass | Value Bundle Upgrade | 749 | `value_upgrade` |
| 3 | Developer product | Second Wind | 29 | `revive_1` |
| 3 | Developer product | Second Wind x3 | 69 | `revive_3` |
| 4 | Developer product | Power Hour | 99 | `power_hour` |
| 4 | Developer product | Calm Wall Hour | 79 | `calm_wall_hour` |
| 4 | Developer product | Income 3 Hours | 199 | `income_3h` |
| 4 | Developer product | Speed 3 Hours | 199 | `speed_3h` |
| 4 | Developer product | Power 3 Hours | 249 | `power_3h` |
| 5 | Developer product | Gift: Neon Sunset | 99 | `gift_neon_sunset` |
| 5 | Developer product | Gift: Pixel Pulse | 99 | `gift_pixel_pulse` |
| 5 | Developer product | Gift: Cherry Blossom | 149 | `gift_cherry_blossom` |
| 5 | Developer product | Gift: Trail Set | 249 | `gift_trail_set` |
| 6 | Game pass | Daily Boost | 199 | `daily_boost` |
| 7 | Developer product | Season Pass (premium track) | 399 | `season_premium` |

Totals: **9 game passes** and **12 developer products** on top of the 16 already planned. Icons: 512x512, no text that
disagrees with the description, no real brands, no Robux logo. The Candy Pop style is sold only through the Rookie
Kit and the bundles, never as its own pass. Never delete a product that has sold.

## 11. Open decisions for agent_reco

1. The single prices in section 2 (all discount claims follow them).
2. Whether `Config.Store`'s "nothing for sale on free rewards, nothing discounted" principle may be relaxed: bundles are
   discounted by definition and 7.2 sells on daily rewards.
3. Second Wind: flat 29 or a higher price for high zones, and whether the daily cap is 3.
4. Whether M1 is resolved before any `cash_pack` bundle is ever considered (this plan never includes it).

## 12. Not checked

- No code ran and no Studio test was done; this is a design. Whether `StoreLogic.clean` really avoids a
  `Config.Data.Version` bump for new `store` fields was read, not tested.
- Roblox rules were taken from `docs/STORE-GO-LIVE.md` and not re-read from a signed-in Creator Hub. Gifting, discount
  wording, streak or expiry pressure toward minors, and Subscriptions need a fresh read before building.
- The revive success rate, the gap length and the 10% wall slow are starting values, not simulated.
- Prices are not tested against the audience or the Robux earn/spend of the real economy.
- Visual look of the new trail kinds (`comet`, `pixel`, `petals`, `candy`) was not prototyped.
