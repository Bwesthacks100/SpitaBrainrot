'use strict';
// Deterministic mirror of DataService.save / saveWithin and StoreService.process (receipt acknowledgement).
// A tiny cooperative scheduler stands in for task.spawn / task.wait; time is virtual.
const assert = require('assert');
const fs = require('fs');

function world() {
  const w = { now: 0, tasks: [], store: null, landed: [], hang: false, release: false, calls: 0 };
  w.spawn = (gen) => { const t = { gen, wake: 0, done: false }; w.tasks.push(t); return t; };
  w.run = (seconds) => { // advance virtual time in 0.05 steps, resuming every ready task
    const end = w.now + seconds;
    while (w.now < end - 1e-9) {
      for (const t of w.tasks) if (!t.done && t.wake <= w.now + 1e-9) { const r = t.gen.next(); if (r.done) t.done = true; else t.wake = w.now + r.value; }
      w.now += 0.05;
    }
  };
  // backend.update mimics UpdateAsync: the callback runs when the call starts; the write lands when it returns.
  w.update = function* (fn) {
    w.calls++;
    const value = fn(w.store && JSON.parse(w.store));
    if (w.hang) { const mine = w.hang; while (!(w.release || mine.freed)) yield 0.05; }
    if (value) { w.store = JSON.stringify(value); w.landed.push(value.profile.grants.slice()); }
    return true;
  };
  const saving = {}, receiptDirty = {};
  w.profile = { grants: [], receipts: {} };
  function* saveUnlocked() { return yield* w.update(() => ({ profile: JSON.parse(JSON.stringify(w.profile)) })); }
  w.save = function* () {
    while (saving.p) yield 0.05;
    saving.p = true;
    const gen = receiptDirty.p;
    const ok = yield* saveUnlocked();
    saving.p = false;
    if (ok && receiptDirty.p === gen) receiptDirty.p = undefined;
    return ok;
  };
  w.saveWithin = function* (seconds) {
    let done = false, result = false;
    w.spawn((function* () { result = yield* w.save(); done = true; })());
    const deadline = w.now + seconds;
    while (!done && w.now < deadline) yield 0.05;
    return done && result;
  };
  w.holding = () => saving.p === true;
  // StoreService.process: log the receipt with the grant, then acknowledge only after a real save.
  w.process = function* (id, wait) {
    if (!w.profile.receipts[id]) { w.profile.receipts[id] = true; w.profile.grants.push(id); }
    receiptDirty.p = (receiptDirty.p || 0) + 1;
    const ok = yield* w.saveWithin(wait);
    return ok ? 'Granted' : 'NotProcessedYet';
  };
  w.drive = (gen) => { const o = { out: undefined, done: false }; w.spawn((function* () { o.out = yield* gen; o.done = true; })()); return o; };
  return w;
}

module.exports = (test) => {
  test('save guard: a hung write is not abandoned; the receipt waits a bounded time and is not acknowledged', () => {
    const w = world(); w.hang = {};
    const r = w.drive(w.process('r1', 20));
    w.run(19.9); assert.strictEqual(r.done, false);
    w.run(0.3); assert.strictEqual(r.out, 'NotProcessedYet');
    assert.strictEqual(w.holding(), true, 'the lock is still held by the hung write');
    assert.strictEqual(w.landed.length, 0);
    // a later save cannot overlap the hung write
    const later = w.drive(w.save()); w.run(5); assert.strictEqual(w.calls, 1); assert.strictEqual(later.done, false);
  });
  test('save guard: a late-landing write lands once, then the retried receipt is a duplicate that is saved and acknowledged', () => {
    const w = world(); const h = w.hang = {};
    const r = w.drive(w.process('r1', 20)); w.run(21);
    assert.strictEqual(r.out, 'NotProcessedYet');
    h.freed = true; w.run(0.5); // the hung write finally returns
    assert.strictEqual(w.landed.length, 1); assert.deepStrictEqual(w.landed[0], ['r1']);
    w.hang = false;
    const retry = w.drive(w.process('r1', 20)); w.run(1);
    assert.strictEqual(retry.out, 'Granted');
    assert.deepStrictEqual(w.profile.grants, ['r1'], 'granted once');
    assert.deepStrictEqual(JSON.parse(w.store).profile.grants, ['r1'], 'stored once with its receipt id');
  });
  test('save guard: a second receipt waiting behind a hung write cannot be acknowledged until its own data is stored', () => {
    const w = world(); const h = w.hang = {};
    const a = w.drive(w.process('r1', 20)); w.run(1);
    const b = w.drive(w.process('r2', 20)); w.run(25);
    assert.strictEqual(a.out, 'NotProcessedYet'); assert.strictEqual(b.out, 'NotProcessedYet');
    h.freed = true; w.hang = false; w.run(1);
    assert.deepStrictEqual(JSON.parse(w.store).profile.grants.sort(), ['r1', 'r2'], 'the queued save carries both grants');
  });
  test('save guard: a healthy backend acknowledges at once', () => {
    const w = world(); const r = w.drive(w.process('r1', 20)); w.run(1);
    assert.strictEqual(r.out, 'Granted');
  });
  test('save guard source: lock held until the call returns, only the wait is bounded, no PurchaseGranted without a save', () => {
    const d = fs.readFileSync('src/server/DataService.luau', 'utf8');
    const s = fs.readFileSync('src/server/StoreService.luau', 'utf8');
    const save = d.slice(d.indexOf('function DataService.save('), d.indexOf('function DataService.saveWithin'));
    assert(save.includes('saving[player] = true') && save.indexOf('pcall(saveUnlocked') < save.indexOf('saving[player] = nil'));
    const within = d.slice(d.indexOf('function DataService.saveWithin'), d.indexOf('function DataService.release'));
    assert(within.includes('task.spawn') && within.includes('os.clock() < deadline'));
    assert(!/saving\[player\] = nil/.test(within), 'a timeout never releases the lock');
    assert(s.includes('DataService.saveWithin(player, Config.Data.ReceiptSaveWait)'));
    assert(/ReceiptSaveWait = \d+/.test(fs.readFileSync('src/shared/Config.luau', 'utf8')));
    const renew = d.slice(d.indexOf('function DataService.renewAll'), d.indexOf('function DataService.start'));
    assert(renew.includes('task.spawn') && renew.includes('not saving[p]'));
    assert(d.slice(d.indexOf('BindToClose')).includes('Config.Data.CloseWait'));
  });
};
