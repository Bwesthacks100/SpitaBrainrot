'use strict';
// Phase 11 (Store) checks. Required from run.js. The real catalog is all disabled with Id = nil; the
// fixtures below enable a COPY of products (test ids, never real ones) to exercise receipts and entitlements.
const M = require('./mirror');
const S = require('./storemirror');

module.exports = function register({ test, assert, read }) {
  const clone = (x) => JSON.parse(JSON.stringify(x));
  const prof = () => M.newProfile();
  const withPads = (p, n = 2, rarity = 'Rare') => { for (let i = 1; i <= n; i++) { p.inventory.push({ id: 'p' + i, creature: 'Toasty Toado', rarity, distance: 1, acquired: 1, placed: true }); p.placements[String(i)] = 'p' + i; } return p; };
  const ids = { vip: 101, double_money: 102, double_power: 103, double_speed: 104, auto_collect: 105, storage: 106, base_slots: 107, galaxy_spit: 108, offline_boost: 109, income_hour: 201, speed_hour: 202, cash_pack: 203, neon_sunset: 110, pixel_pulse: 111, cherry_blossom: 112, trail_set: 113, rookie_kit: 114 };
  // Runs `fn` with every product verified, enabled and numbered, then puts the real catalog back.
  function verified(fn) {
    const saved = S.PRODUCTS.map((p) => ({ Enabled: p.Enabled, Id: p.Id })), rules = S.K.RulesVerified;
    S.K.RulesVerified = 1; for (const p of S.PRODUCTS) { p.Enabled = true; p.Id = ids[p.Key]; }
    try { return fn(); } finally { S.PRODUCTS.forEach((p, i) => { p.Enabled = saved[i].Enabled; if (saved[i].Id === undefined) delete p.Id; else p.Id = saved[i].Id; }); S.K.RulesVerified = rules; }
  }
  const ctx = (extra = {}) => ({ now: 1000, eligible: true, ...extra });
  const receipt = (key, purchaseId, extra = {}) => ({ PurchaseId: purchaseId, ProductId: ids[key], PlayerId: 1, CurrencySpent: 99, CurrencyType: 'Robux', ...extra });

  console.log('Store (11): catalog');
  test('every product ships disabled with no id, and the rules are unverified: nothing can be bought', () => {
    assert.strictEqual(S.PRODUCTS.length, 21); assert.strictEqual(S.K.RulesVerified, 0);
    for (const p of S.PRODUCTS) { assert.strictEqual(p.Enabled, false, p.Key); assert.strictEqual(p.Id, undefined, p.Key + ' has no id'); assert.deepStrictEqual(S.availability(p), [false, 'disabled'], p.Key); }
    const cfg = read('src/shared/Config.luau'); const products = cfg.slice(cfg.indexOf('Config.Products = {'), cfg.indexOf('\n}\n', cfg.indexOf('Config.Products = {')));
    assert.strictEqual((products.match(/Enabled = false/g) || []).length, 21); assert.strictEqual((products.match(/Id = nil/g) || []).length, 21);
    assert.ok(!/\bId = \d/.test(products) && !/ProductId|GamePassId|rbxassetid/i.test(products), 'no invented ids');
    assert.ok(S.snapshot(prof(), 5).every((x) => x.available === false && x.reason === 'disabled' && x.owned === false));
    const keys = S.PRODUCTS.map((p) => p.Key); assert.strictEqual(new Set(keys).size, 21);
    for (const need of ['vip', 'double_money', 'double_power', 'double_speed', 'auto_collect', 'storage', 'base_slots', 'galaxy_spit', 'offline_boost', 'neon_sunset', 'pixel_pulse', 'cherry_blossom', 'trail_set', 'rookie_kit']) assert.ok(keys.includes(need), need);
  });
  test('a product is available only when verified AND enabled AND numbered, in that order of reasons', () => {
    const p = { Key: 'x', Enabled: true, Id: 5 };
    assert.deepStrictEqual(S.availability({ Enabled: false, Id: 5 }), [false, 'disabled']); assert.deepStrictEqual(S.availability({ Enabled: true }), [false, 'no_id']);
    assert.deepStrictEqual(S.availability(p), [false, 'unverified']); S.K.RulesVerified = 1; try { assert.deepStrictEqual(S.availability(p), [true, null]); } finally { S.K.RulesVerified = 0; }
  });
  test('no entitlement means no change: a default profile has neutral multipliers and the economy is unchanged', () => {
    const p = withPads(prof()); const base = M.totalRate(p);
    assert.deepStrictEqual([S.income(p), S.power(p), S.speed(p), S.storageBonus(p), S.slotBonus(p), S.offlineBonus(p), S.autoCollect(p), S.isVip(p)], [1, 1, 1, 0, 0, 0, false, false]);
    assert.strictEqual(M.totalRate(p), base); assert.deepStrictEqual(p.store, { owned: {}, timed: {}, receipts: {}, granted: {} });
  });

  console.log('Store (11): receipts (fixtures)');
  test('fixture: cancellation grants nothing and writes no receipt', () => verified(() => {
    const p = prof(); const before = clone(p);
    const r = S.promptFinished(p, 'cash_pack', false); assert.deepStrictEqual([r.ok, r.reason], [false, 'cancelled']); assert.deepStrictEqual(p, before);
  }));
  test('fixture: retry — a failed grant leaves the profile untouched and Roblox is told to retry; the retry pays once', () => verified(() => {
    const p = prof(); const before = clone(p);
    const first = S.processReceipt(p, receipt('cash_pack', 'R1'), ctx({ fault: () => { throw new Error('boom'); } }));
    assert.deepStrictEqual([first.decision, first.reason], ['not_processed', 'failed']); assert.deepStrictEqual(p, before);
    const second = S.processReceipt(p, receipt('cash_pack', 'R1'), ctx()); assert.strictEqual(second.decision, 'granted'); assert.strictEqual(second.duplicate, false);
    assert.strictEqual(p.money, 25000); assert.strictEqual(p.store.receipts.R1.key, 'cash_pack');
    const third = S.processReceipt(p, receipt('cash_pack', 'R1'), ctx()); assert.strictEqual(third.decision, 'granted'); assert.strictEqual(third.duplicate, true); assert.strictEqual(p.money, 25000, 'redelivery pays nothing');
  }));
  test('fixture: missing id — an unknown, missing or id-less product is never granted', () => verified(() => {
    const p = prof(); const before = clone(p);
    for (const bad of [undefined, null, 0, 999999, '201', NaN]) { const r = S.processReceipt(p, { PurchaseId: 'M' + String(bad), ProductId: bad, PlayerId: 1 }, ctx()); assert.deepStrictEqual([r.decision, r.reason], ['not_processed', 'unknown_product'], String(bad)); }
    for (const info of [null, 5, {}, { ProductId: 201 }, { PurchaseId: '', ProductId: 201 }, { PurchaseId: 7, ProductId: 201 }, { PurchaseId: 'x'.repeat(200), ProductId: 201 }]) assert.strictEqual(S.processReceipt(p, info, ctx()).reason, 'bad_receipt', JSON.stringify(info));
    assert.deepStrictEqual(p, before);
    const noId = S.PRODUCTS.find((x) => x.Key === 'cash_pack'); const keep = noId.Id; delete noId.Id;
    try { assert.strictEqual(S.processReceipt(p, { PurchaseId: 'N', ProductId: undefined, PlayerId: 1 }, ctx()).decision, 'not_processed'); assert.strictEqual(S.productById(undefined), null); } finally { noId.Id = keep; }
  }));
  test('fixture: ineligible player — no profile, read-only profile or policy refusal grants nothing and records nothing', () => verified(() => {
    const p = prof(); const before = clone(p);
    assert.strictEqual(S.processReceipt(null, receipt('cash_pack', 'I1'), ctx()).reason, 'no_profile');
    assert.strictEqual(S.processReceipt(p, receipt('cash_pack', 'I2'), ctx({ eligible: false })).reason, 'ineligible'); assert.deepStrictEqual(p, before);
    assert.strictEqual(S.processReceipt(p, receipt('cash_pack', 'I2'), ctx()).decision, 'granted', 'eligible later: the same receipt can then be granted');
  }));
  test('fixture: duplicate receipt — the same purchase id never pays twice, a new purchase id pays again', () => verified(() => {
    const p = prof(); S.processReceipt(p, receipt('cash_pack', 'D1'), ctx()); S.processReceipt(p, receipt('cash_pack', 'D1'), ctx());
    assert.strictEqual(p.money, 25000); S.processReceipt(p, receipt('cash_pack', 'D2'), ctx()); assert.strictEqual(p.money, 50000);
    assert.strictEqual(Object.keys(p.store.receipts).length, 2);
    const reloaded = M.migrateProfile(JSON.parse(JSON.stringify(p))); assert.strictEqual(S.processReceipt(reloaded, receipt('cash_pack', 'D1'), ctx()).duplicate, true, 'the log survives a rejoin');
    assert.strictEqual(reloaded.money, 50000);
  }));
  test('fixture: with the real (disabled) catalog a receipt grants nothing at all', () => {
    const p = prof(); const before = clone(p);
    for (const id of [101, 102, 201, 203, undefined]) assert.strictEqual(S.processReceipt(p, { PurchaseId: 'live' + id, ProductId: id, PlayerId: 1 }, ctx()).decision, 'not_processed');
    assert.deepStrictEqual(p, before);
  });
  test('a pass is not a receipt; a developer product is not a pass; an old receipt is still recognised after many purchases', () => verified(() => {
    const p = prof(); assert.strictEqual(S.processReceipt(p, receipt('vip', 'V1'), ctx()).reason, 'not_a_product'); assert.strictEqual(p.store.owned.vip, undefined);
    assert.strictEqual(S.syncPass(p, 'cash_pack', true).reason, 'unknown_product'); assert.strictEqual(S.syncPass(p, 'nope', true).reason, 'unknown_product');
    for (let i = 0; i < 600; i++) S.processReceipt(p, receipt('cash_pack', 'B' + i), { now: 1000 + i, eligible: true });
    assert.strictEqual(Object.keys(p.store.receipts).length, 600, 'no receipt is ever evicted');
    const money = p.money; const again = S.processReceipt(p, receipt('cash_pack', 'B0'), ctx());
    assert.deepStrictEqual([again.decision, again.duplicate], ['granted', true], 'the very first receipt is still recognised after 600 later purchases'); assert.strictEqual(p.money, money);
  }));

  console.log('Store (11): entitlements are decided by the server');
  test('passes: ownership comes from the platform check; disabled products cannot be switched on; losing a pass removes it', () => {
    const p = prof();
    assert.strictEqual(S.syncPass(p, 'vip', true).reason, 'disabled'); assert.strictEqual(S.isVip(p), false, 'a disabled pass cannot be turned on');
    p.store.owned.vip = true; assert.strictEqual(S.isVip(p), true, '(state only: the service never writes it for a disabled product)');
    verified(() => { const q = prof(); assert.ok(S.syncPass(q, 'vip', true).ok); assert.strictEqual(S.isVip(q), true); S.syncPass(q, 'vip', false); assert.strictEqual(S.isVip(q), false); });
  });
  test('effects: double money, VIP, double power and speed, auto collect, storage, pads, offline, cosmetic', () => verified(() => {
    const p = withPads(prof()); const base = M.totalRate(p);
    S.syncPass(p, 'double_money', true); assert.ok(Math.abs(M.totalRate(p) - 2 * base) < 1e-9);
    S.syncPass(p, 'vip', true); assert.ok(Math.abs(M.totalRate(p) - 2 * 1.1 * base) < 1e-9, 'VIP stacks');
    S.syncPass(p, 'double_power', true); S.syncPass(p, 'double_speed', true); assert.deepStrictEqual([S.power(p), S.speed(p)], [2, 2]);
    S.syncPass(p, 'auto_collect', true); assert.strictEqual(S.autoCollect(p), true);
    S.syncPass(p, 'base_slots', true); assert.strictEqual(S.slotBonus(p), 4);
    const cap = M.storageCapacity(0); S.syncPass(p, 'storage', true); assert.strictEqual(S.storageBonus(p), 25); assert.strictEqual(cap + S.storageBonus(p), 45);
    S.syncPass(p, 'offline_boost', true); assert.strictEqual(S.offlineBonus(p), 0.25);
    assert.strictEqual(M.spitUnlocked(p, 10), false); S.syncPass(p, 'galaxy_spit', true); assert.strictEqual(!!M.spitUnlocked(p, 10), true, 'Galaxy (style 10) unlocked outright');
  }));
  test('pads and offline: the extra-pads pass adds pads up to the 64 the world builds; the offline boost raises the offline rate', () => verified(() => {
    const p = prof(); p.inventory.push({ id: 'z', creature: 'Toasty Toado', rarity: 'Common', distance: 1, acquired: 1 });
    assert.strictEqual(M.ePlace(p, 'z', 9).reason, 'bad_pad', 'level 1 has 8 pads');
    S.syncPass(p, 'base_slots', true); assert.strictEqual(M.ePlace(p, 'z', 9).ok, true, 'the pass opens pads 9-12');
    const full = prof(); full.baseLevel = 7; S.syncPass(full, 'base_slots', true); full.inventory.push({ id: 'y', creature: 'Toasty Toado', rarity: 'Common', distance: 1, acquired: 1 });
    assert.strictEqual(M.ePlace(full, 'y', 65).reason, 'bad_pad', 'never past the 64 pads the world builds');
    const off = prof(); const r0 = M.eOfflineRate(off); S.syncPass(off, 'offline_boost', true); assert.ok(Math.abs(M.eOfflineRate(off) - (r0 + 0.25)) < 1e-12);
  }));
  test('timed boosts: active until they expire, extend instead of stacking, and never run past the cap', () => verified(() => {
    const p = withPads(prof()); const base = M.totalRate(p); S.clock.now = () => 1000;
    try {
      S.processReceipt(p, receipt('income_hour', 'T1'), ctx()); assert.ok(Math.abs(M.totalRate(p) - 2 * base) < 1e-9); assert.strictEqual(p.store.timed.income_hour, 4600);
      S.clock.now = () => 4599; assert.ok(Math.abs(M.totalRate(p) - 2 * base) < 1e-9); S.clock.now = () => 4600; assert.strictEqual(M.totalRate(p), base, 'expired exactly on time');
      S.clock.now = () => 1000; S.processReceipt(p, receipt('income_hour', 'T2'), ctx()); assert.strictEqual(p.store.timed.income_hour, 8200, 'a second hour extends the first');
      for (let i = 0; i < 40; i++) S.processReceipt(p, receipt('income_hour', 'C' + i), ctx());
      assert.ok(p.store.timed.income_hour <= 1000 + S.K.TimedBoostMaxSeconds, 'capped'); S.processReceipt(p, receipt('speed_hour', 'S1'), ctx()); assert.strictEqual(S.speed(p), 2);
    } finally { S.clock.now = () => 1000; }
  }));
  test('profile v7: the store block is added without touching anything else and a damaged block is repaired', () => {
    const v6 = { version: 6, money: 4, inventory: [], extra: 1, ...M.socialDefaults(), events: require('./eventsmirror').defaults(), cosmetics: {} }; const out = M.migrateProfile(clone(v6));
    assert.strictEqual(out.version, M.C.dataVersion); assert.deepStrictEqual(out.store, { owned: {}, timed: {}, receipts: {}, granted: {} }); assert.strictEqual(out.extra, 1);
    const bad = M.migrateProfile({ ...clone(out), store: { owned: 3, timed: 'x' } }); assert.deepStrictEqual(bad.store, { owned: {}, timed: {}, receipts: {}, granted: {} });
  });


  console.log('Store: trail styles and Rookie Kit (step 1 of the Spit shop plan)');
  const PAID = ['neon_sunset', 'pixel_pulse', 'cherry_blossom', 'candy_pop'];
  test('paid styles: appended after cosmic, flagged paid, locked at infinite distance, never a SpitStyleBonus row', () => {
    assert.deepStrictEqual(M.SPIT_IDS.slice(0, 12).concat(PAID), M.SPIT_IDS); assert.deepStrictEqual(M.PAID_SPIT_IDS, PAID);
    assert.strictEqual(M.SPIT_IDS[11], 'cosmic'); assert.strictEqual(M.SPIT_IDS.indexOf('galaxy'), 9, 'earlier indices unchanged');
    const p = prof(); p.bestDistance = Infinity;
    for (const id of PAID) { const i = M.SPIT_IDS.indexOf(id) + 1; assert.strictEqual(!!M.spitUnlocked(p, i), false, id); assert.strictEqual(M.eEquipSpit(p, id).reason, 'locked', id); p.cosmetics[id] = true; assert.strictEqual(!!M.spitUnlocked(p, i), true, id + ' unlocks by entitlement'); }
    const cfg = read('src/shared/Config.luau'); const block = cfg.slice(cfg.indexOf('Config.SpitStyleBonus = {'), cfg.indexOf('Config.SpitAudio = {'));
    for (const id of PAID) assert.ok(!new RegExp('\\t' + id + ' = \\{').test(block), id + ' has no gameplay bonus');
    const wd = read('src/shared/WorldData.luau'), el = read('src/server/EconomyLogic.luau');
    assert.ok(/if style and style\.paid then\s+return false/.test(el) && /store = style\.paid == true/.test(el) && /if style\.paid then "" else/.test(el), 'no distance path and no zone name for a paid row');
    assert.strictEqual((wd.match(/, paid = true \}/g) || []).length, 4);
  });
  test('catalog: five new offers, disabled, no id, target prices, bundles list styles, no "% off" text', () => {
    const want = { rookie_kit: 49, neon_sunset: 99, pixel_pulse: 99, cherry_blossom: 149, trail_set: 249 };
    for (const [k, price] of Object.entries(want)) { const x = S.product(k); assert.ok(x, k); assert.strictEqual(x.TargetPrice, price, k); assert.strictEqual(x.Enabled, false); assert.strictEqual(x.Id, undefined); assert.strictEqual(x.Kind, 'pass'); }
    assert.deepStrictEqual(S.product('trail_set').Styles, ['neon_sunset', 'pixel_pulse', 'cherry_blossom']); assert.strictEqual(S.product('trail_set').Effect, 'bundle');
    assert.deepStrictEqual(S.product('rookie_kit').Styles, ['candy_pop']); assert.deepStrictEqual(S.product('rookie_kit').Grants, [{ Effect: 'timedIncome', Key: 'income_hour', Seconds: 3600 }]);
    assert.strictEqual(S.K.RulesVerified, 0);
    for (const x of S.PRODUCTS) assert.ok(!/%\s*off|\boff\b|discount|\bsale\b/i.test(x.Name + ' ' + x.Desc), x.Key + ' prints no discount');
    assert.ok(!/nothing here is random or timed against the player or discounted/.test(read('src/shared/Config.luau')));
  });
  test('a bundle grants every style it lists; a cosmetic pass grants its own', () => verified(() => {
    const p = prof(); S.syncPass(p, 'trail_set', true);
    for (const id of ['neon_sunset', 'pixel_pulse', 'cherry_blossom']) assert.strictEqual(p.cosmetics[id], true, id);
    assert.strictEqual(p.cosmetics.candy_pop, undefined); assert.deepStrictEqual(S.cosmetics(p), ['neon_sunset', 'pixel_pulse', 'cherry_blossom']);
    const q = prof(); S.syncPass(q, 'neon_sunset', true); assert.deepStrictEqual(Object.keys(q.cosmetics), ['neon_sunset']);
  }));
  test('Rookie Kit: Candy Pop plus one Income Hour, granted once however often it is re-synced', () => verified(() => {
    const p = withPads(prof()); const base = M.totalRate(p); S.clock.now = () => 1000;
    try {
      S.syncPass(p, 'rookie_kit', true); assert.strictEqual(p.cosmetics.candy_pop, true); assert.strictEqual(p.store.timed.income_hour, 4600); assert.strictEqual(p.store.granted['rookie_kit/income_hour'], true);
      assert.ok(Math.abs(M.totalRate(p) - 2 * base) < 1e-9);
      S.clock.now = () => 2000; S.syncPass(p, 'rookie_kit', true); S.syncPass(p, 'rookie_kit', true); assert.strictEqual(p.store.timed.income_hour, 4600, 'a re-sync adds no time');
      S.syncPass(p, 'rookie_kit', false); S.clock.now = () => 3000; S.syncPass(p, 'rookie_kit', true); assert.strictEqual(p.store.timed.income_hour, 4600, 'refund and rebuy is not a second grant');
    } finally { S.clock.now = () => 1000; }
  }));
  test('refund: a pass that is no longer owned takes its style back, unless another owned pass or a free reward covers it', () => verified(() => {
    const p = prof(); S.syncPass(p, 'trail_set', true); S.syncPass(p, 'neon_sunset', true);
    S.syncPass(p, 'trail_set', false); assert.strictEqual(p.cosmetics.neon_sunset, true, 'the single pass still covers it');
    assert.strictEqual(p.cosmetics.pixel_pulse, undefined); assert.strictEqual(p.cosmetics.cherry_blossom, undefined);
    S.syncPass(p, 'neon_sunset', false); assert.deepStrictEqual(p.cosmetics, {});
    const q = prof(); S.syncPass(q, 'rookie_kit', true); q.spit = 'candy_pop'; S.syncPass(q, 'rookie_kit', false); assert.strictEqual(q.cosmetics.candy_pop, undefined); assert.strictEqual(q.spit, 'basic', 'an equipped revoked style falls back');
    const g = prof(); S.syncPass(g, 'galaxy_spit', true); g.bestDistance = 0; S.syncPass(g, 'galaxy_spit', false); assert.strictEqual(g.cosmetics.galaxy, undefined);
    const e = prof(); e.cosmetics.bubblegum = true; assert.ok(M.CALENDAR_COSMETICS.includes('bubblegum'), 'the calendar gives Bubblegum free'); S.syncPass(e, 'galaxy_spit', true); S.syncPass(e, 'galaxy_spit', false); assert.strictEqual(e.cosmetics.bubblegum, true, 'an unrelated earned style is untouched');
  }));
  test('a bundle Includes lets its parts count as owned (pass lookup follows Includes)', () => verified(() => {
    const x = S.product('trail_set'); const saved = x.Includes; x.Includes = ['double_money', 'galaxy_spit'];
    try { const p = withPads(prof()); const base = M.totalRate(p); S.syncPass(p, 'trail_set', true); assert.ok(Math.abs(M.totalRate(p) - 2 * base) < 1e-9); assert.strictEqual(p.cosmetics.galaxy, true); S.syncPass(p, 'trail_set', false); assert.ok(Math.abs(M.totalRate(p) - base) < 1e-9); assert.strictEqual(p.cosmetics.galaxy, undefined); }
    finally { if (saved === undefined) delete x.Includes; else x.Includes = saved; }
  }));
  test('SpitStyle: pixel, petals and candy draw their own shapes (not the default dot); comet lengthens the trail; Low and reduced scale the rate', () => {
    const ss = read('src/client/SpitStyle.luau');
    for (const [k, shape] of [['pixel', 'block'], ['petals', 'petal'], ['candy', 'bubble']]) assert.ok(new RegExp('\\b' + k + ' = \\{[^\\n]*shape = "' + shape + '"').test(ss), k);
    assert.ok(/comet = \{[^\n]*trailLife = 2\.5/.test(ss) && /d\.Lifetime = if reduced/.test(ss));
    assert.ok(/local rate = \(if reduced then look\.rate \* 0\.4 else look\.rate\) \* \(if ClientState\.graphics <= 1 then 0\.25 else 1\)/.test(ss) && /spawnSprites\(ball, style, look, rate\)/.test(ss) && /e\.Rate = rate/.test(ss), 'one scaled rate feeds both paths');
    assert.ok(/MAX_SPRITES/.test(ss) && /\bball\.Parent\b/.test(ss) && !/rbxassetid/.test(ss), 'capped, stops with the ball, no asset ids');
  });
  test('Luau source: StoreLogic bundle, grant-once and revoke wiring; ShopClient Store label', () => {
    const lg = read('src/server/StoreLogic.luau'), sc = read('src/client/ShopClient.luau');
    assert.ok(/granted = \{\}/.test(lg) && /if not profile\.store\.granted\[flag\] then/.test(lg) && /profile\.store\.granted\[flag\] = true/.test(lg) && /profile\.cosmetics\[id\] = nil/.test(lg) && /b\.Includes and owns\(profile, b\.Key\)/.test(lg));
    assert.strictEqual((sc.match(/\(Store\)/g) || []).length, 2); assert.ok(!/unlock by spitting into new zones\)/.test(sc));
  });

  console.log('Store (11): Luau source contracts (no live spend, no client grants)');
  test('Luau StoreService: a client can only sync or ask for a prompt; nothing a client sends grants anything', () => {
    const sv = read('src/server/StoreService.luau');
    assert.ok(/action == "sync"/.test(sv) && /action == "prompt"/.test(sv) && !/action == "(grant|claim|buy|own|unlock)"/.test(sv));
    const handler = sv.slice(sv.indexOf('StoreRequest").OnServerEvent'), sv.indexOf('PromptGamePassPurchaseFinished'));
    assert.ok(!/profile\.|StoreLogic\.(syncPass|processReceipt)|markDirty|\.money/.test(handler), 'the request handler touches no profile');
    const prompt = sv.slice(sv.indexOf('local function prompt'), sv.indexOf('function StoreService.start'));
    assert.ok(/StoreLogic\.availability\(p\)[\s\S]*PromptGamePassPurchase[\s\S]*PromptProductPurchase/.test(prompt) && /if not ok then\s+return why or "unavailable"/.test(prompt), 'a prompt needs an available product');
    assert.strictEqual((sv.match(/PromptProductPurchase\(|PromptGamePassPurchase\(/g) || []).length, 2, 'only the two prompt calls, both behind the availability check');
    assert.strictEqual((sv.match(/\.ProcessReceipt = /g) || []).length, 1);
  });
  test('Luau StoreService.process: eligibility from the profile, saved before PurchaseGranted, anything else NotProcessedYet', () => {
    const sv = read('src/server/StoreService.luau'); const f = sv.slice(sv.indexOf('function StoreService.process'), sv.indexOf('local function prompt'));
    assert.ok(/processReceipt\(profile, info, \{ now = os\.time\(\), eligible = profile ~= nil \}\)/.test(f));
    const order = ['r.decision ~= "granted"', 'DataService.saveWithin(player, Config.Data.ReceiptSaveWait)', 'PurchaseGranted'].map((k) => f.indexOf(k)); assert.ok(order.every((x, i) => x >= 0 && (i === 0 || x > order[i - 1])), 'granted only after the save: ' + order);
    assert.ok(/if not DataService\.saveWithin\(player, Config\.Data\.ReceiptSaveWait\) then\s+(--[^\n]*\s+)*return Enum\.ProductPurchaseDecision\.NotProcessedYet/.test(f));
    assert.ok(/UserOwnsGamePassAsync/.test(sv) && /StoreLogic\.availability\(p\)/.test(sv.slice(sv.indexOf('function StoreService.refreshPasses'), sv.indexOf('function StoreService.process'))), 'pass ownership is re-read on the server, for available passes only');
  });
  test('Luau StoreLogic: idempotent receipt log, no randomness, and every entitlement consumer reads the server profile', () => {
    const lg = read('src/server/StoreLogic.luau');
    assert.ok(/profile\.store\.receipts\[info\.PurchaseId\]/.test(lg) && /duplicate = true/.test(lg));
    assert.ok(/local logged = [\s\S]*if not ctx\.eligible then/.test(lg), 'a repeat is acknowledged before eligibility is judged');
    assert.ok(!/Random|math\.random|NextNumber/.test(lg + read('src/server/StoreService.luau') + read('src/client/StoreClient.luau')), 'no paid randomness');
    assert.ok(!/ProcessReceipt|PromptProductPurchase|MarketplaceService/.test(lg.replace(/--.*$/gm, '')), 'the logic cannot spend');
    for (const [f, re] of [['src/server/EconomyLogic.luau', /StoreLogic\.income\(profile\)/], ['src/server/EconomyLogic.luau', /StoreLogic\.slotBonus\(profile\)/], ['src/server/EconomyLogic.luau', /StoreLogic\.storageBonus\(profile\)/], ['src/server/EconomyLogic.luau', /StoreLogic\.offlineBonus\(profile\)/],
      ['src/server/ShotService.luau', /StoreLogic\.power\(profile\)/], ['src/server/ShotService.luau', /StoreLogic\.speed\(profile\)/], ['src/server/ChaseService.luau', /StoreLogic\.speed\(profile\)/], ['src/server/EconomyService.luau', /StoreLogic\.autoCollect\(profile\)/],
      ['src/server/SocialLogic.luau', /StoreLogic\.storageBonus\(profile\)/], ['src/server/Bootstrap.server.luau', /StoreLogic\.power\(profile\)/]]) assert.ok(re.test(read(f)), f + ' ' + re);
    const cl = read('src/client/StoreClient.luau'); assert.ok(!/MarketplaceService|\.money|price|discount|sale|countdown/i.test(cl.replace(/--.*$/gm, '').replace(/"[^"]*"/g, '')), 'the client shows no prices, timers or discounts');
    assert.ok(/Menus\.registerButton\(\{ id = "store"/.test(cl) && /StoreService\.start\(/.test(read('src/server/Bootstrap.server.luau')));
    for (const r of ['StoreRequest', 'StoreReply', 'StoreSync']) assert.ok(read('src/shared/Remotes.luau').includes('"' + r + '"'));
  });
};
