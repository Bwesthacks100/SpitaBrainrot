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

## Rule used to judge "not pay-to-win"

A paid item may sell **looks, convenience, storage and income pace**. It must **not** change spit distance, runner
speed, the chase wall, creature odds or what a run yields, **unless a free player gets the same thing at the same
rate by playing**. Applied to this plan:

- **Rejected on that rule:** Power Hour, Calm Wall Hour, a paid Speed Hour inside any bundle, Luck Hour, 3-hour
  Power/Speed packs, streak saver, paid doubled daily rewards, and any paid cash (season, daily). Section 6 and 7 give
  the reasons and the compliant alternatives.
- **One kept exception, with parity:** Second Wind (section 5). A free player can reach the **same 3 uses a day** by
  playing (1 on the first spit of the day, 1 at 5 minutes of playtime, 1 at 15), so a purchase only skips the wait. If agent_reco judges that still too close to pay-to-win, drop it:
  the rest of the plan stands without it.
- The **existing** catalog already sells `double_power`, `double_speed` and `speed_hour`. They are outside this plan,
  which never bundles or discounts them; whether to keep them is flagged in section 11.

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
  calendar. `Config.Store` says nothing here is for sale; bundles (sold at a discount) relax that, which is an owner decision (section 11). Selling on the free daily rewards is not offered.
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
| **Price** | **329 Robux** |
| **Type** | Game pass |
| **What a buyer gets** | `auto_collect` + `storage` (+25 creature slots) + one-time Income Hour (3 hours is not used; 1 hour). Reference value 199 + 149 + 79 = 427, so **329 is 23% off**. |
| **Fields** | `Key="starter_pack"`, `Kind="pass"`, `Effect="bundle"`, `Includes={"auto_collect","storage"}`, `Grants={income_hour}`, `TargetPrice=329`, `Enabled=false`, `Id=nil`. `StoreLogic`'s `pass(profile, effect)` lookup must also accept an included key. |
| **Balance** | Convenience and income pace only: no spit power, runner speed, wall or luck effect. The one Income Hour is one-time. The Speed Hour was removed from this pack because it raises runner speed. |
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
| **Fields** | `Kind="pass"`, `Effect="cosmetic"`, `Value="neon_sunset"` etc., `Enabled=false`, `Id=nil`, `TargetPrice`. For the Trail Set, `Effect="cosmetic"` with `Value` as a list, or `Effect="bundle"` with `Styles={...}` (new). Data rows: `WorldData.spitStyles` (append). Client: `SpitStyle.LOOKS` (new trail kinds). UI: the Spit shop's styles list says "unlock by spitting into new zones" (`ShopClient.luau:145`, `:369`) and `EconomyLogic.snapshot` fills in a zone name from `zones[i-1]`; paid styles need a "Store" label instead; this is a text change in the existing Spit shop list, not a new panel. |
| **Unlock rule (entitlement only)** | Today `EconomyLogic.spitUnlocked` (`:392`) unlocks style *i* when `bestDistance` passes zone *i-1*, and `WorldData.zones` has 12 entries whose last bound is `math.huge`, so style 13 can never unlock by distance and style 14 and later have no zone. That is an accident of the current data, not a rule. The build must add an explicit flag on each paid row (`WorldData.spitStyles` field `paid = true`) and make `spitUnlocked` return `profile.cosmetics[id] == true` for flagged rows, with no distance path. A Node test must assert that every paid row is locked at `bestDistance = math.huge`, and `EconomyLogic.snapshot` must send no zone name for it. |
| **Balance** | **None.** No row is added to `Config.SpitStyleBonus` (it is off anyway), so these never change distance, wall, luck or mutation. A test that no paid style has a bonus row is cheap and should be added when building. |
| **Roblox-rule risk** | **Low.** Cosmetic, fixed, non-random. Two small things: a refund of a pass is picked up on join but `syncPass` does not remove `profile.cosmetics[id]`, so a refunded style stays (a revoke step is a small fix); and reduced-motion and Graphics Low must scale the new particles the way the existing ones do (`SpitStyle.decorate`). |
| **Appeal** | **High.** Trails are seen by everyone near the launch pad and are the cheapest thing for a child to want. |
| **Excluded item: separate impact effects** | Not offered, no price, no product. Separate **impact effects** (the `impact` field of a row is mostly unused; `SpitStyle.impact` draws one ring) sold apart from the trail would need a second equip slot (`profile.spitImpact`) and a data version bump. Not worth it before the single styles sell. |
| **Parts touched** | None of the alley. `WorldData.spitStyles` (append only), `SpitStyle.luau`, `ShopClient.luau` text, `Config.Products`. |


## 5. Run-based product: Second Wind (revive after the wall)

### 5.1 Design, with free parity

When the wall catches the runner, the server holds the pending creature for a short window and offers **Second Wind**:
the runner stands up where they were caught and the wall is pushed back by a fixed gap. It is **not random**: the
creature was already rolled at the reveal (`ChaseService.luau:364`), so a revive keeps that exact creature and rolls
nothing new. One revive per run; caught again means lost.

**Parity for free players (the pay-to-win answer):** the daily limit is **3 uses for everyone**, free or paid, with
the same run effect (same creature kept, same gap).
- **Free route to all 3, every day, no purchase:** use 1 is available from the first spit of the server day
  (`EventsMath.dayOf`); use 2 is granted by the existing playtime reward `p5` (5 minutes, `Config.PlaytimeRewards`) and
  use 3 by `p15` (15 minutes). These are fixed, not dealt or random, and need no login streak. They are a new `Revives = 1`
  field on those two playtime rows, claimed with the existing playtime claim (`EventsLogic.claimPlaytime`).
- **What payment buys:** the same uses sooner (tokens that are available in the first minutes of the day and across
  sessions). It never raises the daily total above 3, so a paying and a free player who both play 15 minutes have
  identical access.
- If agent_reco still sees that as pay-to-win, drop Second Wind; nothing else depends on it.

- **Price (to skip the wait):** **29 Robux** for one (`revive_1`), **69 Robux** for three (`revive_3`). Developer products (consumable).
  Tokens live in `profile.store.revives` so nobody has to pay while frozen under a prompt.
- **Caps:** 3 uses per day total for everyone (free uses count toward it), 6 unused tokens held, 1 per run. A purchase over the held cap is refused before the
  prompt (like `tier_cap`).
- **UI placement (existing UI only):** the capture result is already drawn by `ChaseHud.captured`
  (`ChaseHud.luau:358`). Two buttons are added to that same panel: "Second Wind (2 left today)" and, when no token is
  left and a product is available, "Get more", which opens the existing Store panel. No new screen.

### 5.2 Fields

Existing: `Key`, `Name`, `Kind="product"`, `Enabled=false`, `Id=nil`, `Effect`, `Value`, `Desc`, `TargetPrice`.
New: `Effect="revive"`, `Value=1` or `3`; `Config.Chase.ReviveWindowSeconds` (about 8), `Config.Chase.ReviveGapSeconds`
(start at 2.0 s of wall travel); `Config.Store.ReviveDailyCap = 3`, `ReviveHeldCap = 6`; `Revives = 1` on the `p5` and `p15` playtime rows.

### 5.3 Balance

- Saves one creature per use, at most 3 a day for any player. A creature's rarity follows the zone reached, so a revive in a high zone is worth more.
  The daily cap and the free baseline bound that; an optional higher price tier for zones above Mythic is a later
  option (one more Dashboard item), not part of the plan.
- The gap must **not** guarantee an escape. The build includes a `ChaseMath` simulation in `tests/node` that prints the
  revive success rate by zone and speed level; target roughly 60 to 70%.
- The free path, wall speed and creature odds do not change.

### 5.4 Roblox-rule risk

**Medium.** Not random and not hidden, so not a paid random item, but the prompt appears mid-run: it is shown only after
capture while the runner is frozen, and a receipt that arrives after the window still becomes a token. Idempotency is the
existing `processReceipt`. The Hub text must state the daily cap and that it keeps the same creature.

### 5.5 Appeal

**High**: it sells relief at the moment of loss. Even with parity, it is the item most open to a fairness complaint.

### 5.6 Parts touched (alley code and world)

**None of the world or the alley.** The runner is moved by the server code that already places them
(`placeAtImpact`, `recoverFromCapture`, `ChaseService.luau:310`); the wall is a record clients draw (`RunState` /
`RunSync`, `WallVisual.luau`), so a different wall start in a new `RunState` is enough. Code: `ChaseService.luau` (hold
window before `recoverFromCapture`), `RunLogic.luau` (a new legal edge `Resolved -> Escape` used only by revive;
`SocialLogic.noteRun` and the listeners must fire once, after the window ends), `StoreLogic.luau`, `StoreService.luau`,
`ChaseHud.luau`, `tests/node/mirror.js`, `Types.luau`. `StoreLogic.clean` fills defaults for missing `store` keys, so a
`Config.Data.Version` bump is probably not needed (to confirm when building).

## 6. Longer boosts

The existing income timer (stacked up to 24 h) is the only boost that stays; it needs the shared-timer change below.

| Candidate | Verdict | Reason |
|---|---|---|
| **Income 3 Hours** (`income_3h`) | **Offer, 199 Robux** | Not a config-only row: `StoreLogic.income` multiplies every active `timedIncome` product (`StoreLogic.luau:131`) and `applyProduct` keeps one timer per product key, so two income products would run at 4x with separate 24 h caps. Required change: both rows carry `Timer="income"`; `applyProduct` adds seconds to the shared `store.timed.income`, one cap (`TimedBoostMaxSeconds`) applies, and `StoreLogic.income` applies the multiplier **once per distinct timer** (and the snapshot reads `timedLeft` by timer). No live data exists yet (nothing is sold), so no migration; if any `timed.income_hour` entry exists, fold it into `timed.income` taking the later end. Result: 3 hours of the same 2x, never 4x, adding to the same 24 h pool. Fields: `Kind="product"`, `Effect="timedIncome"`, `Timer="income"`, `Value=2`, `Seconds=10800`, `Enabled=false`, `Id=nil`, `TargetPrice=199`. Balance: same as the existing hour, longer; 16% off 3 x 79. Rule risk: low. Appeal: medium. Parts touched: none of the alley; `Config.Products`, `StoreLogic`, `StoreClient` countdown. |
| **Power Hour** | **Rejected** | Doubling spit power reaches farther zones and rarer creatures for payers only. Free players cannot get the same at the same rate. |
| **Calm Wall Hour** | **Rejected** | A slower wall means more escapes for payers only. |
| **Speed Hour / 3-hour Speed or Power packs** | **Not added** | Same reason. (`speed_hour` and `double_speed` already exist in the catalog; see section 11.) |
| **Luck Hour** | **Rejected** | A paid luck boost changes odds, which `STORE-GO-LIVE.md` 2.1 and M1 treat as a paid random item; it would need odds disclosure and PolicyService gating. |

Compliant alternative for players who want to "spend to feel stronger": the cosmetic styles in section 4.

## 7. Gifting, double rewards, streak saver

### 7.1 Gifting to friends (cosmetics only), with a durable path

Payment and delivery are **two separate steps**, so a failed save or a missing friend can never lose the gift:

1. **Buy a gift credit** (developer product). The server first saves a **gift intent** in the buyer's profile
   (`store.giftIntent = { id, key, at }`, one open intent at a time; a second prompt is refused while one is open) and
   only then calls `PromptProductPurchase`. The `ProcessReceipt` for that product turns the open intent into a
   **gift credit** `store.giftCredits[PurchaseId] = { key }`. It uses the existing receipt log, so it is granted once and
   the buyer is saved before the receipt is acknowledged. The receipt is tied to its intent by the product key plus the
   open intent id, not by anything in memory; if no intent is open the credit is still granted and can be sent later.
2. **Send the credit** (a free action, no Robux), **online only**: the friend must be a friend (`IsFriendsWith`) in the
   same server with a loaded, writable profile. The existing creature gift cannot be reused as is
   (`SocialService.luau:674` needs a live target; `SocialLogic.prepare/apply` reserve and remove *inventory items*, not
   `store.giftCredits`). The build adds a **credit transfer** next to it with a durable state machine:
   - `held` -> **reserve**: the buyer's credit becomes `reserved = { to = friendId, txn, at }` and the buyer is **saved**
     first; a reserved credit cannot be reserved again, sent again, redirected or redeemed.
   - **deliver**: the friend's profile gets `cosmetics[id] = true` and `store.giftsIn[creditId] = true` (idempotent: a
     repeat is a no-op) and is saved.
   - **consume**: only after the friend's save is confirmed, the buyer's credit is deleted and saved.
   - **recovery is roll-forward only; there is no abort fence.** A reserved credit is bound to one friend and one
     `txn`. The abort-list idea from the previous draft is dropped: the friend's `UpdateAsync` cannot atomically read a
     list stored on the buyer's key, and `DataService.saveWithin` lets a timed-out write land later, so a fence across
     two profiles cannot be made safe.
     - Delivery is **idempotent on the recipient** (`giftsIn[creditId]` plus `cosmetics[id]`), so repeating it, or a late
       first write landing after a retry, produces the same state. That is what makes retry safe.
     - On a failed, timed-out or unknown result the reservation **stays**. Recovery retries delivery to the **same
       friend** with the same `txn` whenever both are online, until the friend's save is **acknowledged**; then the
       credit is consumed. The buyer cannot redirect, resend or redeem a reserved credit, so one credit can never reach
       two people.
     - Consume needs a stored proof: the acknowledgement of a friend save that contains the marker (see DataService
       changes below), or a durable read of the friend's profile that shows `giftsIn[creditId]`.
     - **There is no automatic release, ever.** A reserved credit stays bound to the same friend and `txn` until
       delivery is proven. Reservation age, an observed expired lease or an absent marker never prove that a pending or
       retried write cannot land later (`DataService.saveUnlocked` does not reject an unchanged session just because its
       lease timestamp expired), so none of them can free the credit to go to someone else. The buyer sees "sending to
       <friend>"; the credit is delivered when the friend is next online with an acknowledged save.
     - **Accepted cost:** if the friend never returns, the credit stays reserved for that friend. The paid gift is
       cosmetic and was meant for them, so this is a small loss. A manual release by the owner (outside the game, from
       durable proof) is the only other path and is not designed here. A recipient-side atomic protocol that could allow a
       safe release was considered and not proposed, because it needs recipient-side transactions that DataService does
       not offer.
   - **DataService changes this needs** (named, not designed in detail): (1) a per-save result that distinguishes
     "acknowledged and landed" from "timed out, may still land" (today `saveWithin` abandons the wait but the write can
     land later); a timed-out save is treated as unknown, never as failed; (2) a read-only fetch of another user's stored
     profile without taking the lease (to prove an already-delivered marker for consume after a crash; never to release). These are the
     riskiest part of the gift build, which is why it is sized M to L.
   Required recovery tests (Node mirror plus a Studio spec): friend save times out then lands late after a retry (one
   delivery, credit consumed once); friend save times out then fails and the retry succeeds; friend save times out and
   the friend never returns (credit stays reserved, cannot be sent elsewhere or redeemed, even after days); a retry after the credit is already old times out and a later recovery sees no marker and an expired lease (still reserved); marker read fails (reservation
   kept); buyer save fails after reserve; buyer leaves during
   delivery; friend leaves mid-write; repeat delivery with the same `txn` (no-op); two sends of one credit (second
   refused); crash between the friend's acknowledged save and the buyer's consume (next join consumes, no duplicate).
   Offline delivery is **not** designed (it would need a mailbox entry kind, a recipient-side claim and an offline
   profile write); it is out of scope, and a credit simply waits until the friend is online with the buyer.

If the friend leaves, nothing is lost: the gift stays as an unsent credit in the buyer's Store panel, which the Hub
description states ("a gift you have not sent yet stays with you"). A credit can also be redeemed by the buyer for
themselves. This replaces the earlier "grant the buyer silently" idea.

| | |
|---|---|
| **Price** | `gift_neon_sunset` 99, `gift_pixel_pulse` 99, `gift_cherry_blossom` 149, `gift_trail_set` 249 |
| **Type** | Developer products (consumable for the buyer) |
| **Fields** | `Kind="product"`, `Effect="giftCosmetic"`, `Value="neon_sunset"` (or a list), `Enabled=false`, `Id=nil`, `TargetPrice`; profile fields `store.giftIntent`, `store.giftCredits` (with `held`/`reserved` state), `store.giftsIn`. |
| **Balance** | None (cosmetic). |
| **Roblox-rule risk** | **Medium.** Gifting is not native for products; the two-step design keeps the receipt idempotent and recoverable. Friends only, rate limited like `StoreService`. Re-read the developer-product policy before building. |
| **Appeal** | **Medium-high.** |
| **UI placement** | The existing Store panel: a "Gift" button beside each cosmetic row and a "Gift credits" row with "Send" and "Use myself". The friend sees a notice through the existing `SocialAnnounce` toast. No new screen and no mailbox use. |
| **Parts touched** | None of the alley. `StoreService`, `StoreLogic`, `SocialService` (a credit-send action), `SocialLogic` (credit transfer state machine), `StoreClient`, and the client that shows `SocialAnnounce` (`SocialClient.luau`). |

### 7.2 Paid double rewards on the daily and login rewards

**Does not fit, not offered.** The login, playtime and chest payouts are cash and income seconds
(`EventsLogic.payout`, `EventsLogic.luau:96`). Cash buys the Mutation Machine, a random outcome, so paying Robux for
more of it is the same indirect paid-random path that M1 blocks for `cash_pack`. It could return only after M1(b)
(region gating) is built, and it would double the Money and Seconds part only, never Shards. No product key, no
Dashboard item.

### 7.3 Streak saver

**Not offered.** Same cash reasoning is not the issue here (it adds no cash); the reasons are that it sells fear of losing
a streak to a young audience, protects a small payout, and needs new state. If agent_reco overrules, give every player a
free save a week first. No product key, no price, no Dashboard item.

## 8. Season pass (outline only)

- **Shape.** An 8-week season, 30 levels, a free and a premium track. Levels come from things players already do (spits,
  escapes, missions) via the same records as `Config.DailyMissions`. **Rewards are fixed, visible in advance, and
  contain no cash and no income seconds** (so Robux cannot fund the Machine): exclusive spit styles and trails, titles,
  and badges only. No random rewards, no Robux level skips.
- **Price.** **399 Robux**, a developer product (`season_premium`) that sets `profile.season.premium = "s1"`, so one
  product is reused each season.
- **Fields (new).** `Kind="product"`, `Effect="season"`, `Season="s1"`, `Enabled=false`, `Id=nil`, `TargetPrice=399`;
  rewards in a new `Config.SpitSeason` table. Do not name it `Config.Seasons` (it holds the date-based holiday boosts,
  `Config.luau:2275`).
- **UI placement.** A **"Season" tab inside the existing Events panel** (`EventsClient.luau:281` already has the tabs
  Daily, Quests, Calendar, World, built with `PanelKit`). No new panel. Buying uses the existing Store panel row.
- **Balance.** Cosmetic only.
- **Roblox-rule risk.** **Medium.** Expiring rewards pressure children; plan a catch-up path (the missed season's trail
  returns later in the shop) and show the premium contents before purchase.
- **Appeal.** **High** for engaged players; the largest build.
- **Parts touched.** None of the alley. `EventsLogic` progress hook, `EventsClient` tab.

## 9. Ranked build order

All steps ship disabled. Each step ends with `npm test` green **with the alley guard hashes unedited**.

| # | Build | Size | Why this order |
|---|---|---|---|
| 1 | **Trails and Rookie Kit** (section 4, 3.1): new styles with an entitlement-only unlock, passes, bundle and one-time grant support | **M** (about 3 to 5 days) | No pay-to-win, uses the path `galaxy_spit` already proves, and the 49 Robux kit is the best first purchase. Builds the `Includes`/`Grants`/`Styles` support step 2 reuses. |
| 2 | **Starter Pack, Value Bundle, Value upgrade** (3.2, 3.3) | **S to M** (about 2 days after step 1) | Mostly config rows; sells the existing passes as sets. |
| 3 | **Gift cosmetics** (7.1) | **M to L** (about 5 to 7 days, durable credit transfer with recovery tests) | Pure cosmetic and extends step 1; follows the pattern of the existing durable transfer but is new code. Chosen before Second Wind because it has no fairness question. |
| 4 | **Income 3 Hours** (section 6) | **S** (about 1 day) | One config row plus the shared-timer change in `StoreLogic`; Node mirror tests for the stacking. |
| 5 | **Second Wind** (section 5), only if agent_reco accepts the free-parity rule | **L** (about 1.5 to 2 weeks with the balance simulation) | Highest appeal, but touches the run state machine and carries the fairness risk. |
| 6 | **Season pass** (section 8) | **XL** | Outline only; do after the shop has data. |

Not planned: Power Hour, Calm Wall Hour, Luck Hour, speed packs, paid daily double, streak saver, separate impact effects.

## 9.1 What was built (mission "Spit shop build, part one", ASK-64, ASK-65, ASK-66)

Every row ships `Enabled=false`, `Id=nil`, `RulesVerified=0`. No ID, no publish, no Robux, alley untouched, guard hashes unedited.

- **Step 1 (ASK-64): trails and Rookie Kit.** Four paid spit styles (`neon_sunset`, `pixel_pulse`, `cherry_blossom`, `candy_pop`) that unlock by entitlement only, Trail Set 249, Rookie Kit 49. Bundles carry `Styles`, `Includes` and one-time `Grants` (`store.granted`); a refund revokes what no other owned pass covers.
- **Step 2 (ASK-65): Starter Pack 329, Value Bundle 999, Value Upgrade 749.** `Needs` / `Unless` gating, a bundle whose parts are all owned is hidden, the snapshot lists `parts`, row text and visibility live in `StoreRow.luau`. `TargetPrice` on the twelve singles.
- **Step 4 (ASK-66): Income 3 Hours** (`income_3h`, 199, `timedIncome`, 10800 s). Both income rows carry `Timer="income"`. `applyProduct` and the one-time grants add seconds to one shared `store.timed.income` under the single `TimedBoostMaxSeconds` cap; `StoreLogic.income` (and `speed`) multiplies once per distinct timer; the snapshot reads `timedLeft` by timer; `StoreLogic.clean` folds an old `timed.income_hour` entry into `timed.income` (later end wins), no data version bump. A speed hour keeps its own timer. Node mirror tests cover stacking (1 h + 3 h = 4 h), the 24 h cap across both, x2 never x4, the fold-in, pack grants on the shared timer, and the speed hour; the same checks are in `Store.spec.luau`. `StoreClient` needed no change (it already shows the snapshot's `timedLeft`).

Decisions kept: the existing boosts (`double_power`, `double_speed`, `speed_hour`) stay as they are and are not bundled; Second Wind stays in the plan but is built last (step 5); no cash is sold for Robux (cash packs and daily double stay out until M1).

## 10. Creator Dashboard items agent_reco would need to create

**Nothing was created.** Prices are proposals; descriptions follow `STORE-GO-LIVE.md` section 5 (no price, no
"chance"/"lucky"/"mystery", say what resets or stacks). Developer products need regional pricing opt-in. The existing
singles from `STORE-GO-LIVE.md` 5.1 and 5.2 must exist before the bundles that include them.

| Build | Hub type | Name | Proposed price | `Config.Products` key |
|---|---|---|---|---|
| 1 | Game pass | Rookie Kit | 49 | `rookie_kit` |
| 1 | Game pass | Neon Sunset | 99 | `neon_sunset` |
| 1 | Game pass | Pixel Pulse | 99 | `pixel_pulse` |
| 1 | Game pass | Cherry Blossom | 149 | `cherry_blossom` |
| 1 | Game pass | Trail Set | 249 | `trail_set` |
| 2 | Game pass | Starter Pack | 329 | `starter_pack` |
| 2 | Game pass | Value Bundle | 999 | `value_bundle` |
| 2 | Game pass | Value Bundle Upgrade | 749 | `value_upgrade` |
| 3 | Developer product | Gift: Neon Sunset | 99 | `gift_neon_sunset` |
| 3 | Developer product | Gift: Pixel Pulse | 99 | `gift_pixel_pulse` |
| 3 | Developer product | Gift: Cherry Blossom | 149 | `gift_cherry_blossom` |
| 3 | Developer product | Gift: Trail Set | 249 | `gift_trail_set` |
| 4 | Developer product | Income 3 Hours | 199 | `income_3h` |
| 5 | Developer product | Second Wind | 29 | `revive_1` |
| 5 | Developer product | Second Wind x3 | 69 | `revive_3` |
| 6 | Developer product | Season Pass (premium track) | 399 | `season_premium` |

Totals: **8 game passes** and **8 developer products** on top of the 16 already planned. Icons: 512x512, no text that
disagrees with the description, no real brands, no Robux logo. Candy Pop is sold only through the Rookie Kit. Never
delete a product that has sold.

## 11. Open decisions for agent_reco

1. The single prices in section 2 (all discount claims follow them).
2. `Config.Store` says nothing is discounted; bundles are discounted by definition. May that be relaxed?
3. Second Wind: accept the free-parity rule (3 uses a day for everyone; free route is first spit, 5 and 15 minutes of play), or drop it.
4. The catalog already contains `double_power`, `double_speed` and `speed_hour`, which fail the rule in this plan. This
   plan does not bundle them; keep, rename as "boosts" or remove is a separate call.
5. Cash paid with Robux (daily double, season cash) stays out until M1 is resolved.

## 12. Not checked

- No code ran and no Studio test was done; this is a design. Whether `StoreLogic.clean` avoids a `Config.Data.Version`
  bump for new `store` fields was read, not tested. That the last zone bound is `math.huge` was read from
  `WorldData.luau:190` and `Config.Rarity`, not run.
- Roblox rules were taken from `docs/STORE-GO-LIVE.md`, not re-read from a signed-in Creator Hub. Gifting, discount
  wording, expiring-reward pressure toward minors and Subscriptions need a fresh read before building.
- The credit transfer is a new design modelled on the `SocialLogic` transfer; its recovery paths were not prototyped.
- The revive success rate, the gap length and the prices are starting values, not simulated or market-tested.
- The look of the new trail kinds (`comet`, `pixel`, `petals`, `candy`) was not prototyped.
- The doc was not rendered in a browser; table column counts were checked by script.
