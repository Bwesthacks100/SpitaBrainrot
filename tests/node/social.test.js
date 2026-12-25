'use strict';
// Phase 09 (Social) checks. Required from run.js; no Roblox runtime. Mirrors: socialmirror.js / mirror.js.
const M = require('./mirror');
const SO = require('./socialmirror');

module.exports = function register({ test, assert, read }) {
  const clone = (x) => JSON.parse(JSON.stringify(x));
  let idn = 0;
  const ctx = (now = 1000, fault) => ({ now, newId: () => 'm' + ++idn, fault });
  const item = (id, extra = {}) => ({ id, creature: 'Toasty Toado', rarity: 'Common', distance: 50, acquired: 1, ...extra });
  const prof = (items = [], optIn = true) => { const p = M.newProfile(); p.inventory = items; p.social.tradeOptIn = optIn; return p; };
  const ids = (p) => p.inventory.map((i) => i.id).sort();
  const allIds = (...ps) => ps.flatMap((p) => p.inventory.map((i) => i.id)).sort();

  console.log('Social (09): profile v5, records, rules');
  test('profile v5: the migration adds mailbox, trade log, records and achievements and keeps every existing field', () => {
    const v4 = { version: 4, money: 7, inventory: [item('a', { distance: 900 }), item('b', { distance: 120 })], bestDistance: 5000, tutorial: { stage: 2, done: false, skipped: false }, progression: M.defaultProgression(), discovered: {}, extra: { keep: 1 } };
    const out = M.migrateProfile(clone(v4));
    assert.strictEqual(out.version, M.C.dataVersion); assert.ok(M.C.dataVersion >= 5);
    assert.deepStrictEqual(out.mailbox, []); assert.deepStrictEqual(out.transfers, {}); assert.deepStrictEqual(out.trades, { done: {}, log: [] });
    assert.deepStrictEqual(out.social, { tradeOptIn: false, visitsOpen: true }, 'trading is opt-in');
    assert.strictEqual(out.records.longestSpit, 900, 'seeded from creatures already brought home, not from bestDistance of failed runs');
    assert.deepStrictEqual(out.extra, { keep: 1 }); assert.strictEqual(out.money, 7);
    assert.deepStrictEqual(M.migrateProfile(clone(out)), out, 'migrating a v5 profile changes nothing');
    const broken = M.migrateProfile({ ...clone(out), mailbox: 'x', records: { escapes: 'many' }, social: 5 });
    assert.deepStrictEqual(broken.mailbox, []); assert.strictEqual(broken.records.escapes, 0); assert.strictEqual(broken.social.tradeOptIn, false);
  });
  test('records: an escape extends the streak and records the spit, a capture ends it, an abort changes nothing', () => {
    const p = prof(); const r = p.records;
    M.noteRun(p, 'success', item('x', { distance: 700 })); M.noteRun(p, 'success', item('y', { distance: 300 }));
    assert.deepStrictEqual([r.escapes, r.winStreak, r.bestStreak, r.longestSpit], [2, 2, 2, 700]);
    M.noteRun(p, 'aborted'); assert.deepStrictEqual([r.escapes, r.winStreak, r.captures], [2, 2, 0]);
    M.noteRun(p, 'captured'); assert.deepStrictEqual([r.winStreak, r.bestStreak, r.captures], [0, 2, 1]);
    M.noteRun(p, 'success', item('z', { distance: 10 })); assert.deepStrictEqual([r.winStreak, r.bestStreak, r.longestSpit], [1, 2, 700]);
  });
  test('records: a run settled through the run logic updates escapes once (a repeated finish does not)', () => {
    const p = prof(); const s = M.newRun(); M.beginRun(s);
    M.launchRun(s, item('w', { distance: 400 }), 0, 1); M.advance(s, 100); M.advance(s, 200); M.advance(s, 300);
    const first = M.settle(s, p, s.runId, 'success'); const again = M.settle(s, p, s.runId, 'success');
    assert.strictEqual(first.ok, true); assert.strictEqual(again.ok, false);
    assert.deepStrictEqual([p.records.escapes, p.records.longestSpit], [1, 400]);
  });
  test('lifetime money counts every way money arrives (collect, sale, offline claim, unplace) and never spending', () => {
    const p = prof([item('a', { rarity: 'Rare', placed: true })]); p.placements = { 1: 'a' }; p.padCash = { 1: 40 };
    M.eCollect(p, 1); assert.strictEqual(p.records.lifetimeMoney, 40);
    p.padCash = { 1: 10 }; M.eUnplace(p, 1); assert.strictEqual(p.records.lifetimeMoney, 50);
    const sale = M.sellPrice('Rare'); M.eSell(p, 'a'); assert.strictEqual(p.records.lifetimeMoney, 50 + sale);
    p.offline.pending = 200; M.eClaimOffline(p, 5); assert.strictEqual(p.records.lifetimeMoney, 250 + sale);
    const before = p.records.lifetimeMoney; p.money = 1e6; M.eBuyUpgrade(p, 'Power', 1); assert.strictEqual(p.records.lifetimeMoney, before, 'spending is not earning');
  });

  console.log('Social (09): opt-in trading');
  test('trading needs both players opted in; you cannot invite yourself; an invitation can be declined or expires', () => {
    const a = prof(), b = prof([], false);
    assert.strictEqual(SO.invite('t', a, b, 1, 2, 0)[1], 'not_opted_in');
    assert.strictEqual(SO.invite('t', b, a, 2, 1, 0)[1], 'not_opted_in');
    assert.strictEqual(SO.invite('t', a, a, 1, 1, 0)[1], 'self');
    b.social.tradeOptIn = true;
    const [s] = SO.invite('t', a, b, 1, 2, 0);
    assert.strictEqual(SO.accept(s, 1, 1).reason, 'not_invited', 'only the invited player can accept');
    assert.strictEqual(SO.decline(s, 2).closed, 'declined'); assert.strictEqual(SO.accept(s, 2, 2).reason, 'not_invited');
    const [s2] = SO.invite('t2', a, b, 1, 2, 0);
    assert.strictEqual(SO.tick(s2, 1000), 'expired'); assert.strictEqual(s2.state, 'closed');
    const [s3] = SO.invite('t3', a, b, 1, 2, 0);
    assert.strictEqual(SO.accept(s3, 2, SO.S.InviteSeconds + 1).closed, 'expired', 'a late accept is refused');
  });
  test('only a player offering their own creature is blocked from rebirth', () => {
    const a = prof([item('a1')]), b = prof([item('b1')]);
    const [s] = SO.invite('t', a, b, 1, 2, 0);
    assert.ok(!SO.hasTradeOffer(s, 2, b), 'unanswered invite');
    assert.ok(SO.accept(s, 2, 1).ok && SO.setOffer(s, 1, a, ['a1'], 2).ok);
    assert.ok(SO.hasTradeOffer(s, 1, a) && !SO.hasTradeOffer(s, 2, b), 'only the owner is blocked');
    assert.ok(SO.setOffer(s, 1, a, [], 3).ok && !SO.hasTradeOffer(s, 1, a), 'offer withdrawn');
  });
  const open = (pa, pb) => { const [s] = SO.invite('t', pa, pb, 1, 2, 0); SO.accept(s, 2, 1); return s; };
  test('favorites, locked, placed, reserved and exclusive creatures are blocked; so are unknown and foreign items', () => {
    const a = prof([item('fav', { favorite: true }), item('lock', { locked: true }), item('ex', { exclusive: true }), item('pad', { placed: true }), item('res', { reserved: 'x' }), item('ok')]);
    a.placements = { 3: 'pad' }; const b = prof([item('theirs')]); const s = open(a, b);
    for (const [id, why] of [['fav', 'favorite'], ['lock', 'locked'], ['ex', 'locked'], ['pad', 'placed'], ['res', 'reserved'], ['nope', 'unknown_item'], ['theirs', 'unknown_item']]) assert.strictEqual(SO.setOffer(s, 1, a, [id], 2).reason, why, id);
    a.inventory.push(item('placedByMap')); a.placements[4] = 'placedByMap'; assert.strictEqual(SO.setOffer(s, 1, a, ['placedByMap'], 2).reason, 'placed', 'placement map alone blocks');
    assert.strictEqual(SO.setOffer(s, 1, a, ['ok', 'ok'], 2).reason, 'duplicate');
    assert.strictEqual(SO.setOffer(s, 1, a, 'ok', 2).reason, 'bad_offer'); assert.strictEqual(SO.setOffer(s, 1, a, [5], 2).reason, 'bad_offer');
    assert.strictEqual(SO.setOffer(s, 1, a, ['ok'], 2).ok, true);
    const many = prof(Array.from({ length: SO.S.MaxOffer + 1 }, (_, i) => item('i' + i))); const s2 = open(many, b);
    assert.strictEqual(SO.setOffer(s2, 1, many, many.inventory.map((i) => i.id), 2).reason, 'too_many');
    assert.strictEqual(SO.setOffer(s, 9, a, ['ok'], 2).reason, 'not_open', 'a stranger cannot edit the trade');
  });
  test('item details show mutation and income to the other side', () => {
    const v = SO.itemView(item('m', { rarity: 'Epic', mutation: 'Golden' }));
    assert.strictEqual(v.mutation, 'Golden'); assert.strictEqual(v.income, M.itemIncome('Epic', 'Golden')); assert.strictEqual(SO.itemView(item('n')).mutation, 'Normal');
    assert.ok(v.income > M.itemIncome('Epic') && v.sale > 0);
  });
  test('changed offers: every change resets both approvals and the countdown, and an approval of an older revision is refused', () => {
    const a = prof([item('a1'), item('a2')]), b = prof([item('b1')]); const s = open(a, b);
    SO.setOffer(s, 1, a, ['a1'], 3); assert.strictEqual(SO.approve(s, 1, 0, 4).reason, 'changed', 'revision 0 is stale');
    assert.strictEqual(SO.approve(s, 1, s.rev, 4).ok, true); assert.strictEqual(SO.approve(s, 2, s.rev, 5).countdown, true);
    assert.strictEqual(s.state, 'countdown'); assert.strictEqual(s.countdownEnd, 5 + SO.S.TradeCountdownSeconds);
    SO.setOffer(s, 2, b, ['b1'], 6); // the partner changes their offer during the countdown
    assert.strictEqual(s.state, 'open'); assert.deepStrictEqual(s.approved, { 1: false, 2: false }); assert.strictEqual(s.countdownEnd, 0);
    const stale = s.rev - 1; assert.strictEqual(SO.approve(s, 1, stale, 7).reason, 'changed');
    SO.approve(s, 1, s.rev, 7); SO.approve(s, 2, s.rev, 7);
    SO.setOffer(s, 1, a, ['a1', 'a2'], 8); assert.strictEqual(s.state, 'open', 'adding an item resets');
    SO.setOffer(s, 1, a, [], 9); assert.strictEqual(s.rev > stale, true);
    assert.strictEqual(SO.unapprove(s, 1, 10).ok, true);
  });
  test('two approvals and a countdown are needed; an empty trade cannot be approved; a withdrawn approval stops the clock', () => {
    const a = prof([item('a1')]), b = prof([item('b1')]); const s = open(a, b);
    assert.strictEqual(SO.approve(s, 1, s.rev, 2).reason, 'empty');
    SO.setOffer(s, 1, a, ['a1'], 3); SO.approve(s, 1, s.rev, 4);
    assert.strictEqual(s.state, 'open'); assert.strictEqual(SO.tick(s, 5), null, 'one approval is not enough');
    SO.approve(s, 2, s.rev, 6); assert.strictEqual(SO.tick(s, 6 + SO.S.TradeCountdownSeconds - 0.1), null);
    SO.unapprove(s, 2, 7); assert.strictEqual(SO.tick(s, 100), null); assert.strictEqual(s.state, 'open');
    SO.approve(s, 2, s.rev, 8); assert.strictEqual(SO.approve(s, 2, s.rev, 8).reason, 'not_open', 'a duplicate approval during the countdown is a no-op');
    assert.strictEqual(SO.tick(s, 8 + SO.S.TradeCountdownSeconds), 'ready');
    assert.strictEqual(SO.cancel(s, 1, 'cancelled').closed, 'cancelled'); assert.strictEqual(SO.cancel(s, 1).reason, 'not_live');
    const idle = open(a, b); assert.strictEqual(SO.tick(idle, 1 + SO.S.TradeIdleSeconds + 1), 'idle');
  });
  test('ownership is re-checked at the moment of commit: a sold, favourited or placed offer fails and nothing moves', () => {
    for (const mutate of [(p) => M.eSell(p, 'a1'), (p) => { p.inventory[0].favorite = true; }, (p) => M.ePlace(p, 'a1', 1), (p) => { p.inventory.length = 0; }]) {
      const a = prof([item('a1')]), b = prof([item('b1')]); const s = open(a, b);
      SO.setOffer(s, 1, a, ['a1'], 2); SO.setOffer(s, 2, b, ['b1'], 2); SO.approve(s, 1, s.rev, 3); SO.approve(s, 2, s.rev, 3);
      mutate(a); const before = clone([a, b]);
      assert.strictEqual(SO.validate(s, a, b).ok, false); assert.deepStrictEqual([a, b], before);
    }
  });
  test('room: a trade that would overfill someone is refused, an even swap is always fine', () => {
    const cap = SO.capacity(prof());
    const full = prof(Array.from({ length: cap }, (_, i) => item('f' + i))), other = prof([item('o1'), item('o2')]);
    const s = open(full, other); SO.setOffer(s, 1, full, ['f0'], 2); SO.setOffer(s, 2, other, ['o1', 'o2'], 2);
    assert.deepStrictEqual([SO.validate(s, full, other).reason, SO.validate(s, full, other).side], ['no_room', 1]);
    SO.setOffer(s, 1, full, ['f0', 'f1'], 3); assert.strictEqual(SO.validate(s, full, other).ok, true);
  });

  console.log('Social (09): durable transfers (interrupted trades, retries, reconciliation)');
  // A tiny two-store world: `live` objects are memory, `store` holds the last saved JSON.
  function world() {
    const w = { A: prof([item('a1', { creature: 'Banana Bandito' }), item('a2')]), B: prof([item('b1', { creature: 'Pickle Pigeon' })]), store: {}, saved: [] };
    w.save = (k) => { w.store[k] = JSON.stringify(w[k]); w.saved.push(k); };
    w.save('A'); w.save('B');
    return w;
  }
  const spec = (txn, partner, give, get, extra = {}) => ({ txn, partner, kind: 'trade', give, get, deliver: 'inventory', note: '', fromName: 'x', ...extra });
  // The service's order of operations; `crashAfter` stops the server (memory lost) after that step.
  const STEPS = ['prepA', 'prepB', 'savePrep', 'decideA', 'saveA', 'applyA', 'applyB', 'saveAfterA', 'saveAfterB'];
  function run(w, txn, crashAfter, opts = {}) {
    const a = w.A, b = w.B, giveA = opts.giveA || ['a1'], giveB = opts.giveB || ['b1'];
    const getA = giveB.map((id) => clone(b.inventory.find((i) => i.id === id))), getB = giveA.map((id) => clone(a.inventory.find((i) => i.id === id)));
    const done = (step) => crashAfter === step;
    assert.ok(SO.prepare(a, spec(txn, 2, giveA, getA), 1000).ok); if (done('prepA')) return 'crashed';
    assert.ok(SO.prepare(b, spec(txn, 1, giveB, getB), 1000).ok); if (done('prepB')) return 'crashed';
    w.save('A'); w.save('B'); if (done('savePrep')) return 'crashed';
    assert.ok(SO.decide(a, txn, 1001).ok); if (done('decideA')) return 'crashed';
    w.save('A'); if (done('saveA')) return 'crashed';
    assert.ok(SO.apply(a, txn, ctx(1002)).ok); if (done('applyA')) return 'crashed';
    assert.ok(SO.apply(b, txn, ctx(1002)).ok); if (done('applyB')) return 'crashed';
    w.save('A'); if (done('saveAfterA')) return 'crashed';
    w.save('B'); return 'finished';
  }
  // Both players come back (any order) at `now`; each reconciles against the other's SAVED profile.
  function recover(w, now, order = ['A', 'B']) {
    const mem = { A: JSON.parse(w.store.A), B: JSON.parse(w.store.B) };
    const who = { A: 1, B: 2 };
    for (const k of order) {
      const other = k === 'A' ? 'B' : 'A';
      const r = SO.reconcile(mem[k], (pid, txn) => SO.stateIn(mem[other], txn), ctx(now));
      for (const t of Object.keys(r)) assert.ok(['applied', 'rolledback', 'waiting'].includes(r[t]), r[t]);
      w.store[k] = JSON.stringify(mem[k]); void who;
    }
    return mem;
  }
  const LATE = 1000 + SO.S.TransferTimeoutSeconds + 1;
  test('a trade that finishes moves each creature exactly once, with details intact, and cleans up its record', () => {
    const w = world(); assert.strictEqual(run(w, 'T1', null), 'finished');
    assert.deepStrictEqual(ids(w.A), ['a2', 'b1']); assert.deepStrictEqual(ids(w.B), ['a1']);
    assert.strictEqual(w.A.inventory.find((i) => i.id === 'b1').creature, 'Pickle Pigeon');
    for (const p of [w.A, w.B]) { assert.deepStrictEqual(p.transfers, {}); assert.ok(p.trades.done.T1); assert.strictEqual(p.records.trades, 1); assert.strictEqual(p.trades.log.length, 1); assert.ok(!p.inventory.some((i) => i.reserved)); }
    assert.ok(w.A.discovered.pickle_pigeon, 'the received creature is discovered');
  });
  test('retry / replay: applying or preparing the same transfer again changes nothing', () => {
    const w = world(); run(w, 'T1', null); const before = clone([w.A, w.B]);
    assert.strictEqual(SO.apply(w.A, 'T1', ctx(2000)).already, true); assert.strictEqual(SO.apply(w.B, 'T1', ctx(2000)).already, true);
    assert.strictEqual(SO.prepare(w.A, spec('T1', 2, ['a2'], []), 2000).reason, 'repeat');
    assert.deepStrictEqual([w.A, w.B], before);
    assert.strictEqual(SO.apply(w.A, 'nope', ctx()).reason, 'unknown'); assert.strictEqual(SO.prepare(w.A, spec('', 2, [], []), 1).reason, 'bad_txn');
  });
  test('reserved items cannot be sold, placed, fused or traded again while a transfer is unfinished', () => {
    const w = world(); run(w, 'T1', 'savePrep');
    assert.strictEqual(M.eSell(w.A, 'a1').reason, 'reserved'); assert.strictEqual(M.ePlace(w.A, 'a1', 1).reason, 'reserved');
    assert.strictEqual(M.machine(w.A, 'a1', 0.5, { now: 0, newId: () => 'x' }).reason, 'reserved');
    const s = open(w.A, w.B); assert.strictEqual(SO.setOffer(s, 1, w.A, ['a1'], 2).reason, 'reserved');
    assert.strictEqual(M.fusePlan(w.A, ['a1', 'a1', 'a1']).reason, 'reserved');
  });
  test('a crash at EVERY step: after both players return, ownership is consistent and no creature is lost or duplicated', () => {
    for (const step of STEPS) {
      for (const order of [['A', 'B'], ['B', 'A']]) {
        const w = world(); const total = allIds(w.A, w.B);
        run(w, 'T9', step);
        // memory is gone; recover from what was saved. First soon after (record fresh), then after the timeout.
        let mem = recover(w, 1005, order);
        mem = recover(w, LATE, order);
        const whole = allIds(mem.A, mem.B);
        assert.deepStrictEqual(whole, total, `${step}/${order}: ids conserved`);
        const swapped = ids(mem.A).includes('b1');
        if (swapped) assert.ok(ids(mem.B).includes('a1') && !ids(mem.A).includes('a1') && !ids(mem.B).includes('b1'), `${step}: full swap`);
        else assert.ok(ids(mem.A).includes('a1') && ids(mem.B).includes('b1'), `${step}: nothing moved`);
        for (const p of [mem.A, mem.B]) { assert.deepStrictEqual(p.transfers, {}, `${step}: no record left`); assert.ok(!p.inventory.some((i) => i.reserved), `${step}: nothing stays reserved`); }
        // a crash before the commit point rolls back; after it the trade completes
        const committed = ['saveA', 'applyA', 'applyB', 'saveAfterA', 'saveAfterB'].includes(step);
        assert.strictEqual(swapped, committed, `${step}: ${committed ? 'commit was durable' : 'no durable commit'}`);
      }
    }
  });
  test('disconnect mid-transfer: the partner who stayed finishes; the one who left keeps their items reserved until they return, then reconciles', () => {
    const w = world(); run(w, 'T5', 'saveAfterA'); // A saved after applying; B never saved their apply (left / server died)
    assert.deepStrictEqual(ids(JSON.parse(w.store.A)), ['a2', 'b1']);
    const bStored = JSON.parse(w.store.B); assert.ok(bStored.transfers.T5 && bStored.inventory.find((i) => i.id === 'b1').reserved === 'T5', 'B still holds a reserved record');
    assert.strictEqual(SO.reconcileAction(bStored, 'T5', 'applied', 1001), 'apply', 'a partner that applied commits it');
    assert.strictEqual(SO.reconcileAction(bStored, 'T5', 'unknown', LATE), 'wait', 'if the partner cannot be read, wait (never guess)');
    const mem = recover(w, 1002, ['B']); assert.deepStrictEqual(ids(mem.B), ['a1']);
  });
  test('an undecided record is only rolled back after the timeout and only if the partner never committed', () => {
    const w = world(); run(w, 'T6', 'savePrep'); const a = JSON.parse(w.store.A);
    assert.strictEqual(SO.reconcileAction(a, 'T6', 'prepared', 1100), 'wait');
    assert.strictEqual(SO.reconcileAction(a, 'T6', 'gone', 1100), 'wait', 'the partner may simply not have prepared yet');
    assert.strictEqual(SO.reconcileAction(a, 'T6', 'prepared', LATE), 'rollback');
    assert.strictEqual(SO.reconcileAction(a, 'T6', 'decided', LATE), 'apply', 'a decided partner always wins over the timeout');
    assert.strictEqual(SO.decide(a, 'T6', LATE).reason, 'too_late', 'nobody can decide a record the other side may already have rolled back');
    SO.decide(a, 'T6', 1100); assert.strictEqual(SO.rollback(a, 'T6').reason, 'decided', 'a decided transfer is never rolled back');
    assert.strictEqual(SO.reconcileAction(a, 'zzz', 'gone', 5), 'none');
  });
  test('review: commit evidence outlives 100+ later trades, so a partner that returns late completes instead of rolling back', () => {
    const w = world(); run(w, 'LATE1', 'saveAfterA'); // A applied and saved; B still holds a saved, prepared record (never saved after)
    const A = JSON.parse(w.store.A); assert.ok(A.trades.done.LATE1);
    A.inventory.push({ id: 'x0', creature: 'Toasty Toado', rarity: 'Common', distance: 1, acquired: 1 });
    for (let i = 1; i <= 150; i++) { // 150 further completed gifts/trades by A, far past the old 100-entry log
      const t = 'N' + i; A.transfers[t] = { txn: t, partner: 9, kind: 'gift', give: [], get: [], deliver: 'mailbox', note: '', fromName: 'x', state: 'decided', at: 1500 + i };
      assert.ok(SO.apply(A, t, ctx(1500 + i)).ok);
    }
    assert.ok(A.trades.done.LATE1 !== undefined, 'the proof is still there after 150 more');
    const B = JSON.parse(w.store.B);
    assert.strictEqual(SO.reconcileAction(B, 'LATE1', SO.stateIn(A, 'LATE1'), LATE), 'apply');
    SO.reconcile(B, (pid, txn) => SO.stateIn(A, txn), ctx(LATE));
    assert.deepStrictEqual(ids(B), ['a1'], 'B received A creature; nothing was rolled back');
    assert.ok(ids(A).includes('b1'), 'A retained the creature received from B');
    assert.strictEqual(ids(A).filter((i) => i === 'b1').length + ids(B).filter((i) => i === 'b1').length, 1, 'b1 exists exactly once');
    // evidence only expires with age; a record older than that never guesses a rollback
    const old = JSON.parse(w.store.B); assert.strictEqual(SO.reconcileAction(old, 'LATE1', 'gone', 1000 + SO.S.DoneKeepSeconds + 1), 'wait');
    const aged = JSON.parse(w.store.A); SO.apply(aged, 'NEW', ctx(1)); const t2 = 'AGE'; aged.transfers[t2] = { txn: t2, partner: 9, kind: 'gift', give: [], get: [], deliver: 'mailbox', note: '', fromName: 'x', state: 'decided', at: 1 };
    SO.apply(aged, t2, ctx(1002 + SO.S.DoneKeepSeconds + 5)); assert.strictEqual(aged.trades.done.LATE1, undefined, 'entries older than DoneKeepSeconds are dropped');
  });
  test('expired trade evidence is ambiguous: neither forced rollback nor forced apply is safe', () => {
    const committed = world(); run(committed, 'OLD', 'saveAfterA');
    const A = JSON.parse(committed.store.A), B = JSON.parse(committed.store.B);
    const age = 1003 + SO.S.DoneKeepSeconds + 1;
    A.transfers.PRUNE = { txn: 'PRUNE', partner: 9, kind: 'gift', give: [], get: [], deliver: 'mailbox', note: '', fromName: 'x', state: 'decided', at: age };
    assert.ok(SO.apply(A, 'PRUNE', ctx(age)).ok);
    const uncommitted = world(); run(uncommitted, 'OLD', 'savePrep');
    const C = JSON.parse(uncommitted.store.A), D = JSON.parse(uncommitted.store.B);
    assert.ok(SO.rollback(C, 'OLD').ok);
    assert.deepStrictEqual(B, D, 'waiting profile is identical in the two histories');
    assert.strictEqual(SO.stateIn(A, 'OLD'), 'gone'); assert.strictEqual(SO.stateIn(C, 'OLD'), 'gone');
    for (const p of [B, D]) {
      assert.strictEqual(SO.reconcile(p, () => 'gone', ctx(age)).OLD, 'waiting');
      assert.strictEqual(p.inventory.find((i) => i.id === 'b1').reserved, 'OLD');
    }
    const forcedRollback = clone(B); assert.ok(SO.rollback(forcedRollback, 'OLD').ok);
    assert.strictEqual(allIds(A, forcedRollback).filter((id) => id === 'b1').length, 2, 'rollback duplicates the committed partner item');
    const forcedApply = clone(D); assert.ok(SO.apply(forcedApply, 'OLD', ctx(age)).ok);
    assert.strictEqual(allIds(C, forcedApply).filter((id) => id === 'a1').length, 2, 'apply duplicates the uncommitted partner item');
  });
  test('review: a partner whose load failed (temporary default profile) is never taken as proof; the stored profile decides or we wait', () => {
    const w = world(); run(w, 'FL1', 'saveAfterA'); const A = JSON.parse(w.store.A), B = JSON.parse(w.store.B);
    const defaults = prof(); // what a failed-load session holds in memory
    assert.strictEqual(SO.stateIn(defaults, 'FL1'), 'gone', 'a default profile would read as gone and trigger the rollback');
    // B (prepared) asks about A, whose session failed to load: the in-memory default is ignored and the stored A is used
    assert.strictEqual(SO.lookupState(defaults, true, A, 'FL1'), 'applied');
    assert.strictEqual(SO.lookupState(defaults, true, false, 'FL1'), 'unknown', 'store unreadable too: wait');
    assert.strictEqual(SO.reconcileAction(B, 'FL1', SO.lookupState(defaults, true, false, 'FL1'), LATE), 'wait');
    assert.strictEqual(SO.lookupState(null, true, null, 'FL1'), 'gone', 'no profile anywhere: nothing was committed there');
    assert.strictEqual(SO.lookupState(A, false, 'ignored', 'FL1'), 'applied', 'a loaded writable profile is trusted');
    const r = SO.reconcile(B, (pid, txn) => SO.lookupState(defaults, true, false, txn), ctx(LATE)); assert.strictEqual(r.FL1, 'waiting'); assert.ok(B.transfers.FL1, 'still reserved, not rolled back');
    const svc = read('src/server/SocialService.luau'); const lk = svc.slice(svc.indexOf('local function lookup'), svc.indexOf('local done = SocialLogic.reconcile'));
    assert.ok(/DataService\.isReadOnly\(other\)/.test(lk) && /SocialLogic\.lookupState\(online, readOnly, peeked, txn\)/.test(lk) && /DataService\.peek\(partnerId\)/.test(lk), 'the service consults the stored profile for a read-only partner');
  });
  test('a failure in the middle of applying restores the profile and the same transfer can be retried', () => {
    const w = world(); SO.prepare(w.A, spec('T7', 2, ['a1'], [item('b1', { creature: 'Pickle Pigeon' })]), 1000); SO.decide(w.A, 'T7', 1000);
    const before = clone(w.A);
    assert.strictEqual(SO.apply(w.A, 'T7', ctx(1002, () => { throw new Error('boom'); })).reason, 'failed'); assert.deepStrictEqual(w.A, before);
    assert.strictEqual(SO.apply(w.A, 'T7', ctx(1003)).ok, true); assert.deepStrictEqual(ids(w.A), ['a2', 'b1']);
  });
  test('a given creature that was sitting on a pad leaves the pad; nothing placed can be traded in the first place', () => {
    const a = prof([item('a1')]); a.placements = { 1: 'a1' }; a.inventory[0].placed = true;
    assert.strictEqual(SO.prepare(a, spec('P', 2, ['a1'], []), 1).reason, 'placed');
  });

  console.log('Social (09): gifts and the mailbox');
  test('a gift moves the creature into the recipient mailbox exactly once; the sender loses it once', () => {
    const w = world(); const get = [clone(w.A.inventory[0])];
    const sa = { txn: 'G1', partner: 2, kind: 'gift', give: ['a1'], get: [], deliver: 'mailbox', note: '', fromName: 'Ann' };
    const sb = { txn: 'G1', partner: 1, kind: 'gift', give: [], get, deliver: 'mailbox', note: '', fromName: 'Ann' };
    assert.ok(SO.prepare(w.A, sa, 1000).ok && SO.prepare(w.B, sb, 1000).ok); SO.decide(w.A, 'G1', 1000);
    SO.apply(w.A, 'G1', ctx()); SO.apply(w.B, 'G1', ctx()); SO.apply(w.B, 'G1', ctx()); // a retry
    assert.deepStrictEqual(ids(w.A), ['a2']); assert.strictEqual(w.B.mailbox.length, 1); assert.strictEqual(w.B.mailbox[0].item.id, 'a1');
    assert.strictEqual(w.A.records.gifts, 1); assert.strictEqual(w.B.records.gifts, 0, 'only the giver counts a gift');
    assert.ok(!w.A.inventory.some((i) => i.id === 'a1') && !w.B.inventory.some((i) => i.id === 'a1'), 'in the mailbox, in nobody\'s inventory');
  });
  const mailed = () => { const p = prof(); p.mailbox.push({ id: 'mail1', from: 1, fromName: 'Ann', item: item('gift', { favorite: true, placed: true }), note: '', at: 1 }); return p; };
  test('simultaneous claims of one gift give the creature once; the second claim finds nothing', () => {
    const p = mailed(); const r1 = SO.claim(p, 'mail1', ctx()), r2 = SO.claim(p, 'mail1', ctx());
    assert.strictEqual(r1.ok, true); assert.strictEqual(r2.reason, 'unknown_mail');
    assert.deepStrictEqual(ids(p), ['gift']); assert.strictEqual(p.mailbox.length, 0);
    assert.ok(p.inventory[0].favorite === undefined && p.inventory[0].placed === undefined, 'it arrives unplaced and unfavourited');
    assert.strictEqual(SO.claim(p, 5, ctx()).reason, 'unknown_mail'); assert.strictEqual(SO.claim(p, 'x'.repeat(5), ctx()).reason, 'unknown_mail');
  });
  test('claiming keeps the gift when storage is full or the claim fails, and the retry works', () => {
    const p = mailed(); p.inventory = Array.from({ length: SO.capacity(p) }, (_, i) => item('f' + i));
    assert.strictEqual(SO.claim(p, 'mail1', ctx()).reason, 'storage_full'); assert.strictEqual(p.mailbox.length, 1);
    p.inventory.pop(); const before = clone(p);
    assert.strictEqual(SO.claim(p, 'mail1', ctx(1, () => { throw new Error('boom'); })).reason, 'failed'); assert.deepStrictEqual(p, before);
    assert.strictEqual(SO.claim(p, 'mail1', ctx()).ok, true); assert.strictEqual(p.mailbox.length, 0);
  });
  test('a full mailbox refuses another gift before anything is reserved', () => {
    const a = prof([item('a1')]); const b = prof(); b.mailbox = Array.from({ length: SO.S.MailboxMax }, (_, i) => ({ id: 'm' + i, from: 1, fromName: 'x', item: item('z' + i), note: '', at: 1 }));
    assert.strictEqual(SO.prepare(b, { txn: 'G', partner: 1, kind: 'gift', give: [], get: [item('a1')], deliver: 'mailbox', note: '', fromName: 'x' }, 1).reason, 'mailbox_full');
    assert.deepStrictEqual(b.transfers, {});
  });

  console.log('Social (09): titles, achievements, visits, alerts, friends, leaderboards');
  test('achievements unlock once, pay once and unlock their title', () => {
    const p = prof(); p.records.escapes = 10; p.records.bestStreak = 5;
    const first = SO.checkAchievements(p, SO.stats(p, 0), 50);
    assert.deepStrictEqual(first.map((a) => a.id).sort(), ['first_escape', 'streak_5', 'ten_escapes']);
    const money = p.money; assert.deepStrictEqual(SO.checkAchievements(p, SO.stats(p, 0), 60), []); assert.strictEqual(p.money, money, 'no second payout');
    assert.strictEqual(M.setTitle(p, 'Escape Artist').ok, true); assert.strictEqual(M.setTitle(p, 'Curator').reason, 'locked');
    assert.ok(M.titlesOf(p).includes('Escape Artist') && !M.titlesOf(p).includes('Unstoppable'));
  });
  test('visits count for both players, can be switched off, and friends luck is capped', () => {
    const v = prof(), t = prof();
    assert.strictEqual(SO.visit(v, t).ok, true); assert.deepStrictEqual([v.records.visitsMade, t.records.visitsReceived], [1, 1]);
    t.social.visitsOpen = false; assert.strictEqual(SO.visit(v, t).reason, 'closed'); assert.strictEqual(v.records.visitsMade, 1);
    assert.strictEqual(SO.friendsLuck(0), 0); assert.strictEqual(SO.friendsLuck(2), 2 * SO.S.FriendsLuckPerFriend); assert.strictEqual(SO.friendsLuck(99), SO.S.FriendsLuckCap);
    assert.strictEqual(SO.friendsLuck(-3), 0); assert.strictEqual(SO.friendsLuck(NaN), 0);
  });
  test('rare discovery alerts: server from Legendary, worldwide from Divine, none below', () => {
    assert.strictEqual(SO.alertLevel('Epic'), null); assert.strictEqual(SO.alertLevel('Legendary'), 'server'); assert.strictEqual(SO.alertLevel('Godly'), 'server');
    assert.strictEqual(SO.alertLevel('Divine'), 'global'); assert.strictEqual(SO.alertLevel('Transcendent'), 'global'); assert.strictEqual(SO.alertLevel('Bogus'), null);
  });
  test('leaderboards: all nine boards, whole non-negative scores, stable ranking, and a changed stat moves the player', () => {
    // ASK-54: the four headline boards lead (Longest spit, Rebirths, Lifetime money, Income/s), the rest follow.
    assert.deepStrictEqual(SO.S.Boards.map((b) => b.stat), ['longestSpit', 'rebirths', 'lifetimeMoney', 'income', 'power', 'speed', 'discoveries', 'escapes', 'bestStreak']);
    assert.strictEqual(SO.S.BoardTop, 100, 'a real top 100');
    assert.deepStrictEqual([SO.boardScore(12.9), SO.boardScore(-4), SO.boardScore(NaN), SO.boardScore(Infinity), SO.boardScore(1e300)], [12, 0, 0, 0, SO.S.BoardScoreMax]);
    const e = (userId, score) => ({ userId, name: 'p' + userId, score });
    assert.deepStrictEqual(SO.rank([e(3, 5), e(1, 9), e(2, 5)], 2).map((x) => x.userId), [1, 2], 'ties go to the lower user id');
    const a = prof(), b = prof(); const board = (stat) => SO.rank([e(1, SO.boardScore(SO.stats(a, 0)[stat])), e(2, SO.boardScore(SO.stats(b, 0)[stat]))], 9).map((x) => x.userId);
    b.records.escapes = 3; assert.deepStrictEqual(board('escapes'), [2, 1]);
    M.noteRun(a, 'success', item('x')); M.noteRun(a, 'success', item('y')); M.noteRun(a, 'success', item('z')); M.noteRun(a, 'success', item('w'));
    assert.deepStrictEqual(board('escapes'), [1, 2], 'a new escape count reorders the board'); assert.deepStrictEqual(board('bestStreak'), [1, 2]);
    a.power = 500; assert.deepStrictEqual(board('power'), [1, 2]);
    const stored = [e(1, 10), e(7, 4)], live = [e(1, 8), e(2, 6)];
    assert.deepStrictEqual(SO.merge(stored, live, 3).map((x) => [x.userId, x.score]), [[1, 10], [2, 6], [7, 4]], 'the best of stored and live, one row per player');
    assert.strictEqual(SO.merge(stored, live, 1).length, 1);
    assert.strictEqual(SO.boardById('streak').stat, 'bestStreak'); assert.strictEqual(SO.boardById('x'), null);
  });
  test('stats cover every board figure for a played profile', () => {
    const p = prof(); p.records.lifetimeMoney = 1234.7; p.progression.totalRebirths = 4; p.discovered = { a: {}, b: {} };
    const s = SO.stats(p, 55); assert.deepStrictEqual([s.lifetimeMoney, s.rebirths, s.discoveries, s.income, s.power, s.speed], [1234.7, 4, 2, 55, M.C.B.StartPower, 0]);
  });

  console.log('Social (09): Luau source contracts');
  test('Luau Social constants parse and match the mirror (nothing hard-coded in the logic)', () => {
    const lg = read('src/server/SocialLogic.luau'), sv = read('src/server/SocialService.luau'), mt = read('src/shared/SocialMath.luau');
    for (const k of ['MaxOffer', 'TradeCountdownSeconds', 'InviteSeconds', 'TradeIdleSeconds', 'TransferTimeoutSeconds', 'MailboxMax', 'TradeLogMax', 'DoneKeepSeconds']) assert.ok(new RegExp('S\\.' + k).test(lg), k);
    assert.ok(/S\.FriendsLuckCap/.test(mt) && /S\.AlertGlobalRarity/.test(mt) && /S\.BoardScoreMax/.test(mt));
    for (const k of ['SocialRateCount', 'GiftCooldownSeconds', 'VisitCooldownSeconds', 'BoardRefreshSeconds', 'BoardTop']) assert.ok(new RegExp('S\\.' + k).test(sv), k);
    assert.ok(!/\b(30|180|300|50|100)\b/.test(lg.replace(/--.*$/gm, '').replace(/"[^"]*"/g, '')), 'no magic numbers left in SocialLogic');
    assert.ok(/task\.wait\(S\.SessionPollSeconds\)/.test(sv) && /sweep >= S\.SweepSeconds/.test(sv) && !/task\.wait\(0\.5\)|sweep >= 15/.test(sv), 'loop cadences come from Config');
  });
  test('Luau SocialService: one validated, rate-limited request; commit order is prepare -> save -> decide -> apply; the client names ids only', () => {
    const sv = read('src/server/SocialService.luau');
    assert.ok(/OnServerEvent:Connect\(function\(player, action: any, a: any, b: any\)/.test(sv) && /type\(action\) ~= "string" or not ACTIONS\[action\] or not limiter:allow/.test(sv));
    const t = sv.slice(sv.indexOf('local function transfer'), sv.indexOf('local function commitTrade'));
    const order = ['SocialLogic.prepare(profA', 'SocialLogic.prepare(profB', 'saveBoth(pa, pb)', 'SocialLogic.decide(profA', 'SocialLogic.apply(profA', 'SocialLogic.apply(profB'].map((k) => t.indexOf(k));
    assert.ok(order.every((x, i) => x >= 0 && (i === 0 || x > order[i - 1])), 'order ' + order);
    assert.ok(/if not saveBoth\(pa, pb\) then\s+return undo\("save_failed"\)/.test(t), 'both recovery records are saved before the commit point');
    assert.ok(/DataService\.isReadOnly/.test(sv) && /usable\(/.test(sv), 'a read-only (failed-load) profile never trades');
    assert.ok(/SocialService\.reconcile\(player\)/.test(sv) && /DataService\.peek/.test(sv), 'reconciled on join and against the partner stored profile');
    assert.ok(/committing\[s\.id\]/.test(sv), 'a session mid-commit rejects further requests');
    for (const a of ['sync', 'optIn', 'invite', 'accept', 'decline', 'offer', 'approve', 'unapprove', 'cancel', 'gift', 'claim', 'visit', 'board']) assert.ok(new RegExp('\\b' + a + ' = true').test(sv), a);
    assert.ok(!/FireClient\([^)]*profile\b/.test(sv), 'no profile table is sent to clients');
    for (const r of ['SocialRequest', 'SocialReply', 'SocialSync', 'SocialAnnounce']) assert.ok(read('src/shared/Remotes.luau').includes('"' + r + '"'), r);
    assert.ok(/SocialService\.start\(/.test(read('src/server/Bootstrap.server.luau')) && /SocialService\.onJoin\(player\)/.test(read('src/server/Bootstrap.server.luau')));
  });
  test('Luau SocialService.start never blocks the bootstrap thread (SubscribeAsync runs in task.spawn) and the other services start after it', () => {
    const sv = read('src/server/SocialService.luau'); assert.ok(/task\.spawn\(function\(\)\s+pcall\(function\(\)\s+MessagingService:SubscribeAsync/.test(sv));
    const b = read('src/server/Bootstrap.server.luau'); assert.ok(b.indexOf('SocialService.start(') < b.indexOf('EventsService.start(') && b.indexOf('EventsService.start(') < b.indexOf('StoreService.start('));
  });
  test('Luau DataService: v5 migration fills the social fields and a peek never writes', () => {
    const d = read('src/server/DataService.luau');
    assert.ok(/migrations\[4\] = function\(raw\)\s+SocialMath\.clean\(raw\)/.test(d));
    assert.ok(/function DataService\.peek[\s\S]*return nil -- cancel: a peek never writes/.test(d));
    assert.ok(/Version = [5-9],/.test(read('src/shared/Config.luau')));
  });
  test('Luau: reserved items are refused by sale, placement, fusion and the machine; rare finds raise alerts', () => {
    for (const [f, re] of [['src/server/EconomyLogic.luau', /item\.reserved then\s+return fail\("reserved"\)/g], ['src/server/ProgressionLogic.luau', /item\.reserved then\s+(?:\t)*return fail\("reserved"\)/g]]) assert.ok((read(f).match(re) || []).length >= 2, f);
    assert.ok(/SocialLogic\.noteRun\(profile, outcome, awarded\)/.test(read('src/server/RunLogic.luau')));
    assert.ok(/for _, fn in listeners do\s+task\.spawn\(fn, rec\.player, outcome, result\.awarded\)/.test(read('src/server/ChaseService.luau')));
    assert.ok(/SocialMath\.alertLevel\(item\.rarity\)/.test(read('src/server/SocialService.luau')));
  });
};
