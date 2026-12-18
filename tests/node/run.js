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
  assert.ok(read('src/shared/Config.luau').includes('Version = 1'));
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
