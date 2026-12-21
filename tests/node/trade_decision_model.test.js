'use strict';
// An abstract, bounded candidate protocol, NOT the game's trade implementation. State changes
// below stand for atomic durable writes; actual DataStore, migration, crashes and fencing are not modeled.
module.exports = function register({ test, assert }) {
  function explore(allowEarlyCommit) {
    const initial = { decision: 'N', p: [0, 0], ack: [false, false], epoch: [0, 0], order: '' };
    const pending = [initial], seen = new Set(), outcomes = new Set();
    const key = (s) => JSON.stringify(s);
    const copy = (s) => ({ ...s, p: [...s.p], ack: [...s.ack], epoch: [...s.epoch] });
    let checked = 0;
    while (pending.length) {
      const s = pending.pop(), k = key(s);
      if (seen.has(k)) continue;
      seen.add(k); checked++;
      const commit = s.decision.toUpperCase() === 'C';
      const abort = s.decision.toUpperCase() === 'A';
      // A prepared side's original item is reserved and unavailable; a completed side has
      // exactly the item chosen by the durable terminal decision. No usable item may duplicate.
      for (let item = 0; item < 2; item++) {
        let usable = 0;
        if (s.p[item] === 0 || (s.p[item] === 2 && abort)) usable++;
        if (s.p[1 - item] === 2 && commit) usable++;
        if (usable > 1) return { safe: false, state: s, item, checked };
        if (s.p[0] === 2 && s.p[1] === 2) assert.strictEqual(usable, 1, 'terminal ownership');
      }
      if (s.p[0] === 2 && s.p[1] === 2) outcomes.add(`${s.decision.toUpperCase()}:${s.order}`);
      const add = (fn) => { const n = copy(s); fn(n); if (!seen.has(key(n))) pending.push(n); };
      if (s.decision === 'N') {
        for (let i = 0; i < 2; i++) if (s.p[i] === 0) add(n => { n.p[i] = 1; });
        if ((s.p[0] === 1 && s.p[1] === 1) || (allowEarlyCommit && (s.p[0] === 1 || s.p[1] === 1))) add(n => { n.decision = 'C'; });
        add(n => { n.decision = 'A'; }); // timeout competes atomically with commit
      }
      if (commit || abort) {
        for (let i = 0; i < 2; i++) {
          // Only a matching current session fence may resolve a prepared profile. On abort,
          // an unprepared side can record completion without changing its inventory.
          if (s.p[i] !== 2 && (abort || s.p[i] === 1)) add(n => { n.p[i] = 2; n.order += i === 0 ? 'A' : 'B'; });
          if (s.p[i] === 2 && !s.ack[i]) add(n => { n.ack[i] = true; });
        }
      }
      // Compact payload only after both durable acknowledgements; retain an immutable tombstone.
      if ((s.decision === 'C' || s.decision === 'A') && s.ack[0] && s.ack[1]) add(n => { n.decision = n.decision.toLowerCase(); });
      // Model a rejoin/lease takeover once per side. A stale-session save is a no-op by assumption.
      for (let i = 0; i < 2; i++) if (s.epoch[i] === 0) add(n => { n.epoch[i] = 1; });
      // A crash, lost response, failed read, retry or stale fenced write can leave durable state
      // unchanged. Re-exploring every reachable state covers the next successful operation.
    }
    return { safe: true, checked, outcomes };
  }

  test('bounded candidate ledger model preserves usable ownership across decisions, retries and acknowledged compaction', () => {
    const result = explore(false);
    assert.ok(result.safe); assert.ok(result.checked > 100);
    for (const outcome of ['C:AB', 'C:BA', 'A:AB', 'A:BA']) assert.ok(result.outcomes.has(outcome), `missing ${outcome}`);
  });
  test('candidate model detects duplicate ownership if commit precedes both durable preparations', () => {
    const result = explore(true);
    assert.strictEqual(result.safe, false);
  });
};
