# Real-money test plan (ASK-57, task 2 of 2)

For the **owner**, to run once the pass and product IDs exist. It builds on [STORE-GO-LIVE.md](STORE-GO-LIVE.md)
(rules review, descriptions, ID table in its section 6). Nothing here was run: no purchase, no publish, no code
change. All 16 catalog entries (`Config.Products`) are still `Enabled = false`, `Id = nil`, and
`Config.Store.RulesVerified = 0`.

Words: **pass** = game pass (`Kind = "pass"`, ownership re-read with `UserOwnsGamePassAsync`); **product** =
developer product (`Kind = "product"`, granted in `ProcessReceipt`). Test ids are `P-` (passes), `T-` (tier products),
`H-` (timed), `C-` (cash), `F-` (failure cases), `D-` (DataStore).

## 1. Prerequisites and safety

1. **Separate private test experience** (own universe, own root place), as in
   [PRIVATE-TEST-PLACE-PLAN.md](PRIVATE-TEST-PLACE-PLAN.md). Create the 16 passes/products **in that experience**,
   not in production. IDs are per experience, so test IDs are thrown away and the production IDs are copied in
   later (section 9, step 5). Access: Play only for the named test accounts.
2. **Test accounts**: at least two (A for the purchases, B as the second account for the two-server and
   session-lock checks). Each must be allowed to buy (13+, payment/Robux available). Use fresh accounts or ones
   whose data you can lose; never a real player's.
3. **Spending**: Roblox does **not** refund Robux spent in a test. Each purchase below costs its Hub price. Before
   any purchase the owner sets the account spending limit (Roblox account Settings > Parental/Spending controls)
   to an amount that covers the budget in section 2 and no more.
4. **Prices**: put a **cheap default price** on each test item in the test experience (the Hub minimum is a few
   Robux). Price does not matter to the code. Keep the real prices for production.
5. **Rules**: STORE-GO-LIVE.md section 4 pre-flight is done, and **M1 is decided** (cash_pack). If M1 is
   unresolved, `cash_pack` stays out of the run (C-01 is skipped and marked "Not run: M1").
6. **Builds**: the exact place published to the test experience is built from a clean commit
   (`npm test`, `python3 tools/build_place.py build/<name>.rbxlx`). Record the commit and SHA-256 in the table
   header (section 10). Do not hot-edit the place after the run starts.
7. **Switch products on one at a time** (section 9). Enabling all 16 at once hides which one failed and lets a
   mistake spend Robux on several.
8. Do not run this plan in the public or production experience. Do not enable Studio API access on production.

## 2. Budget

One purchase per row unless the row says otherwise. Fill the `Test price` column in section 10.

| Group | Purchases | Notes |
|-------|-----------|-------|
| 10 passes | 10 | Each is bought once. A pass cannot be bought twice, so a failed test means a refund request or a fresh account. |
| tier_1, tier_3, tier_4 | 4 | T-01, T-02, T-03 once each; T-05 one more `tier_4`. T-04 reuses the tiers already bought. |
| income_hour, speed_hour | 4 | H-01 and H-02 once each, H-03 one more of each (the stack test). |
| cash_pack | 1 | Only after M1. |
| Failure cases | 2 | F-04 and F-06 each buy one `income_hour`. F-01, F-03 and F-08 spend nothing; F-02, F-05 and F-07 reuse earlier purchases. |

Total: **21 purchases** (20 without `cash_pack`). Multiply by your test prices and compare the result with the
spending limit before you start. The 24-hour cap in H-03 is not tested live (it would take 24 buys).

The failure cases use `income_hour`, because its timer shows in the Store window.

## 3. Roles and tools

- Tester A and B each join through the Roblox client of the **published** test place (do not rely on Studio for real
  purchases; use the published place).
- Evidence for every row: a screenshot of the Store window / HUD, and the server log line if one exists. Server
  logs come from the in-game Developer Console (F9 or `/console`), Server Log tab, for the right server.
- Record the server `JobId` from `game.JobId` (print it with the Studio command bar only in Studio; in the live
  server read it from the Developer Console log or any `[Spit]` line that prints it). If you cannot read it, write
  "unknown" rather than guessing.
- Read the profile back (section 8, D-06) when a row says "profile".

## 4. Per-product cases (all 16)

Common steps for **every** row (call them **Steps S**):
1. Product is enabled (section 9), place published, tester joins a fresh server.
2. Open the **Store** window (left menu button "Store", or the Store / Passes / VIP plaza stations).
3. Confirm the entry is **not** marked "Not available yet" and has a buy button.
4. Click buy, confirm in the Roblox prompt. Note Robux balance before and after.
5. Wait for the Store window to refresh (a second or two). Check the **expected result** below.
6. Leave through the menu, wait 10 seconds, rejoin a **new** server. Check the result is still there.

### 4.1 Passes (10)

For a pass the grant comes from a fresh ownership check after `PromptGamePassPurchaseFinished`, not from
`ProcessReceipt`. Passes have no receipts, so the "duplicate receipt" cases do not apply to them.

| Id | Key | Expected result after buy | What to look at | After rejoin |
|----|-----|---------------------------|-----------------|--------------|
| P-01 | `quantum` | Store/Shop offer shows owned. A treadmill station shows the Quantum look and a training tick gives **2x the speed level** compared with the same tier before buying (the tier stays free). Running speed and spit power are **not** doubled. | Speed level gain per treadmill tick, before vs after; treadmill gain text; Quantum nameplate | Still owned, still 2x. Also see P-11 for the rebirth. |
| P-02 | `vip` | VIP title appears (`VIP` player attribute true) and income is **+10%** (`K.VipIncome`). | Income/s on the HUD before vs after | Title and bonus remain |
| P-03 | `double_money` | Pad income is **2x** | Income/s before vs after | Remains |
| P-04 | `double_power` | Spit power level counts **2x** (further spits). Zone creature odds are unchanged | Power stat in the spit UI; spit distance | Remains |
| P-05 | `double_speed` | Runner speed **level** counts 2x | Speed stat | Remains |
| P-06 | `auto_collect` | Pad cash is collected without stepping on pads | Wallet rises with no pad touch | Remains |
| P-07 | `storage` | Storage capacity is **25 higher** | Capacity text in storage | Remains |
| P-08 | `base_slots` | **Four** more display pads in the base | Count of pads in the base | Remains |
| P-09 | `galaxy_spit` | Galaxy spit style appears in the spit style list and is equippable. It has **no** luck/mutation bonus | Spit style list, equip it and spit | Style still listed and owned |
| P-10 | `offline_boost` | Offline earnings are **+25%** | Leave for a known time with a creature placed, compare the "while you were away" cash with a baseline | Remains |

Pass pitfalls to check in each row: (a) the effect applies **without** a rejoin; (b) the price/Hub text matches
the Store description; (c) nothing is granted to the other tester account B in the same server.

### 4.2 Quantum survives a rebirth

| Id | Steps | Expected | Evidence |
|----|-------|----------|----------|
| P-11 | `quantum` is owned (P-01). Note the treadmill gain per tick. Rebirth (Progression window, confirm). After the reset, train again. | Rebirth completes; `treadmillTier` and `spitPlatformTier` reset to 1, speed level resets, **`store.owned.quantum` stays true** (a pass is never reset, `applyReset` in `ProgressionLogic` does not touch `store.owned`). The gain after rebirth is still **2x** the same tier's normal gain (and still stacks with the rebirth bonus). The Quantum offer still shows owned. | Screenshot of gain before and after; profile `store.owned` (D-06) |

### 4.2a Getting a test account to rebirth (needed by P-11, T-04, T-05)

A rebirth needs **$500,000** (`Config.Progression.RebirthMoneyBase`, x6 for each later rebirth, so a second
rebirth on one account needs $3,000,000) **and** a creature caught in zone 12, the Infinity Realm
(`RebirthZone`; the item's `distance` must exceed `ProgressionMath.rebirthZone().lower`, and exclusives do not
count). `cash_pack` ($25,000) does not close that gap. Pick one:

- **(a) Play it.** Grind a fresh account to the cash and the zone-12 catch. Slow, but needs no tooling. Budget
  the time; do it **before** buying the tier/quantum items, or buy them while grinding.
- **(b) Seed the test account's saved profile** (test universe only, account **offline**, Studio API access on as
  in D-06, then off again): read `player_<UserId>` from `SpitBrainrotProfiles`, and in an `UpdateAsync` set
  `profile.money = 500000` and add to `profile.inventory` one entry copied from an existing item with `distance`
  above the zone-12 lower bound. Keep `lock` and `stamp` as the record had them. **Not verified**: whether this
  write is accepted by the game's lock and stamp checks, so try it on a throwaway account first; if the next join
  loads defaults or errors, fall back to (a). Never seed an account that has real data.

One rebirth per account is the cheap plan: run **P-11 and T-04 together** on one account (owns `quantum`, has
tier-product tiers applied, then rebirth once). Run T-05's post-rebirth check on a **second** seeded account, or
mark it Not run.

### 4.3 Tier products: tier_1, tier_3, tier_4

Start from a fresh account at treadmill tier 1 for T-01 to T-04. `Config.Treadmill` cap is 20 tiers
(`TrainingMath.maxTier("Treadmill")`).

| Id | Key | Steps | Expected | Evidence |
|----|-----|-------|----------|----------|
| T-01 | `tier_1` | Steps S at tier 1. | Treadmill tier becomes **2**. `store.pendingTiers` stays 0. Receipt appears (D-06). | Tier shown on the treadmill station and Training window |
| T-02 | `tier_3` | Steps S at tier 1. | Tier becomes **4** (1 + 3). | Same |
| T-03 | `tier_4` | Steps S at tier 1. | Tier becomes **5**. | Same |
| T-04 | tiers reset on rebirth | After T-01 to T-03 (tier 5, or buy one tier product), rebirth. | Applied tiers are **gone**: `treadmillTier` is **1** after the rebirth. The Hub and in-game text say the same ("Applied tiers RESET on rebirth"). **This is the line most likely to cause refund requests.** | Tier before and after the rebirth |
| T-05 | overflow kept at the cap | Overflow only happens when the tier rises between the prompt and the receipt. At tier 16 click `tier_4` (16 + 4 = 20 is allowed). **Before confirming the Roblox prompt**, raise the tier to 17 with free training (use a second device, or have the account already one training tick from the next tier). Then confirm. | Receipt is granted: tier goes to **20** and `store.pendingTiers` is **1** (the overflow is saved, not lost). After a rebirth: tier is 1, then **1 pending tier is delivered**, so tier becomes 2 and `pendingTiers` is 0. | Profile `store.pendingTiers` before/after (D-06), tier before/after rebirth |
| T-06 | prompt over the cap refused | At tier 18 click `tier_4` (18 + 4 > 20). | The server answers `tier_cap`; **no Roblox prompt opens** and Robux are unchanged. The button is hidden or disabled. Also: with `pendingTiers > 0` any tier prompt is refused. | Screenshot of the Store window; Robux unchanged |

T-05 is timing sensitive. If you cannot hit the window, mark it "Not run" and say so in the table; the overflow
rule (`StoreLogic.deliverTiers`) is covered by the Node fixtures, but that is not a Robux test. Do not mark it Pass.
Reaching tier 16 by free training takes time; plan for it, or accept extra tier purchases and add them to the budget.

### 4.4 Timed products: income_hour, speed_hour

Each grants `Seconds = 3600` of a 2x multiplier, tracked in `store.timed[key]` as an `os.time()` expiry, capped
at `K.TimedBoostMaxSeconds = 86400` ahead of now.

| Id | Key | Steps | Expected | Evidence |
|----|-----|-------|----------|----------|
| H-01 | `income_hour` | Steps S. | Income/s doubles; the Store window shows about **1 h** left. | Income before/after, timer text |
| H-02 | `speed_hour` | Steps S. | Speed level counts 2x; timer about **1 h**. | Speed before/after, timer text |
| H-03 | stack and cap | Buy `income_hour` a second time. Timer reads about **2 h** (stacks, `start = max(now, expiry)`). The 24 h cap (`TimedBoostMaxSeconds`) needs 24 buys: **do not buy 24 times**. Check the cap with the Node fixture in `tests/node/store.test.js` and mark "Not run live" unless the owner wants to spend. | Two buys read 2 h. Timer never exceeds 24 h. | Timer after each buy |
| H-04 | counts down offline | With `income_hour` active (timer, say, 1 h), leave. Rejoin after about 10 minutes. | Timer shows about **50 min**, not the original 1 h and not reset. It runs on the server clock (`os.time()`), so it counts down while you are offline. | Timer text before leaving and after rejoining, wall clock times |

H-03 and H-04 are run for `income_hour` and, if you have the budget, repeated for `speed_hour`; note which in
the table.

### 4.5 Cash pack

| Id | Key | Steps | Expected | Evidence |
|----|-----|-------|----------|----------|
| C-01 | `cash_pack` | **Only if M1 is resolved.** Note cash. Steps S. | Cash rises by **exactly $25,000** (`Money = 25000`), not more, every time. One receipt logged. Rejoin: cash is saved, not granted again. If M1 chose the PolicyService gate, also test a restricted-region account if you have one; otherwise record "region gate untested". | Wallet before/after; receipt in profile |

Count: 10 passes (P-01 to P-10), Quantum rebirth (P-11, counts under `quantum`), 3 tier products (T-01 to T-03),
2 timed (H-01, H-02), 1 cash (C-01) = **16 catalog entries**, each with at least one row. T-04 to T-06 and
H-03/H-04 are behaviour rows on top of those.

## 5. Failure cases (F-)

Use a cheap developer product, `income_hour`, for F-01 to F-05 unless noted.

| Id | Case | Steps | Expected | Evidence |
|----|------|-------|----------|----------|
| F-01 | Cancelled prompt | Click buy, then **Cancel** in the Roblox prompt (or close it). Also for a pass. | Nothing is granted. **No receipt** in the profile. **Robux unchanged**. The server never sees a receipt, and the code path (`StoreLogic.promptFinished`) only reports `cancelled`. The Store window shows no change. The 5 s prompt cooldown may reply "cooldown" if you click again at once; that is expected. | Robux before/after; profile receipts count unchanged |
| F-02 | Duplicate receipt | **A forced duplicate cannot be produced live**: Roblox has no way to force a redelivery. Live evidence is observational only: after any normal purchase, `store.receipts` holds **one** entry (key = the `PurchaseId`, product key right) and the effect applied once. The only live redelivery is F-04 (paid, left before the save): after that rejoin check the grant arrived **once**. The duplicate path itself (`duplicate = true`, pays nothing) is covered by the Node fixtures in `tests/node/store.test.js` only, and that is not a Robux test. | One receipt per purchase, one grant per receipt, redelivery after F-04 pays once | Receipt entries (D-06) vs Robux spent |
| F-03 | Leave during the prompt | Click buy and leave the game while the Roblox prompt is open (do not confirm). | Nothing granted, Robux unchanged. Rejoin: no receipt. | Robux; profile |
| F-04 | Leave after paying, before the save | Confirm the purchase, then **leave immediately** (within about a second, before the Store window updates). | Roblox redelivers the receipt on the next join (the server returned `NotProcessedYet` because there was no player, or the save did not complete). After rejoin the product is granted **exactly once**: one timer hour / one tier / one $25,000. Robux were spent once. | Value before, after rejoin; receipts count = 1 |
| F-05 | Rejoin after a failed save | You cannot make DataStore fail on purpose in the live place. Use F-04 as the real-world version. If a `[Spit]` save warning appears in the server log during any test, note the time and check the product arrived on the next join. The failure paths themselves (`not_processed`, `failed`) are Node fixtures. | Same as F-04: granted once after redelivery | Server log, receipt count |
| F-06 | Guards: `purchase_pending` and cooldown | (a) Buy a product, and in the same second try to rebirth or train-buy: while the receipt is pending the server answers **`purchase_pending`**. (b) Click buy twice within 5 s. | (a) refused with `purchase_pending`, it clears when the receipt save finishes; (b) second click answers **`cooldown`**, one prompt only. | Store/Progression reply text |
| F-07 | **Optional.** Pass refund | After P-xx for a cheap pass, refund it (Roblox support/Transactions page, or ask the owner of the group to refund through the Hub). Rejoin. | `refreshPasses` on join reads `UserOwnsGamePassAsync` false and removes the entitlement (`store.owned[key] = nil`). The effect is gone on that join. Roblox may not let you refund your own test pass or a group may need to do it: if you cannot get a refund, mark this row **Blocked** (allowed; it does not block go-live) and say why. A refund cannot be reversed by the game within a session. **Passes only.** Developer product refunds are not detected by the code. | Store window after rejoin; profile `store.owned` |
| F-08 | Client cannot grant | Not a Robux test. From the Developer Console, check that no client message can grant: the only store remote is `StoreRequest`, with actions `sync` and `prompt`. | A client-sent product id is ignored; `prompt` takes a **key**, not an id. | Code review plus a try with a made-up key: reply `unknown_product` |

## 6. Rules to keep in mind while testing

- A product that has sold must never be disabled or removed (**R1**). Rolling back (section 9, step 7) means
  `RulesVerified = 0` only **before** the first real sale; after it, rolling back strands redelivered receipts as
  `NotProcessedYet` forever.
- Test purchases in the test experience do not affect production data, as the stores are per experience.

## 7. Studio is not enough (what cannot be tested before publishing)

Studio and an unpublished place (`RunService:IsStudio()` or `game.PlaceId == 0`) use `Config.Data.StoreName .. Config.Data.DevSuffix`, i.e.
`SpitBrainrotProfiles_Dev` (`DataService.luau`). The published place uses `SpitBrainrotProfiles`. So passing
`npm test`, the Studio specs, or any Studio run is **no proof** of the published store, and Studio cannot open
a real purchase prompt. These checks therefore happen only in the published test place.

## 8. DataStore checks (D-)

| Id | Check | Steps | Expected | Evidence |
|----|-------|-------|----------|----------|
| D-01 | Profile writes to the right store | Join the published test place with account A, buy `income_hour`, leave. | The profile is saved under `SpitBrainrotProfiles` (no suffix) of the **test universe**. Check with D-06. | Studio API read of key `player_<UserId>` |
| D-02 | Session lock with two servers | A is in server 1. Start a second server for A (join from another device/private server, or ask Roblox to put A in another instance). | The second server's load waits or runs read-only; **only one writer** at a time (`lock.jobId`). No profile is overwritten; no purchase is lost or doubled. | Logs on both servers, `JobId`s, profile after both leave |
| D-03 | Save before acknowledge | Buy, then immediately leave (as F-04) and read the profile. | The receipt is in the stored profile **before** Roblox marks it granted (`StoreService.process` saves first). If it is missing in the store but Robux were spent, the receipt must be redelivered on join. | D-06 read right after leaving |
| D-04 | `BindToClose` save | Buy, then have the owner **shut down the test server** (Hub > Servers > Shut down). | The profile is saved on close (`DataService.start` BindToClose runs `save(p, true)`). Rejoin: product present, once. | Profile read after shutdown |
| D-05 | Read-only `loadFailed` path | You cannot make the live store fail. Check in the Node/Studio specs only (`DataService` `loadFailed` entries are read-only, `StoreService.usable` refuses them). Live: if a `[Spit] profile load failed` warning shows, buy nothing: the prompt is blocked (`usable` returns nil, `canPrompt(nil)` is false). | No grant to a read-only profile; a product for a player with no profile returns `NotProcessedYet` | Warning text if it ever appears |
| D-06 | Read the saved profile back | In the **test universe only**: Experience Settings > Security > enable Studio Access to API Services. In Studio, open the test place, run in the command bar: `local s = game:GetService("DataStoreService"):GetDataStore("SpitBrainrotProfiles") print(game:GetService("HttpService"):JSONEncode(s:GetAsync("player_<UserId>")))` Then **disable the setting again**. Redact UserIds in anything you share. The record is `{ profile, lock, stamp }` (`DataService.saveUnlocked`), so read `.profile` and `.lock`. | `profile.store.owned`, `.timed`, `.receipts` (one entry per purchase), `.pendingTiers`, `profile.treadmillTier`; `lock.jobId` names the server that last wrote. Use the published store name, not the `_Dev` one. | Pasted JSON (redacted) |
| D-07 | Receipt log survives rejoin | Rejoin after every product test. | `store.receipts` still lists every earlier `PurchaseId` (never trimmed). | D-06 |

Never enable API access on the production experience, and do not read or write production keys.

## 9. Switch the products on (owner steps, after the IDs exist)

The code change is small and is made by hand. Do it for a **test build** first.

1. Open `src/shared/Config.luau`, `Config.Products` (line 2414 on this branch).
2. For the first product in the run, replace `Id = nil` with its **test experience** ID (from the ID table in
   STORE-GO-LIVE.md section 6) and set `Enabled = true`. Example: `Id = 1234567`, `Enabled = true`. Do **one
   product at a time**; keep the others `Enabled = false, Id = nil`.
3. Set `Config.Store.RulesVerified = 1` **last** (`Config.Store`, line 2408 on this branch). Until it is 1,
   `StoreLogic.availability` returns `unverified` for everything and no prompt opens.
4. Update the tests deliberately in the same change. `tests/node/store.test.js` ("every product ships disabled
   with no id...") asserts `RulesVerified == 0`, `Enabled = false` x16, `Id = nil` x16 and no numeric id; and
   `tests/studio/Store.spec.luau` (the "every shipped product is disabled" check and the restore check) asserts
   the same. Change the expected values to match what you enabled (the same edit in both files), so `npm test` passes on
   the test build. `tests/node/quantum.js` and the `verified()` fixture in `store.test.js` temporarily set their
   own values and restore them, so they need no change. Run `npm test`.
5. Rebuild (`python3 tools/build_place.py build/<name>.rbxlx`), open it in Studio, and **publish to the test
   experience only** (File > Publish to Roblox As..., pick the test experience, check the name before confirming).
6. Run the cases for that product (section 4), fill the row, then repeat from step 2 for the next product.
7. **Roll back** (before any real sale): set `RulesVerified = 0` and republish. After a real sale, **never**
   disable the product or set `RulesVerified = 0` in the public experience: pending receipts would return
   `NotProcessedYet` forever (R1 in STORE-GO-LIVE.md). Stop selling through the Hub instead (take the pass off
   sale or un-list the product) and leave `Enabled = true`.
8. **For go-live in production** after sign-off (section 11): put the **production** IDs in the same table,
   `Enabled = true` for the passed products only, `RulesVerified = 1`, keep `cash_pack` off unless M1 is closed,
   fix the tests, `npm test`, publish to production, then run the "first purchase" smoke check (P-02 or the
   cheapest item) once with the owner account.

The IDs stay out of the repo until this step (STORE-GO-LIVE.md section 6).

## 10. Pass/fail table

Fill one row per run. Result is **Pass**, **Fail**, **Blocked** (could not run, say why) or **Not run**.
Never write Pass for a row you did not run.

Header: commit `________` SHA-256 of place `________` test universe/place IDs `________` date `________`
owner `________`

| Id | Case | Product | Test price | Tester | Date | Build | Server JobId | Evidence (screenshot / log) | Result | Notes |
|----|------|---------|-----------:|--------|------|-------|--------------|-----------------------------|--------|-------|
| P-01 | Reward, rejoin | quantum | | | | | | | | |
| P-02 | Reward, rejoin | vip | | | | | | | | |
| P-03 | Reward, rejoin | double_money | | | | | | | | |
| P-04 | Reward, rejoin | double_power | | | | | | | | |
| P-05 | Reward, rejoin | double_speed | | | | | | | | |
| P-06 | Reward, rejoin | auto_collect | | | | | | | | |
| P-07 | Reward, rejoin | storage | | | | | | | | |
| P-08 | Reward, rejoin | base_slots | | | | | | | | |
| P-09 | Reward, rejoin | galaxy_spit | | | | | | | | |
| P-10 | Reward, rejoin | offline_boost | | | | | | | | |
| P-11 | Quantum survives rebirth | quantum | | | | | | | | |
| T-01 | +1 tier applied | tier_1 | | | | | | | | |
| T-02 | +3 tiers applied | tier_3 | | | | | | | | |
| T-03 | +4 tiers applied | tier_4 | | | | | | | | |
| T-04 | Tiers reset on rebirth | tier_* | | | | | | | | |
| T-05 | Overflow kept at cap | tier_4 | | | | | | | | |
| T-06 | Prompt over tier 20 refused | tier_4 | | | | | | | | |
| H-01 | Hour granted | income_hour | | | | | | | | |
| H-02 | Hour granted | speed_hour | | | | | | | | |
| H-03 | Stacks, 24 h cap | income_hour, speed_hour | | | | | | | | |
| H-04 | Counts down offline | income_hour, speed_hour | | | | | | | | |
| C-01 | Fixed $25,000 | cash_pack | | | | | | | | |
| F-01 | Cancelled prompt grants nothing | any | | | | | | | | |
| F-02 | One receipt, one grant | any product | | | | | | | | |
| F-03 | Leave during prompt | income_hour | | | | | | | | |
| F-04 | Leave after paying, before save | income_hour | | | | | | | | |
| F-05 | Rejoin after a failed save | income_hour | | | | | | | | |
| F-06 | `purchase_pending` and cooldown guards | income_hour | | | | | | | | |
| F-07 | Pass refund seen on next join | one cheap pass | | | | | | | | |
| F-08 | Client cannot grant | n/a | | | | | | | | |
| D-01 | Writes to the published store | income_hour | | | | | | | | |
| D-02 | Session lock, two servers | n/a | | | | | | | | |
| D-03 | Save before acknowledge | income_hour | | | | | | | | |
| D-04 | `BindToClose` save | income_hour | | | | | | | | |
| D-05 | Read-only `loadFailed` | n/a | | | | | | | | |
| D-06 | Profile read back (API access on test universe only) | any | | | | | | | | |
| D-07 | Receipt log survives rejoin | any | | | | | | | | |

Rows: 11 (P) + 6 (T) + 4 (H) + 1 (C) + 8 (F) + 7 (D) = 37 test cases; the first rows cover all 16 catalog entries
(P-01 to P-10, T-01 to T-03, H-01, H-02, C-01).

## 11. Go-live sign-off

Do not set production `RulesVerified = 1` until every box is ticked by the owner.

- [ ] Every row for an entry you plan to sell is **Pass** (a row marked Blocked/Not run is listed with a reason
      and its entry stays `Enabled = false`).
- [ ] No row for F-01, F-04, T-04, T-06, P-11 or D-03 is Fail or Not run.
- [ ] M1 decided and recorded; `cash_pack` left off or gated.
- [ ] STORE-GO-LIVE.md section 4 pre-flight is done on the day; Hub text matches section 5.
- [ ] Production IDs checked against the production experience (M5), none copied from the test universe.
- [ ] Spending-limit and test accounts closed or reset; Studio API access **off** on both universes.
- [ ] `npm test` passes with the production ids and expectations.
- [ ] R1 understood: nothing that has sold will be disabled.

Signed: ______________ Date: ____________ Commit: ____________ Place version: ____________

## 12. Not checked

- No test in this document has been run: no purchase, no publish, no Studio session, no live Creator Hub or
  DataStore access. Every expected result comes from reading the code on this branch, not from observing it.
- Roblox behaviour that this plan assumes: prompt cancel semantics, receipt redelivery on rejoin, refund handling
  of passes, the Hub menu names, and the Developer Console server log. Re-check them against the current docs
  and UI on the day.
- How the JobId can be read in the live server was not verified; use whatever the owner's log tooling shows.
- No rebirth-cost, tier-timing or Studio-API-access wording was checked against a real account.
