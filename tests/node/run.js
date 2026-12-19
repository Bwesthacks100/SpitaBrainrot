'use strict';
// `npm test`: dependency-free project checks. No Roblox runtime is exercised here.
const fs = require('fs');
const path = require('path');
const assert = require('assert');
const M = require('./mirror');

const root = path.resolve(__dirname, '..', '..');
let passed = 0, failed = 0;
function test(name, fn) {
  try { fn(); passed++; console.log('  ok   ' + name); }
  catch (e) { failed++; console.log('  FAIL ' + name + '\n       ' + e.message); }
}
const near = (a, b, eps, msg) => assert.ok(Math.abs(a - b) <= eps, `${msg || ''} expected ${b}, got ${a}`);
const read = (p) => fs.readFileSync(path.join(root, p), 'utf8');

console.log('Project mapping');
const project = JSON.parse(read('default.project.json'));
function walk(node, trail, out) {
  if (node.$path) out.push({ trail, p: node.$path });
  for (const [k, v] of Object.entries(node)) if (!k.startsWith('$') && typeof v === 'object') walk(v, trail + '/' + k, out);
  return out;
}
const mapped = walk(project.tree, '', []);
test('default.project.json maps Shared, Server and Client', () => {
  const t = mapped.map((m) => m.trail).join(' ');
  assert.ok(t.includes('/ReplicatedStorage/Shared'));
  assert.ok(t.includes('/ServerScriptService/Server'));
  assert.ok(t.includes('/StarterPlayer/StarterPlayerScripts/Client'));
});
test('every mapped path exists and is non-empty', () => {
  for (const m of mapped) {
    const abs = path.join(root, m.p);
    assert.ok(fs.existsSync(abs), 'missing ' + m.p);
    assert.ok(fs.readdirSync(abs).length > 0, 'empty ' + m.p);
  }
});
test('Workspace folder skeleton and ServerStorage declared', () => {
  const ws = project.tree.Workspace;
  for (const f of ['Lobby', 'Bases', 'Alley', 'Shops', 'Events', 'SafeLine']) assert.ok(ws[f], f);
  assert.ok(project.tree.ServerStorage && project.tree.StarterGui);
});
test('every Luau file under src has --!strict', () => {
  const stack = ['src'];
  while (stack.length) {
    const d = stack.pop();
    for (const f of fs.readdirSync(path.join(root, d), { withFileTypes: true })) {
      const p = path.join(d, f.name);
      if (f.isDirectory()) stack.push(p);
      else if (f.name.endsWith('.luau')) assert.ok(read(p).startsWith('--!strict'), p + ' lacks --!strict');
    }
  }
});

console.log('Bootstrap runs once');
for (const [file, key] of [['src/server/Bootstrap.server.luau', 'ServerBootstrap'], ['src/client/Bootstrap.client.luau', 'ClientBootstrap']]) {
  test(`${file} is guarded and prints exactly once`, () => {
    const s = read(file);
    assert.strictEqual((s.match(new RegExp(`runOnce\\("${key}"\\)`, 'g')) || []).length, 1);
    assert.ok(s.indexOf('runOnce') < s.indexOf('print('), 'guard must precede the print');
    assert.strictEqual((s.match(/print\("\[Spit\] (server|client) bootstrap"\)/g) || []).length, 1);
    assert.ok(/return\s*\nend/.test(s.slice(s.indexOf('runOnce'), s.indexOf('print('))), 'guard must return');
  });
}
test('runOnce semantics (mirrored): second call refuses', () => {
  const ran = {};
  const runOnce = (k) => (ran[k] ? false : (ran[k] = true));
  assert.strictEqual(runOnce('a'), true);
  assert.strictEqual(runOnce('a'), false);
});
test('Bootstrap scripts are the only Script/LocalScript entry points', () => {
  const entries = [];
  const stack = ['src'];
  while (stack.length) {
    const d = stack.pop();
    for (const f of fs.readdirSync(path.join(root, d), { withFileTypes: true })) {
      if (f.isDirectory()) stack.push(path.join(d, f.name));
      else if (/\.(server|client)\.luau$/.test(f.name)) entries.push(f.name);
    }
  }
  assert.deepStrictEqual(entries.sort(), ['Bootstrap.client.luau', 'Bootstrap.server.luau']);
});

console.log('Persistence safety (source checks)');
test('DataService refuses to save after a failed load and uses a dev namespace', () => {
  const s = read('src/server/DataService.luau');
  assert.ok(/e\.loadFailed/.test(s) && /never overwrite/i.test(s));
  assert.ok(s.includes('DevSuffix') && s.includes('IsStudio'));
  assert.ok(read('src/shared/Config.luau').includes('Version = 2'));
});

console.log('Balance math (JS mirror, constants parsed from Config.luau)');
test('config constants match balance.md', () => {
  assert.strictEqual(M.C.B.StartPower, 10);
  assert.strictEqual(M.C.B.BaseDistance, 40);
  assert.deepStrictEqual(M.ORDER.map((n) => M.C.tiers[n].multiplier), [0.7, 0.9, 1, 1.2, 1.35]);
});
test('D = 40 at power 10 and charge 1; power exponent applies', () => {
  near(M.distance(10, 1), 40, 1e-9);
  near(M.distance(20, 1), 40 * Math.pow(2, 1.15), 1e-9);
});
test('D=40: runner 2s, wall 4.28s', () => {
  near(40 / M.runnerSpeed(0), 2, 1e-9);
  near((40 + M.lead(40)) / M.wallSpeed(40), 4.2763, 1e-3);
});
test('D=250: runner 12.5s, wall 8.75s; level 6 runner 7.81s', () => {
  near(250 / M.runnerSpeed(0), 12.5, 1e-9);
  near((250 + M.lead(250)) / M.wallSpeed(250), 8.75, 1e-9);
  near(250 / M.runnerSpeed(6), 7.8125, 1e-9);
});
test('lead = max(25, 0.12D)', () => { assert.strictEqual(M.lead(40), 25); near(M.lead(500), 60, 1e-9); });
test('spare seconds: positive at 40, negative at 250 level 0, speed level helps', () => {
  assert.ok(M.spareSeconds(40, 0) > 0);
  assert.ok(M.spareSeconds(250, 0) < 0);
  assert.ok(M.spareSeconds(250, 6) > M.spareSeconds(250, 0));
});
test('risk labels', () => {
  assert.strictEqual(M.riskLabel(10), 'comfortable');
  assert.strictEqual(M.riskLabel(2), 'close');
  assert.strictEqual(M.riskLabel(0.5), 'dangerous');
  assert.strictEqual(M.riskLabel(-3.75), 'upgrade');
  assert.strictEqual(M.predict(10, 0, 0.1).risk, M.riskLabel(M.spareSeconds(28, 0)));
});
test('rarity bounds are inclusive on unrounded distance', () => {
  assert.strictEqual(M.rarityFor(100), 'Common');
  assert.strictEqual(M.rarityFor(100.0001), 'Uncommon');
  assert.strictEqual(M.rarityFor(250), 'Uncommon');
  assert.strictEqual(M.rarityFor(50000), 'Eternal');
  assert.strictEqual(M.rarityFor(50000.5), 'Transcendent');
  assert.strictEqual(M.rarityFor(1e12), 'Transcendent');
  assert.strictEqual(M.C.rarity.length, 12);
});
test('meter oscillates 0 -> 1 -> 0 and tiers map to meter bands', () => {
  const p = M.C.shot.MeterPeriod;
  near(M.meterValue(0), 0, 1e-9); near(M.meterValue(p / 2), 1, 1e-9); near(M.meterValue(p), 0, 1e-9);
  assert.deepStrictEqual([0, 0.6, 0.8, 0.92, 0.99].map(M.tierForMeter), M.ORDER);
});

console.log('Launch (JS mirror of ShotLogic)');
const POWER = 10;
function shotAtMeter(meter) {
  const st = M.newState();
  assert.ok(M.begin(st, 0, true).ok);
  const t = meter * (M.C.shot.MeterPeriod / 2); // rising half of the oscillation
  return M.release(st, t, t, true, POWER, 0);
}
test('weak < normal < perfect distance at equal power', () => {
  const weak = shotAtMeter(0.2), normal = shotAtMeter(0.65), perfect = shotAtMeter(0.93);
  assert.deepStrictEqual([weak.tier, normal.tier, perfect.tier], ['Weak', 'Good', 'Perfect']);
  assert.ok(weak.distance < normal.distance && normal.distance < perfect.distance, [weak.distance, normal.distance, perfect.distance].join(' < '));
  near(weak.distance, 28, 1e-9); near(normal.distance, 36, 1e-9); near(perfect.distance, 48, 1e-9);
});
test('distance rises with every tier', () => {
  const ds = [0.2, 0.6, 0.8, 0.92, 0.99].map((m) => shotAtMeter(m).distance);
  for (let i = 1; i < ds.length; i++) assert.ok(ds[i] > ds[i - 1]);
});
test('shot from outside the pad is rejected (begin and release)', () => {
  assert.strictEqual(M.begin(M.newState(), 0, false).reason, 'out_of_pad');
  const st = M.newState(); M.begin(st, 0, true);
  assert.strictEqual(M.release(st, 1, 1, false, POWER, 0).reason, 'out_of_pad');
  assert.strictEqual(st.session, null, 'session must clear on rejection');
  assert.strictEqual(st.cooldownUntil, 0, 'rejection must not start a cooldown');
});
test('pad geometry: inside, slack edge, outside, NaN', () => {
  assert.ok(M.isOnPad(0, 0, 0, 0, 3));
  assert.ok(M.isOnPad(M.C.shot.PadRadius + 3, 0, 0, 0, 3));
  assert.ok(!M.isOnPad(M.C.shot.PadRadius + 3.01, 0, 0, 0, 3));
  assert.ok(!M.isOnPad(NaN, 0, 0, 0, 3));
});
test('cancelled input: no shot, no cooldown, can start again', () => {
  const st = M.newState();
  assert.ok(M.begin(st, 0, true).ok);
  assert.strictEqual(M.cancel(st), true);
  assert.strictEqual(M.release(st, 1, 1, true, POWER, 0).reason, 'not_charging');
  assert.ok(M.begin(st, 1.1, true).ok, 'restart after cancel');
  assert.strictEqual(M.cancel(M.newState()), false, 'cancel with nothing active is a no-op');
});
test('timestamp validation: lying, NaN, string, too short, timeout', () => {
  const run = (claim, now) => { const st = M.newState(); M.begin(st, 0, true); return M.release(st, now, claim, true, POWER, 0); };
  assert.strictEqual(run(1, 1).ok, true);
  assert.strictEqual(run(3, 1).reason, 'bad_timestamp'); // claims longer than real
  assert.strictEqual(run(0.01, 1.5).reason, 'bad_timestamp');
  assert.strictEqual(run(NaN, 1).reason, 'bad_timestamp');
  assert.strictEqual(run('1', 1).reason, 'bad_timestamp');
  assert.strictEqual(run(0.05, 0.05).reason, 'too_short');
  assert.strictEqual(run(30, 30).reason, 'timeout');
});
test('double begin is busy; cooldown blocks the next shot until it ends', () => {
  const st = M.newState();
  assert.ok(M.begin(st, 0, true).ok);
  assert.strictEqual(M.begin(st, 0.1, true).reason, 'busy');
  const r = M.release(st, 1, 1, true, POWER, 0);
  assert.ok(r.ok);
  assert.strictEqual(M.begin(st, 1.5, true).reason, 'cooldown');
  assert.ok(M.begin(st, 1 + r.flightTime + M.C.shot.CooldownSeconds + 0.01, true).ok);
});
test('distance is clamped to MaxDistance', () => {
  assert.strictEqual(M.predict(1e6, 0, 1).distance, M.C.shot.MaxDistance);
});

console.log('DataService leases (JS mirror)');
const { makeBackend, Server, LOCK } = require('./datamirror');
for (const cancelReturns of ['old', 'nil']) {
  test(`idle server renewing its lease keeps ownership; takeover refused (cancel returns ${cancelReturns})`, () => {
    const clock = { now: 0 }, b = makeBackend(cancelReturns);
    const A = new Server('A', b, clock), B = new Server('B', b, clock);
    const ea = A.load('k');
    assert.ok(ea.locked && !ea.loadFailed);
    for (let t = 60; t <= 300; t += 60) { clock.now = t; A.renewAll(); } // idle, never dirty
    assert.ok(B.load('k').loadFailed, 'B must not load while A renews');
    assert.strictEqual(B.save('k'), false, 'read-only B cannot save');
  });
  test(`stale server cannot overwrite after takeover (cancel returns ${cancelReturns})`, () => {
    const clock = { now: 0 }, b = makeBackend(cancelReturns);
    const A = new Server('A', b, clock), B = new Server('B', b, clock);
    const ea = A.load('k');
    clock.now = LOCK + 1; // A stalled past the lease without renewing
    const eb = B.load('k');
    assert.ok(eb.locked, 'B takes over the expired lease');
    eb.profile.bestDistance = 54;
    assert.strictEqual(B.save('k', true), true);
    ea.profile.bestDistance = 28; ea.dirty = true;
    assert.strictEqual(A.save('k'), false, 'stale save must fail');
    assert.strictEqual(b.store.k.profile.bestDistance, 54, 'newer progress preserved');
    assert.ok(ea.lost && ea.dirty, 'A stops saving and keeps its pending flag');
    assert.strictEqual(A.save('k', true), false);
  });
  test(`save/release under a foreign lock report failure and keep dirty (cancel returns ${cancelReturns})`, () => {
    const clock = { now: 0 }, b = makeBackend(cancelReturns);
    const A = new Server('A', b, clock), B = new Server('B', b, clock);
    const ea = A.load('k');
    b.store.k.lock = { jobId: 'B', at: 0 }; // B owns it now
    ea.dirty = true;
    assert.strictEqual(A.save('k'), false);
    assert.strictEqual(ea.dirty, true);
    assert.strictEqual(A.save('k', true), false);
    assert.strictEqual(ea.locked, true, 'must not claim the lock was released');
  });
}
test('normal save, release and reload round-trip', () => {
  const clock = { now: 0 }, b = makeBackend('old');
  const A = new Server('A', b, clock), B = new Server('B', b, clock);
  const ea = A.load('k'); ea.profile.bestDistance = 40; ea.dirty = true;
  assert.ok(A.save('k') && !ea.dirty);
  assert.ok(A.save('k', true));
  assert.strictEqual(B.load('k').profile.bestDistance, 40);
});
test('DataService source: ownership-checked saves, stamp commit check, lease renewal for all entries', () => {
  const s = read('src/server/DataService.luau');
  assert.ok(s.includes('old.lock.jobId == jobId') && s.includes('committed('));
  assert.ok(/function DataService\.renewAll/.test(s) && !/if e\.dirty then\s*DataService\.save/.test(s));
});

console.log('Chase (JS mirror of ChaseMath, Config.Chase)');
const CH = M.C.chase;
test('wall speed comes from the landing distance only: same distance, same wall after a speed upgrade', () => {
  const d = 120;
  const before = M.wallSpeedFor(d);
  const runnerBefore = M.runnerSpeed(0), runnerAfter = M.runnerSpeed(6);
  const after = M.wallSpeedFor(d); // speed level never enters the wall formula
  assert.strictEqual(before, after);
  assert.ok(runnerAfter > runnerBefore, 'the upgrade does speed the runner');
  near(before, 12 + 0.08 * d, 1e-9);
  assert.ok(/ChaseMath\.wallSpeed\(landing: number\): number\s*return LaunchMath\.wallSpeed\(landing\)/.test(read('src/shared/ChaseMath.luau')));
  assert.ok(!/speedLevel|speed level/i.test(read('src/shared/ChaseMath.luau').match(/function ChaseMath\.wallSpeed[\s\S]*?\nend/)[0]));
});
test('a longer shot gives a faster wall and a later wall start', () => {
  const ds = [28, 40, 100, 250, 500, 2000];
  for (let i = 1; i < ds.length; i++) {
    assert.ok(M.wallSpeedFor(ds[i]) > M.wallSpeedFor(ds[i - 1]));
    assert.ok(M.wallStart(ds[i]) > M.wallStart(ds[i - 1]));
  }
});
test('wall timeline matches balance.md at D=40 and D=250 (line 0)', () => {
  near(M.wallCrossTime(M.wallStart(40), M.wallSpeedFor(40), 0), 4.2763, 1e-3);
  near(M.wallCrossTime(M.wallStart(250), M.wallSpeedFor(250), 0), 8.75, 1e-9);
  near(M.wallCrossTime(M.wallStart(250), M.wallSpeedFor(250), 0) - 250 / M.runnerSpeed(0), M.spareSeconds(250, 0), 1e-9);
});
test('wall position falls linearly and is clamped before RUN; gap and progress behave', () => {
  const start = M.wallStart(40), v = M.wallSpeedFor(40);
  assert.strictEqual(M.wallPos(start, v, -5), start);
  near(M.wallPos(start, v, 2), start - 2 * v, 1e-9);
  near(M.gapOf(65, 40), 25, 1e-9);
  assert.strictEqual(M.progress(40, 40), 0);
  assert.strictEqual(M.progress(0, 40), 1);
  assert.strictEqual(M.progress(-5, 40), 1);
  near(M.progress(10, 40), 0.75, 1e-9);
});
test('Config: wall width equals the alley width, countdown 3 s, tie epsilon is one frame', () => {
  assert.strictEqual(CH.WallWidth, M.C.alleyWidth);
  assert.strictEqual(CH.CountdownSeconds, 3);
  assert.ok(CH.TieEpsilon > 0 && CH.TieEpsilon <= 1 / 59);
});
test('crossing time interpolates inside the step and ignores non-crossing steps', () => {
  near(M.crossingTime(10, 0, 0, 1, 5), 0.5, 1e-9);
  near(M.crossingTime(10, 0, 5, 1, 5), 1, 1e-9, 'landing exactly on the line counts');
  assert.strictEqual(M.crossingTime(10, 0, 8, 1, 5), null);
  assert.strictEqual(M.crossingTime(4, 0, 2, 1, 5), null, 'already past the line');
});
test('a tie goes to the runner; one frame later it does not', () => {
  assert.strictEqual(M.decide(5, 5, CH.TieEpsilon), 'success');
  assert.strictEqual(M.decide(5 + CH.TieEpsilon, 5, CH.TieEpsilon), 'success');
  assert.strictEqual(M.decide(5 + CH.TieEpsilon * 1.01, 5, CH.TieEpsilon), 'captured');
  assert.strictEqual(M.decide(4.9, 5, CH.TieEpsilon), 'success');
});
test('capture allowance never kills a runner the tie rule would save', () => {
  const v = M.wallSpeedFor(100);
  assert.strictEqual(M.isCaught(-v * CH.TieEpsilon * 0.5, v, CH.TieEpsilon), false);
  assert.strictEqual(M.isCaught(-v * CH.TieEpsilon * 2, v, CH.TieEpsilon), true);
  assert.strictEqual(M.isCaught(3, v, CH.TieEpsilon), false);
});
test('finish line is the visible safe line, shared by SafeLine, ChaseMath.home and both crossing times', () => {
  assert.strictEqual(M.C.safeLineZ, 12);
  assert.ok(read('src/server/WorldBuilder.luau').includes('Config.World.SafeLineZ'));
  assert.ok(/Vector3\.new\(pad\.X, pad\.Y, Config\.World\.SafeLineZ\)/.test(read('src/shared/ChaseMath.luau')));
  const sv = read('src/server/ChaseService.luau');
  assert.ok(/wallCrossTime\(rec\.wallStart, rec\.wallSpeed, 0\)/.test(sv) && /crossingTime\(rec\.prevS, rec\.prevT, s, t, 0\)/.test(sv));
  assert.ok(!/FinishTolerance/.test(sv), 'the server has no early-finish tolerance');
  assert.ok(/landing = ChaseMath\.alongAlley\(impact, ChaseMath\.home\(\)/.test(read('src/server/ShotService.luau')));
});
test('suggestion: speed when even half the shot is unsafe, otherwise a shorter shot', () => {
  assert.strictEqual(M.suggestion(2000, 0), 'speed');
  assert.strictEqual(M.suggestion(60, 0), 'shorter');
});
test('every rarity has a fixed creature list, income and wall name; picks stay in the list', () => {
  for (const r of M.C.rarity) {
    const list = M.C.creatures[r.name];
    assert.ok(list && list.length >= 3, 'creatures for ' + r.name);
    assert.ok(M.C.income[r.name] > 0 && M.C.wallNames[r.name], 'income and wall for ' + r.name);
    for (const roll of [0, 0.34, 0.999999, 1, -1]) assert.ok(list.includes(M.pickCreature(r.name, roll)));
  }
  assert.strictEqual(new Set(M.C.rarity.flatMap((r) => M.C.creatures[r.name])).size, 36, 'creature names are unique');
  assert.strictEqual(M.C.income.Common, 1);
  assert.strictEqual(M.C.income.Transcendent, 48828125);
  assert.strictEqual(M.C.wallNames.Rare, 'Tsunami');
});
test('creature rarity follows the landing zone', () => {
  assert.strictEqual(M.rarityFor(54), 'Common');
  assert.ok(M.C.creatures[M.rarityFor(54)].includes(M.pickCreature(M.rarityFor(54), 0.5)));
});
test('proximity is silent far away and loudest at the wall', () => {
  assert.strictEqual(M.proximity(CH.ProximityDistance, CH.ProximityDistance), 0);
  assert.strictEqual(M.proximity(0, CH.ProximityDistance), 1);
  assert.ok(M.proximity(10, 60) > M.proximity(30, 60));
});

console.log('Banking (JS mirror of RunLogic)');
const item = (id = 'a') => ({ id, creature: 'Toasty Toado', rarity: 'Common', distance: 54, acquired: 0 });
const profile = () => ({ money: 0, inventory: [] });
// A run driven to Escape on a given clock.
function runToEscape(pending) {
  const s = M.newRun();
  assert.ok(M.beginRun(s).ok);
  assert.ok(M.launchRun(s, pending || item(), 0, 1.5));
  assert.deepStrictEqual(M.advance(s, 1.5), ['Reveal']);
  assert.deepStrictEqual(M.advance(s, 1.5 + CH.RevealSeconds), ['Countdown']);
  assert.deepStrictEqual(M.advance(s, 1.5 + CH.RevealSeconds + CH.CountdownSeconds), ['Escape']);
  return s;
}
test('state machine walks Idle..Resolved in order and rejects every other edge', () => {
  const phases = ['Idle', 'Charging', 'Flight', 'Reveal', 'Countdown', 'Escape', 'Resolved'];
  const legal = new Set(['Idle>Charging', 'Charging>Idle', 'Charging>Flight', 'Flight>Reveal', 'Reveal>Countdown',
    'Countdown>Escape', 'Escape>Resolved', 'Resolved>Charging', 'Resolved>Idle']);
  for (const a of phases) for (const b of phases) assert.strictEqual(M.canMove(a, b), legal.has(a + '>' + b), a + '>' + b);
  const lua = read('src/server/RunLogic.luau');
  for (const e of ['Idle = { Charging = true }', 'Charging = { Idle = true, Flight = true }', 'Flight = { Reveal = true }', 'Escape = { Resolved = true }'])
    assert.ok(lua.includes(e), e);
});
test('each run gets its own id; begin is refused while a run is live', () => {
  const s = M.newRun();
  assert.strictEqual(M.beginRun(s).runId, 1);
  assert.strictEqual(M.beginRun(s).reason, 'busy');
  M.cancelRun(s);
  assert.strictEqual(M.beginRun(s).runId, 2);
  M.launchRun(s, item(), 0, 1);
  assert.strictEqual(M.beginRun(s).ok, false, 'no new charge during flight');
});
test('launch only from Charging; cancel only from Charging', () => {
  const s = M.newRun();
  assert.strictEqual(M.launchRun(s, item(), 0, 1), false);
  assert.strictEqual(M.cancelRun(s), false);
});
test('a long frame cannot skip an entry action: advance reports every phase entered', () => {
  const s = M.newRun(); M.beginRun(s); M.launchRun(s, item(), 0, 1);
  assert.deepStrictEqual(M.advance(s, 1000), ['Reveal', 'Countdown', 'Escape']);
  assert.deepStrictEqual(M.advance(s, 1001), []);
});
test('WIN: runner beats the wall -> inventory +1, pending cleared', () => {
  const s = runToEscape(), p = profile();
  const r = M.finishRun(s, p, s.runId, 4, 5);
  assert.ok(r.ok && r.outcome === 'success' && r.awarded.id === 'a');
  assert.strictEqual(p.inventory.length, 1);
  assert.strictEqual(s.pending, null);
  assert.strictEqual(s.phase, 'Resolved');
});
test('LOSS: wall wins -> inventory +0, pending reward removed, nothing else touched', () => {
  const s = runToEscape(), p = { money: 77, inventory: [item('old')] };
  const r = M.finishRun(s, p, s.runId, 6, 5);
  assert.strictEqual(r.outcome, 'captured');
  assert.strictEqual(r.awarded, null);
  assert.deepStrictEqual(p, { money: 77, inventory: [item('old')] }, 'only the pending reward goes');
  assert.strictEqual(s.pending, null);
  const s2 = runToEscape(), p2 = profile();
  assert.strictEqual(M.settle(s2, p2, s2.runId, 'captured').outcome, 'captured');
  assert.strictEqual(p2.inventory.length, 0);
});
test('TIE goes to the runner and awards exactly once', () => {
  const s = runToEscape(), p = profile();
  assert.strictEqual(M.finishRun(s, p, s.runId, 5, 5).outcome, 'success');
  assert.strictEqual(p.inventory.length, 1);
});
test('REPEATED finish events: inventory delta stays exactly one', () => {
  const s = runToEscape(), p = profile();
  const id = s.runId;
  assert.ok(M.finishRun(s, p, id, 4, 5).ok);
  for (let i = 0; i < 25; i++) {
    const again = M.finishRun(s, p, id, 4, 5);
    assert.strictEqual(again.ok, false);
    assert.strictEqual(again.reason, 'already_resolved');
  }
  assert.strictEqual(p.inventory.length, 1);
});
test('first resolution wins: a late finish cannot undo a capture and a late capture cannot undo a win', () => {
  const s = runToEscape(), p = profile();
  M.settle(s, p, s.runId, 'captured');
  assert.strictEqual(M.finishRun(s, p, s.runId, 1, 5).ok, false);
  assert.strictEqual(p.inventory.length, 0);
  const s2 = runToEscape(), p2 = profile();
  M.finishRun(s2, p2, s2.runId, 1, 5);
  assert.strictEqual(M.settle(s2, p2, s2.runId, 'captured').ok, false);
  assert.strictEqual(p2.inventory.length, 1);
});
test('a stale run id cannot resolve the current run', () => {
  const s = runToEscape(), p = profile();
  assert.strictEqual(M.finishRun(s, p, s.runId + 5, 1, 5).reason, 'stale_run');
  assert.strictEqual(M.finishRun(s, p, s.runId - 1, 1, 5).reason, 'stale_run');
  assert.strictEqual(p.inventory.length, 0);
  assert.strictEqual(s.phase, 'Escape');
});
test('finish before RUN is refused (cannot win without a chase)', () => {
  const s = M.newRun(); M.beginRun(s); M.launchRun(s, item(), 0, 1);
  for (const t of [0.5, 1.2, 4.2]) {
    M.advance(s, t);
    assert.strictEqual(M.finishRun(s, profile(), s.runId, 0, 99).ok, false, s.phase);
  }
  assert.strictEqual(M.settle(s, profile(), s.runId, 'success').reason, 'not_escaping');
});
test('RESET during reveal: aborted, inventory +0, pending gone, next run may begin', () => {
  const s = M.newRun(), p = profile();
  M.beginRun(s); M.launchRun(s, item(), 0, 1); M.advance(s, 1.1);
  assert.strictEqual(s.phase, 'Reveal');
  const r = M.settle(s, p, s.runId, 'aborted');
  assert.ok(r.ok && r.outcome === 'aborted' && r.awarded === null);
  assert.strictEqual(p.inventory.length, 0);
  assert.strictEqual(s.pending, null);
  assert.strictEqual(M.settle(s, p, s.runId, 'aborted').reason, 'already_resolved', 'cleanup is idempotent');
  assert.ok(M.beginRun(s).ok, 'retry after reset');
});
test('DISCONNECT in chase: aborted, a late finish cannot award', () => {
  const s = runToEscape(), p = profile();
  assert.ok(M.settle(s, p, s.runId, 'aborted').ok);
  assert.strictEqual(M.finishRun(s, p, s.runId, 1, 5).ok, false);
  assert.strictEqual(p.inventory.length, 0);
});
test('abort from Idle / Charging-only states is not a resolution', () => {
  const s = M.newRun();
  assert.strictEqual(M.settle(s, profile(), 0, 'aborted').ok, false);
  M.beginRun(s);
  assert.strictEqual(M.settle(s, profile(), s.runId, 'aborted').reason, 'not_live');
});
test('the same creature instance id cannot be awarded twice even through two runs', () => {
  const p = profile();
  const a = runToEscape(item('same')); M.finishRun(a, p, a.runId, 1, 5);
  const b = runToEscape(item('same')); M.finishRun(b, p, b.runId, 1, 5);
  assert.strictEqual(p.inventory.length, 1);
});
test('two inventory deltas over a session: win, loss, win -> +2', () => {
  const s = M.newRun(), p = profile();
  const play = (id, wins) => {
    assert.ok(M.beginRun(s).ok);
    M.launchRun(s, item(id), 0, 1); M.advance(s, 1000);
    M.finishRun(s, p, s.runId, wins ? 1 : 9, 5);
  };
  play('1', true); play('2', false); play('3', true);
  assert.deepStrictEqual(p.inventory.map((i) => i.id), ['1', '3']);
});
test('retry after capture skips the shot cooldown; nothing else changes', () => {
  const st = M.newState(); M.begin(st, 0, true);
  const r = M.release(st, 1, 1, true, 10, 0);
  assert.strictEqual(M.begin(st, 1.5, true).reason, 'cooldown');
  M.clearCooldown(st);
  assert.ok(M.begin(st, 1.5, true).ok);
  assert.ok(r.flightTime > 0);
});

console.log('Movement validation (service-level mirror of stepEscape)');
// z of the safe line is 12; an avatar at alley distance s stands at z = 12 - s.
const zAt = (s) => M.C.safeLineZ - s;
function runWith(landing, level, plan, dt = 1 / 60) {
  const rec = M.newEscape(landing, level, zAt(landing));
  let x = 0, y = 3, z = zAt(landing), t = 0, out = { done: null };
  for (let i = 0; i < 60 * 60 && !out.done; i++) {
    t = (i + 1) * dt;
    [x, y, z] = plan(t, { x, y, z, rec });
    out = M.stepEscapeMirror(rec, x, y, z, t);
  }
  return { out, rec, t };
}
const runSpeed = (level) => (t, p) => [p.x, p.y, Math.max(p.z + M.runnerSpeed(level) / 60, -1e9)]; // runs toward home (+z)
test('honest runner at speed 0 beats a D=40 wall and finishes at the safe line (z=12)', () => {
  const { out, rec } = runWith(40, 0, runSpeed(0));
  assert.strictEqual(out.done, 'finish');
  near(rec.walker.z, 12, 0.5, 'finished at the visible line, not 14 studs earlier');
  assert.strictEqual(M.decide(out.t, rec.wallTime, M.C.chase.TieEpsilon), 'success');
});
test('STATIONARY then teleport home: no award (landing 40, speed 20, t=1.6)', () => {
  let teleported = false;
  const { out } = runWith(40, 0, (t, p) => {
    if (t >= 1.6 && !teleported) { teleported = true; return [p.x, p.y, 12]; }
    return [p.x, p.y, p.z];
  });
  assert.strictEqual(out.done, 'captured', 'the teleport is refused each frame and the wall wins');
});
test('banked time is capped: a runner idle for 5 s cannot move more than bankCap(speed) in one step', () => {
  const w = { x: 0, y: 3, z: 0, bucket: 0, t: 0 };
  assert.strictEqual(M.acceptStep(w, 0, 3, 0, 5, 20), true);
  assert.strictEqual(M.acceptStep(w, 0, 3, -(M.bankCap(20) + 1), 5.001, 20), false);
  assert.strictEqual(M.acceptStep(w, 0, 3, -(M.bankCap(20) - 1), 5.002, 20), true);
});
test('OFF-WORLD finish positions award nothing (X=10000, Y=10000, NaN, Infinity)', () => {
  for (const bad of [[10000, 3, 12], [0, 10000, 12], [NaN, 3, 12], [0, 3, Infinity], [0, -500, 12]]) {
    const { out } = runWith(40, 0, (t, p) => (t >= 1 ? bad : [p.x, p.y, p.z]));
    assert.notStrictEqual(out.done, 'finish', JSON.stringify(bad));
  }
});
test('a lag-spike catch-up inside the budget is accepted; sustained speed hacking is not', () => {
  const w = { x: 0, y: 3, z: 100, bucket: 0, t: 0 };
  assert.ok(M.acceptStep(w, 0, 3, 100 - 6, 0.3, 20), 'one 0.3 s hitch of honest running');
  const { out } = runWith(250, 0, (t, p) => [p.x, p.y, p.z + M.runnerSpeed(0) * 3 / 60]); // 3x speed
  assert.notStrictEqual(out.done, 'finish', 'triple speed never reaches home inside the wall time');
});
test('SUSTAINED 1.25x speed is not funded: landing 180, level 0 (wall 7.77 s)', () => {
  const honest = runWith(180, 0, runSpeed(0));
  assert.strictEqual(honest.out.done, 'captured', 'honest level-0 runner loses this shot');
  const hack = runWith(180, 0, (t, p) => [p.x, p.y, p.z + M.runnerSpeed(0) * 1.25 / 60]);
  assert.notStrictEqual(hack.out.done === 'finish' ? M.decide(hack.out.t, hack.rec.wallTime, M.C.chase.TieEpsilon) : 'captured', 'success');
  assert.strictEqual(M.C.chase.SpeedTolerance, 1);
});
test('SKIPPED Reveal frames: a hitch across Reveal/Countdown/Escape still starts the run at the impact point', () => {
  const s = M.newRun(); M.beginRun(s); M.launchRun(s, item('h'), 0, 1.5);
  const entered = M.advance(s, 7.01);
  assert.deepStrictEqual(entered, ['Reveal', 'Countdown', 'Escape']);
  const origin = { z: 0 }, impact = { z: -250 };
  let pos = origin;
  for (const ph of entered) pos = M.applyPhaseEntry(pos, ph, origin, impact);
  assert.strictEqual(pos, impact);
  const sv = read('src/server/ChaseService.luau');
  assert.ok(/phase == "Countdown" then\s*placeAtImpact\(rec\)/.test(sv));
  assert.ok(/rec\.escapeStart = rec\.logic\.escapeAt\s*placeAtImpact\(rec\)/.test(sv));
  assert.ok(sv.indexOf('placeAtImpact(rec)', sv.indexOf('rec.escapeStart')) < sv.indexOf('rec.walker = {'), 'placed before the walker is seeded');
});
test('startup sample: server seeds the walker with the same bankCap allowance as the mirror', () => {
  assert.ok(/bucket = ChaseMath\.bankCap\(rec\.runnerSpeed\), t = 0 \}/.test(read('src/server/ChaseService.luau')));
  const rec = M.newEscape(180, 0, zAt(180));
  assert.strictEqual(rec.walker.bucket, M.bankCap(20));
  // first sample 0.05 s after RUN that moved 1.2 studs (just above 20*0.05 = 1): accepted
  assert.strictEqual(M.acceptStep(rec.walker, 0, 3, rec.walker.z + 1.2, 0.05, 20), true);
  // but the allowance is one-off: the same overshoot repeated forever is refused once spent
  let refused = 0;
  for (let i = 1; i <= 200; i++) if (!M.acceptStep(rec.walker, 0, 3, rec.walker.z + 1.2, 0.05 + i * 0.05, 20)) refused++;
  assert.ok(refused > 0, 'sustained 1.2 studs / 0.05 s (24 studs/s) is eventually refused');
});
test('HONEST long sampling gap is accepted: 20 studs in 1 s at speed 20 (server hitch / replication gap)', () => {
  const rec = M.newEscape(40, 0, -28);
  const r = M.stepEscapeMirror(rec, 0, 3, -8, 1);
  assert.strictEqual(rec.walker.z, -8, 'position accepted, not rolled back');
  assert.ok(r.s > 0);
  const w = { x: 0, y: 3, z: 0, bucket: 0, t: 0 };
  assert.strictEqual(M.acceptStep(w, 0, 3, -20, 1, 20), true, 'a gap of 1 s funds its own 20 studs');
  assert.strictEqual(M.acceptStep(w, 0, 3, -20 - 30, 2, 20), false, '30 studs in 1 s is over WalkSpeed plus the one-off allowance');
});
test('long gaps cannot bank: a 10 s idle then a one-frame teleport is still refused', () => {
  const w = { x: 0, y: 3, z: 0, bucket: 12, t: 0 };
  assert.strictEqual(M.acceptStep(w, 0, 3, 0, 10, 20), true);
  assert.ok(w.bucket <= M.bankCap(20));
  assert.strictEqual(M.acceptStep(w, 0, 3, -40, 10.017, 20), false);
});
test('DELAYED REPLICATION: server samples a stale position at 60 Hz for 1 s, then the honest catch-up arrives', () => {
  const w = { x: 0, y: 3, z: -80, bucket: M.bankCap(20), t: 0 };
  for (let i = 1; i <= 60; i++) assert.strictEqual(M.acceptStep(w, 0, 3, -80, i / 60, 20), true, 'stale sample ' + i);
  assert.strictEqual(M.acceptStep(w, 0, 3, -60, 1 + 1 / 60, 20), true, '20 studs caught up after a 1 s stall is accepted');
  assert.strictEqual(w.z, -60);
});
test('replication stalls longer than MaxStallSeconds do not fund an unlimited catch-up', () => {
  const w = { x: 0, y: 3, z: -80, bucket: M.bankCap(20), t: 0 };
  for (let i = 1; i <= 60 * 5; i++) M.acceptStep(w, 0, 3, -80, i / 60, 20);
  assert.strictEqual(M.acceptStep(w, 0, 3, -80 + 60, 5 + 1 / 60, 20), false, '60 studs after a 5 s stall is refused');
  assert.ok(w.bucket <= M.bankCap(20));
  assert.strictEqual(M.acceptStep(w, 0, 3, -80 + 20, 5 + 2 / 60, 20), true, 'a stall-sized catch-up is still honoured');
});
test('a runner who stands still is captured; a slow level-0 runner at D=250 loses, level 6 wins', () => {
  assert.strictEqual(runWith(60, 0, (t, p) => [p.x, p.y, p.z]).out.done, 'captured');
  const slow = runWith(250, 0, runSpeed(0)), fast = runWith(250, 6, runSpeed(6));
  assert.strictEqual(slow.out.done === 'finish' ? M.decide(slow.out.t, slow.rec.wallTime, M.C.chase.TieEpsilon) : 'captured', 'captured');
  assert.strictEqual(M.decide(fast.out.t, fast.rec.wallTime, M.C.chase.TieEpsilon), 'success');
});
test('FULL LOOP (mirror): shot -> flight -> reveal -> countdown -> escape -> finish -> one award; then a captured retry', () => {
  const s = M.newRun(), p = { inventory: [] };
  const cycle = (level, plan, id) => {
    assert.ok(M.beginRun(s).ok);
    assert.ok(M.launchRun(s, item(id), 0, 1.5));
    const phases = [];
    for (const t of [1.5, 1.5 + CH.RevealSeconds, 1.5 + CH.RevealSeconds + CH.CountdownSeconds]) phases.push(...M.advance(s, t));
    assert.deepStrictEqual(phases, ['Reveal', 'Countdown', 'Escape']);
    const { out, rec } = runWith(40, level, plan);
    if (out.done === 'finish') M.finishRun(s, p, s.runId, out.t, rec.wallTime);
    else M.settle(s, p, s.runId, 'captured');
    return s.outcome;
  };
  assert.strictEqual(cycle(0, runSpeed(0), 'w1'), 'success');
  assert.strictEqual(p.inventory.length, 1);
  assert.strictEqual(cycle(0, (t, q) => [q.x, q.y, q.z], 'l1'), 'captured');
  assert.strictEqual(p.inventory.length, 1);
  assert.strictEqual(cycle(0, runSpeed(0), 'w2'), 'success');
  assert.deepStrictEqual(p.inventory.map((i) => i.id), ['w1', 'w2']);
});

console.log('Independent runners');
test('two simultaneous runners: each has its own wall; one wall passing the other runner is harmless', () => {
  const A = { landing: 250, level: 0, run: runToEscape(item('A')), p: profile() };
  const B = { landing: 40, level: 0, run: runToEscape(item('B')), p: profile() };
  for (const r of [A, B]) { r.v = M.wallSpeedFor(r.landing); r.start = M.wallStart(r.landing); }
  assert.notStrictEqual(A.v, B.v);
  // At t = 3 s A's wall (start 280, speed 32) sits at 184; B's wall already hit the pad line.
  const t = 3;
  assert.ok(M.wallPos(A.start, A.v, t) > 150, 'A wall still far from home');
  // B's wall front passes A's runner position (a position near home) without affecting A.
  const aRunnerS = 200;
  assert.ok(M.wallPos(B.start, B.v, 4.3) < aRunnerS, "B's wall has passed A's runner");
  assert.strictEqual(A.run.phase, 'Escape', "A's run is untouched by B's wall");
  // Outcomes resolve per player: B is fast enough, A is too slow at level 0.
  const bWall = M.wallCrossTime(B.start, B.v, 0);
  const aWall = M.wallCrossTime(A.start, A.v, 0);
  M.finishRun(B.run, B.p, B.run.runId, 40 / M.runnerSpeed(0), bWall);
  M.finishRun(A.run, A.p, A.run.runId, 250 / M.runnerSpeed(0), aWall);
  assert.strictEqual(B.p.inventory.length, 1);
  assert.strictEqual(A.p.inventory.length, 0);
  assert.strictEqual(A.run.outcome, 'captured');
  assert.strictEqual(B.run.outcome, 'success');
});
test('a speed upgrade turns the same shot from a capture into a win without changing the wall', () => {
  const d = 250, wallT = M.wallCrossTime(M.wallStart(d), M.wallSpeedFor(d), 0);
  const t0 = d / M.runnerSpeed(0), t6 = d / M.runnerSpeed(6);
  assert.strictEqual(M.decide(t0, wallT, CH.TieEpsilon), 'captured');
  assert.strictEqual(M.decide(t6, wallT, CH.TieEpsilon), 'success');
  assert.strictEqual(M.wallSpeedFor(d), 12 + 0.08 * d);
});
test('ChaseService source: per-player records, server-set speed, rate-limited claim, cleanup on every exit', () => {
  const sv = read('src/server/ChaseService.luau');
  assert.ok(/local recs: \{ \[Player\]: Rec \}/.test(sv));
  assert.ok(sv.includes('hum.WalkSpeed = speed or') && sv.includes('rec.runnerSpeed'));
  assert.ok(/RunFinishClaim"\)\.OnServerEvent:Connect\(function\(player, runId: any\)\s*if not claimLimiter:allow/.test(sv));
  for (const reason of ['"reset"', '"disconnect"', 'hum.Died']) assert.ok(sv.includes(reason), reason);
  assert.ok(sv.includes('CharacterRemoving') && sv.includes('PlayerRemoving'));
  assert.ok(/RunLogic\.finish\(/.test(sv) && !/profile\.inventory/.test(sv), 'only RunLogic touches inventory');
  assert.ok(/outcome == "success" and result\.awarded then\s*DataService\.markDirty/.test(sv), 'dirty only on a real award');
});
test('ShotService hands the result to ChaseService and keeps one limiter per handler', () => {
  const sv = read('src/server/ShotService.luau');
  assert.ok(sv.includes('ChaseService.onLaunch') && sv.includes('ChaseService.canStart') && sv.includes('clearCooldown'));
  assert.strictEqual((sv.match(/OnServerEvent:Connect/g) || []).length, (sv.match(/limiter:allow/g) || []).length);
  assert.ok(read('src/shared/Remotes.luau').match(/"RunState"[\s\S]*"RunSync"[\s\S]*"RunFinishClaim"/));
});
test('clients cannot start a run, award, or move the wall: no remote carries those', () => {
  const remotes = read('src/shared/Remotes.luau');
  assert.ok(!/"(Award|SetWall|ClaimReward|Finish)"/.test(remotes));
  const client = read('src/client/ChaseClient.luau');
  assert.ok(!/inventory|DataService/.test(client));
});
test('every chase remote is created by Remotes.init through NAMES', () => {
  const names = [...read('src/shared/Remotes.luau').matchAll(/^\t"(\w+)",/gm)].map((m) => m[1]);
  for (const n of ['RunState', 'RunSync', 'RunFinishClaim']) assert.ok(names.includes(n), n);
  for (const f of ['src/client/ChaseClient.luau', 'src/server/ChaseService.luau'])
    for (const m of read(f).matchAll(/Remotes\.get\("(\w+)"\)/g)) assert.ok(names.includes(m[1]), m[1]);
});

console.log('Inventory migration (JS mirror of DataService.migrate)');
test('v1 profile gains an empty inventory and keeps every existing field', () => {
  const v1 = { version: 1, money: 500, power: 14, speedLevel: 3, bestDistance: 99, settings: { reducedCameraMotion: true }, lastLogout: 123 };
  const out = M.migrateProfile(JSON.parse(JSON.stringify(v1)));
  assert.strictEqual(out.version, M.C.dataVersion);
  assert.deepStrictEqual(out.inventory, []);
  for (const k of Object.keys(v1)) if (k !== 'version') assert.deepStrictEqual(out[k], v1[k], k);
});
test('migration never overwrites an existing inventory or a current profile', () => {
  const inv = [item('keep')];
  const out = M.migrateProfile({ version: 1, money: 1, inventory: inv });
  assert.deepStrictEqual(out.inventory, inv, 'existing inventory kept');
  const v2 = { version: 2, money: 9, inventory: [item('x'), item('y')] };
  assert.deepStrictEqual(M.migrateProfile(JSON.parse(JSON.stringify(v2))), { ...v2, power: 10, speedLevel: 0, bestDistance: 0, settings: { reducedCameraMotion: false }, lastLogout: 0 });
});
test('future versions and non-tables are refused rather than mangled', () => {
  assert.strictEqual(M.migrateProfile({ version: 99 }), null);
  assert.strictEqual(M.migrateProfile(null), null);
  assert.strictEqual(M.migrateProfile({ version: 'x' }), null);
});
test('DataService source matches: version 2, v1->v2 step keeps fields, default has inventory', () => {
  const sv = read('src/server/DataService.luau');
  assert.ok(/\[1\] = function\(raw\)\s*if type\(raw\.inventory\) ~= "table" then\s*raw\.inventory = \{\}/.test(sv));
  assert.ok(/inventory = \{\},/.test(sv));
  assert.ok(!/raw\.(money|power|speedLevel|bestDistance)\s*=/.test(sv.match(/local migrations[\s\S]*?\n\}\n/)[0]));
});
test('profile is dirtied only by an award or a valid placement (source)', () => {
  const sv = read('src/server/ChaseService.luau');
  assert.strictEqual((sv.match(/DataService\.markDirty/g) || []).length, 2);
});

console.log('Presentation and placement');
test('capture of a non-Common run still describes rarity and wall name (item survives resolution)', () => {
  const sv = read('src/server/ChaseService.luau');
  assert.ok(/local pending = rec\.item\s*local rarity = pending and pending\.rarity/.test(sv));
  assert.ok(!/local pending = rec\.logic\.pending/.test(sv));
  // The rarity -> wall/color lookup that describe() and the client use exists for every rarity.
  for (const r of M.C.rarity) assert.ok(M.C.wallNames[r.name], r.name);
});
test('ChaseHud escape readouts stack in a UIListLayout (no overlap) and every width is scale-based with a cap', () => {
  const h = read('src/client/ChaseHud.luau');
  assert.ok(/UIListLayout/.test(h) && /RunStack/.test(h));
  assert.ok(!/UDim2\.fromOffset\((3|4|5)\d\d,/.test(h), 'no fixed 300-500 px widths');
  assert.ok(/UISizeConstraint/.test(h));
});
test('placeLimiter is module level and forgotten on PlayerRemoving', () => {
  const sv = read('src/server/ChaseService.luau');
  assert.ok(/^local placeLimiter = /m.test(sv) && /placeLimiter:forget\(p\)/.test(sv));
});
test('Reveal disables controls AFTER cinematic() (cinematic recovers an active camera and re-enables them)', () => {
  const c = read('src/client/ChaseClient.luau');
  assert.ok(c.indexOf('CameraRig.cinematic(') < c.indexOf('CameraRig.setControlsEnabled(false)'));
});
test('creature is rolled on impact (Reveal), not at release', () => {
  const sv = read('src/server/ChaseService.luau');
  const reveal = sv.slice(sv.indexOf('phase == "Reveal" then'));
  assert.ok(reveal.indexOf('pickCreature') > 0 && reveal.indexOf('pickCreature') < reveal.indexOf('makeCarry'));
  assert.ok(!/creature = ChaseMath\.pickCreature\(rarity/.test(sv));
});
test('wall is spawned on Reveal for every client and refreshed (not rebuilt) on Escape', () => {
  const c = read('src/client/ChaseClient.luau'), w = read('src/client/WallVisual.luau');
  assert.ok(/st\.phase == "Reveal" then\s*WallVisual\.spawn\(st\)/.test(c));
  assert.ok(/existing\.state\.runId == state\.runId/.test(w));
  assert.ok(/toAll\(describe\(rec, "Reveal"\)\)/.test(read('src/server/ChaseService.luau')));
});
test('avatar glides to impact during Reveal on the server (cinematic move)', () => {
  assert.ok(/CinematicSeconds\) , 0, 1\)|CinematicSeconds, 0, 1\)/.test(read('src/server/ChaseService.luau')));
});
test('placement: owned item is marked once; unknown, repeated and non-string ids change nothing', () => {
  const p = { inventory: [item('a'), item('b')] };
  assert.strictEqual(M.placeItem(p, 'a'), true);
  assert.strictEqual(M.placeItem(p, 'a'), false);
  assert.strictEqual(M.placeItem(p, 'zzz'), false);
  assert.strictEqual(M.placeItem(p, 42), false);
  assert.strictEqual(M.placeItem(p, { id: 'b' }), false);
  assert.deepStrictEqual(p.inventory.map((i) => !!i.placed), [true, false]);
});
test('placement button has an Activated handler wired to a rate-limited, validated server remote', () => {
  const h = read('src/client/ChaseHud.luau'), sv = read('src/server/ChaseService.luau');
  assert.ok(/placeButton\.Activated:Connect/.test(h) && !/display-only/.test(h));
  assert.ok(/PlaceCreature"\)\.OnServerEvent:Connect\(function\(player, itemId: any\)\s*if not placeLimiter:allow/.test(sv));
  assert.ok(/RunLogic\.place\(profile, itemId\)/.test(sv));
});

console.log('Request limiting');
test('Util rate limiter mirror bounds a burst and recovers next window', () => {
  const lim = { b: {}, allow(k, now) { const x = this.b[k]; if (!x || now - x.s >= 10) { this.b[k] = { s: now, n: 1 }; return true; } if (x.n >= 3) return false; x.n++; return true; } };
  let allowed = 0; for (let i = 0; i < 1000; i++) if (lim.allow('p', 1)) allowed++;
  assert.strictEqual(allowed, 3);
  assert.ok(lim.allow('p', 11));
});
test('every client-initiated remote handler is rate limited', () => {
  const b = read('src/server/Bootstrap.server.luau');
  assert.ok(/ProfileSync"\)\.OnServerEvent:Connect\(function\(player\)\s*if syncLimiter:allow/.test(b));
  assert.ok(b.includes('syncLimiter:forget'));
  const sv = read('src/server/ShotService.luau');
  assert.strictEqual((sv.match(/OnServerEvent:Connect/g) || []).length, (sv.match(/limiter:allow/g) || []).length);
});

console.log('Client regressions (source checks; runtime pending in Studio)');
test('cheeks use a Weld offset, never a world CFrame write; no WeldConstraint', () => {
  const s = read('src/client/SpitAnimator.luau');
  assert.ok(!s.includes('WeldConstraint') && !/c\.CFrame\s*=/.test(s) && s.includes('w.C0 ='));
});
test('delayed camera recovery is tied to a flight generation', () => {
  const s = read('src/client/FlightController.luau');
  assert.strictEqual((s.match(/currentOwnFlight == myFlight/g) || []).length, 3);
  assert.ok(!/task\.delay\([^\n]*CameraRig\.recover\)/.test(s));
});

console.log(`\n${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
