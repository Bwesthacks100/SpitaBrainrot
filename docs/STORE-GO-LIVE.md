# Store go-live review (ASK-57)

Scope: review of `Config.Products` (16 entries: 10 game passes, 6 developer products) as of the ASK-56 branch
(commit 8e9a599, PR #22 not yet merged). Nothing was enabled, no IDs were assigned, nothing was published or
bought. Code was not changed. `Config.Store.RulesVerified` stays `0`.

Sources read for the rules (re-read them on the day you launch; Roblox changes them):
[Paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items),
[Developer products](https://create.roblox.com/docs/production/monetization/developer-products),
[Regional pricing](https://create.roblox.com/docs/production/monetization/regional-pricing).
I could not check them through a signed-in Creator Hub, so every "verify in the Hub" line below is for the owner.

## 1. Verdict

The store code is safe to ship as written (server-authoritative, idempotent receipts, disabled by default). The
catalog itself has **one real policy risk**: Cash Pack sells cash, and cash buys the Mutation Machine, which is a
random outcome. That makes the machine a *paid random item through in-game currency*. See M1. Everything else is
disclosure and setup work.

## 2. Findings per rule

### 2.1 Paid random items
Rule: if Robux (or an in-game currency bought with Robux) can buy a random outcome, you must show every possible
outcome with its numeric odds before the spend, and respect `PolicyService:GetPolicyInfoForPlayerAsync(player)
.ArePaidRandomItemsRestricted` (the player must not reach the generator in restricted regions). Also check
`IsPaidItemTradingAllowed` for items that can be traded.

- No product is random. Every product has a fixed effect (tier count, multiplier, fixed $25,000, fixed 3600 s).
  Config comments, `StoreClient` and the descriptions agree. Pass.
- **Cash Pack (`cash_pack`) feeds a random sink.** `ProgressionLogic.machine` takes `profile.money`, costs
  `MachineCostFactor x sale price` (min 250), fails 25% of the time and otherwise rolls a mutation from fixed odds.
  Cash bought with Robux therefore buys a random outcome. Odds are already shown in the UI
  (`ProgressionClient.luau:405-410`), which satisfies the disclosure half. The region half is **not implemented**:
  no `PolicyService` call exists anywhere in `src`. Requirement before Cash Pack is enabled: see M1.
- Other cash sinks are deterministic upgrades and shop purchases. Luck/Mutation upgrades raise odds of *free*
  rolls, but they are bought for a fixed price, not a random one. Pass.
- **Creature features, are they paid random rewards?**
  - Catching a creature (`ChaseService.luau:364`, `EconomyMath.rollOutcome`): rarity comes from the zone reached
    by distance, a Luck jackpot (+1 rarity) and a Mutation roll. The spit is free; no Robux or Robux-bought
    currency is spent *per roll*. Not a paid random item.
  - Paid items that change the inputs: Double Power, Double Speed, Speed Hour, Quantum and tier skips raise how far
    you get, so they raise the rarity pool. No paid item changes odds directly, and nothing sells a roll. This is a
    pay-for-advantage design, not paid randomness. Still disclose it in the descriptions (see 2.2).
  - Mutation Machine: **paid random if cash is purchasable** (above). Free-only until Cash Pack is on.
  - Fusion (3 identical creatures, `FuseCount`): fixed ladder, not random. Pass. Daily/calendar/playtime rewards
    are fixed (Config comment: "never random, nothing for sale"). Pass.
  - Spit styles `SpitStyleBonus` (Luck/Mutation +%): off (`SpitBonusEnabled = 0`), earned, and Galaxy Spit has no
    bonus row, so it stays cosmetic. Pass.
  - Trading/gifting (`SocialService`): creatures are tradeable. Machine-mutated creatures bought indirectly with
    Robux could be traded, so `IsPaidItemTradingAllowed` applies to them. Tie this into M1.

### 2.2 Disclosure of what players get
Rule: the store listing and in-game UI must say what the player gets and must not mislead.
- Tier products: description says tiers skip requirements, **reset on rebirth** and overflow is saved. Good. The
  reset is the thing most likely to cause refund complaints; put it in the Roblox product description as well
  (see section 5), because the Roblox prompt shows only the Roblox description.
- Timed products: say "one hour". Needs also: stacks up to 24 h (`TimedBoostMaxSeconds`) and the timer runs while
  offline? Code uses `os.time` server clock so it counts down offline. Say so in the description.
- Cash Pack "Always the same amount" is good wording.
- Double Power / Double Speed / Double Money: say what is doubled (spit power level / speed level, not distance),
  and that rebirth keeps the pass. Current in-game text is accurate; the Quantum text states it does not double
  running speed or spit power. Good.
- Prices are not shown in the general Store window (`StoreClient`), only the Roblox prompt and the Quantum offers
  show them (`QuantumOffers` reads `PriceInRobux` from Roblox). That is the safe direction for regional pricing
  (no hard-coded number can disagree with the prompt). Pass.
- Disabled products read "Not available yet" and have no buy button. Pass.

### 2.3 Regional pricing
- Passes: Regional Pricing is on by default (managed pricing). Developer products: **opt-in**; the owner sets a
  default price and Roblox adjusts per region.
- `TargetPrice` exists only for the four Quantum entries (1499 / 149 / 359 / 449). It is documentation, not read by
  any purchase path (grep shows no other use). Do not rely on it as the live price.
- `QuantumOffers` "Best value" compares Roblox-returned prices, so it stays correct under regional pricing.
  It calls `GetProductInfoAsync` on the client with `pcall`; a failure only hides the buy button. Pass.
- Pick one default price per product in the Hub; do not put prices in descriptions (they would go stale and
  differ by region).
- Pricing note for the owner: tier_4 at 449 vs tier_1 x4 = 596 and tier_3 + tier_1 = 508, so "Best value"
  holds. Recheck if any default price is changed.

### 2.4 Receipts (developer products)
Reviewed `StoreService.process` and `StoreLogic.processReceipt`.
- Passes never go through `ProcessReceipt`; ownership is re-read with `UserOwnsGamePassAsync` on join and after
  `PromptGamePassPurchaseFinished`. A refund is picked up on next join. Pass.
- Idempotent by `PurchaseId`, log never trimmed, profile deep-copied and restored on failure, saved *before*
  `PurchaseGranted`, `NotProcessedYet` for no player / read-only profile / save failure. Good. Roblox now checks
  `ProcessReceipt` behaviour and stops surfacing a product outside the game if it keeps failing, so these paths
  matter for discoverability, not only correctness.
- Risk R1: a receipt for a product that is later set `Enabled = false` (or whose RulesVerified is reset) returns
  `NotProcessedYet` forever (`availability` is checked in `processReceipt`). Roblox will redeliver it on every
  join and the player never gets what they paid for. Rule for the owner: never disable or remove a product that
  has sold; if one must stop selling, un-list it in the Hub and leave `Enabled = true`.
- Risk R2: `receipts` grows by one entry per purchase forever. Fine for launch volume; note for DataStore size
  (4 MB value limit) if a player buys hundreds of products.
- Duplicate receipts return `granted` without re-saving. This is correct only if the original grant was saved.
  `markReceipt`/`receiptPending` guard it (prompt is refused while a receipt is pending). Pass.
- The server does not check the `CurrencySpent` on the receipt against anything. Not needed.
- Prompt abuse: server-side cooldown 5 s, rate limiter, `tier_cap` check. Pass. The client never sends an id.

## 3. Must change before launch

| # | Item | Why | Blocks |
|---|------|-----|--------|
| M1 | Either (a) keep `cash_pack` out of the launch catalog, or (b) gate the Mutation Machine (and any trade of machine-mutated creatures) with `PolicyService:GetPolicyInfoForPlayerAsync` `ArePaidRandomItemsRestricted` / `IsPaidItemTradingAllowed`, checked on the server per player, with a clear "not available in your region" message. Odds UI already exists. | Cash bought with Robux buys a random outcome. | `cash_pack` only |
| M2 | Owner sets `Config.Store.RulesVerified = 1` only after the checklist in section 4 passes. This is an owner action, not a worker one. | Code refuses all purchases otherwise. | Everything |
| M3 | Put the full description from section 5 in the Hub for every item (reset on rebirth, stacking, what is *not* doubled). | The Roblox prompt shows only Hub text. | Tier products, boosts |
| M4 | Add a rule to the release notes: products that have sold are never disabled (R1). | Receipt stuck forever. | Process |
| M5 | Confirm in the Hub that every ID is for *this* experience, then copy IDs into Config only through the table in section 6. | Wrong-experience ID makes `UserOwnsGamePassAsync` false for everyone. | Everything |

Not required by policy, recommended: add a "Not sold for Robux in your region" fallback text for the machine; show
the Roblox price in the Store window by reusing the `QuantumOffers` price lookup.

If you choose M1(a), leave `cash_pack` `Enabled = false` and skip its row in section 5. No code change is then
needed.

## 4. Pre-flight checks for the owner (before `RulesVerified = 1`)

1. The listed policy pages above still say what section 2 says (odds disclosure, PolicyService field names,
   regional pricing defaults).
2. M1 resolved.
3. Experience is published, you are the owner (or group with Robux-earning permission), and the 13+ / monetization
   eligibility shows in Creator Hub > Monetization.
4. Each item below exists in the Hub for the right experience; each *pass* is On Sale; each *developer product* is
   created (and Listed only if you want it sold outside the experience; ProcessReceipt is implemented).
5. Regional pricing: passes default on; developer products opted in with a default price (section 5).
6. Hub names/descriptions match section 5 exactly; icons uploaded and moderated.
7. Hand over to task #2 (real-money test plan) before enabling anything in a public server.

## 5. Owner checklist: what to create

Create everything under Creator Hub > the experience > Monetization. Names are short; descriptions are what the
Roblox prompt shows (max about 1000 chars; these are short). Icons: 512x512 PNG, no text that disagrees with the
description, no real brands, no Robux logo, no "free", no price. Use the matching game art (the Quantum offers use
the Quantum Treadmill model render). Prices are *defaults*; Roblox adjusts regionally. Quantum prices are the
`TargetPrice` values in Config; the other six pass prices and three product prices are **owner decisions, left
blank here on purpose** (the code has no target for them).

### 5.1 Game passes (10)

| Key | Name | Description | Default price | Icon notes |
|-----|------|-------------|---------------|-----------|
| quantum | Quantum Treadmill | Permanent. Auto-equipped. 2x treadmill speed LEVEL gain, stacking with rebirth. Does not double running speed or spit power. Free training and all 20 tiers stay free. | 1499 | Render of the Quantum Treadmill, neon rails visible |
| vip | VIP | A VIP title and +10% income, permanent. | owner | Gold crown/badge |
| double_money | Double Money | Pads earn twice as much. Permanent. | owner | Cash stack with x2 |
| double_power | Double Power | Your spit power level counts twice, so spits can travel farther. Permanent. Creature odds per zone do not change. | owner | Spit with x2 |
| double_speed | Double Speed | Your runner speed level counts twice. Permanent. | owner | Runner with x2 |
| auto_collect | Auto Collect | Pad cash is collected for you. Permanent. | owner | Magnet over a pad |
| storage | Extra Storage | Room for 25 more creatures. Permanent. | owner | Crate with +25 |
| base_slots | Extra Pads | Four more display pads in your base. Permanent. | owner | Four pads |
| galaxy_spit | Galaxy Spit | The Galaxy spit style. Cosmetic only, no bonus. | owner | Galaxy spit trail |
| offline_boost | Offline Boost | Earn 25% more while you are away. Permanent. | owner | Moon/clock |

### 5.1b Trail styles and the Rookie Kit (ASK-64, step 1 of `docs/SPIT-SHOP-PLAN.md`)

Five more game passes. All ship `Enabled = false`, `Id = nil`; `Config.Store.RulesVerified` stays `0`. Prices are the
owner's decisions (agent_reco) and live only in `TargetPrice` (documentation, never read at runtime).

| Key | Name | Description | Default price | Icon notes |
|-----|------|-------------|---------------|-----------|
| neon_sunset | Neon Sunset | The Neon Sunset spit style. Cosmetic only, no bonus. | 99 | Orange-pink comet trail |
| pixel_pulse | Pixel Pulse | The Pixel Pulse spit style. Cosmetic only, no bonus. | 99 | Square pixel blocks |
| cherry_blossom | Cherry Blossom | The Cherry Blossom spit style. Cosmetic only, no bonus. | 149 | Drifting pink petals |
| trail_set | Trail Set | Three spit styles: Neon Sunset, Pixel Pulse and Cherry Blossom. | 249 | The three trails together |
| rookie_kit | Rookie Kit | The Candy Pop spit style, sold only here, and one Income Hour: double income for one hour, once. | 49 | Candy bubbles with a clock |

Notes:
- A bundle (`Effect = "bundle"`) is its own game pass. The server turns `Styles` into `profile.cosmetics`, applies
  `Grants` once (flag `store.granted["<pass>/<grant>"]`, so a re-sync, rejoin or refund-then-rebuy never repeats
  them) and, for `Includes`, counts the listed passes as owned.
- **Bundles may cost less than their parts**, but the discount must be true against the live single prices (they are
  regional) and **no text prints a "% off" number** (name, description, Hub text). `tests/node/store.test.js` checks the
  catalog text for this. Singles and bundles stay separate passes; a refunded pass takes its styles back on the next join
  unless another owned pass or a free reward still gives them.
- Paid styles are entitlement-only: no spit distance unlocks them (`WorldData.spitStyles[].paid`), and none has a
  `SpitStyleBonus` row, so they never change distance, wall, luck or mutation.
- Candy Pop is not sold on its own: do not create a pass for it.

### 5.1c Starter Pack and Value Bundle (ASK-65, step 2 of `docs/SPIT-SHOP-PLAN.md`)

Three more game passes, all `Enabled = false`, `Id = nil`, `RulesVerified = 0`. Prices are agent_reco's reference prices in `TargetPrice`.

| Key | Name | Contents | Default price |
|-----|------|----------|---------------|
| starter_pack | Starter Pack | Auto Collect, Extra Storage, one Income Hour (once) | 329 |
| value_bundle | Value Bundle | Double Money, VIP, Auto Collect, Offline Boost, Extra Storage, Extra Pads, Galaxy spit | 999 |
| value_upgrade | Value Upgrade | The Value Bundle minus Auto Collect and Extra Storage; for Starter Pack owners | 749 |

Notes:
- Never in a bundle: Cash Pack, Double Power, Double Speed, Speed Hour.
- `Needs` / `Unless` (optional Config fields): Value Upgrade needs Auto Collect and Extra Storage (through the pack or the singles); Value Bundle is hidden from players who have both, so nobody pays 999 after the pack. Anything whose `Includes` are all owned is hidden too (Starter Pack after both passes). The server answers a hidden prompt with `not_needed`.
- Ownership by inclusion: the pass lookup follows `Includes`, so owning a bundle and a part never stacks an effect. The pack's Income Hour is granted once per pack (Rookie Kit plus Starter Pack gives two hours).
- Reference single prices (`TargetPrice`): double_money 399, vip 249, auto_collect 199, offline_boost 199, storage 149, base_slots 149, galaxy_spit 149, income_hour 79, speed_hour 79, double_power 299, double_speed 299, cash_pack 99. No text prints a "% off" number.

### 5.2 Developer products (6)

| Key | Name | Description | Default price | Icon notes |
|-----|------|-------------|---------------|-----------|
| tier_1 | +1 treadmill tier | Bypasses cash and speed requirements for one treadmill tier. Applied tiers RESET on rebirth. If you are at the cap, the tier is saved for your next rebirth. | 149 | Treadmill with +1 |
| tier_3 | +3 treadmill tiers | Same as +1, for three tiers. Applied tiers RESET on rebirth. | 359 | Treadmill with +3 |
| tier_4 | +4 treadmill tiers | Same as +1, for four tiers. Applied tiers RESET on rebirth. | 449 | Treadmill with +4 |
| income_hour | Income Hour | Double income for one hour. Counts down while you are offline. Buying again adds an hour, up to 24 hours in total. | owner | Cash with clock |
| income_3h | Income 3 Hours | Double income for three hours. Counts down while you are offline. Shares one timer with Income Hour: buying either adds its time to the same clock (income is doubled once, never four times), up to 24 hours in total. | owner (199 target) | Cash with a 3 clock |
| speed_hour | Speed Hour | Double speed level for one hour. Counts down while you are offline. Buying again adds an hour, up to 24 hours in total. | owner | Runner with clock |
| cash_pack | Cash Pack | A fixed $25,000 of in-game cash. Always the same amount. (Do not create until M1 is decided.) | owner | Cash pile |

Notes for the owner when creating them:
- Tier products: purchase is refused by the server when it would exceed tier 20, so a player cannot waste Robux on
  an over-cap tier.
- Do not name or describe anything as a "chance", "lucky", "mystery" or "box".
- Developer products: enable regional pricing (opt-in) when you create them; leave them unlisted outside the
  experience until task #2's test has passed, because ProcessReceipt needs to be live and verified first.
- Never delete a developer product that has sold (R1).

## 6. ID table (fill in; do not commit real IDs until task #2 starts)

| Key | Kind | Hub name | Real ID | Enabled? | Notes |
|-----|------|----------|---------|----------|-------|
| quantum | pass | Quantum Treadmill | | | |
| vip | pass | VIP | | | |
| double_money | pass | Double Money | | | |
| double_power | pass | Double Power | | | |
| double_speed | pass | Double Speed | | | |
| auto_collect | pass | Auto Collect | | | |
| storage | pass | Extra Storage | | | |
| base_slots | pass | Extra Pads | | | |
| galaxy_spit | pass | Galaxy Spit | | | |
| offline_boost | pass | Offline Boost | | | |
| neon_sunset | pass | Neon Sunset | | | |
| pixel_pulse | pass | Pixel Pulse | | | |
| cherry_blossom | pass | Cherry Blossom | | | |
| trail_set | pass | Trail Set | | | |
| rookie_kit | pass | Rookie Kit | | | |
| starter_pack | pass | Starter Pack | | | |
| value_bundle | pass | Value Bundle | | | |
| value_upgrade | pass | Value Upgrade | | | |
| tier_1 | product | +1 treadmill tier | | | |
| tier_3 | product | +3 treadmill tiers | | | |
| tier_4 | product | +4 treadmill tiers | | | |
| income_hour | product | Income Hour | | | |
| income_3h | product | Income 3 Hours | | | |
| speed_hour | product | Speed Hour | | | |
| cash_pack | product | Cash Pack | | | |

When the IDs are in: set each `Id`, set `Enabled = true` one product at a time as task #2 verifies it, and set
`Config.Store.RulesVerified = 1` last. `tests/node/store.test.js` asserts `RulesVerified == 0` and all-disabled; that
test must be updated deliberately in the same change.

## 7. Not checked

- Live Creator Hub state (no Open Cloud key, see `docs/ask-56/SETUP.md`), so no existing pass/product could be
  listed or compared.
- Roblox's rules were read from the public docs through a search summary, not from a signed-in account, and
  may have changed since.
- No Studio or Marketplace purchase was run (out of scope; task #2).
- Section 5 prices for the non-Quantum items are intentionally unset.
