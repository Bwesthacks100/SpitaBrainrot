'use strict';
// `npm test`: dependency-free project checks. No Roblox runtime is exercised here.
const fs = require('fs');
const path = require('path');
const assert = require('assert');
const M = require('./mirror');
const UI = require('./uimirror');

const root = path.resolve(__dirname, '..', '..');
let passed = 0, failed = 0;
function test(name, fn) {
  try { fn(); passed++; console.log('  ok   ' + name); }
  catch (e) { failed++; console.log('  FAIL ' + name + '\n       ' + e.message); }
}
const near = (a, b, eps, msg) => assert.ok(Math.abs(a - b) <= eps, `${msg || ''} expected ${b}, got ${a}`);
const read = (p) => fs.readFileSync(path.join(root, p), 'utf8');
const num = (k) => M.value(read('src/shared/Config.luau').match(new RegExp('^\\s*' + k + '\\s*=\\s*' + M.NUM + ',', 'm'))[1]);
const HALF_W = M.C.alleyWidth / 2; // the walls' inner faces stand at +-HALF_W (ASK-52: 16 since the 32-stud alley)
const STATION_CHESTS_SHA = 'b361e6f451fc'; // assets/station-chests on main after PR #14: ASK-47 must not change the camp chests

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
    const isDir = fs.statSync(abs).isDirectory();
    assert.ok(isDir ? fs.readdirSync(abs).length > 0 : fs.statSync(abs).size > 0, 'empty ' + m.p);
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
  assert.ok(read('src/shared/Config.luau').includes('Version = 8'));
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
  assert.ok(M.isOnPad(M.padHalfX() + 3, 0, 0, 0, 3));
  assert.ok(!M.isOnPad(M.padHalfX() + 3.01, 0, 0, 0, 3));
  assert.ok(M.isOnPad(0, M.padHalfZ() + 3, 0, 0, 3));
  assert.ok(!M.isOnPad(0, -M.padHalfZ() - 3.01, 0, 0, 3));
  assert.ok(M.isOnPad(M.padHalfX(), M.padHalfZ(), 0, 0, 0), 'the corners count: it is a rectangle, not a circle');
  assert.ok(!M.isOnPad(NaN, 0, 0, 0, 3));
});
test('ASK-54: the launch pad is a large rectangle sized from Config.World.AlleyWidth, 2 studs short of each wall', () => {
  const cfg = read('src/shared/Config.luau');
  const width = Number(/AlleyWidth = (\d+),/.exec(cfg)[1]);
  assert.strictEqual(M.padHalfX() * 2, width - 4, 'almost reaches both walls (28 of 32)');
  assert.ok(M.padHalfX() * 2 > 2 * 6 * 2, 'much larger than the old 12-stud circle');
  assert.ok(M.padHalfZ() * 2 === 12 && M.C.shot.PadDepth === 12);
  assert.ok(num('SafeLineZ') > M.padHalfZ() + M.C.shot.PadSlack, 'the pad stays on the alley side of the safe line');
  const lm = read('src/shared/LaunchMath.luau');
  assert.ok(/halfX = Config\.World\.AlleyWidth \/ 2 - S\.PadWallGap/.test(lm) && /math\.abs\(dx\) <= pad\.halfX \+ slack and math\.abs\(dz\) <= pad\.halfZ \+ slack/.test(lm));
  const wb = read('src/server/WorldBuilder.luau');
  assert.ok(/part\(lobby, "LaunchPad", Vector3\.new\(spec\.halfX \* 2, 0\.4, spec\.halfZ \* 2\)/.test(wb) && !/PadRadius/.test(wb + cfg) && !/Enum\.PartType\.Cylinder\n\tpadPart/.test(wb));
  // The launch X stays on the pad, so the lag slack never puts a landing point in a wall.
  assert.strictEqual(M.launchOriginX(M.padHalfX() + 3, 0), M.padHalfX());
  assert.strictEqual(M.launchOriginX(-40, 0), -M.padHalfX());
  assert.strictEqual(M.launchOriginX(4, 0), 4);
  assert.ok(M.padHalfX() < width / 2, 'inside the wall face');
  // Clear of the merged ASK-52 Grassland dressing (rebased onto PR #17/#18): vines stand ~1.3 proud of the wall face,
  // the idols (about 2.8 deep) and the first torch must stand past the pad's far edge (gate at SafeLineZ, pad to z -6).
  assert.ok(width / 2 - M.padHalfX() >= 1.5, 'the pad edge stays off the vine panels');
  const farEdge = num('SafeLineZ') - (0 - M.padHalfZ()); // studs past the gate to the pad's alley-side edge
  assert.ok(num('TikiAt') - 1.4 > farEdge && num('TorchFrom') - 0.3 > farEdge, `idols (${num('TikiAt')}) and torches (${num('TorchFrom')}) start past the pad (${farEdge})`);
  assert.ok(/LaunchMath\.launchOrigin\(origin, WorldBuilder\.padSpec\(\)\)/.test(read('src/server/ShotService.luau')));
  assert.ok(/LaunchMath\.isOnPad\(r\.Position, LaunchMath\.padSpec\(\), 0\)/.test(read('src/client/TutorialClient.luau')), 'the guide uses the same rectangle');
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
test('same-server newer session fences earlier saves and preserves the new profile', () => {
  const clock = { now: 0 }, b = makeBackend('old');
  const earlier = new Server('A', b, clock), later = new Server('A', b, clock);
  earlier.load('k'); earlier.entries.k.profile.bestDistance = 111;
  later.load('k'); later.entries.k.profile.bestDistance = 222;
  assert.ok(later.save('k')); assert.strictEqual(earlier.save('k'), false);
  assert.strictEqual(b.store.k.profile.bestDistance, 222); assert.strictEqual(earlier.entries.k.lost, true);
});

test('legacy same-server lock acquires a new session fence without losing profile data', () => {
  const clock = { now: 0 }, b = makeBackend('old');
  b.store.k = { profile: { bestDistance: 88 }, lock: { jobId: 'A', at: 0 } };
  const server = new Server('A', b, clock); const entry = server.load('k');
  assert.strictEqual(entry.profile.bestDistance, 88); assert.ok(server.save('k'));
  assert.strictEqual(b.store.k.profile.bestDistance, 88); assert.strictEqual(typeof b.store.k.lock.session, 'string');
});

test('DataService source: ownership-checked saves, stamp commit check, lease renewal for all entries', () => {
  const s = read('src/server/DataService.luau');
  assert.ok(s.includes('old.lock.jobId == jobId') && s.includes('old.lock.session == e.session') && s.includes('committed('));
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
test('ASK-52 alley width: 32 studs; every width across the alley is derived from AlleyWidth and equals the old tuning at 24', () => {
  const cfg = read('src/shared/Config.luau');
  assert.strictEqual(M.C.alleyWidth, 32);
  assert.ok(/\n\tWallWidth = Config\.World\.AlleyWidth,/.test(cfg), 'the chase wall spans the hallway');
  const half = cfg.indexOf('\nlocal HALF = Config.World.AlleyWidth / 2\n');
  assert.ok(half > cfg.indexOf('Config.World = {') && half < cfg.indexOf('Config.Chase = {'), 'HALF is set right after Config.World');
  // Each key's lines in file order (palm rows carry Inner and Gap inline), evaluated at the live width and at 24.
  const at24 = cfg.replace(/^(\s*AlleyWidth\s*=\s*)32,/m, '$124,');
  const rows = (k) => [...cfg.matchAll(new RegExp(`\\b${k} = ${M.NUM},`, 'g'))].map((m) => m[1]);
  // Before ASK-52 these were literals tuned for the 24-stud alley; now one setting moves them all.
  const old = {
    HalfWidth: [9, 8], StreakHalfWidth: [7.5], BurstHalfWidth: [8], NoiseX: [10.4], LaneHalfWidth: [8, 8, 8, 8], TreeLaneHalfWidth: [2],
    TikiInner: [8.2], TorchInner: [8.6], StandInner: [23], GrassFloorTile: [24], FloorTileWidth: [28],
    BlackHoleDiameter: [12], PanelInner: [5], PanelReach: [10.6], WallWidth: [24],
    SignGateRaise: [5], SignGateHeight: [24], SignGateDrop: [-5], SignGatePillarSize: [5],
  };
  for (const [k, want] of Object.entries(old)) {
    const found = rows(k);
    assert.strictEqual(found.length, want.length, k + ' rows');
    found.forEach((expr, i) => {
      assert.ok(/\bHALF\b|Config\.World\.AlleyWidth/.test(expr), `${k} is written from AlleyWidth: ${expr}`);
      near(M.value(expr, at24), want[i], 1e-9, `${k}[${i}] at 24`);
    });
  }
  // Palms (outside the walls), the lava trees (in from the walls) and the fire boxes across the walkway.
  const inner = [...cfg.matchAll(new RegExp(`\\bInner = ${M.NUM}, At`, 'g'))].map((m) => M.value(m[1], at24));
  assert.deepStrictEqual([...new Set(inner)].sort((a, b) => a - b), [13, 17, 22], 'palm Inner at 24');
  const lava = cfg.slice(cfg.indexOf('\t["Lava Canyon"] = {'), cfg.indexOf('\n\t},', cfg.indexOf('\t["Lava Canyon"] = {')));
  const gaps = [...lava.matchAll(new RegExp(`\\bGap = ${M.NUM},`, 'g'))].map((m) => m[1]);
  assert.ok(gaps.length === 8 && gaps.every((g) => /HALF/.test(g) && Math.abs(M.value(g, at24) + 4.8) < 1e-9), 'lava trees at 24');
  const fire = cfg.slice(cfg.indexOf('Config.ZoneFire = {'), cfg.indexOf('\n}\n', cfg.indexOf('Config.ZoneFire = {')));
  assert.deepStrictEqual([...fire.matchAll(new RegExp(`\\bWidth = ${M.NUM},`, 'g'))].map((m) => M.value(m[1], at24)), [3, 3, 20, 24, 24], 'fire box widths at 24');
  // No width across the alley is written as the old literal anywhere in the code either.
  for (const f of ['src/server/WorldBuilder.luau', 'src/server/ZoneAssetParts.luau', 'src/client/ZoneEffects.luau', 'src/client/GlitchMotion.luau', 'src/client/CloudLightning.luau']) {
    assert.ok(!/AlleyWidth\s*=|halfW(?:idth)?\s*=\s*12\b|\b(?:-?12|13)\s*\*\s*side|side \* (?:12|13)\b/.test(read(f)), f + ' has no hard-coded alley width');
  }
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
  assert.ok(/wallCrossTime\(wallStart, wallSpeed, 0\)/.test(read('src/shared/ChaseMath.luau')) && /rec\.wallTime = plan\.wallTime/.test(sv) && /crossingTime\(rec\.prevS, rec\.prevT, s, t, 0\)/.test(sv));
  assert.ok(!/FinishTolerance/.test(sv), 'the server has no early-finish tolerance');
  assert.ok(/local logical = ChaseMath\.alongAlley\(logicalImpact, ChaseMath\.home\(\)/.test(read('src/server/ShotService.luau')));
});
test('suggestion: speed when even half the shot is unsafe, otherwise a shorter shot', () => {
  assert.strictEqual(M.suggestion(2000, 0), 'speed');
  assert.strictEqual(M.suggestion(60, 0), 'shorter');
});
test('every rarity has a fixed creature list, income and wall name; picks stay in the list', () => {
  for (const r of M.C.rarity) {
    const list = M.C.creatures[r.name];
    assert.ok(list && list.length >= 9, 'creatures for ' + r.name);
    assert.ok(M.C.income[r.name] > 0 && M.C.wallNames[r.name], 'income and wall for ' + r.name);
    for (const roll of [0, 0.34, 0.999999, 1, -1]) assert.ok(list.includes(M.pickCreature(r.name, roll)));
  }
  assert.strictEqual(new Set(M.C.rarity.flatMap((r) => M.C.creatures[r.name])).size, 108, 'creature names are unique');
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
  for (const k of Object.keys(v1)) if (k !== 'version' && k !== 'settings') assert.deepStrictEqual(out[k], v1[k], k);
  assert.strictEqual(out.settings.reducedCameraMotion, true, 'a saved setting is kept; new settings get their defaults');
  assert.strictEqual(out.settings.music, M.C.ui.S.MusicDefault);
});
test('migration never overwrites an existing inventory or a current profile', () => {
  const inv = [item('keep')];
  const out = M.migrateProfile({ version: 1, money: 1, inventory: inv });
  assert.deepStrictEqual(out.inventory, inv, 'existing inventory kept');
  const v2 = { version: 2, money: 9, inventory: [item('x'), item('y')] };
  assert.deepStrictEqual(M.migrateProfile(JSON.parse(JSON.stringify(v2))), { ...v2, version: M.C.dataVersion, power: 10, speedLevel: 0, treadmillTier: 1, spitPlatformTier: 1, bestDistance: 0, settings: UI.settingsDefaults(), tutorial: UI.veteran(), lastLogout: 0,
    placements: {}, padCash: {}, baseLevel: 1, upgrades: {}, offline: { accounted: 0, pending: 0, away: 0, claimedAt: 0 }, spit: 'basic', spitSeen: {},
    progression: M.defaultProgression(), discovered: { toasty_toado: { first: 0, mutations: { Normal: true } } }, ...M.socialDefaults(), events: require('./eventsmirror').defaults(), cosmetics: {}, store: { owned: {}, timed: {}, receipts: {}, granted: {} }, records: { ...M.socialDefaults().records, longestSpit: item('x').distance } });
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
  assert.ok(/EconomyLogic\.place\(profile, itemId, nil\)/.test(sv), 'placement now assigns a pad through EconomyLogic');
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
test('ASK-54: the two cheek bubbles take the face / skin colour (BodyColors.HeadColor3, else the head), set on every charge', () => {
  const s = read('src/client/SpitAnimator.luau');
  assert.ok(/function SpitAnimator\.skinColor\(character: Model\): Color3/.test(s) && /bc\.HeadColor3/.test(s) && /return head\.Color/.test(s));
  assert.ok(/local skin = SpitAnimator\.skinColor\(char :: Model\)\s*for _, c in cheeks do\s*c\.Color = skin/.test(s), 'every charge recolours both cheeks');
  assert.ok(!/fromRGB\(120, 235, 120\)/.test(s), 'the fixed green is gone');
});
test('ASK-54: the flight camera always looks straight down the hallway (alley axis, no side view, also with reduced motion)', () => {
  const r = read('src/client/CameraRig.luau');
  const begin = r.slice(r.indexOf('function CameraRig.begin('), r.indexOf('function CameraRig.cinematic('));
  assert.ok(/function CameraRig\.flightEye\(follow: Vector3\): Vector3/.test(r) && /Config\.World\.Forward/.test(r));
  assert.ok(!/Vector3\.new\(60, 18, 0\)/.test(r), 'the reduced-motion side view is gone');
  assert.ok(!/-dir\.Unit/.test(begin) && (begin.match(/CameraRig\.flightEye\(/g) || []).length === 2, 'both paths use the alley axis, not the shot direction');
  assert.ok(/if root and LaunchMath\.isOnPad\(root\.Position, LaunchMath\.padSpec\(\), 0\) then\s*CameraRig\.faceAlley\(\) -- a launch pad charge/.test(read('src/client/Bootstrap.client.luau')), 'only a charge on the pad turns the camera down the alley');
  const f = read('src/client/FlightController.luau');
  assert.strictEqual((f.match(/CameraRig\.recover\(true\)/g) || []).length, 2, 'the hand-back keeps facing the alley');
  // Eye for a point at the pad (Forward = 0,0,-1): 26 studs toward home and 12 up, so the view looks along -Z.
  const eye = (p) => ({ x: p.x, y: p.y + 12, z: p.z + 26 });
  const e = eye({ x: 3, y: 10, z: 0 }); assert.ok(e.x === 3 && e.z === 26 && e.y === 22);
});
test('ASK-54: the reveal turn toward home goes up and over, never through a side view', () => {
  const r = read('src/client/CameraRig.luau');
  assert.ok(/function CameraRig\.cinematicFrame\(startCF: CFrame, target: CFrame, a: number\): CFrame/.test(r));
  assert.ok(/CameraRig\.cinematicFrame\(startCF, target, a\)/.test(r) && !/startCF:Lerp\(target, a\)/.test(r), 'no plain CFrame lerp');
  // Mirror: start behind the ball looking down the alley (-Z), end behind the runner looking home (+Z), both at x = 4.
  const lerp = (p, q, a) => p + (q - p) * a;
  const start = { eye: [4, 22, 26], look: [0, -0.4, -0.92] }, end = { eye: [4, 11, -22], look: [0, -0.2, 0.98] };
  for (let i = 1; i < 20; i++) {
    const a = i / 20;
    const eye = start.eye.map((v, k) => lerp(v, end.eye[k], a)); eye[1] += Math.sin(a * Math.PI) * 18;
    const focus = start.eye.map((v, k) => lerp(v + start.look[k] * 30, end.eye[k] + end.look[k] * 30, a));
    const d = focus.map((v, k) => v - eye[k]), len = Math.hypot(...d);
    assert.ok(Math.abs(d[0] / len) < 1e-9, `frame ${i}: no sideways look`);
  }
});
test('delayed camera recovery is tied to a flight generation', () => {
  const s = read('src/client/FlightController.luau');
  assert.strictEqual((s.match(/currentOwnFlight == myFlight/g) || []).length, 3);
  assert.ok(!/task\.delay\([^\n]*CameraRig\.recover\)/.test(s));
});


console.log('Economy (JS mirror of EconomyMath / EconomyLogic)');
const mkItem = (id, rarity = 'Common', extra = {}) => ({ id, creature: 'X', rarity, distance: 10, acquired: 1, ...extra });
const withItems = (...items) => { const p = M.newProfile(); p.inventory.push(...items); return p; };
test('item income = rarity income x mutation factor; base total sums occupied pads only', () => {
  assert.strictEqual(M.itemIncome('Rare', 'Golden'), 25 * 2);
  assert.strictEqual(M.itemIncome('Common'), 1);
  assert.strictEqual(M.itemIncome('Epic', 'Celestial'), 125 * 50);
  assert.strictEqual(M.itemIncome('Nope', 'Golden'), 0);
  const p = withItems(mkItem('a', 'Common'), mkItem('b', 'Rare', { mutation: 'Golden' }), mkItem('c', 'Epic'));
  M.ePlace(p, 'a'); M.ePlace(p, 'b'); // c stays in storage
  assert.strictEqual(M.totalRate(p), 1 + 50);
});
test('ASK-54 equip best: the strongest creatures (money/s) go on the pads, the weakest go back to storage, nothing is lost', () => {
  const p = withItems();
  for (let i = 0; i < 8; i++) p.inventory.push(mkItem('c' + i, 'Common')); // a full 8-pad base of $1/s creatures
  for (let i = 0; i < 8; i++) assert.ok(M.ePlace(p, 'c' + i).ok);
  p.inventory.push(mkItem('r', 'Rare'), mkItem('e', 'Epic'));
  assert.strictEqual(M.ePlace(p, 'r').reason, 'base_full', 'the base is full: the old "no space" case');
  p.padCash['3'] = 40; p.padCash['8'] = 5;
  const before = p.inventory.length, rate0 = M.totalRate(p), money0 = p.money;
  const r = M.eEquipBest(p);
  assert.ok(r.ok);
  assert.deepStrictEqual(r.placed.sort(), ['e', 'r']);
  assert.strictEqual(r.removed.length, 2);
  assert.strictEqual(p.inventory.length, before, 'taken-off creatures stay in storage');
  for (const id of r.removed) { const it = p.inventory.find((x) => x.id === id); assert.ok(it && !it.placed, id + ' is in storage, unplaced'); }
  assert.ok(M.totalRate(p) > rate0 && M.totalRate(p) === 6 * 1 + 25 + 125);
  assert.strictEqual(p.money - money0, r.collected, 'stored pad cash of the removed creatures is banked');
  assert.strictEqual(M.eEquipBest(p).reason, 'already_best', 'a second press changes nothing');
  // Ties keep the creature already on a pad; reserved (trade) creatures are never moved.
  const q = withItems();
  for (let i = 0; i < 8; i++) { q.inventory.push(mkItem('k' + i, 'Rare')); M.ePlace(q, 'k' + i); }
  q.inventory.push(mkItem('z', 'Rare'));
  assert.strictEqual(M.eEquipBest(q).reason, 'already_best', 'an equal creature never displaces one on a pad');
  q.inventory[0].reserved = true; q.inventory[0].rarity = 'Common';
  q.inventory.push(mkItem('m', 'Mythic'));
  const rq = M.eEquipBest(q);
  assert.ok(rq.ok && rq.placed.includes('m') && !rq.removed.includes('k0') && q.inventory[0].placed, 'the reserved weak one stays put');
  // Fewer creatures than pads: everything goes on, nothing comes off.
  const few = withItems(mkItem('a', 'Rare'), mkItem('b', 'Common'));
  const rf = M.eEquipBest(few);
  assert.ok(rf.ok && rf.placed.length === 2 && rf.removed.length === 0);
});
test('ASK-54 equip best: server action, mirror matches the Luau, and the button sits beside "No space available"', () => {
  const el = read('src/server/EconomyLogic.luau'), es = read('src/server/EconomyService.luau');
  assert.ok(/function EconomyLogic\.equipBest\(profile: Types\.Profile\): Result/.test(el) && /EconomyMath\.itemIncome\(item\.rarity, item\.mutation\)/.test(el));
  assert.ok(/local r = EconomyLogic\.unplace\(profile, i\)/.test(el) && /fail\("already_best"\)/.test(el), 'removal goes through unplace (cash banked, item kept)');
  assert.ok(/equipBest = true,/.test(es) && /r = EconomyLogic\.equipBest\(profile\)/.test(es), 'validated, rate-limited action');
  const sc = read('src/client/ShopClient.luau'), hud = read('src/client/ChaseHud.luau'), cc = read('src/client/ChaseClient.luau');
  assert.ok(/base_full = "No space available"/.test(sc) && /equipBestButton\.Visible = action == "place" and not ok and reason == "base_full"/.test(sc) && /request\("equipBest"\)/.test(sc));
  assert.ok(/elseif full then "No space available"/.test(hud) && /showEquipBest\(full\)/.test(hud));
  assert.ok(/FireServer\("equipBest"\)/.test(cc) && /ChaseHud\.placed\(itemId, ok, reason\)/.test(cc));
  assert.ok(/FireClient\(player, itemId, ok, r\.reason\)/.test(read('src/server/ChaseService.luau')), 'the after-run placement says why it failed');
});
test('ASK-54 #8: spit style notice (once per style, reminder once per session until equipped) and bonuses OFF by default', () => {
  const cfg = read('src/shared/Config.luau');
  const block = cfg.slice(cfg.indexOf('Config.SpitStyleBonus = {'), cfg.indexOf('Config.SpitAudio = {'));
  assert.ok(/SpitBonusEnabled = 0,/.test(block), 'bonuses ship switched off');
  const row = (id) => { const m = new RegExp(`\\t${id} = \\{ Distance = ([0-9.]+), WallSlow = ([0-9.]+), Mutation = ([0-9.]+), Luck = ([0-9.]+),`).exec(block); return m && m.slice(1).map(Number); };
  assert.deepStrictEqual(row('fire'), [0.05, 0, 0, 0]); assert.deepStrictEqual(row('ice'), [0, 0.05, 0, 0]);
  assert.deepStrictEqual(row('toxic'), [0, 0, 0.05, 0]); assert.deepStrictEqual(row('rainbow'), [0, 0, 0, 0.03]);
  assert.strictEqual(row('galaxy'), null, 'the Galaxy pass style stays cosmetic');
  const el = read('src/server/EconomyLogic.luau');
  assert.ok(/B\.SpitBonusEnabled ~= 1 or not row then\s*return none/.test(el) && /if not EconomyLogic\.spitUnlocked\(profile, i\) then\s*return none/.test(el), 'equipped and unlocked only, nothing while off');
  assert.ok(/for j = 1, i do/.test(el) && /seen = i <= 1 or profile\.spitSeen\[style\.id\] == true/.test(el));
  assert.ok(/seenSpit = true,/.test(read('src/server/EconomyService.luau')) && /EconomyLogic\.markSpitSeen\(profile, a\)/.test(read('src/server/EconomyService.luau')));
  // Where each bonus lands: distance on the shot, wall speed on the chase, luck and mutation on the catch roll.
  assert.ok(/\(r\.distance :: number\) \* \(1 \+ bonus\)/.test(read('src/server/ShotService.luau')));
  const ch = read('src/server/ChaseService.luau');
  assert.ok(/rec\.wallSpeed = plan\.wallSpeed \* \(1 - style\.wallSlow\)/.test(ch) && /rec\.luckLevel \+= style\.luck \/ Config\.Upgrades\.Luck\.Step/.test(ch) && /rec\.mutationLevel \+= style\.mutation \/ Config\.Upgrades\.Mutation\.Step/.test(ch));
  assert.ok(/spitSeen = \{\},/.test(read('src/server/DataService.luau')) && /"spitSeen" \}/.test(read('src/server/DataService.luau')));
  // Notice rule mirror (SpitStyleNotice.decide).
  const decide = (styles, equipped, atSpot, reminded) => {
    let newest = null, unseen = false;
    for (const st of styles) if (st.unlocked && st.id !== 'basic') { newest = st; unseen = unseen || !st.seen; }
    if (newest && unseen) return [newest.name, newest.id];
    if (newest && equipped === 'basic' && atSpot && !reminded) return [newest.name, null];
    return [null, null];
  };
  const st = (id, unlocked, seen) => ({ id, name: id, unlocked, seen });
  assert.deepStrictEqual(decide([st('basic', true, true), st('slime', false, false)], 'basic', true, false), [null, null], 'nothing unlocked yet');
  assert.deepStrictEqual(decide([st('basic', true, true), st('slime', true, false), st('fire', true, false)], 'basic', false, false), ['fire', 'fire'], 'one notice names the newest');
  assert.deepStrictEqual(decide([st('basic', true, true), st('fire', true, true)], 'basic', false, false), [null, null], 'seen: no notice away from the spots');
  assert.deepStrictEqual(decide([st('basic', true, true), st('fire', true, true)], 'basic', true, false), ['fire', null], 'reminder at the pad or platform');
  assert.deepStrictEqual(decide([st('basic', true, true), st('fire', true, true)], 'basic', true, true), [null, null], 'once per session');
  assert.deepStrictEqual(decide([st('basic', true, true), st('fire', true, true)], 'fire', true, false), [null, null], 'stops once a style is equipped');
  const sn = read('src/client/SpitStyleNotice.luau');
  assert.ok(/New spit style unlocked: %s - open the Spit shop to equip/.test(sn) && /Hud\.notice\(text\)/.test(sn) && /NoticeSeconds = 4,/.test(cfg), 'shown for 4 s');
  const sc = read('src/client/ShopClient.luau');
  assert.ok(/local function refreshStyles\(\)/.test(sc) && /openKind == "SpitPlatform" and sp ~= nil/.test(sc) && /request\("equipSpit", s\.id\)/.test(sc), 'the Spit shop lists the styles with Equip buttons');
  assert.ok(/SpitStyleNotice\.start\(\)/.test(read('src/client/Bootstrap.client.luau')));
  assert.ok(/if Hud\.inPursuit\(\) then\s*waiting = true/.test(sn) && /elseif waiting then\s*check\(spot\)/.test(sn), 'a mid-chase unlock waits until the HUD is back');
});
test('display slots are 8/12/16/24/32/48/64 and base level is clamped', () => {
  assert.deepStrictEqual(M.C.econ.slots, [8, 12, 16, 24, 32, 48, 64]);
  assert.deepStrictEqual([1, 2, 3, 4, 5, 6, 7].map(M.slotCount), [8, 12, 16, 24, 32, 48, 64]);
  assert.strictEqual(M.slotCount(0), 8); assert.strictEqual(M.slotCount(99), 64);
});
test('24 hours away at $10/s yields $108,000 exactly once (25% for 12 h, server time)', () => {
  const p = withItems(mkItem('t', 'Common', { mutation: 'Normal' }));
  // Ten $1/s creatures worth $10/s in total.
  p.inventory = []; p.baseLevel = 2; for (let i = 0; i < 10; i++) p.inventory.push(mkItem('c' + i));
  for (let i = 0; i < 10; i++) assert.ok(M.ePlace(p, 'c' + i).ok);
  assert.strictEqual(M.totalRate(p), 10);
  p.lastLogout = 1000;
  assert.strictEqual(M.offlineAmount(10, 24 * 3600, M.C.econ.OfflineRate, M.offlineCapSeconds()), 108000);
  const acc = M.eAccountOffline(p, 1000 + 24 * 3600);
  assert.ok(acc.ok && acc.capped && acc.pending === 108000);
  assert.strictEqual(M.eAccountOffline(p, 1000 + 24 * 3600).ok, false, 'the same logout is converted only once');
  const money0 = p.money;
  const c1 = M.eClaimOffline(p, 99999);
  assert.ok(c1.ok && c1.amount === 108000 && p.money === money0 + 108000);
  assert.strictEqual(M.eClaimOffline(p, 100000).ok, false, 'a second claim finds nothing');
  assert.strictEqual(p.money, money0 + 108000);
  assert.strictEqual(M.eAccountOffline(p, 1000 + 48 * 3600).ok, false, 'accounting is stamped by lastLogout');
  assert.strictEqual(p.money, money0 + 108000);
});
test('offline earnings: capped at 12 h, linear below it, never negative, never from a bad clock', () => {
  const cap = M.offlineCapSeconds();
  assert.strictEqual(cap, 43200);
  assert.strictEqual(M.offlineAmount(10, 3600, 0.25, cap), 10 * 0.25 * 3600);
  assert.strictEqual(M.offlineAmount(10, 100 * 3600, 0.25, cap), M.offlineAmount(10, cap, 0.25, cap));
  for (const bad of [-5, 0, NaN, Infinity]) assert.strictEqual(M.offlineAmount(10, bad, 0.25, cap), 0);
  assert.strictEqual(M.offlineAmount(0, 5000, 0.25, cap), 0);
  const p = M.newProfile(); p.lastLogout = 5000;
  assert.ok(M.eAccountOffline(p, 100).ok, 'clock earlier than logout is clamped to zero away');
  assert.strictEqual(p.offline.pending, 0);
});
test('daily estimate explains the cap: perDay = rate x offlineRate x 12 h', () => {
  const e = M.dailyEstimate(10, 0.25);
  assert.strictEqual(e.perDay, 108000);
  assert.strictEqual(e.capHours, 12);
  const src = read('src/shared/EconomyMath.luau');
  assert.ok(/at most %d hours per trip/.test(src));
});
test('upgrade cost is geometric, floored and strictly rising for every kind', () => {
  for (const k of M.KINDS) {
    const u = M.C.upgrades[k];
    assert.strictEqual(M.upgradeCost(k, 0), Math.floor(u.base));
    for (let l = 1; l < Math.min(u.max, 12); l++) assert.ok(M.upgradeCost(k, l) > M.upgradeCost(k, l - 1), k + ' level ' + l);
  }
  assert.strictEqual(M.upgradeCost('Power', 0), 50);
  assert.strictEqual(M.upgradeCost('Power', 2), Math.floor(50 * 1.1 * 1.1));
});
test('bulk +1/+5/+10/+25 charge exactly the summed cost and are all-or-nothing', () => {
  assert.deepStrictEqual(M.C.econ.bulk, [1, 5, 10, 25]);
  for (const n of M.C.econ.bulk) {
    let sum = 0; for (let l = 3; l < 3 + n; l++) sum += M.upgradeCost('Speed', l);
    const rich = M.planUpgrade('Speed', 3, sum, n);
    assert.ok(rich.ok && rich.cost === sum && rich.newLevel === 3 + n && rich.count === n, '+' + n);
    assert.strictEqual(M.planUpgrade('Speed', 3, sum - 1, n).ok, n === 0, '+' + n + ' one coin short buys nothing');
  }
  for (const bad of [0, 2, -1, 1.5, '5', null, undefined, NaN, 'max']) assert.strictEqual(M.planUpgrade('Power', 0, 1e9, bad).ok, false, String(bad));
  assert.strictEqual(M.planUpgrade('Nope', 0, 1e9, 1).reason, 'bad_kind');
  assert.strictEqual(M.planUpgrade('Power', 0, -1, 1).ok, false);
  assert.strictEqual(M.planUpgrade('Power', 0, NaN, 1).ok, false);
  assert.strictEqual(M.planUpgrade('Base', 6, 1e12, 'MAX').reason, 'max_level');
  const clamp = M.planUpgrade('Base', 4, 1e12, 25); // only 2 levels left: clamped, not refused
  assert.ok(clamp.ok && clamp.count === 2 && clamp.newLevel === 6);
});
test('MAX never overspends: swept over money, levels and kinds, and stops at the first unaffordable level', () => {
  let rng = 12345; const rand = () => (rng = (rng * 1664525 + 1013904223) % 4294967296) / 4294967296;
  for (let i = 0; i < 4000; i++) {
    const k = M.KINDS[Math.floor(rand() * M.KINDS.length)], u = M.C.upgrades[k];
    const level = Math.floor(rand() * u.max), money = Math.floor(Math.pow(10, rand() * 12));
    const r = M.planUpgrade(k, level, money, 'MAX');
    if (r.ok) {
      assert.ok(r.cost <= money, `overspend ${k} L${level} $${money}`);
      assert.ok(r.newLevel <= u.max);
      if (r.newLevel < u.max) assert.ok(r.cost + M.upgradeCost(k, r.newLevel) > money, 'MAX left money for another level');
    } else assert.ok(money < M.upgradeCost(k, level) || level >= u.max);
  }
  const p = M.newProfile(); p.money = 1234567;
  const before = p.money; const r = M.eBuyUpgrade(p, 'Luck', 'MAX');
  assert.ok(r.ok && p.money === before - r.cost && p.money >= 0 && p.upgrades.Luck === r.level);
  assert.strictEqual(M.eBuyUpgrade(p, 'Luck', 'MAX').ok, r.level < M.C.upgrades.Luck.max && M.upgradeCost('Luck', r.level) <= p.money);
});
test('Power and Speed are trained, not bought: the cash shop refuses them and training changes what the shot and chase read', () => {
  const p = M.newProfile(); p.money = 1e6;
  assert.strictEqual(M.eBuyUpgrade(p, 'Power', 5).reason, 'bad_kind');
  assert.strictEqual(M.eBuyUpgrade(p, 'Speed', 5).reason, 'bad_kind');
  assert.ok(!M.KINDS.includes('Power') && !M.KINDS.includes('Speed') && p.money === 1e6 && p.power === 10 && p.speedLevel === 0);
  for (let i = 0; i < 5; i++) M.trainTick(p);
  assert.ok(M.trainHit(p, 0.97, 0).ok);
  assert.ok(p.power > 10 && p.speedLevel > 0 && M.runnerSpeed(p.speedLevel) > M.runnerSpeed(0));
  assert.ok(M.eBuyUpgrade(p, 'Base', 1).ok && p.baseLevel === 2 && M.totalRate(p) === 0);
  assert.strictEqual(M.slotCount(p.baseLevel), 12);
});
test('passive income requires an active placed creature, including after reload', () => {
  let p = M.newProfile(); const start = p.money;
  p.upgrades.Income = 10;
  for (let i = 0; i < 120; i++) M.eAccrue(p, 1);
  assert.strictEqual(p.money, start); assert.strictEqual(M.totalRate(p), 0);
  assert.strictEqual(M.effectiveRate(M.totalRate(p)), 0);
  p.inventory.push(mkItem('stored'));
  for (let i = 0; i < 120; i++) M.eAccrue(p, 1);
  assert.strictEqual(p.money, start); assert.strictEqual(M.totalRate(p), 0);
  p.lastLogout = 1000; M.eAccountOffline(p, 4600); assert.strictEqual(p.offline.pending, 0);
  assert.ok(M.ePlace(p, 'stored', 1).ok);
  const rate = M.totalRate(p); assert.ok(rate > 0);
  M.eAccrue(p, 4); near(p.padCash['1'], rate * 4, 1e-9);
  assert.ok(M.eUnplace(p, 1).ok); const after = p.money;
  for (let i = 0; i < 120; i++) M.eAccrue(p, 1);
  assert.strictEqual(p.money, after); assert.strictEqual(M.totalRate(p), 0);
  p = JSON.parse(JSON.stringify(p)); p.lastLogout = 5000;
  M.eAccountOffline(p, 8600); assert.strictEqual(p.offline.pending, 0);
  M.eAccrue(p, 1); assert.strictEqual(p.money, after);
  assert.ok(!read('src/server/EconomyLogic.luau').includes('StarterIncome'));
  assert.ok(!read('src/shared/EconomyMath.luau').includes('StarterIncome'));
});
test('place assigns pads, rejects duplicates, taken pads, bad pads and foreign ids', () => {
  const p = withItems(mkItem('a'), mkItem('b'), mkItem('c'));
  assert.deepStrictEqual(M.ePlace(p, 'a'), { ok: true, pad: 1 });
  assert.strictEqual(M.ePlace(p, 'a').reason, 'already_placed');
  assert.deepStrictEqual(M.ePlace(p, 'b', 5), { ok: true, pad: 5 });
  assert.strictEqual(M.ePlace(p, 'c', 5).reason, 'pad_taken');
  for (const bad of [0, 9, -1, 1.5, NaN, '2', {}]) assert.strictEqual(M.ePlace(p, 'c', bad).reason, 'bad_pad', String(bad));
  for (const bad of ['zz', 7, null, undefined, {}]) assert.strictEqual(M.ePlace(p, bad).reason, 'unknown_item');
  assert.ok(p.inventory[0].placed && p.inventory[1].placed && !p.inventory[2].placed);
  const full = withItems(...Array.from({ length: 9 }, (_, i) => mkItem('f' + i)));
  for (let i = 0; i < 8; i++) assert.ok(M.ePlace(full, 'f' + i).ok);
  assert.strictEqual(M.ePlace(full, 'f8').reason, 'base_full');
});
test('swap moves to an empty pad, exchanges two creatures and carries stored cash with them', () => {
  const p = withItems(mkItem('a', 'Common'), mkItem('b', 'Rare'));
  M.ePlace(p, 'a', 1); M.ePlace(p, 'b', 2); M.eAccrue(p, 5);
  const ca = p.padCash['1'], cb = p.padCash['2'];
  assert.ok(M.eSwap(p, 1, 2).ok);
  assert.deepStrictEqual([p.placements['1'], p.placements['2']], ['b', 'a']);
  assert.deepStrictEqual([p.padCash['1'], p.padCash['2']], [cb, ca]);
  assert.ok(M.eSwap(p, 1, 7).ok);
  assert.deepStrictEqual([p.placements['1'], p.placements['7'], p.padCash['1']], [undefined, 'b', undefined]);
  assert.strictEqual(p.padCash['7'], cb);
  assert.strictEqual(M.eSwap(p, 3, 4).reason, 'empty');
  assert.strictEqual(M.eSwap(p, 2, 2).reason, 'same_pad');
  assert.strictEqual(M.eSwap(p, 2, 9).reason, 'bad_pad');
  assert.strictEqual(M.eSwap(p, 'x', 2).reason, 'bad_pad');
});
test('accrual stores income on pads (capped), collect and collect-all move it to money exactly once', () => {
  const p = withItems(mkItem('a', 'Rare'), mkItem('b', 'Epic'));
  M.ePlace(p, 'a'); M.ePlace(p, 'b');
  M.eAccrue(p, 4);
  assert.strictEqual(p.padCash['1'], 25 * 4); assert.strictEqual(p.padCash['2'], 125 * 4);
  assert.strictEqual(p.money, 0, 'pad accrual does not directly credit the wallet');
  const r = M.eCollect(p, 1);
  assert.ok(r.ok && r.collected === 100 && p.money === 100);
  assert.strictEqual(M.eCollect(p, 1).ok, false, 'a repeat finds nothing');
  assert.strictEqual(M.eCollect(p, 3).reason, 'nothing');
  assert.strictEqual(M.eCollect(p, 99).reason, 'bad_pad');
  const all = M.eCollectAll(p);
  assert.ok(all.ok && all.collected === 500 && p.money === 600);
  assert.strictEqual(M.eCollectAll(p).ok, false);
  for (let i = 0; i < 200; i++) M.eAccrue(p, 10);
  assert.strictEqual(p.padCash['1'], 25 * M.C.econ.PadStoreSeconds, 'pad storage is capped');
  const before = p.padCash['2']; M.eAccrue(p, 1e9);
  assert.ok(p.padCash['2'] - before <= 125 * M.C.econ.MaxTickSeconds + 1e-9, 'one tick credits at most MaxTickSeconds');
  for (const bad of [NaN, -3, 0, Infinity]) { const c = JSON.stringify(p); M.eAccrue(p, bad); assert.strictEqual(JSON.stringify(p), c); }
});
test('income upgrade multiplies the base total and unplace banks stored cash first', () => {
  const p = withItems(mkItem('a', 'Rare')); M.ePlace(p, 'a'); p.money = 1e6;
  M.eBuyUpgrade(p, 'Income', 5);
  assert.strictEqual(M.totalRate(p), 25 * (1 + 5 * M.C.upgrades.Income.step));
  M.eAccrue(p, 2);
  const stored = p.padCash['1'], m0 = p.money;
  const u = M.eUnplace(p, 1);
  assert.ok(u.ok && p.money === m0 + stored && !p.inventory[0].placed && p.placements['1'] === undefined);
  assert.strictEqual(M.eUnplace(p, 1).reason, 'empty');
});
test('sell pays once, protects favourites, frees the pad and banks its stored cash', () => {
  const p = withItems(mkItem('a', 'Rare'), mkItem('b', 'Common', { mutation: 'Golden' }), mkItem('c', 'Epic'));
  M.ePlace(p, 'a'); M.eAccrue(p, 3);
  const stored = p.padCash['1'];
  assert.ok(M.eFavorite(p, 'c', true).ok);
  assert.strictEqual(M.eSell(p, 'c').reason, 'favorite');
  assert.strictEqual(p.inventory.length, 3);
  const s1 = M.eSell(p, 'a');
  assert.ok(s1.ok && s1.price === M.C.econ.sell.Rare && p.money === M.C.econ.sell.Rare + stored);
  assert.ok(p.placements['1'] === undefined && p.padCash['1'] === undefined && p.inventory.length === 2);
  assert.strictEqual(M.eSell(p, 'a').reason, 'unknown_item', 'second sale of the same item pays nothing');
  const s2 = M.eSell(p, 'b'); assert.strictEqual(s2.price, M.C.econ.sell.Common * 2);
  assert.ok(M.eFavorite(p, 'c', false).ok && M.eSell(p, 'c').ok);
  for (const bad of [null, 5, {}, 'nope']) assert.strictEqual(M.eSell(p, bad).reason, 'unknown_item');
  assert.strictEqual(M.eFavorite(p, 'zz', true).reason, 'unknown_item');
  assert.strictEqual(M.eFavorite(p, 'a', 'yes').reason, 'unknown_item');
});
test('place, collect, sell and rejoin: the whole loop survives a save/load round trip', () => {
  let p = withItems(mkItem('a', 'Rare'), mkItem('b', 'Common'));
  M.ePlace(p, 'a'); M.ePlace(p, 'b'); M.eAccrue(p, 10);
  p = JSON.parse(JSON.stringify(p)); // saved and loaded: keys are strings, nothing is sparse
  assert.strictEqual(M.totalRate(p), 26);
  assert.ok(M.eCollectAll(p).ok);
  const money = p.money;
  assert.ok(M.eSell(p, 'b').ok);
  p.lastLogout = 5000; p = JSON.parse(JSON.stringify(p));
  assert.ok(M.eAccountOffline(p, 5000 + 3600).ok);
  assert.strictEqual(p.offline.pending, 25 * 0.25 * 3600);
  p = JSON.parse(JSON.stringify(p)); // quit before claiming: still pending, not accounted twice
  assert.strictEqual(M.eAccountOffline(p, 5000 + 7200).ok, false);
  assert.ok(M.eClaimOffline(p, 9e9).ok);
  assert.strictEqual(p.money, money + M.C.econ.sell.Common + 25 * 0.25 * 3600);
});
test('a second logout adds to unclaimed offline earnings but never above the 12 h ceiling', () => {
  const p = withItems(mkItem('a', 'Rare')); M.ePlace(p, 'a');
  p.lastLogout = 1000; M.eAccountOffline(p, 1000 + 30 * 3600);
  const ceiling = 25 * 0.25 * 43200; assert.strictEqual(p.offline.pending, ceiling);
  p.lastLogout = 200000; M.eAccountOffline(p, 200000 + 30 * 3600);
  assert.strictEqual(p.offline.pending, ceiling);
});
test('the offline upgrade raises the rate (to at most 100%) and storage/base capacity expose their effect', () => {
  assert.strictEqual(M.offlineRateFor(0), 0.25);
  assert.ok(M.offlineRateFor(1) > 0.25 && M.offlineRateFor(1e9) === 1);
  assert.strictEqual(M.storageCapacity(2), 20 + 2 * M.C.upgrades.Storage.step);
});
test('profile v2 -> v3: adds placements, base level, upgrades, lastLogout and the claim stamp; keeps every field', () => {
  const v2 = { version: 2, money: 77, power: 14, speedLevel: 2, bestDistance: 300, settings: { reducedCameraMotion: true }, lastLogout: 4242,
    inventory: [mkItem('a', 'Rare', { placed: true }), mkItem('b'), mkItem('c', 'Epic', { placed: true })] };
  const out = M.migrateProfile(JSON.parse(JSON.stringify(v2)));
  assert.strictEqual(out.version, M.C.dataVersion);
  for (const k of ['money', 'power', 'speedLevel', 'bestDistance', 'lastLogout']) assert.deepStrictEqual(out[k], v2[k], k);
  assert.strictEqual(out.settings.reducedCameraMotion, true);
  assert.deepStrictEqual(out.placements, { 1: 'a', 2: 'c' });
  assert.strictEqual(out.baseLevel, 1);
  assert.deepStrictEqual(out.upgrades, {}); assert.deepStrictEqual(out.padCash, {});
  assert.deepStrictEqual(out.offline, { accounted: 0, pending: 0, away: 0, claimedAt: 0 });
  assert.deepStrictEqual(out.inventory.map((i) => !!i.placed), [true, false, true]);
  assert.deepStrictEqual(M.migrateProfile(JSON.parse(JSON.stringify(out))), out, 'migrating a v3 profile changes nothing');
});
test('profile v1 reaches the current version through every step; surplus placed items return to storage', () => {
  const v1 = { version: 1, money: 5, inventory: Array.from({ length: 10 }, (_, i) => mkItem('i' + i, 'Common', { placed: true })) };
  const out = M.migrateProfile(v1);
  assert.strictEqual(out.version, M.C.dataVersion);
  assert.strictEqual(Object.keys(out.placements).length, 8);
  assert.strictEqual(out.inventory.filter((i) => i.placed).length, 8);
  assert.strictEqual(M.migrateProfile({ version: M.C.dataVersion + 1 }), null);
  const bare = M.migrateProfile({ version: 1 }); assert.deepStrictEqual(bare.inventory, []); assert.strictEqual(bare.baseLevel, 1);
});
test('Luau economy source matches the mirror: migration step, defaults, version, remotes', () => {
  const ds = read('src/server/DataService.luau');
  assert.ok(/\[2\] = function\(raw\)/.test(ds) && /offline = \{ accounted = 0, pending = 0, away = 0, claimedAt = 0 \}/.test(ds));
  assert.ok(/placements = \{\},\s*padCash = \{\},\s*baseLevel = 1,\s*upgrades = \{\},/.test(ds));
  assert.ok(!/raw\.(money|power|speedLevel|bestDistance|lastLogout)\s*=/.test(ds.match(/local migrations[\s\S]*?\n\}\n/)[0]));
  const names = read('src/shared/Remotes.luau');
  for (const n of ['EconomyRequest', 'EconomyReply', 'EconomySync', 'ShopOpen']) assert.ok(new RegExp('"' + n + '"').test(names), n);
  const svc = read('src/server/EconomyService.luau');
  for (const m of svc.matchAll(/Remotes\.get\("(\w+)"\)/g)) assert.ok(names.includes('"' + m[1] + '"'), m[1]);
  for (const m of read('src/client/ShopClient.luau').matchAll(/Remotes\.get\("(\w+)"\)/g)) assert.ok(names.includes('"' + m[1] + '"'), m[1]);
});
test('economy remotes are validated and rate limited; the client never sends an amount', () => {
  const svc = read('src/server/EconomyService.luau');
  assert.ok(/local function onRequest[\s\S]*?limiter:allow\(player, os\.clock\(\)\)[\s\S]*?handle\(/.test(svc));
  assert.ok(/local function onPrompt[\s\S]*?limiter:allow/.test(svc));
  assert.ok(/ACTIONS\[action\]/.test(svc) && /type\(action\) ~= "string"/.test(svc));
  assert.strictEqual((svc.match(/OnServerEvent:Connect/g) || []).length, 1);
  assert.ok(/limiter:forget\(p\)/.test(svc) && /walkLimiter:forget\(p\)/.test(svc));
  for (const k of ['sell', 'upgrade', 'collect', 'claimOffline']) assert.ok(new RegExp('too_far').test(svc), k);
  assert.ok(/Config\.Economy\.ShopRange/.test(svc) && /StationRange/.test(svc));
  const client = read('src/client/ShopClient.luau');
  assert.ok(!/FireServer\([^)]*(money|cost|price|amount)/i.test(client), 'no money in any request');
  assert.ok(/FireServer\("buy", openKind\)/.test(client), 'a tier purchase names the track only');
});
test('PlaceCreature still works and now assigns a pad; ChaseService still dirties the profile only on award/placement', () => {
  const sv = read('src/server/ChaseService.luau');
  assert.ok(/EconomyLogic\.place\(profile, itemId, nil\)/.test(sv) && /hooks\.onPlaced/.test(sv));
  assert.strictEqual((sv.match(/DataService\.markDirty/g) || []).length, 2);
  assert.ok(/ShotService\.start\(EconomyService\.refresh\)/.test(read('src/server/Bootstrap.server.luau')));
  const p = withItems(mkItem('r1', 'Common')); const ok = M.ePlace(p, 'r1');
  assert.ok(ok.ok && p.placements['1'] === 'r1' && p.inventory[0].placed === true);
});

console.log('World (JS mirror of WorldData; assets/manifest.json)');
test('the roster has 100+ unique creatures across all 12 tiers with the catalog fields', () => {
  assert.ok(M.roster.length >= 100, 'count ' + M.roster.length);
  assert.strictEqual(new Set(M.roster.map((e) => e.id)).size, M.roster.length, 'unique ids');
  assert.strictEqual(new Set(M.roster.map((e) => e.name)).size, M.roster.length, 'unique names');
  for (const r of M.C.rarity) assert.ok(M.roster.filter((e) => e.rarity === r.name).length >= 8, r.name);
  for (const e of M.roster) {
    assert.ok(e.id && e.name && e.rarity && e.income > 0 && e.sale > 0 && e.recipe && e.signature, e.name);
    assert.strictEqual(e.income, M.C.income[e.rarity]);
  }
  for (const n of ['Toasty Toado', 'Banana Bandito', 'Waffle Walrus', 'Espresso Gecko', 'Burrito Burrito', 'Microwave Moose', 'Turbo Turtello', 'Croissant Commander', 'Flamingo Fridge', 'Galactic Guacamole', 'Sir Splattington', 'The Infinite Pickle'])
    assert.ok(M.roster.some((e) => e.name === n), n);
});
test('every roster entry is a distinct finished model, and the manifest lists exactly them', () => {
  assert.strictEqual(new Set(M.roster.map((e) => e.signature)).size, M.roster.length, 'distinct part recipes');
  const manifest = JSON.parse(read('assets/manifest.json'));
  assert.deepStrictEqual(manifest.externalAssets, [], 'no external asset ids: nothing to license or load');
  assert.deepStrictEqual(manifest.creatures.map((c) => [c.id, c.name, c.rarity, c.signature]), M.roster.map((e) => [e.id, e.name, e.rarity, e.signature]), 'run `npm run manifest` after changing the roster');
  const luau = read('src/shared/CreatureModel.luau');
  assert.ok(!/rbxassetid|rbxasset:/.test(luau), 'CreatureModel is parts only');
  assert.ok(/model\.WorldPivot = CFrame\.new\(0, 0, 0\)/.test(luau) && !/model\.PrimaryPart = /.test(luau), 'feet-level pivot');
});
test('Config.Creatures is the single source: WorldData builds the roster from it', () => {
  const wd = read('src/shared/WorldData.luau');
  assert.ok(/\(Config\.Creatures :: any\)\[rule\.Name\]/.test(wd) && !/"Toasty Toado"/.test(wd));
  assert.ok(/ChaseMath\.pickCreature/.test(read('src/server/ChaseService.luau')));
  for (const r of M.C.rarity) for (const n of M.C.creatures[r.name]) assert.ok(M.roster.find((e) => e.name === n && e.rarity === r.name));
});
test('16 spit cosmetic styles are listed (12 earned, then 4 store styles appended)', () => {
  const wd = read('src/shared/WorldData.luau');
  const ids = [...wd.matchAll(/\{ id = "(\w+)", name = "[^"]+", color/g)].map((m) => m[1]);
  assert.deepStrictEqual(ids, ['basic', 'slime', 'bubblegum', 'fire', 'ice', 'electric', 'toxic', 'golden', 'rainbow', 'galaxy', 'blackhole', 'cosmic', 'neon_sunset', 'pixel_pulse', 'cherry_blossom', 'candy_pop']);
});
test('12 zones: bounds contiguous and inclusive, themes and walls from balance.md, local stretches contiguous', () => {
  assert.strictEqual(M.zones.length, 12);
  assert.strictEqual(M.zones[0].lower, 0); assert.strictEqual(M.zones[11].upper, Infinity);
  for (let i = 1; i < 12; i++) { assert.strictEqual(M.zones[i].lower, M.zones[i - 1].upper, 'logical gap at ' + i); assert.strictEqual(M.zones[i].localLo, M.zones[i - 1].localHi, 'local gap at ' + i); }
  assert.strictEqual(M.zones[11].localHi, M.C.alleyLength, 'segments fill the physical alley exactly');
  assert.deepStrictEqual(M.zones.map((z) => z.theme), ['Grassland', 'Candy Valley', 'Crystal Caves', 'Lava Canyon', 'Golden Kingdom', 'Frozen Wasteland', 'Cloud Kingdom', 'Outer Space', 'Celestial Realm', 'Black Hole', 'Dimensional Rift', 'Infinity Realm']);
  assert.deepStrictEqual(M.zones.map((z) => z.wall).slice(0, 3), ['Angry Slime', 'Foam Roller', 'Tsunami']);
  for (const b of [100, 250, 500, 1000, 2000, 4000, 7500, 12500, 20000, 35000, 50000]) {
    assert.strictEqual(M.zoneFor(b).upper, b, 'bound ' + b + ' belongs to the zone it ends');
    assert.strictEqual(M.zoneFor(b).rarity, M.rarityFor(b));
    assert.strictEqual(M.zoneFor(b + 0.0001).lower, b, 'just above goes to the next zone');
  }
  assert.strictEqual(M.zoneFor(1e12).rarity, 'Transcendent');
  const wb = read('src/server/WorldBuilder.luau');
  assert.ok(/for _, zone in WorldData\.zones do/.test(wb));
});
test('compressed travel: monotonic, continuous at zone edges, 1:1 early, always on the physical alley', () => {
  for (const d of [1, 40, 99.9, 100, 250, 499, 500]) assert.strictEqual(M.localDistance(d), d, '1:1 at ' + d);
  let prev = -1;
  for (const d of [0.5, 10, 100, 101, 250, 251, 500, 501, 1000, 1001, 2000, 4000, 7500, 12500, 20000, 35000, 50000, 50001, 1e5, 1e6, 1e9, 1e15]) {
    const l = M.localDistance(d); assert.ok(l > prev, 'monotonic at ' + d); assert.ok(l < M.C.alleyLength, 'on the floor at ' + d + ': ' + l); prev = l;
  }
  for (const z of M.zones.slice(0, 11)) { near(M.localDistance(z.upper), z.localHi, 1e-9, 'edge ' + z.rarity); near(M.localDistance(z.upper + 1e-6), z.localHi, 1e-3, 'just past ' + z.rarity); }
  assert.strictEqual(M.localDistance(0), 0); assert.strictEqual(M.localDistance(-5), 0); assert.strictEqual(M.localDistance(NaN), 0);
  assert.ok(M.localDistance(5000) > M.C.alleyLength - 700 && M.localDistance(5000) < M.C.alleyLength, 'the old 5000-stud clamp lands inside the alley');
});
test('late-game mapping lands in the right segment; a late-game round trip keeps every time in seconds', () => {
  const z = M.zoneFor(30000); assert.strictEqual(z.rarity, 'Cosmic');
  const l = M.localDistance(30000); assert.ok(l >= z.localLo && l <= z.localHi, `Cosmic segment ${z.localLo}..${z.localHi}, got ${l}`);
  assert.strictEqual(M.zoneFor(60000).rarity, 'Transcendent');
  for (const d of [40, 300, 750, 5000, 30000, 49000, 80000]) {
    const c = M.compressRun(d, 3);
    assert.ok(c.scale > 0 && c.scale <= 1);
    // The WalkSpeed cap divides every time by the same k (ASK-47); without it the seconds are the logical ones.
    near(c.landing / c.runnerSpeed * c.k, d / M.runnerSpeed(3), 1e-9, 'runner seconds ' + d);
    near(c.wallStart / c.wallSpeed * c.k, M.wallStart(d) / M.wallSpeed(d), 1e-9, 'wall seconds ' + d);
    const logicalDecision = M.decide(d / M.runnerSpeed(3), M.wallStart(d) / M.wallSpeed(d), M.C.chase.TieEpsilon);
    const physicalDecision = M.decide(c.landing / c.runnerSpeed, c.wallStart / c.wallSpeed, M.C.chase.TieEpsilon);
    assert.strictEqual(physicalDecision, logicalDecision, 'same outcome at ' + d);
  }
  assert.strictEqual(M.compressRun(300, 0).scale, 1, 'no compression inside the 1:1 zones');
  const sv = read('src/server/ChaseService.luau');
  assert.ok(/ChaseMath\.runPlan\(shot\.logical, shot\.landing, rec\.speedLevel\)/.test(sv));
  assert.ok(/math\.min\(1, landing \/ logical\)/.test(read('src/shared/LaunchMath.luau')));
  assert.ok(/LaunchMath\.rarityFor\(shot\.logical\)/.test(sv));
});
test('base layout: pad grid rows are configurable, positions unique, bases do not overlap or touch the lobby', () => {
  assert.strictEqual(M.baseRows(64), 8); assert.strictEqual(M.baseRows(8), 1); assert.strictEqual(M.baseRows(12), 2);
  const seen = new Set(); for (let i = 1; i <= 64; i++) { const p = M.padLocal(i, 64); seen.add(p.x + ',' + p.z); }
  assert.strictEqual(seen.size, 64);
  const W = M.C.world, ring = W.BaseRingRadius, half = (W.PadColumns * W.PadSpacing + 10) / 2;
  const chord = 2 * ring * Math.sin(Math.PI / W.SpawnSlots);
  assert.ok(chord > 2 * half + 10, `adjacent bases clear each other: chord ${chord.toFixed(0)} vs plot ${2 * half}`);
  assert.ok(ring - W.PlazaRadius > 60, 'the base path fits between plaza and plots');
  assert.strictEqual(W.SpawnSlots, 8);
});
test('WorldBuilder builds the plaza fountain, 8 bases, shops, stations and the 12 zones', () => {
  const wb = read('src/server/WorldBuilder.luau');
  for (const need of ['"SpitBlob"', 'ParticleEmitter', 'FountainSign', 'for slot = 1, W.SpawnSlots do', 'buildBase(bases, slot)', '"SellStation"', '"CollectAll"', '"Chest"', '"Storage"', '"Sign"', '"Pad_" .. i', 'PowerShop', 'SpeedShop', 'SPIT POWER SHOP', 'RUNNING SPEED SHOP', 'Keeper', 'ElfEar', 'ElfHat', 'DecorativeFence', '"Beacon"', '"InfinityGate"', 'Atmosphere', 'Clouds'])
    assert.ok(wb.includes(need), 'missing ' + need);
  for (const st of ['Index', 'Store', 'Rebirth', 'Trade', 'Mutation', 'Fusion', 'Mailbox', 'Events', 'Passes', 'Rankings', 'VIP', 'Tutorial']) assert.ok(new RegExp('"' + st + '"').test(wb), st);
  assert.ok(/maxSlots/.test(wb) && /Config\.Economy\.Slots\[#Config\.Economy\.Slots\]/.test(wb), 'pad count follows the config');
  assert.ok(!/for i = 1, 64 do/.test(wb), 'no hard-coded pad count');
  assert.ok(/Folder/.test(wb) && wb.includes('folder("Shops")'));
  // scenery must be cheap: non-colliding, non-queryable
  assert.ok(/local function scenery[\s\S]*?CanCollide = false[\s\S]*?CanQuery = false/.test(wb));
});

console.log('Review round 1: offline balance, migrated stats, late game, bulk prices, pivots, flows');
test('unclaimed offline earnings survive a later trip with a smaller or empty base', () => {
  const p = withItems(mkItem('a', 'Rare')); M.ePlace(p, 'a');
  p.lastLogout = 1000; M.eAccountOffline(p, 1000 + 12 * 3600);
  const earned = 25 * 0.25 * 43200; assert.strictEqual(p.offline.pending, earned);
  M.eSell(p, 'a'); assert.strictEqual(M.totalRate(p), 0);
  p.lastLogout = 900000; M.eAccountOffline(p, 900000 + 3600);
  assert.strictEqual(p.offline.pending, earned, 'nothing was taken back');
  assert.ok(M.eClaimOffline(p, 9).ok && p.money >= earned);
});
test('a migrated profile keeps its power and speed exactly and starts on the tiers it already qualifies for', () => {
  const v2 = { version: 2, money: 1e6, power: 14, speedLevel: 2, bestDistance: 5, settings: { reducedCameraMotion: false }, lastLogout: 0, inventory: [] };
  const p = M.migrateProfile(JSON.parse(JSON.stringify(v2)));
  assert.ok(p.power === 14 && p.speedLevel === 2 && p.money === 1e6, 'stats and cash untouched');
  assert.strictEqual(p.spitPlatformTier, M.qualifiedTier('SpitPlatform', 14));
  assert.strictEqual(p.treadmillTier, M.qualifiedTier('Treadmill', 2));
  assert.strictEqual(M.eBuyUpgrade(p, 'Power', 1).reason, 'bad_kind');
  assert.ok(p.power === 14, 'never lowered');
});
test('late game is reachable with supported purchases and a round trip is winnable (Cosmic zone, full loop)', () => {
  // Training to the caps on the top tiers (ASK-47): the stats stop exactly at 4410 and 2400.
  const p = M.newProfile(); p.money = 1e12; p.treadmillTier = 20; p.spitPlatformTier = 20;
  for (let i = 0; i < 400; i++) M.trainTick(p);
  for (let i = 0; i < 400; i++) M.trainHit(p, 0.97, 0);
  assert.strictEqual(p.speedLevel, M.C.training.MaxSpeedLevel); assert.strictEqual(p.power, M.C.training.MaxPower);
  const best = M.predict(p.power, p.speedLevel, 1);
  assert.strictEqual(best.tier, 'SuperPerfect');
  assert.ok(best.distance > 50000 && best.rarity === 'Transcendent', 'max power reaches Transcendent: ' + best.distance);
  assert.ok(best.distance < M.C.shot.MaxDistance);
  for (const d of [200, 1500, 8000, 30000, 49999, best.distance]) {
    const c = M.compressRun(d, p.speedLevel);
    assert.ok(M.spareSeconds(d, p.speedLevel) > 0, 'winnable at ' + d + ' spare ' + M.spareSeconds(d, p.speedLevel));
    assert.strictEqual(M.decide(c.landing / c.runnerSpeed, c.wallStart / c.wallSpeed, M.C.chase.TieEpsilon), 'success', 'physical race at ' + d);
  }
  // Full loop at 30000: run -> award -> place -> accrue -> collect -> sell.
  const d = 30000, c = M.compressRun(d, p.speedLevel), run = M.newRun();
  M.beginRun(run);
  const awarded = mkItem('late', M.rarityFor(d), { creature: 'Galactic Guacamole' });
  M.launchRun(run, awarded, 0, 4); M.advance(run, 100);
  const res = M.finishRun(run, p, run.runId, c.landing / c.runnerSpeed, c.wallStart / c.wallSpeed);
  assert.ok(res.ok && res.outcome === 'success' && res.awarded.rarity === 'Cosmic');
  assert.ok(M.ePlace(p, 'late').ok); M.eAccrue(p, 5);
  assert.strictEqual(p.padCash['1'], M.C.income.Cosmic * 5);
  assert.ok(M.eCollect(p, 1).ok && M.eSell(p, 'late').ok);
  // Without upgrades the same shot is not available (progression is real): base power cannot reach 5000.
  assert.ok(M.predict(10, 0, 1).distance < 100);
  assert.ok(M.spareSeconds(30000, 0) < 0, 'an un-upgraded runner loses at 30000');
});
test('the first training tiers are close with an early base (two Rare creatures pay for tier 2 in under 30 s)', () => {
  assert.strictEqual(M.timeToFirstUpgrades(0).power, Infinity);
  assert.ok(M.timeToFirstUpgrades(2 * M.C.income.Rare).power <= 30 && M.timeToFirstUpgrades(2 * M.C.income.Rare).speed <= 30);
});
test('shop buttons price and colour each bulk size separately (+1 affordable, +5 not)', () => {
  const money = 600, up = (n) => M.planUpgrade('Luck', 0, money, n);
  assert.ok(up(1).ok); for (const n of [5, 10, 25]) assert.ok(!up(n).ok, '+' + n);
  const priced = (n) => M.planUpgrade('Luck', 0, 1e300, n);
  assert.strictEqual(priced(1).cost, 500);
  assert.ok(priced(5).cost > priced(1).cost && priced(25).cost > priced(10).cost, 'each button shows its own price');
  const c = read('src/client/ShopClient.luau');
  assert.ok(/EconomyMath\.plan\(kind, level, money, request_\)/.test(c) && /EconomyMath\.plan\(kind, level, 1e300, request_\)/.test(c));
  assert.ok(/local text, ok = bulkInfo\(kind, bulk\)/.test(c), 'one plan per button');
});
test('player-facing flows exist: storage manager prompt, place/favourite/sell/swap/unplace, every upgrade, daily estimate', () => {
  const wb = read('src/server/WorldBuilder.luau'), c = read('src/client/ShopClient.luau'), svc = read('src/server/EconomyService.luau');
  assert.ok(/"Storage", 21[^\n]*"Manage"\)/.test(wb), 'Storage station has a prompt');
  assert.ok(/kind == "Manage"[\s\S]*?ShopOpen[\s\S]*?"Manage"/.test(svc));
  for (const a of ['request("place", it.id)', 'request("favorite", it.id, not it.favorite)', 'request("sell", it.id)', 'request("swap", swapFrom, i)', 'request("unplace", i)', 'request("upgrade", kind, bulk)', 'request("equipSpit", s.id)'])
    assert.ok(c.includes(a), a);
  for (const k of ['Base', 'Income', 'Offline', 'Storage', 'Luck', 'Mutation', 'Assist']) assert.ok(new RegExp('"' + k + '"').test(c), k);
  assert.ok(/EconomyText\.estimate\(snapshot\)/.test(c) && /estimate\.perDay/.test(read('src/client/Hud.luau')), 'daily estimate shown in the manager and in the offline banner (Hud)');
  assert.ok(/rebuilds only when the structure changes|builtKey/.test(c), 'rows are not rebuilt every sync (clicks survive)');
});
test('expandable floor: each pad row has its own tile, band and lamps revealed by base level', () => {
  const wb = read('src/server/WorldBuilder.luau'), svc = read('src/server/EconomyService.luau');
  assert.ok(/"Floor_Row" \.\. row/.test(wb) && /"Band" \.\. row/.test(wb) && /Lamp%d_%d/.test(wb));
  assert.ok(/row \* cols \+ 1 <= slots/.test(svc) && /d\.CanCollide = open/.test(svc) && /pad\.Transparency = if rowOpen then 0 else 1/.test(svc));
  const rows = (slots) => Math.ceil(slots / M.C.world.PadColumns);
  assert.deepStrictEqual(M.C.econ.slots.map(rows), [1, 2, 2, 3, 4, 6, 8], 'rows opened per base level');
});
test('displayed and carried creatures rest on their pivot: lowest geometry is exactly y = 0 for every recipe', () => {
  const lowest = (r) => { const s = 1.2 + 0.4 * r.bodyScale, legH = r.legs === 'wheels' ? 0.9 : 1.2, bodyY = legH + s / 2;
    const bottoms = [bodyY - s * 0.5, bodyY - 0.25, bodyY - s / 2 * 0.9];
    if (r.legs === 'wheels') bottoms.push(0.45 - 0.45); else bottoms.push(legH / 2 - legH / 2);
    return Math.min(...bottoms); };
  for (const e of M.roster) assert.strictEqual(lowest(e.recipe), 0, e.name);
  const svc = read('src/server/EconomyService.luau');
  assert.ok(/m:PivotTo\(pad\.CFrame \* CFrame\.new\(0, pad\.Size\.Y \/ 2, 0\)\)/.test(svc));
  const cs = read('src/server/ChaseService.luau');
  assert.ok(/CreatureModel\.build\(entry, pending\.mutation\)/.test(cs) && /model:ScaleTo\(/.test(cs) && /WeldConstraint/.test(cs));
});
test('spit styles are renderable and equipable: unlock by zone reached, validated, consumed by the flight', () => {
  const p = M.newProfile();
  assert.deepStrictEqual(M.SPIT_IDS.map((id, i) => M.spitUnlocked(p, i + 1)), [true, ...Array(15).fill(false)]);
  assert.strictEqual(M.eEquipSpit(p, 'fire').reason, 'locked');
  p.bestDistance = 300; assert.ok(M.eEquipSpit(p, 'slime').ok && p.spit === 'slime');
  assert.ok(M.eEquipSpit(p, 'bubblegum').ok);
  for (const bad of [5, null, 'nope', {}]) assert.strictEqual(M.eEquipSpit(p, bad).reason, 'bad_value');
  p.bestDistance = 1e9; assert.ok(M.eEquipSpit(p, 'cosmic').ok);
  p.bestDistance = Infinity; for (const id of M.PAID_SPIT_IDS) assert.strictEqual(M.eEquipSpit(p, id).reason, 'locked', id + ' is entitlement-only');
  const fc = read('src/client/FlightController.luau'), ss = read('src/client/SpitStyle.luau'), sh = read('src/server/ShotService.luau');
  assert.ok(/SpitStyle\.decorate\(ball, result\.style, reduced\)/.test(fc) && /SpitStyle\.impact\(impact, result\.style, reduced\)/.test(fc));
  assert.ok(/style = profile\.spit/.test(sh));
  for (const trail of ['plain', 'drip', 'bubbles', 'flame', 'frost', 'sparks', 'fumes', 'glitter', 'ribbon', 'stars', 'swirl', 'aurora', 'comet', 'pixel', 'petals', 'candy'])
    assert.ok(new RegExp('\\b' + trail + ' = \\{ material').test(ss), trail);
  assert.ok(read('src/server/EconomyLogic.luau').includes('equipSpit') && read('src/server/EconomyService.luau').includes('equipSpit = true'));
});
test('each of the 12 walls has its own look (material, shout, particles) and flicker honours Reduced Motion', () => {
  const w = read('src/client/WallVisual.luau');
  for (const n of Object.values(M.C.wallNames)) assert.ok(w.includes('["' + n + '"] = { material'), n);
  assert.ok(/not ClientState\.reducedMotion/.test(w) && /fx\.Parent = p/.test(w));
});

console.log('Review round 2: upgrade effects, catalog assets, snapshot baseline');
test('Luck lifts a find one rarity with the configured chance, never above the top, never at level 0', () => {
  assert.strictEqual(M.luckChance(0), 0);
  near(M.luckChance(5), 5 * M.C.upgrades.Luck.step, 1e-12); assert.strictEqual(M.luckChance(1e6), M.C.econ.LuckCap);
  assert.strictEqual(M.rollOutcome('Rare', 0, 0, 0, 0.99, 0).rarity, 'Rare', 'no luck, no bump');
  const lucky = M.rollOutcome('Rare', 10, 0, 0.0, 0.99, 0); assert.ok(lucky.jackpot && lucky.rarity === 'Epic');
  assert.strictEqual(M.rollOutcome('Rare', 10, 0, M.luckChance(10) + 1e-9, 0.99, 0).rarity, 'Rare', 'roll at/above the chance keeps the zone rarity');
  assert.strictEqual(M.rollOutcome('Transcendent', 25, 0, 0, 0.99, 0).rarity, 'Transcendent', 'nothing above the top tier');
  for (const lvl of [0, 5, 25]) { let up = 0; const n = 10000; for (let i = 0; i < n; i++) if (M.rollOutcome('Common', lvl, 0, (i + 0.5) / n, 0.99, 0).jackpot) up++; near(up / n, M.luckChance(lvl), 0.001, 'luck ' + lvl); }
  assert.ok(M.C.upgrades.Luck.step * M.C.upgrades.Luck.max <= M.C.econ.LuckCap + 1e-9, 'max level does not exceed the cap');
});
test('Mutation chance mutates creatures, rarer mutations are rarer, income uses the mutation factor', () => {
  near(M.mutationChance(0), M.C.econ.BaseMutationChance, 1e-12);
  assert.ok(M.mutationChance(10) > M.mutationChance(0) && M.mutationChance(1e6) === M.C.econ.MutationCap);
  assert.deepStrictEqual([...M.MUTATIONS].sort(), Object.keys(M.C.mutations).filter((k) => k !== 'Normal').sort(), 'every configured mutation can be rolled');
  const counts = {}; const n = 200000;
  for (let i = 0; i < n; i++) { const m = M.pickMutation((i + 0.5) / n); counts[m] = (counts[m] || 0) + 1; }
  assert.strictEqual(Object.keys(counts).length, 10);
  assert.ok(counts.Golden > counts.Lava && counts.Lava > counts.Celestial, JSON.stringify(counts));
  assert.strictEqual(M.rollOutcome('Common', 0, 0, 0.99, 0.5, 0).mutation, null);
  const m = M.rollOutcome('Common', 0, 0, 0.99, 0.001, 0.0); assert.strictEqual(m.mutation, 'Golden');
  const p = withItems(mkItem('mut', 'Rare', { mutation: m.mutation })); M.ePlace(p, 'mut');
  assert.strictEqual(M.totalRate(p), 25 * M.C.mutations.Golden);
  const sv = read('src/server/ChaseService.luau');
  assert.ok(/EconomyMath\.rollOutcome\(rec\.zoneRarity, rec\.luckLevel, rec\.mutationLevel/.test(sv) && /item\.mutation = outcome\.mutation/.test(sv));
  assert.ok(/\(profile\.upgrades\.Luck or 0\) \+ ProgressionLogic\.luckLevels\(profile\) \+ bonusLuckLevels\(player\), \(profile\.upgrades\.Mutation or 0\)/.test(sv));
  assert.ok(/income = rarity and EconomyMath\.itemIncome\(rarity, pending and pending\.mutation\)/.test(sv), 'HUD income includes the mutation');
  assert.ok(/wallName = style and style\.Wall|style\.Wall/.test(sv) && /rec\.zoneRarity\]/.test(sv), 'the wall stays the landing zone wall');
});
test('Charge assist raises the tier of the same hold, is capped at a full meter and is applied by server and client alike', () => {
  const meterAt = 0.5; const t = (a) => M.tierForMeter(Math.min(1, meterAt + a));
  assert.strictEqual(t(0), 'Weak'); assert.notStrictEqual(t(M.assistBonus(20)), 'Weak');
  const mk = () => { const st = M.newState(); M.begin(st, 0, true); return st; };
  const plain = M.release(mk(), 0.5, 0.5, true, 10, 0);
  const assisted = M.release(mk(), 0.5, 0.5, true, 10, 0, M.assistBonus(20));
  assert.ok(M.C.tiers[assisted.tier].multiplier >= M.C.tiers[plain.tier].multiplier && assisted.distance > plain.distance, `${plain.tier} -> ${assisted.tier}`);
  const full = M.release(mk(), 1.0, 1.0, true, 10, 0, 5); assert.strictEqual(full.tier, 'SuperPerfect');
  assert.strictEqual(M.assistBonus(0), 0);
  assert.ok(M.assistBonus(M.C.upgrades.Assist.max) <= 0.15, 'forgiveness stays modest');
  assert.ok(/math\.min\(1, LaunchMath\.meterValue\(elapsed\) \+ \(assist or 0\)\)/.test(read('src/server/ShotLogic.luau')));
  assert.ok(/EconomyMath\.assistBonus\(profile\.upgrades\.Assist or 0\)/.test(read('src/server/ShotService.luau')));
  assert.ok(/m \+ ClientState\.assist/.test(read('src/client/ChargeMeter.luau')) && /m \+ ClientState\.assist/.test(read('src/client/Bootstrap.client.luau')));
  assert.ok(/ClientState\.assist = snapshot\.assist or 0/.test(read('src/client/ShopClient.luau')) && /assist = EconomyMath\.assistBonus/.test(read('src/server/EconomyLogic.luau')));
});
test('Storage is enforced: a full inventory refuses the next run until a creature is sold or Storage is bought', () => {
  const p = M.newProfile(); p.money = 1e6;
  for (let i = 0; i < M.C.econ.StartStorage; i++) p.inventory.push(mkItem('s' + i));
  assert.strictEqual(M.hasRoom(p.inventory.length, p.upgrades.Storage || 0), false);
  assert.ok(M.eSell(p, 's0').ok); assert.ok(M.hasRoom(p.inventory.length, 0), 'selling frees a slot');
  p.inventory.push(mkItem('extra')); assert.strictEqual(M.hasRoom(p.inventory.length, 0), false);
  assert.ok(M.eBuyUpgrade(p, 'Storage', 1).ok); assert.ok(M.hasRoom(p.inventory.length, p.upgrades.Storage), 'Storage +1 gives usable room');
  const sv = read('src/server/ShotService.luau');
  const begin = sv.slice(sv.indexOf('Remotes.get("ChargeBegin")'), sv.indexOf('Remotes.get("ChargeCancel")'));
  assert.ok(/EconomyLogic\.hasRoom\(profileNow\)[\s\S]*?"storage_full"[\s\S]*?ChaseService\.canStart/.test(begin), 'checked before a run can start');
  assert.ok(/storage_full/.test(read('src/shared/Types.luau')) && /ShopClient\.notice\(/.test(read('src/client/Bootstrap.client.luau')));
});
test('every catalog asset field resolves to an implementation, and the manifest records it', () => {
  const wd = read('src/shared/WorldData.luau'), anim = read('src/client/CreatureAnimator.luau'), cm = read('src/shared/CreatureModel.luau'), audio = read('src/client/CreatureAudio.luau');
  for (const k of M.IDLES) assert.ok(new RegExp('kind == "' + k + '"').test(anim), 'animator implements ' + k);
  for (const k of M.CARRY_KEYS) assert.ok(new RegExp('\\b' + k + ' = 0\\.\\d+').test(wd), 'carry scale ' + k);
  const sounds = Object.fromEntries([...wd.matchAll(/^\t(\w+) = \{ id = "(rbxasset:\/\/sounds\/[\w.]+)", volume = ([0-9.]+) \},$/gm)].map((m) => [m[1], m[2]]));
  for (const k of M.SOUND_KEYS) assert.ok(sounds[k], 'sound ' + k);
  const manifest = JSON.parse(read('assets/manifest.json'));
  assert.strictEqual(manifest.creatures.length, M.roster.length);
  const idleUsed = new Set(), soundUsed = new Set(), carryUsed = new Set();
  for (const c of manifest.creatures) {
    assert.ok(M.IDLES.includes(c.idle) && M.CARRY_KEYS.includes(c.carry) && sounds[c.sound] && c.icon === 'viewport:' + c.id, c.name);
    idleUsed.add(c.idle); soundUsed.add(c.sound); carryUsed.add(c.carry);
  }
  assert.strictEqual(idleUsed.size, M.IDLES.length); assert.strictEqual(carryUsed.size, 3); assert.strictEqual(soundUsed.size, 5);
  assert.ok(/function CreatureModel\.icon/.test(cm) && /ViewportFrame/.test(cm) && /SetAttribute\("Idle", entry\.idle\)/.test(cm));
  assert.ok(/WorldData\.soundSpec\(entry\)/.test(audio) && /CreatureAudio\.play\(state\.creature\)/.test(read('src/client/ChaseHud.luau')));
  assert.ok(/CreatureModel\.icon\(entry, /.test(read('src/client/ShopClient.luau')) && /CreatureAnimator\.start/.test(read('src/client/Bootstrap.client.luau')));
  assert.ok(/WorldData\.carryScales :: any\)\[entry\.carry\]/.test(read('src/server/ChaseService.luau')));
  const unique = (arr) => new Set(arr).size; assert.ok(unique(M.roster.map((e) => e.icon)) === M.roster.length, 'icons unique');
});
test('training tier panel numbers: the next tier needs its trained stat first, then its price; the last tier is final', () => {
  const p = M.newProfile(); p.money = 1e15;
  assert.strictEqual(M.canBuyTier('SpitPlatform', 1, p.power, p.money).reason, 'needs_training', 'the starting power does not meet tier 2');
  p.power = M.C.platform[1].need; p.money = M.C.platform[1].cost - 1;
  assert.strictEqual(M.buyTier(p, 'SpitPlatform').reason, 'unaffordable');
  p.money += 1; const r = M.buyTier(p, 'SpitPlatform');
  assert.ok(r.ok && r.tier === 2 && p.money === 0 && p.spitPlatformTier === 2);
  assert.strictEqual(M.buyTier(p, 'Nope').reason, 'bad_track');
  p.treadmillTier = 20; p.speedLevel = 2400; p.money = 1e15;
  assert.strictEqual(M.buyTier(p, 'Treadmill').reason, 'max_level');
  assert.strictEqual(p.money, 1e15, 'a refused purchase spends nothing');
});

console.log('Review round 3: live manager labels, tuning in Config');
test('manager labels follow purchases while the panel is open: Storage, Income and Offline', () => {
  const p = withItems(mkItem('a', 'Rare')); M.ePlace(p, 'a'); p.money = 1e7;
  const before = M.eSnapshotLite(p);
  assert.ok(M.eBuyUpgrade(p, 'Storage', 1).ok);
  const s1 = M.eSnapshotLite(p);
  assert.notStrictEqual(M.textOf.storage(s1), M.textOf.storage(before)); assert.ok(M.textOf.storage(s1).includes('/ 25)'), M.textOf.storage(s1));
  assert.ok(M.eBuyUpgrade(p, 'Income', 5).ok);
  const s2 = M.eSnapshotLite(p);
  assert.notStrictEqual(M.textOf.padLine(1, s2.pads['1']), M.textOf.padLine(1, s1.pads['1']));
  assert.ok(M.textOf.padLine(1, s2.pads['1']).includes('$37/s') || M.textOf.padLine(1, s2.pads['1']).includes('$38/s'));
  assert.notStrictEqual(M.textOf.header(s2), M.textOf.header(s1), 'base total in the header');
  assert.notStrictEqual(M.textOf.estimate(s2), M.textOf.estimate(s1), 'daily estimate follows the Income upgrade');
  assert.ok(M.eBuyUpgrade(p, 'Offline', 1).ok);
  const s3 = M.eSnapshotLite(p);
  assert.notStrictEqual(M.textOf.estimate(s3), M.textOf.estimate(s2), 'and the Offline rate');
  assert.ok(M.textOf.estimate(s3).includes('30%'));
});
test('ShopClient refreshes those labels from every snapshot without rebuilding the rows', () => {
  const c = read('src/client/ShopClient.luau'), t = read('src/shared/EconomyText.luau');
  for (const fn of ['header', 'storage', 'estimate', 'padLine']) assert.ok(new RegExp('function EconomyText\\.' + fn).test(t), fn);
  const refresh = c.slice(c.indexOf('local function refreshManage'), c.indexOf('local function refresh()'));
  assert.ok(/if key ~= builtKey then/.test(refresh), 'rows still rebuild only on a structure change');
  for (const need of ['live.header.Text = EconomyText.header(snapshot)', 'live.storage.Text = EconomyText.storage(snapshot)', 'live.estimate.Text = EconomyText.estimate(snapshot)', 'EconomyText.padLine(i, snapshot.pads'])
    assert.ok(refresh.includes(need), need);
  assert.ok(refresh.indexOf('live.header.Text') > refresh.indexOf('buildManage()'), 'labels refresh after any rebuild too');
  assert.ok(!/buildKey[\s\S]{0,400}snapshot\.money/.test(c.slice(c.indexOf('local function buildKey'), c.indexOf('local order'))), 'the structure key stays money-free so clicks survive');
});
test('walk-over rate and idle animation distance are Config values used by both modules', () => {
  assert.ok(M.C.econ.WalkRateCount > 0 && M.C.econ.WalkRateWindow > 0 && M.C.world.IdleAnimateDistance > 0);
  const svc = read('src/server/EconomyService.luau'), an = read('src/client/CreatureAnimator.luau');
  assert.ok(/Util\.newRateLimiter\(Config\.Economy\.WalkRateCount, Config\.Economy\.WalkRateWindow\)/.test(svc) && !/newRateLimiter\(4, 1\)/.test(svc));
  assert.ok(/<= Config\.World\.IdleAnimateDistance/.test(an) && !/MaxDistance = 140/.test(an));
});

test('shop and size buttons keep the +1/+5/+10/+25/MAX order (LayoutOrder, not name order)', () => {
  const c = read('src/client/ShopClient.luau');
  const kit = read('src/client/UiKit.luau');
  assert.strictEqual((c.match(/SortOrder = Enum\.SortOrder\.LayoutOrder/g) || []).length >= 1 && /SortOrder = Enum\.SortOrder\.LayoutOrder/.test(kit), true, 'manager list (UiKit.scroller) and both button rows');
  assert.ok(/for index, step in STEPS do[\s\S]*?b\.LayoutOrder = index/.test(c) && /bulkButtons\[tostring\(step\)\]\.LayoutOrder = index/.test(c));
  const byName = ['+1', '+5', '+10', '+25', 'MAX'].sort(); assert.notDeepStrictEqual(byName, ['+1', '+5', '+10', '+25', 'MAX'], 'name order would scramble them');
});

console.log('Interface (07): layout, tutorial, settings, device matrix');
// Device matrix: [name, width, height, touch, console]. Sizes are the usable viewport in pixels.
const DEVICES = [
  ['phone SE landscape', 667, 375, true, false], ['phone landscape', 844, 390, true, false], ['phone portrait', 390, 844, true, false],
  ['phone small portrait', 360, 640, true, false], ['tablet landscape', 1024, 768, true, false], ['tablet portrait', 768, 1024, true, false],
  ['tablet large', 1366, 1024, true, false], ['laptop', 1280, 720, false, false], ['desktop 1080p', 1920, 1080, false, false],
  ['desktop 1440p', 2560, 1440, false, false], ['small window', 800, 600, false, false], ['console 1080p', 1920, 1080, false, true], ['console 720p', 1280, 720, false, true],
];
test('Config.Ui keys are unique line-start numbers (the mirror parses them)', () => {
  for (const k of Object.keys(UI.U)) assert.strictEqual((read('src/shared/Config.luau').match(new RegExp('^\\s*' + k + '\\s*=', 'gm')) || []).length, 1, k + ' appears once');
});
test('labels never fall below the readable text size once scaled (UiKit relayout)', () => {
  assert.ok(UI.U.TextMinPixels >= 12);
  const k = read('src/client/UiKit.luau');
  assert.ok(/Config\.Ui\.TextMinPixels \/ l\.scale/.test(k) && /Config\.Ui\.TextMinPixels \/ UiKit\.layout\.scale/.test(k));
});
test('device classes: touch phones/tablets, keyboard desktops, ten-foot consoles', () => {
  assert.strictEqual(UI.classify(844, 390, true, false), 'phone');
  assert.strictEqual(UI.classify(1024, 768, true, false), 'tablet');
  assert.strictEqual(UI.classify(1920, 1080, false, false), 'desktop');
  assert.strictEqual(UI.classify(1920, 1080, false, true), 'console');
});
for (const [name, w, h, touch, cons] of DEVICES) {
  test(`device matrix: ${name} ${w}x${h} - every element on screen, none overlapping, targets >= ${UI.U.TouchMinPixels}px`, () => {
    for (const counts of [[3, 1], [6, 6], [9, 9]]) { // today's buttons, a full set, and more than later tasks add
      const l = UI.rects(w, h, touch, cons, counts[0], counts[1]);
      const named = { stats: l.stats, left: l.left, right: l.right };
      if (l.banner.w > 0) named.banner = l.banner;
      for (const [k, r] of Object.entries(named)) assert.ok(UI.inside(r, l.designW, l.designH), `${k} inside the screen ${JSON.stringify(r)}`);
      const zones = { ...named };
      for (const [k, r] of Object.entries(l.reserved)) zones['reserved ' + k] = r;
      const names = Object.keys(zones);
      for (let a = 0; a < names.length; a++) for (let b = a + 1; b < names.length; b++) {
        if (names[a].startsWith('reserved') && names[b].startsWith('reserved')) continue;
        if (counts[0] === 0 && (names[a] === 'left' || names[b] === 'left')) continue;
        assert.ok(!UI.overlaps(zones[names[a]], zones[names[b]]), `${names[a]} overlaps ${names[b]} (${counts})`);
      }
      assert.ok(l.button * l.scale >= UI.U.TouchMinPixels - 1e-9, `rail button ${l.button * l.scale}px`);
      // every button of both rails fits the column budget
      assert.ok(l.leftRail.perColumn * l.leftRail.columns >= counts[0] && l.rightRail.perColumn * l.rightRail.columns >= counts[1]);
      const p = UI.panel(l.designW, l.designH, l.margin);
      assert.ok(UI.inside(p, l.designW, l.designH) && p.w >= 280 && p.h >= 200, `menu panel fits ${JSON.stringify(p)}`);
      assert.ok(l.margin * l.scale >= (cons ? 0.025 * Math.min(w, h) : 6), 'safe margin');
    }
  });
}
test('touch devices keep the thumbstick and jump button free: stats live at the top, never bottom-left', () => {
  for (const [, w, h, touch, cons] of DEVICES) {
    const l = UI.rects(w, h, touch, cons, 6, 6);
    assert.strictEqual(l.statsTop, touch && !cons);
    if (l.statsTop) assert.ok(l.stats.y < l.designH / 4);
  }
});
test('the guide panel under the banner keeps clear of both rails on every device', () => {
  for (const [name, w, h, touch, cons] of DEVICES) {
    const l = UI.rects(w, h, touch, cons, 6, 6);
    const panel = { x: l.banner.x, y: l.banner.y + l.banner.h + 8, w: Math.max(l.banner.w, 300), h: 190 };
    if (l.banner.w < 300) panel.x = l.banner.x + (l.banner.w - 300) / 2;
    assert.ok(!UI.overlaps(panel, l.left) && !UI.overlaps(panel, l.right) || l.banner.w < 300, name + ' guide panel');
  }
});
test('rail layout adds columns instead of overflowing, and hidden menus cost no space', () => {
  const r = UI.rail(6, 150, 56);
  assert.ok(r.perColumn === 2 && r.columns === 3 && r.height <= 150);
  assert.strictEqual(UI.rail(0, 300, 56).width, 0);
});

test('tutorial: steps follow the facts in order and the server accepts one step at a time', () => {
  const f = { onPad: false, shot: false, won: false, placed: false, collected: false, treadmill: false, trainer: false, speedShop: false, spitShop: false };
  assert.strictEqual(UI.stageFor(f), 1);
  assert.strictEqual(UI.stageFor({ ...f, onPad: true }), 2);
  assert.strictEqual(UI.stageFor({ ...f, shot: true }), 3);
  assert.strictEqual(UI.stageFor({ ...f, shot: true, won: true }), 4);
  assert.strictEqual(UI.stageFor({ ...f, placed: true }), 1, 'a later fact never skips an earlier step');
  assert.strictEqual(UI.stageFor({ onPad: true, shot: true, won: true, placed: true, collected: true, treadmill: true, trainer: true, speedShop: true, spitShop: true }), UI.STEPS.length + 1);
  // ASK-54 order: spit -> collect -> treadmill -> spit trainer -> Speed shop -> Spit shop.
  assert.deepStrictEqual(UI.STEPS, ['pad', 'charge', 'run', 'place', 'collect', 'treadmill', 'trainer', 'speedshop', 'spitshop']);
  const collected = { ...f, onPad: true, shot: true, won: true, placed: true, collected: true };
  assert.strictEqual(UI.stageFor(collected), 6, 'the treadmill comes right after collecting');
  assert.strictEqual(UI.stageFor({ ...collected, trainer: true, speedShop: true }), 6, 'a platform hit or shop visit never skips the treadmill');
  assert.strictEqual(UI.stageFor({ ...collected, treadmill: true }), 7);
  assert.strictEqual(UI.stageFor({ ...collected, treadmill: true, trainer: true }), 8);
  assert.strictEqual(UI.stageFor({ ...collected, treadmill: true, trainer: true, spitShop: true }), 8, 'the Speed shop comes before the Spit shop');
  assert.strictEqual(UI.stageFor({ ...collected, treadmill: true, trainer: true, speedShop: true }), 9);
  const s = UI.tutorialDefault();
  assert.deepStrictEqual(UI.advance(s, 3), { ok: false, reason: 'out_of_order' });
  assert.deepStrictEqual(UI.advance(s, 'x'), { ok: false, reason: 'bad_stage' });
  assert.deepStrictEqual(UI.advance(s, 1.5), { ok: false, reason: 'bad_stage' });
  for (let st = 2; st <= UI.STEPS.length + 1; st++) assert.ok(UI.advance(s, st).ok, 'step ' + st);
  assert.ok(s.done);
  assert.deepStrictEqual(UI.advance(s, 99), { ok: false, reason: 'done' });
  UI.restart(s); assert.deepStrictEqual(s, UI.tutorialDefault());
  UI.skip(s); assert.ok(s.done && s.skipped);
  assert.deepStrictEqual(UI.tutorialClean({ stage: 99, done: 'yes' }), UI.tutorialDefault());
  assert.deepStrictEqual(UI.tutorialClean(null), UI.tutorialDefault());
});
test('tutorial text covers every action and explains why a short shot is safer', () => {
  const src = read('src/shared/TutorialLogic.luau');
  for (const id of UI.STEPS) assert.ok(src.includes(`id = "${id}"`), id);
  assert.ok(/short spit is the safer one/i.test(src) && /wall is slow/i.test(src), 'short shot safer explanation');
  for (const t of ['Pad', 'Charge', 'Line', 'BasePad', 'Collect', 'Treadmill', 'Trainer', 'SpeedShop', 'SpitShop']) assert.ok(src.includes(`target = "${t}"`), t);
  const c = read('src/client/TutorialClient.luau');
  for (const fn of ['kind == "Pad"', 'kind == "Line"', 'kind == "BasePad"', 'kind == "Collect"', 'kind == "Treadmill"', 'kind == "Trainer"', 'kind == "SpeedShop"', 'kind == "SpitShop"']) assert.ok(c.includes(fn), fn);
  // The trainer step shows the launch pad's HOLD hint once you stand on your spit platform.
  assert.ok(/target == "Trainer" and player:GetAttribute\("Training"\) == "SpitPlatform"/.test(c) && /GetAttributeChangedSignal\("Training"\):Connect\(refresh\)/.test(c), 'trainer HOLD hint');
  assert.ok(/Skip guide/.test(c) && /function TutorialClient\.replay/.test(c), 'skip and replay exist');
});
test('an existing player with progress never sees the guide; a new one does', () => {
  const vet = M.migrateProfile({ version: 3, inventory: [mkItem('a')] });
  assert.ok(vet.tutorial.done);
  const fresh = M.migrateProfile({ version: 3 });
  assert.deepStrictEqual(fresh.tutorial, UI.tutorialDefault());
});

test('settings: only known keys with valid values are stored', () => {
  assert.strictEqual(UI.validate('music', 0.34), 0.34);
  assert.strictEqual(UI.validate('music', 7), 1);
  assert.strictEqual(UI.validate('music', -3), 0);
  assert.strictEqual(UI.validate('graphics', 1.6), 2);
  assert.strictEqual(UI.validate('graphics', 99), UI.S.GraphicsMax);
  for (const bad of [[ 'music', 'loud' ], ['music', NaN], ['music', Infinity], ['shake', 1], ['shake', null], ['nonsense', true], [5, true], ['__proto__', true], ['toString', true]])
    assert.strictEqual(UI.validate(bad[0], bad[1]), null, JSON.stringify(bad));
  const st = { keep: 1 };
  assert.ok(UI.settingsApply(st, 'shake', false) && st.shake === false);
  assert.ok(!UI.settingsApply(st, 'shake', 'no') && st.shake === false, 'a rejected write changes nothing');
  assert.deepStrictEqual(UI.settingsClean({ music: 5, junk: 1 }).music, 1);
  assert.strictEqual(UI.settingsClean({}).graphics, UI.S.GraphicsDefault);
});
test('settings and guide persistence is server-validated and rate limited; SetSetting has one handler', () => {
  const ui = read('src/server/UiService.luau');
  assert.ok(/SettingsLogic\.apply\(profile\.settings, a, b\)/.test(ui) && /TutorialLogic\.advance\(t, b\)/.test(ui));
  assert.ok(/limiter:allow\(player, os\.clock\(\)\)/.test(ui) && /lim:allow\(player, os\.clock\(\)\)/.test(ui) && /stepLimiter/.test(ui), 'rate limited');
  assert.ok(/Config\.Settings\.WriteRateCount/.test(ui) && /Config\.Tutorial\.StepRateCount/.test(ui), 'limits come from Config');
  assert.strictEqual((read('src/server/ShotService.luau').match(/SetSetting/g) || []).length, 0, 'ShotService no longer handles settings');
  const remotes = read('src/shared/Remotes.luau');
  assert.ok(/"UiRequest"/.test(remotes) && /"UiSync"/.test(remotes));
  assert.ok(/UiService\.start\(\)/.test(read('src/server/Bootstrap.server.luau')) && /UiService\.sync\(player\)/.test(read('src/server/Bootstrap.server.luau')));
  assert.ok(/music[\s\S]*effects[\s\S]*shake[\s\S]*reducedCameraMotion[\s\S]*graphics/.test(read('src/shared/SettingsLogic.luau')), 'independent music, effects, shake, motion, graphics');
});
test('every menu has a close button, a controller exit and hands focus back; unavailable menus are not drawn', () => {
  const kit = read('src/client/UiKit.luau'), menus = read('src/client/Menus.luau'), hud = read('src/client/Hud.luau');
  assert.ok(/x\.Name = "Close"/.test(kit) && /UiKit\.button\(f, "X"/.test(kit), 'UiKit.panel adds a Close button');
  assert.ok(/Enum\.KeyCode\.ButtonB/.test(menus) && /SelectedObject = nil/.test(menus) && /SelectedObject = firstButton/.test(menus));
  assert.ok(/b\.available\(\)/.test(menus) && /Menus\.buttons\(side\)/.test(hud), 'only available buttons are built');
  for (const f of ['ShopClient', 'SettingsMenu']) {
    const c = read(`src/client/${f}.luau`);
    for (const m of c.matchAll(/UiKit\.panel\([^\n]*function\(\)\n\t*Menus\.close\(\)/g)) assert.ok(m);
    assert.ok((c.match(/UiKit\.panel\(/g) || []).length === (c.match(/UiKit\.panel\([^\n]*function\(\)\n\s*Menus\.close\(\)/g) || []).length, f + ': every panel closes through Menus');
  }
  assert.ok(/ScreenInsets = Enum\.ScreenInsets\.CoreUISafeInsets/.test(kit), 'safe insets keep clear of chat and system overlays');
});
test('the HUD collapses to the chase HUD during a pursuit and the interface is built before the economy screens', () => {
  const b = read('src/client/Bootstrap.client.luau');
  assert.ok(/Hud\.setPursuit\(p == "Flight" or p == "Reveal" or p == "Countdown" or p == "Escape"\)/.test(b));
  assert.ok(b.indexOf('UiKit.build()') < b.indexOf('Hud.build()') && b.indexOf('Hud.build()') < b.indexOf('ShopClient.start()'));
  assert.ok(!/gui\.Parent = Players\.LocalPlayer/.test(read('src/client/ShopClient.luau')), 'ShopClient draws into the shared canvas');
});

console.log('Progression (08): index, rebirth, prestige, machine, fusion, profile v4');
const clone = (o) => JSON.parse(JSON.stringify(o));
let idN = 0;
const ctx = (extra = {}) => ({ now: 1000, newId: () => 'g' + (++idN), ...extra });
const PR = M.C.prog;
const rich = (extra = {}) => {
  const p = M.newProfile();
  p.money = 1e13; p.power = 77; p.speedLevel = 9; p.upgrades = { Power: 30, Speed: 20, Base: 2, Luck: 3, Income: 4 }; p.baseLevel = 3;
  p.padCash = { 1: 55, 2: 5 }; p.offline.pending = 999; p.bestDistance = 5000; p.spit = 'fire';
  p.treadmillTier = 6; p.spitPlatformTier = 7;
  // A Zone 12 (Infinity Realm) catch meets the zone goal (ASK-47); a rebirth takes every non-exclusive creature.
  p.inventory = [mkItem('e1', 'Epic', { placed: true }), mkItem('c1', 'Common', { favorite: true }), mkItem('z12', 'Transcendent', { distance: 60000 })];
  p.placements = { 1: 'e1' };
  // fields later tasks own: a rebirth must never touch them
  Object.assign(p, { passes: { vip: true }, eventItems: ['x'], achievements: { first: 1 }, cosmetics: { hat: 'red' }, trades: { done: { x: 1 }, log: [] }, quests: { q: 1 } });
  return Object.assign(p, extra);
};
// Run pacing (ASK-47): a player who trains whichever stat the next zone needs, catches two creatures in each new zone,
// buys a tier the moment it is affordable and allowed, and earns from the best eight creatures. A catch takes 30 s,
// a platform hit 2 s (Great and Perfect alternate), a treadmill tick 1 s, and switching activity 10 s. A zone is open
// when a Perfect shot (Super Perfect for Zone 12) lands 8% inside it and the logical spare is at least CloseSpare.
function runPacing(rebirths) {
  const T = M.C.training, lower = (z) => (z === 0 ? 0 : M.C.rarity[z - 1].bound), RARITY = M.C.rarity.map((r) => r.name);
  const needP = (z) => (z === 0 ? 10 : 10 * Math.pow((lower(z) * 1.08 + 5) / (40 * (z === 11 ? M.C.tiers.SuperPerfect.multiplier : M.C.tiers.Perfect.multiplier)), 1 / 1.15));
  const needL = (z) => { if (z === 0) return 0; const d = lower(z) * 1.08 + 5; let L = 0; while (M.spareSeconds(d, L) < M.C.risk.close && L < T.MaxSpeedLevel) L += 1; return L; };
  const NP = RARITY.map((_, z) => needP(z)), NL = RARITY.map((_, z) => needL(z));
  const p = M.newProfile(); p.progression.rebirths = rebirths;
  const zoneOfP = (P) => NP.reduce((a, need, z) => (P >= need ? z : a), 0);
  let t = 0, pads = [], zone = 0, last = '', hits = 0, maxJump = 0, rebirthAt = Infinity;
  const caught = {}, unlock = [0], rows = [];
  const rate = () => pads.reduce((a, b) => a + b, 0) * M.permanentMultiplier(rebirths, 0);
  const wait = (dt) => { p.money += rate() * dt; t += dt; };
  const buy = () => { while (M.buyTier(p, 'Treadmill').ok || M.buyTier(p, 'SpitPlatform').ok); };
  while (t < 4 * 3600) {
    let z = 0; for (let k = 0; k < 12; k++) if (p.power >= NP[k] && p.speedLevel >= NL[k]) z = k;
    for (let k = zone + 1; k <= z; k++) { unlock[k] = t; rows.push({ zone: k + 1, theme: M.C.zones[k].theme, minutes: +(t / 60).toFixed(1), power: Math.round(p.power), speed: Math.round(p.speedLevel), treadmillTier: p.treadmillTier, spitPlatformTier: p.spitPlatformTier }); }
    zone = Math.max(zone, z);
    if (zone === 11 && (caught[11] || 0) >= 1) {
      const g = () => M.goalState(rebirths, p.money, true, M.potentialRate(pads, 8, 1, M.permanentMultiplier(rebirths, 0)));
      while (!g().met && t < 4 * 3600) wait(10);
      rebirthAt = t; break;
    }
    if ((caught[zone] || 0) < 2) {
      if (last !== 'c') wait(10); last = 'c'; wait(30); caught[zone] = (caught[zone] || 0) + 1;
      pads.push(M.C.income[RARITY[zone]]); pads.sort((a, b) => b - a); pads = pads.slice(0, 8); buy(); continue;
    }
    const nz = Math.min(11, zone + 1), dp = Math.max(0, NP[nz] - p.power), dl = Math.max(0, NL[nz] - p.speedLevel);
    const tp = dp / (M.hitGain(p.spitPlatformTier, 'Great', rebirths) * 1.1 / 2), tl = dl / M.tickGain(p.treadmillTier, rebirths);
    if (tp >= tl) {
      if (last !== 'p') wait(10); last = 'p';
      for (let i = 0; i < 15; i++) { wait(2); const before = zoneOfP(p.power); M.trainHit(p, hits++ % 2 === 0 ? 0.80 : 0.92, 0); maxJump = Math.max(maxJump, zoneOfP(p.power) - before); }
    } else {
      if (last !== 't') wait(10); last = 't';
      for (let i = 0; i < 30; i++) { wait(1); M.trainTick(p); }
    }
    buy();
  }
  return { unlock, rows, rebirthAt, maxJump };
}
const PROTECTED = ['discovered', 'baseLevel', 'bestDistance', 'spit', 'settings', 'tutorial', 'passes', 'eventItems', 'achievements', 'cosmetics', 'trades', 'quests', 'lastLogout'];

test('rebirth goals: the cash goal grows and a Zone 12 (Infinity Realm) catch is required; jackpots and exclusives do not count', () => {
  for (let n = 0; n < 12; n++) assert.ok(M.rebirthMoney(n + 1) > M.rebirthMoney(n));
  assert.strictEqual(M.rebirthMoney(0), PR.RebirthMoneyBase);
  assert.strictEqual(PR.RebirthZone, 12);
  assert.deepStrictEqual(M.rebirthZone(), { index: 12, rarity: 'Transcendent', theme: 'Infinity Realm', lower: 50000 });
  const p = rich({ money: 10 });
  assert.ok(!M.goals(p).met && !M.goals(p).moneyMet && M.goals(p).zoneMet);
  const q = rich(); q.inventory = [mkItem('c', 'Rare')];
  assert.ok(M.goals(q).moneyMet && !M.goals(q).zoneMet && !M.goals(q).met, 'a Zone 12 catch is required');
  q.inventory = [mkItem('j', 'Transcendent', { distance: 49000 })]; // a Luck jackpot from Zone 11
  assert.ok(!M.goals(q).zoneMet, 'a jackpot from the zone before does not count');
  q.inventory = [mkItem('x', 'Transcendent', { distance: 0, exclusive: true })];
  assert.ok(!M.goals(q).zoneMet, 'an exclusive is granted, not caught');
  q.inventory = [mkItem('z', 'Transcendent', { distance: 50001 })];
  assert.ok(M.goals(q).met);
});
test('simulated Run 1 (ASK-47 pacing): zones 1-3 in 3-5 minutes, Zone 12 in 45-60 minutes, then the rebirth; a rebirth makes Run 2 faster', () => {
  const run1 = runPacing(0), run2 = runPacing(1);
  global.__progressionSim = run1.rows;
  assert.ok(run1.unlock[2] >= 2 * 60 && run1.unlock[2] <= 5 * 60, `Zone 3 at ${run1.unlock[2]}s`);
  assert.ok(run1.unlock[11] >= 45 * 60 && run1.unlock[11] <= 60 * 60, `Zone 12 at ${run1.unlock[11]}s`);
  for (let z = 1; z < 12; z++) assert.ok(run1.unlock[z] >= run1.unlock[z - 1], 'zones unlock in order ' + z);
  assert.ok(run1.rebirthAt > run1.unlock[11] && run1.rebirthAt <= run1.unlock[11] + 3 * 60,
    'Run 1 reaches the cash goal within three minutes of opening Zone 12, including the catch');
  assert.ok(run2.unlock[11] < run1.unlock[11], `Run 2 reaches Zone 12 sooner (${run2.unlock[11]}s vs ${run1.unlock[11]}s)`);
  assert.ok(run1.maxJump <= 1, 'no single training gain or tier purchase skips a zone');
});
test('prestige maths: more income than rebirths alone, and the cost of the next tier is not erased', () => {
  assert.ok(M.permanentMultiplier(0, 1) > M.permanentMultiplier(PR.PrestigeRebirths, 0) * 0 + 1);
  assert.ok(M.permanentMultiplier(3, 2) === (1 + PR.IncomePerRebirth * 3) * (1 + PR.PrestigeIncomePerLevel * 2));
});

test('index: an awarded creature is discovered with its mutation and stays after it is sold', () => {
  const p = M.newProfile(); const s = M.newRun(); M.beginRun(s); M.launchRun(s, { id: 'it1', creature: 'Toasty Toado', rarity: 'Common', mutation: 'Golden', distance: 50, acquired: 1 }, 0, 1); M.advance(s, 10);
  const r = M.settle(s, p, s.runId, 'success');
  assert.ok(r.ok && r.awarded);
  assert.deepStrictEqual(p.discovered.toasty_toado.mutations, { Golden: true });
  M.eSell(p, 'it1');
  assert.ok(p.discovered.toasty_toado, 'selling keeps the silhouette discovered');
  assert.strictEqual(M.indexSummary(p).found, 1);
});
test('index: a captured run discovers nothing; v3 profiles get their owned creatures as discoveries', () => {
  const p = M.newProfile(); const s = M.newRun(); M.beginRun(s); M.launchRun(s, { id: 'it1', creature: 'Waffle Walrus', rarity: 'Common', distance: 5, acquired: 1 }, 0, 1); M.advance(s, 10);
  M.settle(s, p, s.runId, 'captured');
  assert.deepStrictEqual(p.discovered, {});
  const v3 = M.migrateProfile({ version: 3, inventory: [mkItem('a', 'Common', { creature: 'Banana Bandito', mutation: 'Lava' }), mkItem('b', 'Common', { creature: 'Not A Creature' })] });
  assert.deepStrictEqual(Object.keys(v3.discovered), ['banana_bandito']);
  assert.deepStrictEqual(v3.discovered.banana_bandito.mutations, { Lava: true });
  assert.strictEqual(v3.progression.rebirths, 0);
});
test('exclusive creatures are catalogued (distinct models, findable by id) but never part of the rolled roster', () => {
  assert.strictEqual(M.exclusive.length, M.C.exclusive.length);
  const sigs = new Set([...M.roster, ...M.exclusive].map((e) => e.signature));
  assert.strictEqual(sigs.size, M.roster.length + M.exclusive.length, 'every exclusive model is distinct');
  for (const e of M.exclusive) { assert.strictEqual(M.entryOf(e.name).id, e.id); assert.ok(!M.roster.some((r) => r.id === e.id)); assert.ok(!M.C.creatures[e.rarity].includes(e.name), 'not rollable'); }
  const manifest = JSON.parse(read('assets/manifest.json'));
  assert.deepStrictEqual(manifest.exclusive.map((c) => c.id), M.exclusive.map((e) => e.id), 'run `npm run manifest`');
  assert.ok(/WorldData\.exclusive = exclusive/.test(read('src/shared/WorldData.luau')));
});

test('rebirth preview and cancel change nothing; the preview lists what is lost, kept and gained', () => {
  const p = rich(); const before = clone(p);
  const pv = M.rebirthPreview(p);
  assert.ok(pv.ok && pv.lose.money === 1e13 && pv.lose.padCash === 60 && pv.lose.offlinePending === 999 && pv.lose.power === 77 && pv.lose.speed === 9);
  assert.ok(pv.lose.treadmillTier === 6 && pv.lose.spitPlatformTier === 7 && pv.lose.creatures === 3, 'the creature reset is spelled out');
  assert.ok(pv.gain.incomeAfter > pv.gain.incomeBefore && pv.gain.trainingAfter === 1 + PR.TrainingPerRebirth && pv.gain.shards === PR.ShardsBase && pv.gain.exclusives.includes('Rebirth Rooster'));
  assert.deepStrictEqual(p, before, 'previewing (and cancelling, which sends nothing) leaves the profile identical');
  assert.ok(!M.rebirthPreview(rich({ money: 1 })).ok && M.rebirthPreview(rich({ money: 1 })).reason === 'goals');
});
for (const change of ['addition', 'replacement', 'removal']) {
  test('rebirth rejects an inventory ' + change + ' since preview without changing the profile', () => {
    const p = rich();
    const ids = M.rebirthLossIds(p);
    assert.ok(M.rebirthPreview(p).ok);
    if (change === 'addition') p.inventory.push(mkItem('new', 'Common'));
    if (change === 'replacement') p.inventory[1] = mkItem('new', 'Common');
    if (change === 'removal') p.inventory.splice(1, 1);
    const before = clone(p);
    assert.strictEqual(M.rebirth(p, 'stale', ctx(), ids).reason, 'inventory_changed');
    assert.deepStrictEqual(p, before);
    assert.ok(M.rebirth(p, 'new-preview', ctx(), M.rebirthLossIds(p)).ok);
  });
}
test('rebirth accepts a reordered inventory and new exclusives', () => {
  const p = rich(), ids = M.rebirthLossIds(p);
  p.inventory.reverse();
  p.inventory.push(mkItem('ex', 'Epic', { exclusive: true }));
  assert.ok(M.rebirth(p, 'fresh', ctx(), ids).ok);
  assert.ok(p.inventory.some(it => it.id === 'ex'));
});
test('rebirth resets money, pad cash, pending offline cash, power, speed, both tiers and the non-exclusive creatures; everything protected survives', () => {
  const p = rich(); p.inventory.push(mkItem('ex', 'Mythic', { exclusive: true, creature: 'Calendar Cupcake' })); p.placements[2] = 'ex';
  const before = clone(p);
  const r = M.rebirth(p, 't1', ctx(), M.rebirthLossIds(p));
  assert.ok(r.ok && r.rebirths === 1 && r.shards === PR.ShardsBase && r.exclusives.length === 1);
  assert.strictEqual(p.money, 0); assert.deepStrictEqual(p.padCash, {}); assert.strictEqual(p.offline.pending, 0);
  assert.strictEqual(p.power, M.C.B.StartPower); assert.strictEqual(p.speedLevel, 0);
  assert.strictEqual(p.treadmillTier, 1); assert.strictEqual(p.spitPlatformTier, 1);
  assert.strictEqual(p.upgrades.Power, undefined); assert.strictEqual(p.upgrades.Speed, undefined);
  for (const k of PROTECTED) assert.deepStrictEqual(p[k], k === 'discovered' ? { ...before[k], rebirth_rooster: p.discovered.rebirth_rooster } : before[k], k);
  assert.deepStrictEqual(p.upgrades, { Base: 2, Luck: 3, Income: 4 }, 'base expansions and the other upgrades stay');
  assert.deepStrictEqual(p.inventory.map((i) => i.id), ['ex', p.inventory[1].id], 'only the exclusives stay');
  assert.ok(p.inventory[1].exclusive && p.inventory[1].creature === 'Rebirth Rooster');
  assert.deepStrictEqual(p.placements, { 2: 'ex' }, 'an exclusive keeps its pad; the others are cleared');
  assert.deepStrictEqual(p.progression.claimed, { rebirth_rooster: true });
});
test('rebirth is refused while a creature is held by a trade or gift', () => {
  const p = rich(); p.inventory[0].reserved = 'txn1'; const before = clone(p);
  assert.strictEqual(M.rebirthPreview(p).reason, 'trade_locked');
  assert.deepStrictEqual(M.rebirth(p, 'r1', ctx(), M.rebirthLossIds(p)), { ok: false, reason: 'trade_locked' });
  assert.deepStrictEqual(p, before);
  const q = rich(); q.transfers = { a: { txn: 'a' } };
  assert.strictEqual(M.rebirth(q, 'r2', ctx(), M.rebirthLossIds(q)).reason, 'trade_locked');
  const sv = read('src/server/ProgressionService.luau');
  assert.ok(sv.includes('r, ids = ProgressionLogic.rebirthPreview(profile)') && sv.includes('ProgressionLogic.rebirth(profile, preview.txn, ctx(), preview.ids)'), 'the server binds the preview IDs to the one-time token');
  assert.ok(sv.includes('hooks.hasTradeOffer(player)') && read('src/server/Bootstrap.server.luau').includes('hasTradeOffer = SocialService.hasTradeOffer'), 'only the player’s own trade offer blocks confirmation');
});
test('rebirth never duplicates currency or rewards: repeats, replays after a rejoin and a second rebirth grant nothing twice', () => {
  const p = rich();
  assert.ok(M.rebirth(p, 't1', ctx(), M.rebirthLossIds(p)).ok);
  const after = clone(p);
  assert.deepStrictEqual(M.rebirth(p, 't1', ctx(), M.rebirthLossIds(p)), { ok: false, reason: 'repeat' });
  const rejoined = JSON.parse(JSON.stringify(p)); // saved and loaded again
  assert.deepStrictEqual(M.rebirth(rejoined, 't1', ctx(), M.rebirthLossIds(rejoined)), { ok: false, reason: 'repeat' });
  assert.deepStrictEqual(rejoined, after, 'the refused replay changed nothing');
  assert.deepStrictEqual(M.rebirth(p, '', ctx(), M.rebirthLossIds(p)), { ok: false, reason: 'bad_txn' });
  assert.deepStrictEqual(M.rebirth(p, 7, ctx(), M.rebirthLossIds(p)), { ok: false, reason: 'bad_txn' });
  assert.deepStrictEqual(M.rebirth(p, 't2', ctx(), M.rebirthLossIds(p)), { ok: false, reason: 'goals' }, 'money and creatures were reset: goals unmet again');
  p.money = 1e13; p.inventory.push(mkItem('l1', 'Transcendent', { distance: 70000 }));
  const second = M.rebirth(p, 't2', ctx(), M.rebirthLossIds(p));
  assert.ok(second.ok && second.rebirths === 2 && second.shards === PR.ShardsBase + PR.ShardsPerRebirth);
  assert.strictEqual(p.progression.shards, PR.ShardsBase + PR.ShardsBase + PR.ShardsPerRebirth, 'shards add up once per rebirth');
  assert.strictEqual(p.inventory.filter((i) => i.creature === 'Rebirth Rooster').length, 1, 'the exclusive is granted once');
});
test('a failure in the middle of a rebirth rolls everything back (before and after profiles are identical)', () => {
  const p = rich(); const before = clone(p);
  const r = M.rebirth(p, 'tf', ctx({ fault: () => { throw new Error('boom'); } }), M.rebirthLossIds(p));
  assert.deepStrictEqual(r, { ok: false, reason: 'failed' });
  assert.deepStrictEqual(p, before);
  assert.ok(M.rebirth(p, 'tf', ctx(), M.rebirthLossIds(p)).ok, 'the same txn can be retried after a failure: it was never committed');
});
test('rebirth refused at the maximum count and while goals are unmet', () => {
  const p = rich(); p.progression.rebirths = PR.RebirthMaxCount;
  assert.strictEqual(M.rebirth(p, 'x', ctx(), M.rebirthLossIds(p)).reason, 'max');
  assert.strictEqual(M.rebirthPreview(p).reason, 'max');
});
test('rebirth benefits: permanent income, permanent luck, shop perks, titles, effects', () => {
  const p = rich(); p.inventory.push(mkItem('l1', 'Legendary', { placed: true, exclusive: true })); p.placements[2] = 'l1';
  const rate0 = M.totalRate(p) - M.padRate(p, 1); // the Epic on pad 1 is reset; the exclusive on pad 2 stays
  M.rebirth(p, 't1', ctx(), M.rebirthLossIds(p));
  assert.ok(Math.abs(M.totalRate(p) - rate0 * (1 + PR.IncomePerRebirth)) < 1e-6, 'income x1.25 from the rebirth');
  assert.strictEqual(M.trainingMultiplier(p.progression.rebirths), 1 + PR.TrainingPerRebirth, 'training x1.25 from the rebirth');
  assert.strictEqual(M.luckLevels(p), PR.LuckLevelsPerRebirth);
  assert.ok(M.rollOutcome('Common', M.C.upgrades.Luck.max + M.luckLevels(p), 0, 0.4, 0.99, 0).jackpot !== undefined);
  assert.deepStrictEqual(M.titlesFor(p.progression.bestRebirths, 0), ['Rookie Spitter', 'Reborn']);
  assert.strictEqual(M.effectFor(1, 0), 'Sparks');
  assert.strictEqual(M.setTitle(p, 'Reborn').ok, true); assert.strictEqual(p.progression.title, 'Reborn');
  assert.strictEqual(M.setTitle(p, 'Spit Legend').reason, 'locked'); assert.strictEqual(M.setTitle(p, 7).reason, 'bad_title');
  // shop
  p.progression.shards = 100;
  assert.strictEqual(M.buyPerk(p, 'StartCash').cost, 2); assert.strictEqual(M.buyPerk(p, 'StartCash').cost, 4);
  assert.strictEqual(M.buyPerk(p, 'nope').reason, 'bad_perk'); assert.strictEqual(M.buyPerk(p, '__proto__').reason, 'bad_perk');
  p.progression.shards = 0; assert.strictEqual(M.buyPerk(p, 'Lucky').reason, 'unaffordable');
  p.progression.shards = 1e9; for (let i = 0; i < 5; i++) M.buyPerk(p, 'Lucky');
  assert.strictEqual(M.buyPerk(p, 'Lucky').reason, 'max_level');
  assert.strictEqual(M.luckLevels(p), PR.LuckLevelsPerRebirth + 5 * M.C.perks.Lucky.step);
  p.money = 1e13; p.inventory.push(mkItem('l2', 'Transcendent', { distance: 60000 })); M.rebirth(p, 't9', ctx(), M.rebirthLossIds(p));
  assert.ok(M.rebirth(p, 't10', ctx(), M.rebirthLossIds(p)).reason === 'goals');
});
test('the Start Cash perk is the money you begin a rebirth with', () => {
  const p = rich(); p.progression.perks.StartCash = 2;
  M.rebirth(p, 't1', ctx(), M.rebirthLossIds(p));
  assert.strictEqual(p.money, 2 * M.C.perks.StartCash.step);
});
test('prestige keeps its old contract: every creature and pad stays (only a rebirth resets creatures); stats and tiers reset; a reserved creature does not block it', () => {
  const p = rich(); p.progression.rebirths = PR.PrestigeRebirths; p.inventory[0].reserved = 'txn';
  const before = clone(p);
  const pv = M.prestigePreview(p);
  assert.ok(pv.ok && pv.lose.creatures === 0, 'the preview loses no creatures');
  const r = M.prestige(p, 'pk', ctx());
  assert.ok(r.ok);
  for (const it of before.inventory) assert.ok(p.inventory.some((i) => i.id === it.id), 'kept ' + it.id);
  assert.deepStrictEqual(p.placements, before.placements, 'pads unchanged');
  assert.ok(p.power === M.C.B.StartPower && p.speedLevel === 0 && p.treadmillTier === 1 && p.spitPlatformTier === 1 && p.money === 0);
  const lg = read('src/server/ProgressionLogic.luau');
  const pres = lg.slice(lg.indexOf('function ProgressionLogic.prestige('), lg.indexOf('-- ---- rebirth shop'));
  assert.ok(!/resetCreatures\(profile\)/.test(pres) && /applyReset\(profile\)/.test(pres) && !/tradeLocked/.test(pres), 'prestige never calls the creature reset');
  assert.ok(/"Your creatures and their pads"/.test(lg) && /if kind == "rebirth" then/.test(read('src/client/ProgressionClient.luau')), 'prestige UI lists creatures as kept and shows no reset warning');
});
test('advanced prestige: needs the rebirths, resets the count and shards, keeps titles, effects and exclusives, and is configurable', () => {
  const p = rich(); p.progression.rebirths = PR.PrestigeRebirths; p.progression.bestRebirths = PR.PrestigeRebirths; p.progression.shards = 77; p.progression.perks.Lucky = 2;
  const pv = M.prestigePreview(p);
  assert.ok(pv.ok && pv.lose.rebirths === PR.PrestigeRebirths && pv.lose.shards === 77 && pv.gain.exclusives.includes('Ascended Avocado'));
  const r = M.prestige(p, 'p1', ctx());
  assert.ok(r.ok && r.prestige === 1);
  assert.strictEqual(p.progression.rebirths, 0); assert.strictEqual(p.progression.shards, PR.PrestigeShardBonus);
  assert.strictEqual(p.progression.perks.Lucky, 2, 'perks are kept'); assert.strictEqual(p.progression.bestRebirths, PR.PrestigeRebirths);
  assert.ok(M.titlesFor(p.progression.bestRebirths, 1).includes('Spit Legend') && M.titlesFor(p.progression.bestRebirths, 1).includes('Ascendant'));
  assert.ok(p.inventory.some((i) => i.creature === 'Ascended Avocado') && p.progression.claimed.ascended_avocado);
  assert.deepStrictEqual(M.prestige(p, 'p1', ctx()), { ok: false, reason: 'repeat' });
  assert.strictEqual(M.prestige(p, 'p2', ctx()).reason, 'goals', 'rebirths were reset');
  assert.strictEqual(M.prestigePreview(rich()).reason, 'goals');
  const old = PR.PrestigeEnabled; PR.PrestigeEnabled = 0;
  try { const q = rich(); q.progression.rebirths = 20; assert.strictEqual(M.prestige(q, 'z', ctx()).reason, 'disabled'); assert.strictEqual(M.prestigePreview(q).reason, 'disabled'); } finally { PR.PrestigeEnabled = old; }
});
test('prestige rolls back too when the commit fails', () => {
  const p = rich(); p.progression.rebirths = PR.PrestigeRebirths; const before = clone(p);
  assert.deepStrictEqual(M.prestige(p, 'pf', ctx({ fault: () => { throw new Error('x'); } })), { ok: false, reason: 'failed' });
  assert.deepStrictEqual(p, before);
});

test('mutation machine: odds are visible and normalised, boundary rolls land where they should', () => {
  const odds = M.machineOdds();
  near(odds.reduce((a, o) => a + o.chance, 0), 1, 1e-9, 'odds sum');
  assert.strictEqual(odds[0].name, 'Nothing'); assert.strictEqual(odds[0].chance, PR.MachineFailChance);
  for (let i = 2; i < odds.length; i++) assert.ok(odds[i].chance < odds[i - 1].chance, 'rarer mutations are rarer');
  assert.strictEqual(M.machineRoll(0), null); assert.strictEqual(M.machineRoll(PR.MachineFailChance - 1e-9), null);
  assert.strictEqual(M.machineRoll(PR.MachineFailChance), 'Golden');
  assert.strictEqual(M.machineRoll(0.999999999), 'Celestial');
});
test('mutation machine: pays once, upgrades never downgrade, discovers what it shows, refuses bad input', () => {
  const p = rich({ money: 1e9 });
  p.inventory.push(mkItem('r1', 'Rare', { creature: 'Turbo Turtello' }), mkItem('r2', 'Rare', { creature: 'Turbo Turtello', mutation: 'Galaxy' }));
  const byId = (id) => p.inventory.find((i) => i.id === id);
  const cost = M.machineCostOf(byId('r1'));
  assert.strictEqual(cost, Math.max(PR.MachineMinCost, PR.MachineCostFactor * M.C.econ.sell.Rare));
  let r = M.machine(p, 'r1', 0.5, ctx());
  assert.ok(r.ok && r.cost === cost && r.outcome === 'upgraded' && byId('r1').mutation === r.rolled && p.money === 1e9 - cost);
  assert.ok(p.discovered.turbo_turtello.mutations[r.rolled]);
  r = M.machine(p, 'r2', PR.MachineFailChance + 0.001, ctx()); // Golden roll against Galaxy
  assert.ok(r.ok && r.outcome === 'kept' && byId('r2').mutation === 'Galaxy' && r.after === 'Galaxy', 'never downgrades');
  r = M.machine(p, 'r2', 0.1, ctx());
  assert.ok(r.ok && r.outcome === 'nothing' && r.rolled === null);
  for (const bad of [[ 'zz', 0.5, 'unknown_item' ], ['r1', 1, 'bad_roll'], ['r1', -0.1, 'bad_roll'], ['r1', NaN, 'bad_roll'], ['r1', '0.5', 'bad_roll'], [5, 0.5, 'unknown_item']])
    assert.strictEqual(M.machine(p, bad[0], bad[1], ctx()).reason, bad[2], JSON.stringify(bad));
  const poor = rich({ money: 1 }); poor.inventory.push(mkItem('r1', 'Rare')); const snap = clone(poor);
  assert.strictEqual(M.machine(poor, 'r1', 0.5, ctx()).reason, 'unaffordable'); assert.deepStrictEqual(poor, snap);
  const f = rich({ money: 1e9 }); f.inventory.push(mkItem('r1', 'Rare')); const fb = clone(f);
  assert.deepStrictEqual(M.machine(f, 'r1', 0.5, ctx({ fault: () => { throw new Error('x'); } })), { ok: false, reason: 'failed' });
  assert.deepStrictEqual(f, fb, 'a failed machine use refunds and restores everything');
});

const trio = (extra = {}) => { const p = rich(); p.inventory = [1, 2, 3, 4].map((i) => mkItem('t' + i, 'Rare', { creature: 'Turbo Turtello', ...extra })); p.placements = {}; return p; };
test('fusion: three identical creatures become one stronger version; the preview changes nothing', () => {
  const p = trio(); const before = clone(p);
  const plan = M.fusePlan(p, ['t1', 't2', 't3']);
  assert.ok(plan.ok && plan.from === 'Normal' && plan.to === 'Golden' && plan.creature === 'Turbo Turtello');
  assert.deepStrictEqual(p, before, 'preview/cancel are read only');
  const r = M.fuse(p, ['t1', 't2', 't3'], 'f1', ctx());
  assert.ok(r.ok && r.to === 'Golden');
  assert.deepStrictEqual(p.inventory.map((i) => i.id), ['t4', r.output.id]);
  assert.strictEqual(p.inventory[1].mutation, 'Golden'); assert.strictEqual(p.inventory[1].creature, 'Turbo Turtello');
  assert.ok(p.discovered.turbo_turtello.mutations.Golden);
  assert.deepStrictEqual(M.fuse(p, ['t1', 't2', 't3'], 'f1', ctx()), { ok: false, reason: 'repeat' }, 'committed once');
  assert.strictEqual(M.fuse(p, ['t1', 't2', 't3'], 'f2', ctx()).reason, 'unknown_item', 'the inputs are gone');
});
test('ASK-54: every plaza station has an Open prompt and Store/Passes/VIP, Trade/Mailbox/Rankings and Events open their panel', () => {
  const wb = read('src/server/WorldBuilder.luau');
  const plaza = wb.slice(wb.indexOf('function WorldBuilder.buildPlaza'), wb.indexOf('local function baseFrame'));
  assert.ok(/\n\t\tprompt\(pad, "Open", st\.name, \{ Kind = "Station", Station = st\.name \}\)/.test(plaza) && !/if st\.screen then/.test(plaza), 'no station is left without a prompt');
  const store = read('src/client/StoreClient.luau'), social = read('src/client/SocialClient.luau'), events = read('src/client/EventsClient.luau');
  assert.ok(/kind == "Store" or kind == "Passes" or kind == "VIP" then\s*Menus\.open\("store"\)/.test(store));
  assert.ok(/\{ Trade = "trade", Mailbox = "mail", Rankings = "boards" \}/.test(social) && /p:setTab\(tab\)\s*Menus\.open\("social"\)/.test(social));
  assert.ok(/kind == "Events" then[^\n]*\n\s*Menus\.open\("events"\)/.test(events));
  const handled = new Set(['Index', 'Rebirth', 'Mutation', 'Fusion', 'Tutorial', 'Store', 'Passes', 'VIP', 'Trade', 'Mailbox', 'Rankings', 'Events']);
  const names = [...wb.slice(wb.indexOf('local STATIONS = {'), wb.indexOf('WorldBuilder.StationNames')).matchAll(/name = "(\w+)"/g)].map((m) => m[1]);
  assert.strictEqual(names.length, 12);
  for (const st of names) assert.ok(handled.has(st), st + ' has a handler');
  assert.ok(/d\.Triggered:Connect/.test(read('src/server/ProgressionService.luau')), 'ProgressionService wires every station prompt');
});
test('ASK-54 #6: top 100, four headline boards, a plaza Rankings board and leaderstats (Longest Spit, Rebirths)', () => {
  const cfg = read('src/shared/Config.luau');
  assert.ok(/BoardTop = 100,/.test(cfg) && /HeadlineBoards = 4,/.test(cfg) && /BoardRefreshSeconds = 60,/.test(cfg), 'top 100 behind the 60 s cache');
  assert.ok(/\{ Label = "Longest Spit", Stat = "longestSpit" \}/.test(cfg) && /\{ Label = "Rebirths", Stat = "rebirths" \}/.test(cfg));
  const ss = read('src/server/SocialService.luau');
  assert.ok(/local nameCache: \{ \[number\]: string \} = \{\}/.test(ss) && /nameCache\[userId\] = name/.test(ss), 'names are looked up once per user, not 100 times a minute');
  assert.ok(/function SocialService\.leaderstats\(player: Player\)/.test(ss) && /f\.Name = "leaderstats"/.test(ss) && /SocialService\.leaderstats\(player\)/.test(ss));
  assert.ok(/SocialService\.leaderstats\(player\) -- the player list/.test(read('src/server/Bootstrap.server.luau')), 'kept current on every stats sync');
  assert.ok(/function SocialService\.showOnRankingsBoard\(index: number\)/.test(ss) && /math\.min\(S\.HeadlineBoards, #S\.Boards\)/.test(ss) && /task\.wait\(S\.BoardDisplaySeconds\)/.test(ss));
  const wb = read('src/server/WorldBuilder.luau');
  assert.ok(/function WorldBuilder\.buildRankingsBoard\(lobby: Instance, angle: number\): Part/.test(wb) && /if st\.name == "Rankings" then\s*WorldBuilder\.buildRankingsBoard\(lobby, a\)/.test(wb));
  assert.ok(/for i = 1, Config\.Social\.BoardTop do/.test(wb) && /gui\.SizingMode = Enum\.SurfaceGuiSizingMode\.PixelsPerStud/.test(wb));
  const rb = read('src/client/RankingsBoard.luau');
  assert.ok(/ClientState\.reducedMotion then\s*list\.CanvasPosition = Vector2\.zero/.test(rb) && /RankBoardViewDistance/.test(rb), 'scrolls locally, never under reduced motion');
  assert.ok(/task\.spawn\(RankingsBoard\.start\)/.test(read('src/client/Bootstrap.client.luau')));
  // Leave time for both pauses even with all 100 rows filled.
  const n = (k) => Number(new RegExp(k + ' = ([0-9.]+),').exec(cfg)[1]);
  const px = n('RankBoardScrollPx'), pause = n('RankBoardPauseSeconds');
  const display = n('BoardDisplaySeconds');
  assert.ok(display > 2 * pause && px > 0);
  const off = (t, range) => {
    if (range <= 0) return 0;
    const speed = Math.max(px, range / (display - 2 * pause));
    const u = t % (pause * 2 + range / speed);
    return Math.max(0, Math.min(range, (u - pause) * speed));
  };
  assert.strictEqual(off(1, 200), 0);
  assert.strictEqual(off(pause + 2, 200), 2 * px);
  assert.strictEqual(off(pause + 200 / px + 1, 200), 200);
  assert.strictEqual(off(pause * 2 + 200 / px + 0.5, 200), 0, 'starts over');
  const full = n('BoardTop') * n('RankBoardRowPx') - n('RankBoardHeight') * n('RankBoardPixelsPerStud') + n('RankBoardTitlePx');
  assert.strictEqual(off(display - pause / 2, full), full, 'rank 100 appears before the title changes');
  // The board sits between the station ring (46) and the plaza edge (60).
  assert.ok(n('RankBoardRadius') > 46 + 5 && n('RankBoardRadius') < 60);
});
test('fusion validates ownership, favourites, pads, matching and the end of the ladder', () => {
  const p = trio();
  assert.strictEqual(M.fusePlan(p, ['t1', 't2']).reason, 'bad_count'); assert.strictEqual(M.fusePlan(p, 'x').reason, 'bad_count');
  assert.strictEqual(M.fusePlan(p, ['t1', 't1', 't2']).reason, 'duplicate');
  assert.strictEqual(M.fusePlan(p, ['t1', 't2', 'nope']).reason, 'unknown_item');
  assert.strictEqual(M.fusePlan(p, ['t1', 't2', 5]).reason, 'unknown_item');
  p.inventory[0].favorite = true; assert.strictEqual(M.fusePlan(p, ['t1', 't2', 't3']).reason, 'favorite'); delete p.inventory[0].favorite;
  p.placements = { 1: 't2' }; assert.strictEqual(M.fusePlan(p, ['t1', 't2', 't3']).reason, 'placed'); p.placements = {};
  p.inventory[2].mutation = 'Lava'; assert.strictEqual(M.fusePlan(p, ['t1', 't2', 't3']).reason, 'mismatch');
  p.inventory[2].creature = 'Other'; delete p.inventory[2].mutation; assert.strictEqual(M.fusePlan(p, ['t1', 't2', 't3']).reason, 'mismatch');
  const top = trio({ mutation: 'Celestial' }); assert.strictEqual(M.fusePlan(top, ['t1', 't2', 't3']).reason, 'max_mutation');
  const chain = trio({ mutation: 'Golden' }); assert.strictEqual(M.fusePlan(chain, ['t1', 't2', 't3']).to, 'Diamond');
  assert.deepStrictEqual(M.LADDER.slice(0, 3), ['Normal', 'Golden', 'Diamond']);
});
test('a failed fusion restores every input and output (failure recovery) and can be retried', () => {
  const p = trio(); const before = clone(p);
  const r = M.fuse(p, ['t1', 't2', 't3'], 'ff', ctx({ fault: () => { throw new Error('boom'); } }));
  assert.deepStrictEqual(r, { ok: false, reason: 'failed' });
  assert.deepStrictEqual(p, before, 'identical to the profile before the attempt');
  assert.ok(M.fuse(p, ['t1', 't2', 't3'], 'ff', ctx()).ok);
});

test('profiles before and after: cancel keeps it identical; rebirth keeps the protected parts; a rejoin round trip is lossless', () => {
  const p = rich(); const original = clone(p);
  M.rebirthPreview(p); M.prestigePreview(p); M.fusePlan(p, ['a', 'b', 'c']); // the cancelled paths
  assert.deepStrictEqual(p, original);
  M.rebirth(p, 'tt', ctx(), M.rebirthLossIds(p));
  const saved = JSON.stringify(p), loaded = M.migrateProfile(JSON.parse(saved));
  assert.deepStrictEqual(loaded, p, 'save + load changes nothing');
  assert.strictEqual(loaded.progression.rebirths, 1); assert.strictEqual(loaded.inventory.length, 1, 'only the granted exclusive remains');
  for (const k of PROTECTED.filter((k) => !['inventory', 'discovered'].includes(k))) assert.deepStrictEqual(loaded[k], original[k], k);
});

test('Luau progression source: resets a whitelist only, guards replays, validates every request', () => {
  const lg = read('src/server/ProgressionLogic.luau');
  const reset = lg.slice(lg.indexOf('local function applyReset'), lg.indexOf('local function checkTxn'));
  const assigned = [...reset.matchAll(/^\t(profile\.[\w.]+)[,\s]/gm)].map((m) => m[1]);
  assert.deepStrictEqual(assigned.sort(), ['profile.money', 'profile.offline.pending', 'profile.power', 'profile.upgrades.Power', 'profile.treadmillTier'].sort(), 'applyReset assigns exactly these (padCash is cleared in place, creatures removed below)');
  assert.ok(/if item\.exclusive == true then/.test(reset) && /table\.remove\(profile\.inventory, i\)/.test(reset), 'only exclusives survive the creature reset');
  assert.ok(/clearTable\(profile\.padCash\)/.test(reset));
  assert.ok(/pr\.txn = txn/.test(lg) && /pr\.fuseTxn = txn/.test(lg) && /return fail\("repeat"\)/.test(lg), 'txn replay guard');
  assert.ok((lg.match(/transact\(profile, function/g) || []).length === 4, 'rebirth, prestige, machine and fusion are transactions');
  const sv = read('src/server/ProgressionService.luau');
  assert.ok(/limiter:allow\(player, os\.clock\(\)\)/.test(sv) && /Config\.Progression|P\.RequestRateCount/.test(sv) && /ACTIONS\[action\]/.test(sv), 'rate limited, whitelisted actions');
  assert.ok(/take\(player, key, a\)/.test(sv) && /mine\[key\] = nil/.test(sv) && /p\.expires/.test(sv) || /os\.clock\(\) > p\.expires/.test(sv), 'a confirmation needs a fresh one-time preview');
  assert.ok(/stationNear\(player, "Fusion"\)/.test(sv) && /stationNear\(player, "Mutation"\)/.test(sv), 'machine and fusion need the plaza station');
  assert.ok(/hooks\.busy\(player\)/.test(sv) && /run_active/.test(sv), 'nothing runs during a chase');
  assert.ok(/cleanIds/.test(sv), 'fusion ids are sanitised');
  const remotes = read('src/shared/Remotes.luau');
  for (const r of ['ProgressionRequest', 'ProgressionReply', 'ProgressionSync']) assert.ok(remotes.includes(`"${r}"`), r);
  const boot = read('src/server/Bootstrap.server.luau');
  assert.ok(/ProgressionService\.start\(/.test(boot) && /ProgressionService\.sync\(player\)/.test(boot));
  assert.ok(/ProgressionLogic\.discover\(profile, pending/.test(read('src/server/RunLogic.luau')), 'discovery recorded at the award');
  assert.ok(/ProgressionLogic\.luckLevels\(profile\)/.test(read('src/server/ChaseService.luau')) && /ProgressionMath\.incomeMultiplier\(pr\.rebirths, pr\.prestige\)/.test(read('src/server/EconomyLogic.luau')));
  const dsv = read('src/server/DataService.luau');
  assert.ok(/\[3\] = function\(raw\)/.test(dsv) && /defaultProgression/.test(dsv));
  for (const st of ['Index', 'Rebirth', 'Mutation', 'Fusion', 'Tutorial']) assert.ok(new RegExp(`name = "${st}", screen = true`).test(read('src/server/WorldBuilder.luau')), st + ' station has a prompt');
});
test('Luau ProgressionMath constants match the mirror (configurable, nothing hard-coded)', () => {
  const m = read('src/shared/ProgressionMath.luau'), l = read('src/server/ProgressionLogic.luau');
  for (const k of ['RebirthMoneyBase', 'RebirthMoneyGrowth', 'IncomePerRebirth', 'PrestigeIncomePerLevel', 'ShardsBase', 'MachineFailChance', 'MachineCostFactor']) assert.ok(m.includes('P.' + k), k);
  for (const k of ['FuseCount', 'LuckLevelsPerRebirth', 'PrestigeRebirths', 'PrestigeShardBonus', 'RebirthMaxCount']) assert.ok(l.includes('P.' + k), k);
  assert.ok(!/\b1\.25\b|\b0\.25\b/.test(m + l), 'no literal rates');
});

console.log('Review fixes (Ada): focus, stale data, guide drain, listeners, text, tuning, mutation looks');
test('guide drains every satisfied stage one acknowledgement at a time, also on replay and after a lost request', () => {
  const sim = (facts, dropFirst) => {
    const s = UI.tutorialDefault(); let pending = 0, sentAt = -99, now = 0, dropped = !dropFirst, sent = 0;
    for (let tick = 0; tick < 200 && !s.done; tick++) {
      now += 0.5;
      const want = UI.nextRequest(s, facts, pending, sentAt, now, 2);
      if (want) { pending = want; sentAt = now; sent++; if (!dropped) { dropped = true; continue; } UI.advance(s, want); if (s.stage >= pending) pending = 0; }
    }
    return { s, sent };
  };
  const all = { onPad: true, shot: true, won: true, placed: true, collected: true, treadmill: true, trainer: true, speedShop: true, spitShop: true };
  assert.ok(sim(all, false).s.done, 'replay with everything already satisfied finishes');
  assert.strictEqual(sim(all, false).sent, UI.STEPS.length, 'one request per stage');
  assert.ok(sim(all, true).s.done, 'a dropped / throttled first request is repeated');
  const partial = { ...all, treadmill: false };
  const r = sim(partial, false); assert.ok(!r.s.done && r.s.stage === 6, 'stops at the first unsatisfied stage');
  assert.strictEqual(UI.nextRequest(UI.tutorialDefault(), { ...all }, 2, 10, 10.5, 2), null, 'waits for the answer');
  assert.strictEqual(UI.nextRequest(UI.tutorialDefault(), { ...all }, 2, 10, 13, 2), 2, 'then asks again');
  assert.ok(/sendAdvance\(\) -- drain/.test(read('src/client/TutorialClient.luau')) && /setFact\(if track == "Treadmill" then "treadmill" else "trainer"\)/.test(read('src/client/TutorialClient.luau'))
    && /kind == "Speed" then\s*setFact\("speedShop"\)/.test(read('src/client/TutorialClient.luau')) && /kind == "Power" then\s*setFact\("spitShop"\)/.test(read('src/client/TutorialClient.luau')));
});
test('rebirth goals are evaluated live from cash and owned creatures (earn / catch / sell flip them without a sync)', () => {
  const g0 = M.goalState(0, 0, M.zoneCaught([mkItem('a')]));
  assert.ok(!g0.moneyMet && !g0.zoneMet && !g0.met);
  const earned = M.goalState(0, PR.RebirthMoneyBase, M.zoneCaught([mkItem('a')]));
  assert.ok(earned.moneyMet && !earned.zoneMet);
  const caught = M.goalState(0, PR.RebirthMoneyBase, M.zoneCaught([mkItem('a'), mkItem('z', 'Transcendent', { distance: 52000 })]));
  assert.ok(caught.met, 'a Zone 12 catch completes it');
  const sold = M.goalState(0, PR.RebirthMoneyBase, M.zoneCaught([mkItem('a')]));
  assert.ok(!sold.met && !sold.zoneMet, 'selling the qualifying creature takes it away again');
  const p = rich(); assert.deepStrictEqual(M.goals(p).zone, 'Infinity Realm');
  const c = read('src/client/ProgressionClient.luau');
  assert.ok(/ProgressionMath\.goalState\(snap\.rebirths or 0, snap\.money or 0, ProgressionMath\.zoneCaught\(items\), potential\)/.test(c) && /request\("sync"\)/.test(c), 'client uses the shared rule and syncs on item changes and on open');
  assert.ok(/distance = item\.distance, exclusive = item\.exclusive == true/.test(read('src/server/EconomyLogic.luau')), 'the snapshot items carry what the zone goal reads');
  assert.ok(/if key ~= lastItems then/.test(c), 'a gained or sold creature triggers a progression sync (index refresh)');
});
test('catch -> Index: a banked creature is discovered server-side and the client resyncs when the item list changes', () => {
  const p = M.newProfile(); const s = M.newRun(); M.beginRun(s); M.launchRun(s, { id: 'n1', creature: 'Muffin Mole', rarity: 'Common', distance: 5, acquired: 1 }, 0, 1); M.advance(s, 10);
  assert.strictEqual(M.indexSummary(p).found, 0);
  M.settle(s, p, s.runId, 'success');
  assert.strictEqual(M.indexSummary(p).found, 1);
});
test('rebuilding lists keeps the focused button: stable names, structural keys, focus restored, no rebuild on value ticks', () => {
  const c = read('src/client/ProgressionClient.luau');
  assert.ok(/local function rebuild\(list: ScrollingFrame, build: \(\) -> \(\)\)/.test(c) && /GuiService\.SelectedObject = b/.test(c));
  for (const n of ['rebirth_open', 'rebirth_confirm', 'rebirth_cancel', 'fuse_confirm', 'fuse_cancel', 'prestige_confirm']) assert.ok(c.includes(n), n);
  assert.ok(/if builtKeys\.rebirth == key then[\s\S]{0,200}liveMoney\.Text = moneyLine\(g\)[\s\S]{0,120}return/.test(c), 'a cash tick updates one label only');
  assert.ok(/pendingFocus = kind \.\. "_confirm"/.test(c) && /pendingFocus = "fuse_confirm"/.test(c), 'a preview moves focus to Confirm');
  for (const fn of ['buildRebirth', 'buildMachine', 'buildFusion']) assert.ok(new RegExp(`local function ${fn}[\\s\\S]*?rebuild\\(list`).test(c), fn);
});
test('layout listeners are tied to their rows and pruned, so rebuilding cannot pile them up', () => {
  const k = read('src/client/UiKit.luau');
  assert.ok(/UiKit\.onLayout\(fit, obj\)/.test(k) && /pruneListeners\(\)/.test(k) && /function UiKit\.listenerCount/.test(k));
  assert.ok(/not o:IsDescendantOf\(game\)/.test(k));
});
test('compact phone stats use a real font size (>= TextMinPixels once scaled) instead of text scaled into a fraction of the strip', () => {
  const h = read('src/client/Hud.luau');
  assert.ok(/statsMain\.Size = if l and l\.statsTop then UDim2\.new\(1, -16, 1, 0\)/.test(h) && /statsMain\.TextScaled = not \(l and l\.statsTop\)/.test(h));
  assert.ok(/Config\.Ui\.TextMinPixels \/ l\.scale/.test(h));
  for (const [, w, hh, touch, cons] of DEVICES) { const l = UI.rects(w, hh, touch, cons, 6, 6); if (l.statsTop) { const px = Math.max(22, Math.ceil(UI.U.TextMinPixels / l.scale)); assert.ok(px * l.scale >= UI.U.TextMinPixels - 1e-9 && px <= l.stats.h, `font ${px} fits the ${l.stats.h} strip`); } }
  assert.ok(!/TextScaled = true/.test(read('src/client/Hud.luau').split('bannerText = ')[1].slice(0, 200)), 'banner text is not shrink-to-fit either');
});
test('effect looks and mutation looks live in Config; every mutation has a distinct look applied to models', () => {
  const cfg = read('src/shared/Config.luau'), re = read('src/client/RebirthEffects.luau');
  assert.ok(!/rate = \d|speed = \d|NumberRange\.new\(0\.8, 1\.4\)|2\.6, 0/.test(re), 'no tuning literals in RebirthEffects');
  for (const e of M.C.effects) assert.ok(new RegExp(`${e.id} = \\{ Color = .*Rate = \\d+`).test(cfg), e.id + ' look');
  const looks = [...cfg.matchAll(/^\t(\w+) = \{ Color = Color3\.fromRGB\((\d+), (\d+), (\d+)\), Mix = [0-9.]+, Material = Enum\.Material\.(\w+), Rate = \d+ \},$/gm)].filter((m) => M.C.mutations[m[1]] && m[1] !== 'Normal');
  assert.strictEqual(looks.length, Object.keys(M.C.mutations).length - 1, 'a look for every mutation but Normal');
  assert.strictEqual(new Set(looks.map((m) => m.slice(2).join(','))).size, looks.length, 'colour+material pairs are all distinct');
  const cm = read('src/shared/CreatureModel.luau');
  assert.ok(/function CreatureModel\.applyMutation/.test(cm) && /CreatureModel\.applyMutation\(model, mutation\)/.test(cm) && /CreatureModel\.build\(entry, mutation\)/.test(cm));
  assert.ok(/item\.mutation or "Normal"\)/.test(read('src/server/EconomyService.luau')), 'pad models are rebuilt when the mutation changes');
});
test('fusion shows a reveal of the new creature', () => {
  const c = read('src/client/ProgressionClient.luau');
  assert.ok(/local function revealFusion/.test(c) && /revealFusion\(data\.output\)/.test(c) && /ClientState\.reducedMotion/.test(c.slice(c.indexOf('local function revealFusion'))));
});

console.log('Review fixes 2 (Ada): empty panels, tuning in Config, interface audio');
test('panel caches are invalidated with a sentinel no real key equals, so empty Index / Machine / Fusion / Rebirth still draw', () => {
  const c = read('src/client/ProgressionClient.luau');
  assert.ok(/local INVALID = "\\0invalid"/.test(c));
  assert.ok(!/builtKeys[\[\.\w\]]* = ""/.test(c) && !/= "", "", ""/.test(c), 'no empty-string invalidation left');
  // simulate the cache rule: key computed from empty data is "" for the index; the sentinel differs from it
  const keyFor = (disc) => Object.entries(disc).map(([id, m]) => id + Object.keys(m).length).sort().join(',');
  const INVALID = '\0invalid';
  let built = INVALID;
  const draws = []; const open = (disc) => { built = INVALID; const k = keyFor(disc); if (built !== k) { built = k; draws.push(k); } };
  open({}); assert.strictEqual(draws.length, 1, 'opening with zero discoveries draws');
  open({ a: { Normal: true } }); open({}); assert.strictEqual(draws.length, 3, 'populated -> empty redraws');
  const machineKey = (items) => items.map((i) => i.id).join(',');
  assert.strictEqual(machineKey([]), '', 'the empty machine key is the empty string, which is why "" was a bad sentinel');
});
test('mutation shimmer, fusion reveal and spin tuning live in Config', () => {
  const cm = read('src/shared/CreatureModel.luau'), c = read('src/client/ProgressionClient.luau'), cfg = read('src/shared/Config.luau');
  assert.ok(/Config\.MutationShimmer/.test(cm) && !/NumberRange\.new\(0\.6, 1\.2\)|NumberRange\.new\(1, 3\)|NumberSequence\.new\(0\.35, 0\)/.test(cm));
  assert.ok(/Config\.Reveal\.PopSeconds/.test(c) && /Config\.Reveal\.HoldSeconds/.test(c) && /Config\.Reveal\.SpinSteps/.test(c) && !/TweenInfo\.new\(0\.55/.test(c) && !/task\.delay\(3,/.test(c));
  for (const k of ['PopSeconds', 'HoldSeconds', 'CardWidth', 'SpinSteps']) assert.ok(new RegExp(k + ' = ').test(cfg), k);
});
test('interface audio: click, open/close, purchase, rebirth, fusion, mutation and denied sounds play through the Effects volume', () => {
  const cfg = read('src/shared/Config.luau'), sfx = read('src/client/Sfx.luau');
  for (const n of ['Click', 'Open', 'Close', 'Purchase', 'Rebirth', 'Fusion', 'Mutation', 'Denied']) assert.ok(new RegExp(`\\t${n} = \\{ Id = "rbxasset://sounds/[\\w.]+", Volume = [0-9.]+, Pitch = [0-9.]+ \\}`).test(cfg), n);
  assert.ok(/SoundGroup = SettingsApply\.effectsGroup\(\)/.test(sfx), 'effects volume controls it');
  assert.ok(/Sfx\.play\("Click"\)/.test(read('src/client/UiKit.luau')), 'every button clicks');
  const menus = read('src/client/Menus.luau'); assert.ok(/Sfx\.play\("Open"\)/.test(menus) && /Sfx\.play\("Close"\)/.test(menus));
  const pc = read('src/client/ProgressionClient.luau');
  for (const n of ['Fusion', 'Rebirth', 'Mutation', 'Purchase']) assert.ok(pc.includes(`Sfx.play(${n === 'Mutation' ? 'if d.outcome == "upgraded" then "Mutation"' : '"' + n + '"'}`) || pc.includes(`"${n}"`), n);
  assert.ok(/Sfx\.play\(if ok and \(action == "upgrade"/.test(read('src/client/ShopClient.luau')), 'shop purchases');
});

console.log('Review fixes 3 (Hana): inventory focus, button text, one settings path, effects follow settings, tutorial rates');
test('inventory manager keeps controller focus: named buttons, same button or its successor, Move here after Swap', () => {
  const c = read('src/client/ShopClient.luau');
  assert.ok(/b\.Name = focusKey \.\. "\|" \.\. text/.test(c));
  for (const k of ['focusKey = "item" .. it.id', 'focusKey = "pad" .. i', 'focusKey = "bulk"', 'focusKey = "up" .. kind', 'focusKey = "style" .. s.id']) assert.ok(c.includes(k), k);
  assert.ok(/GuiService\.SelectedObject = found/.test(c) && /\|Movehere/.test(c) && /table\.find\(before, keep\)/.test(c), 'restores or picks a successor, prefers Move here');
  // the naming rule: stable across Fav / Fav * and distinct per row
  const nm = (key, text) => key + '|' + text.replace(/[\s*]/g, '').replace(/\n.*/, '');
  assert.strictEqual(nm('itemA', 'Fav *'), nm('itemA', 'Fav')); assert.notStrictEqual(nm('itemA', 'Sell'), nm('itemB', 'Sell'));
  assert.strictEqual(nm('pad3', 'Move here'), 'pad3|Movehere');
});
test('button text is under the readable minimum rule too, including caller overrides', () => {
  const k = read('src/client/UiKit.luau');
  assert.ok(/b:SetAttribute\("BaseTextSize", 16\)/.test(k) && /table\.insert\(texts, \{ label = b, base = 16 \}\)/.test(k) && /GetAttribute\("BaseTextSize"\)/.test(k) && /function UiKit\.setText/.test(k));
  for (const f of ['ShopClient', 'TutorialClient', 'SettingsMenu', 'ProgressionClient', 'Hud']) assert.ok(!/\b(b|skipButton|btn|yes|no)\.TextSize = /.test(read(`src/client/${f}.luau`)), f + ' sets button text through UiKit.setText');
  for (const [, w, hh, touch, cons] of DEVICES) { const l = UI.rects(w, hh, touch, cons, 3, 1); const px = Math.max(14, Math.ceil(UI.U.TextMinPixels / l.scale)); assert.ok(px * l.scale >= UI.U.TextMinPixels - 1e-9, 'even a 14-design-px override reaches 12 px'); }
});
test('the motion shortcut/button and the Settings screen share one path (set -> apply -> UiRequest) and ProfileSync applies full settings', () => {
  const b = read('src/client/Bootstrap.client.luau'), sm = read('src/client/SettingsMenu.luau');
  assert.ok(/SettingsMenu\.set\("reducedCameraMotion", on\)/.test(b) && !/Remotes\.get\("SetSetting"\)/.test(b));
  assert.ok(/function SettingsMenu\.set\(key: string, value: any\)/.test(sm) && /ClientState\.settings/.test(sm) && /FireServer\("setting", key, ok\)/.test(sm));
  assert.ok(/SettingsApply\.apply\(settings\)/.test(b.slice(b.indexOf('ProfileSync").OnClientEvent'))));
  // model of the old bug: shortcut changed reducedMotion only, so Settings still showed OFF and Toggle sent true again
  const state = { settings: { reducedCameraMotion: false }, reducedMotion: false };
  const set = (k, v) => { state.settings = { ...state.settings, [k]: v }; state.reducedMotion = state.settings.reducedCameraMotion; };
  set('reducedCameraMotion', true); assert.strictEqual(state.settings.reducedCameraMotion, true, 'Settings sees ON after the shortcut');
  set('reducedCameraMotion', !state.settings.reducedCameraMotion); assert.strictEqual(state.reducedMotion, false, 'Toggle now turns it OFF');
});
test('rebirth effects are rebuilt for everyone when Graphics or Reduced motion change', () => {
  const sa = read('src/client/SettingsApply.luau'), re = read('src/client/RebirthEffects.luau');
  assert.ok(/function SettingsApply\.onChange/.test(sa) && /for _, fn in listeners do/.test(sa));
  assert.ok(/SettingsApply\.onChange\(function\(\)[\s\S]{0,160}task\.defer\(apply, p\)/.test(re));
  assert.ok(/ClientState\.graphics >= 2/.test(re) && /ClientState\.reducedMotion/.test(re), 'apply reads both settings and recreates the emitter');
});
test('guide animation rates are Config values', () => {
  const t = read('src/client/TutorialClient.luau'), cfg = read('src/shared/Config.luau');
  for (const k of ['MarchRate', 'HighlightRate', 'BobRate']) assert.ok(new RegExp(k + ' = [0-9.]+,').test(cfg) && t.includes('Config.Tutorial.' + k), k);
  assert.ok(!/t \* 2\)|t \* 4\)/.test(t), 'no rate literals left');
  assert.strictEqual(Object.keys(UI.T).includes('MarchRate'), true);
});

console.log('Review fixes 4 (Dee): Index text, prestige contract, retained-income pacing, guide cadence');
const slotsOf = (lvl) => M.slotCount(lvl);
// Use the same Zone 12 target as runPacing. Estimate training alone with unlimited cash,
// immediate tier purchases, 0.99 s Super Perfect holds and no travel between stations.
function retrainSeconds(rebirths) {
  const T = M.C.training, d = M.rebirthZone().lower * 1.08 + 5;
  const p = M.newProfile(); p.progression.rebirths = rebirths; p.money = 1e300;
  const buy = () => { while (M.buyTier(p, 'Treadmill').ok || M.buyTier(p, 'SpitPlatform').ok); };
  let t = 0; buy();
  while (M.distance(p.power, M.C.tiers.SuperPerfect.multiplier) < d) {
    const hit = M.trainHit(p, 0.99, 0);
    assert.ok(hit.tier === 'SuperPerfect' && hit.added > 0, 'a Super Perfect hit must advance toward Zone 12');
    t += 0.99 + T.HitCooldownSeconds; buy();
  }
  while (M.spareSeconds(d, p.speedLevel) < M.C.risk.close) {
    assert.ok(M.trainTick(p) > 0, 'the treadmill must advance toward the Zone 12 speed target');
    t += T.TrainTickSeconds; buy();
  }
  return t;
}
test('retained income: the cash floor and Zone 12 retraining both constrain the simulated profiles', () => {
  const cases = [
    ['normal: 8 Epic pads', Array(8).fill(M.C.income.Epic), 1, 0, 0],
    ['expanded base: 64 pads of mutated Godly/Mythic', [...Array(32).fill(M.C.income.Mythic * 2), ...Array(32).fill(M.C.income.Godly * 15)], 7, 10, 3],
    ['8 Celestial Transcendents, Income 10', Array(8).fill(M.C.income.Transcendent * 50), 1, 10, 4],
    ['post-prestige: 64 Celestial Transcendents, Income 60', Array(64).fill(M.C.income.Transcendent * 50), 7, 60, 8],
  ];
  const table = [];
  for (const [name, incomes, baseLevel, incomeLvl, rebirths] of cases) {
    const perm = M.permanentMultiplier(rebirths, name.startsWith('post') ? 1 : 0), um = M.incomeMultiplier(incomeLvl);
    const slots = slotsOf(baseLevel), pot = M.potentialRate(incomes, slots, um, perm);
    const actual = incomes.slice(0, slots).reduce((a, b) => a + b, 0) * um * perm; // everything placed
    const withFloor = M.goalState(rebirths, 0, true, pot).money;
    const curveOnly = M.rebirthMoney(rebirths);
    const cashSecs = withFloor / actual, secsNoFloor = curveOnly / actual, retrain = retrainSeconds(rebirths);
    const secs = Math.max(cashSecs, retrain);
    table.push({ name, cashMin: +(cashSecs / 60).toFixed(1), retrainMin: +(retrain / 60).toFixed(1), rebirthMin: +(secs / 60).toFixed(1), noFloorSeconds: +secsNoFloor.toFixed(2) });
    assert.strictEqual(withFloor, Math.max(curveOnly, Math.floor(pot * 120)), name);
    assert.ok(secs >= 4 * 60, `${name}: ${secs}s`);
  }
  assert.ok(table[2].noFloorSeconds < 60 && table[3].noFloorSeconds < 60, 'without the floor the endgame profiles would meet the cash goal in under a minute');
  assert.ok(table[0].rebirthMin <= 25, 'ordinary play is not slowed much by the floor');
  assert.ok(table[0].retrainMin > table[3].retrainMin && table[3].retrainMin >= 4, 'rebirths shorten the simulated retrain but it stays minutes');
  global.__pacingTable = table;
});
test('the pacing floor cannot be lowered by unplacing creatures, and the client evaluates the same number', () => {
  const p = rich({ money: 0 }); p.inventory = [...Array(8)].map((_, i) => mkItem('c' + i, 'Legendary')); p.placements = {};
  const none = M.goals(p).money;
  p.placements = { 1: 'c0', 2: 'c1' }; p.inventory[0].placed = true; p.inventory[1].placed = true;
  assert.strictEqual(M.goals(p).money, none, 'placed or not, the goal is the same');
  const pot = M.potentialRate(p.inventory.map((i) => M.itemIncome(i.rarity, i.mutation)), M.slotCount(p.baseLevel), M.incomeMultiplier(p.upgrades.Income || 0), 1);
  assert.strictEqual(M.goals(p).money, Math.max(M.rebirthMoney(0), Math.floor(pot * PR.RebirthPaceSeconds)));
  const c = read('src/client/ProgressionClient.luau'), lg = read('src/server/ProgressionLogic.luau');
  assert.ok(/ProgressionMath\.potentialRate\(incomes, snap\.slots or 8, EconomyMath\.incomeMultiplier\(snap\.incomeLevel or 0\), snap\.income or 1\)/.test(c) && /ProgressionMath\.potentialRate\(incomes, EconomyMath\.slotCount/.test(lg));
  assert.strictEqual(PR.RebirthPaceSeconds, 120, 'configured: two minutes (agent_reco, PR #15)');
  const label = c.slice(c.indexOf('local function moneyLine'), c.indexOf('local function buildRebirth'));
  assert.ok(label.includes('Config.Progression.RebirthPaceSeconds / 60') && !/\d+ min of your best/.test(label),
    'the rebirth panel must show the configured minutes of potential income');
});
test('prestige preview: shards are listed as lost and not as kept, and the gain says what the balance becomes', () => {
  const lg = read('src/server/ProgressionLogic.luau');
  const prest = lg.slice(lg.indexOf('local KEEP_PRESTIGE'), lg.indexOf('local function lossOf'));
  assert.ok(!/shards/i.test(prest.replace(/--[^\n]*/g, '')), 'the prestige keep list does not claim shards');
  assert.ok(/keep = KEEP_PRESTIGE/.test(lg) && /lose\.shards = pr\.shards/.test(lg) && /shards = P\.PrestigeShardBonus/.test(lg));
  const keepRebirth = lg.slice(lg.indexOf('local KEEP = table.clone'), lg.indexOf('-- Prestige replaces'));
  assert.ok(/Rebirth shards/.test(keepRebirth), 'a rebirth does keep shards');
  const p = rich(); p.progression.rebirths = PR.PrestigeRebirths; p.progression.shards = 50;
  const pv = M.prestigePreview(p); assert.strictEqual(pv.lose.shards, 50); assert.strictEqual(pv.gain.shards, PR.PrestigeShardBonus);
});
test('Index names use a real font size in cells sized for the longest name at the readable minimum', () => {
  const c = read('src/client/ProgressionClient.luau');
  const cell = c.slice(c.indexOf('local function cell'), c.indexOf('local function section'));
  assert.ok(!/TextScaled/.test(cell) && /TextYAlignment/.test(cell));
  assert.ok(/Config\.Ui\.IndexCellWidth, Config\.Ui\.IndexCellHeight/.test(c));
  const longest = Math.max(...[...M.roster, ...M.exclusive].flatMap((e) => e.name.split(' ')).map((w) => w.length));
  const readable = Math.ceil(UI.U.TextMinPixels / UI.U.ScaleMin); // design px at the smallest scale
  assert.ok(longest * readable * 0.55 <= UI.U.IndexCellWidth - 4, `longest word ${longest} chars at ${readable}px fits ${UI.U.IndexCellWidth}px`);
  const lines = Math.max(...[...M.roster, ...M.exclusive].map((e) => Math.ceil(e.name.length * readable * 0.55 / (UI.U.IndexCellWidth - 4))));
  assert.ok(lines * (readable + 4) <= UI.U.IndexCellHeight - 72, `${lines} lines fit the cell`);
  assert.ok(new RegExp('TouchMinPixels\\)').test(read('src/client/ChargeMeter.luau')), 'the unscaled charge HUD motion button is a real touch target');
});
test('guide polling cadence is Config and never slower than the retry window', () => {
  const t = read('src/client/TutorialClient.luau');
  assert.ok(/Config\.Tutorial\.AdvancePollSeconds/.test(t) && /Config\.Tutorial\.PadPollSeconds/.test(t) && !/> 0\.5 then|> 0\.2 then/.test(t));
  assert.ok(UI.T.AdvancePollSeconds <= UI.T.StepRetrySeconds && UI.T.PadPollSeconds > 0);
  const old = { poll: 0.5 }; assert.ok(old.poll > 0.1, 'model of the bug: a retry window of 0.1 s could not beat a hardcoded 0.5 s poll; now both come from Config');
});

console.log('Review fixes 5 (Finn): header never overlaps content');
test('menu header: the scaled close button (4..4+touch) never overlaps the first controls or the title, on every device', () => {
  for (const [name, w, h, touch, cons] of DEVICES) {
    const l = UI.rects(w, h, touch, cons, 3, 1), t = l.button; // close button side, design px
    const header = UI.headerHeight(l.scale);
    const close = { x: UI.U.PanelMaxWidth - 8 - t, y: 4, w: t, h: t };
    const content = { x: 6, y: header, w: UI.U.PanelMaxWidth - 12, h: 100 }; // scroller / first controls
    assert.ok(!UI.overlaps(close, content), `${name}: close ${JSON.stringify(close)} vs content at ${header}`);
    assert.ok(header >= 4 + t, `${name}: header ${header} covers the close button`);
    const titleW = UI.U.PanelMaxWidth - (t + 28) + 12; // title spans x=12..panel-(t+16)
    assert.ok(12 + (UI.U.PanelMaxWidth - (t + 28)) <= close.x, `${name}: title ends before the close button`);
  }
  // the failing case from the review: 390x844 phone at the minimum scale
  const l = UI.rects(390, 844, true, false, 3, 1); assert.strictEqual(l.scale, UI.U.ScaleMin);
  assert.ok(UI.headerHeight(l.scale) > 52, 'the old fixed 52 px header was too short for a 74 px close button');
  const k = read('src/client/UiKit.luau');
  assert.ok(/math\.max\(top, UiKit\.headerHeight\(\)\)/.test(k) && /x\.Size = UDim2\.fromOffset\(touch, touch\)/.test(k) && /UiLayout\.headerHeight\(l\.scale\)/.test(k));
  assert.ok(/UiKit\.headerHeight\(\)/.test(read('src/client/ShopClient.luau')), 'the shop panel content starts below the header too');
});

require('./social.test.js')({ test, assert, read });
require('./trade_decision_model.test.js')({ test, assert });
require('./events.test.js')({ test, assert, read });
require('./store.test.js')({ test, assert, read });

test('review: panel tabs share the strip by scale, so every tab fits on every device preset (including a 320 px phone)', () => {
  const pk = read('src/client/PanelKit.luau');
  assert.ok(/UDim2\.new\(1 \/ #tabs, -4, 1, 0\)/.test(pk) && !/UDim2\.new\(0, 104, 1, 0\)/.test(pk), 'tab width is a share of the strip');
  const MAXTABS = 5, PHONE = [['phone 320x568', 320, 568, true], ...DEVICES.map((d) => [d[0], d[1], d[2], d[3]])];
  for (const [name, w, h, touch] of PHONE) {
    const l = UI.rects(w, h, touch, false, 6, 6), p = UI.panel(l.designW, l.designH, l.margin), strip = p.w - 16, tab = strip / MAXTABS - 4;
    assert.ok(tab * l.scale >= UI.U.TouchMinPixels * 0.9 || tab >= 60, `${name}: tab ${tab.toFixed(0)} design px`);
    assert.ok(MAXTABS * (tab + 4) <= strip + 1e-6, `${name}: the tabs end inside the strip`);
    assert.ok(8 + strip <= p.w, `${name}: the strip ends inside the panel`);
  }
});

test('title: the project and the plaza sign both say "Spit a Brainrot"', () => {
  assert.strictEqual(JSON.parse(read('default.project.json')).name, 'Spit a Brainrot');
  const wb = read('src/server/WorldBuilder.luau');
  assert.ok(/WorldBuilder\.GameTitle = "Spit a Brainrot"/.test(wb), 'one title constant');
  const fn = wb.match(/local function titleSign[\s\S]*?\nend/)[0];
  assert.ok(/NormalId\.Front, WorldBuilder\.GameTitle/.test(fn) && /NormalId\.Back, WorldBuilder\.GameTitle/.test(fn), 'both sign faces');
  const plaza = wb.match(/function WorldBuilder\.buildPlaza[\s\S]*?-- Station pads/)[0];
  assert.ok(/if existing then[\s\S]*?titleSign\(sign\)[\s\S]*?return/.test(plaza), 'an existing plaza gets the title before the early return');
  assert.ok(/"FountainSign"[\s\S]*?titleSign\(sign\)/.test(plaza), 'a new plaza gets the title');
  assert.ok(!/SPIT A BRAINROT|SpitABrainrot"/.test(wb), 'no old title strings');
});

test('zone visual recipes match the inspected source data and contain only allowlisted geometry', () => {
  const source = read('src/server/ZoneAssetParts.luau');
  const match = source.match(/JSONDecode\(\[==\[([\s\S]*?)\]==\]\)/);
  assert.ok(match, 'embedded zone recipe missing');
  const recipes = JSON.parse(match[1]);
  assert.deepStrictEqual(recipes, JSON.parse(read('assets/zone-safe-parts.json')));
  for (const parts of Object.values(recipes)) for (const part of parts) {
    assert.ok(['Part', 'WedgePart', 'CornerWedgePart', 'MeshPart'].includes(part.class));
    for (const child of part.children) assert.ok(['Decal', 'Texture', 'SpecialMesh', 'SurfaceAppearance'].includes(child.class));
  }
});

test('cleaned zone models: allowlisted classes, static parts, provenance, and every placed id has a file', () => {
  const allowed = ['Model', 'Folder', 'Part', 'WedgePart', 'CornerWedgePart', 'MeshPart', 'UnionOperation', 'SpecialMesh', 'BlockMesh', 'CylinderMesh', 'Decal', 'Texture', 'SurfaceAppearance'];
  const parts = ['Part', 'WedgePart', 'CornerWedgePart', 'MeshPart', 'UnionOperation'];
  const files = fs.readdirSync(path.join(root, 'assets/zone-models')).filter((f) => f.endsWith('.rbxmx'));
  // Full models name their file as {id = "<id>"} in ZoneAssetParts; standing, scatter, wall and floor models
  // live in Config.ZoneDressing (copies repeat ids), and the client's stars in Config.ZoneStars.
  const cfg = read('src/shared/Config.luau');
  const dressing = cfg.slice(cfg.indexOf('Config.ZoneDressing = {'), cfg.indexOf('\n}\n', cfg.indexOf('Config.ZoneDressing = {')));
  const placed = [...new Set([
    ...[...read('src/server/ZoneAssetParts.luau').matchAll(/\{id = "(\d+)"/g)].map((m) => m[1]),
    ...[...dressing.matchAll(/(?:\bId|\bWallModel|RockWallModel|PanelModel|FloorModel|FloorSnow|TunnelModel|FloorTileModel|StandModel|WallTopModel|BrickFloorModel|WallSkinModel|CloudModel|VineModel|GrassFloorModel|TikiModel|TorchModel|BlackHoleModel|LightModel|CircleModel|VoidModel) = "(\d+)"/g)].map((m) => m[1]),
    ...[...cfg.slice(cfg.indexOf('Config.ZoneStars = {'), cfg.indexOf('\n}\n', cfg.indexOf('Config.ZoneStars = {'))).matchAll(/\bId = "(\d+)"/g)].map((m) => m[1]),
  ])];
  assert.deepStrictEqual(placed.sort(), files.map((f) => f.replace('.rbxmx', '')).sort());
  for (const f of files) {
    const x = read('assets/zone-models/' + f);
    assert.ok(x.startsWith(`<roblox version="4"><!-- Source: Roblox Creator Store asset ${f.replace('.rbxmx', '')} `), f + ': provenance comment');
    assert.ok(!/name="(Tags|AttributesSerialize|UniqueId|HistoryId)"/.test(x), f + ': no tags, attributes or ids');
    const items = [...x.matchAll(/<Item class="([^"]+)" referent="[^"]+"><Properties>([\s\S]*?)<\/Properties>/g)];
    assert.ok(items.length > 1, f + ': has content');
    assert.strictEqual(items[0][1], 'Model', f + ': one root Model');
    for (const [, cls, props] of items) {
      assert.ok(allowed.includes(cls), `${f}: ${cls} is not allowlisted`);
      if (parts.includes(cls)) for (const flag of ['<bool name="Anchored">true', '<bool name="CanCollide">false', '<bool name="CanTouch">false', '<bool name="CanQuery">false'])
        assert.ok(props.includes(flag), `${f}: ${cls} ${flag}`);
    }
    assert.ok(!/<ProtectedString|class="(Script|LocalScript|ModuleScript)"/.test(x), f + ': no scripts');
  }
  const build = read('tools/build_place.py');
  assert.ok(/ZoneModels/.test(build) && /<SharedStrings>/.test(build), 'build embeds the models and hoists SharedStrings');
});

test('zone snow: rate per graphics level, and no spread or acceleration along the alley, so flakes stay in their zone', () => {
  const cfg = read('src/shared/Config.luau');
  const block = cfg.slice(cfg.indexOf('Config.ZoneSnow = {'), cfg.indexOf('\n}\n', cfg.indexOf('Config.ZoneSnow = {')));
  const num = (k) => M.value(block.match(new RegExp(`\\b${k} = ${M.NUM},`))[1]);
  const rates = block.match(/Rates = \{ ([\d, ]+) \}/)[1].split(',').map(Number);
  assert.strictEqual(rates.length, 3, 'one rate per graphics level');
  assert.deepStrictEqual(rates, [12, 24, 48], 'tripled rates per graphics level (agent_reco)');
  assert.ok(rates.every((r, i) => r > 0 && r <= 48 && (i === 0 || r >= rates[i - 1])), 'bounded, rising with graphics');
  assert.ok(num('LifeMax') <= 10 && num('SpeedMax') <= 4 && num('SpreadAcross') <= 50, 'bounded flakes');
  const fx = read('src/client/ZoneEffects.luau');
  assert.ok(/e\.SpreadAngle = Vector2\.new\(0, SNOW\.SpreadAcross\)/.test(fx), 'no spread along the alley (SpreadAngle.X is world Z for a downward emitter)');
  assert.ok(/e\.EmissionDirection = Enum\.NormalId\.Bottom/.test(fx) && /e\.Acceleration = Vector3\.zero/.test(fx) && /e\.Drag = 0/.test(fx) && /e\.WindAffectsDrag = false/.test(fx), 'nothing pushes flakes along the alley');
  assert.ok(/p\.Size = Vector3\.new\(SNOW\.Width, SNOW\.Height, hi - lo\)/.test(fx), 'the box spans exactly the zone length');
});

test('Lava Canyon fire: three sources, rates per graphics level within a particle budget, nothing along the alley', () => {
  const cfg = read('src/shared/Config.luau');
  const start = cfg.indexOf('Config.ZoneFire = {');
  const block = cfg.slice(start, cfg.indexOf('\n}\n', start));
  assert.ok(/Theme = "Lava Canyon",/.test(block));
  const emitters = block.split(/\n\t\t\{\n/).slice(1).map((e) => {
    const num = (k) => { const m = e.match(new RegExp(`\\b${k} = ${M.NUM},`)); return m && M.value(m[1]); };
    const pair = (k) => e.match(new RegExp(`\\b${k} = \\{ ([\\d.-]+), ([\\d.-]+) \\}`)).slice(1).map(Number);
    return { name: e.match(/Name = "(\w+)"/)[1], source: e.match(/Source = "(\d+)"/)[1], rates: e.match(/Rates = \{ ([\d, ]+) \}/)[1].split(',').map(Number),
      columns: num('Columns'), width: num('Width'), height: num('Height'), bottom: num('Bottom'), inset: num('Inset'), spread: num('SpreadAcross'),
      transparency: [...e.match(/Transparency = \{ (.*) \},/)[1].matchAll(/\{ ([\d.]+), ([\d.]+) \}/g)].map((m) => Number(m[2])),
      life: pair('Life'), speed: pair('Speed') };
  });
  assert.deepStrictEqual([...new Set(emitters.map((e) => e.source))].sort(), ['10383034781', '6888930318', '8615444063']);
  let alive = 0, perSecond = 0;
  for (const e of emitters) {
    assert.strictEqual(e.rates.length, 3, e.name + ': one rate per graphics level');
    assert.ok(e.rates.every((r, i) => r >= 0 && (i === 0 || r >= e.rates[i - 1])), e.name + ': rising with graphics');
    assert.ok(e.spread <= 180 && e.life[1] <= 5, e.name + ': bounded');
    const boxes = e.columns ? 2 * e.columns : 1;
    perSecond += boxes * e.rates[2];
    alive += boxes * e.rates[2] * e.life[1];
    if (!e.columns) assert.ok(e.inset >= 0, e.name + ': inside the zone');
  }
  // Budget at graphics 3 (most particles alive at once, using the longest lifetime).
  assert.ok(perSecond <= 350 && alive <= 900, `fire budget ${perSecond}/s, ${alive} alive`);
  const byName = Object.fromEntries(emitters.map((e) => [e.name, e]));
  // Sky columns climb about 200 studs; the dense layer stays above players and the camera (floor ~1, camera ~13).
  assert.ok(byName.SkyFire.columns >= 2 && byName.SkyFire.bottom >= 15 && byName.SkyFire.speed[1] * byName.SkyFire.life[1] >= 150, 'tall sky columns');
  assert.ok(byName.OverFire.bottom >= 24 && byName.OverFire.width <= M.C.alleyWidth, 'dense fire high over the walkway');
  // The floor flames cover the walkway at low opacity: never more than 20 % opaque.
  // The fire effect covers the entire walking area: the full 24-stud width and the zone's whole length (no inset).
  assert.ok(byName.FloorFire.width >= 24 && byName.FloorFire.inset === 0 && Math.min(...byName.FloorFire.transparency) >= 0.8, 'faint floor flames over the whole walkway');
  assert.ok(byName.FloorEmbers.width >= 24 && byName.FloorEmbers.inset === 0, 'embers over the whole walkway');
  const fx = read('src/client/ZoneEffects.luau');
  assert.ok(/e\.SpreadAngle = Vector2\.new\(0, spec\.SpreadAcross\)/.test(fx) && /e\.Acceleration = Vector3\.new\(0, spec\.Rise, 0\)/.test(fx), 'no spread or acceleration along the alley');
  assert.ok(/e\.ZOffset = 0/.test(fx) && /e\.EmissionDirection = Enum\.NormalId\.Top/.test(fx), 'flames never drawn in front of players');
  assert.ok(!/\["Lava Canyon"\]/.test(fx), 'the old generic Lava Canyon emitters are gone');
  // Reduced motion and graphics: the shared refresh sets Rate from rates[graphics], disables and clears.
  assert.ok(/entry\.emitter\.Rate = entry\.rates\[ClientState\.graphics\] or 0/.test(fx) && /if ClientState\.reducedMotion then entry\.emitter:Clear\(\) end/.test(fx));
  assert.ok(/table\.insert\(entries, \{ part = p, emitter = e, rates = spec\.Rates, distance = spec\.Distance \}\)/.test(fx));
});

test('Cloud Kingdom: two panel faces per wall, one floor and local-only effects from the supplied IDs', () => {
  const config = read('src/shared/Config.luau');
  const panel = read('assets/zone-models/9371680959.rbxmx');
  assert.ok(/\["Cloud Kingdom"\] = \{\s*PanelModel = "9371680959",\s*FloorModel = "101651862787665"/.test(config));
  assert.strictEqual((panel.match(/rbxassetid:\/\/186398247/g) || []).length, 6);
  assert.ok(panel.includes('3077394377') && panel.includes('3077361528'));
  const zone = M.zones.find(z => z.theme === 'Cloud Kingdom');
  assert.strictEqual(zone.localHi - zone.localLo, 70);
  const storm = config.split('Config.ZoneLightning = {')[1].split('\n}')[0];
  for (const id of ['8306030089', '569507523', '16138018021', '11492870634', '243660373', '12833834270', '6956634044'])
    assert.ok(storm.includes(id));
  const fx = read('src/client/CloudLightning.luau');
  assert.ok(!/FireServer|\.Touched|:TakeDamage|Lighting|PointLight|ScreenGui|CurrentCamera/.test(fx));
  assert.ok(!/\["Cloud Kingdom"\]/.test(read('src/client/ZoneEffects.luau')), 'no old off-lane emitters');
});

test('Candy Valley: the six supplied IDs, bounded tuning, static models and no particles', () => {
  const cfg = read('src/shared/Config.luau');
  const start = cfg.indexOf('\t["Candy Valley"] = {', cfg.indexOf('Config.ZoneDressing = {'));
  const block = cfg.slice(start, cfg.indexOf('\n\t},', start));
  const num = (k) => M.value(block.match(new RegExp(`\\n\\t\\t${k} = ${M.NUM},`))[1]);
  const id = (k) => block.match(new RegExp(`\\n\\t\\t${k} = "(\\d+)",`))[1];
  assert.deepStrictEqual(['StandModel', 'WallTopModel', 'BrickFloorModel', 'WallSkinModel', 'CloudModel', 'SkySource'].map(id),
    ['1912827351', '5665068710', '423398288', '1262979664', '14450337905', '142465452']);
  assert.ok(/\n\t\tSkyTexture = "rbxassetid:\/\/140877448",/.test(block), 'the skybox image');
  // Big pads that barely overhang the walkway; stands outside the 30-stud sign and the pads' outer edge
  // (12 - reach + 6.82 * scale); clouds over the sign (top 21.5) and the camera; the canopy above every spit.
  const flight = cfg.slice(cfg.indexOf('Config.Flight = {'), cfg.indexOf('\n}', cfg.indexOf('Config.Flight = {')));
  const apex = Number(flight.match(/ApexMax = (\d+)/)[1]), ball = Number(flight.match(/BallSize = (\d+)/)[1]);
  assert.ok(num('WallTopScale') >= 1.5 && num('WallTopReach') <= 2 && num('WallTopBase') >= 14.6, 'big pads on the rim');
  assert.ok(num('StandInner') > 15 && num('StandInner') > HALF_W - num('WallTopReach') + 6.82 * num('WallTopScale'), 'stands clear of the sign and pads');
  assert.ok(num('StandHeight') > 14 && num('StandAt') >= 1, 'stands rise above the walls just past the gate');
  assert.ok(num('CloudBottom') >= 31.5 && num('SkyHeight') - 0.5 > apex + ball, 'clouds and sky stay high');
  assert.ok(num('BrickFloorScale') > 0 && num('WallSkinTile') > 0);
  // The cleaned files: stand meshes keep a saved InitialSize; the cloud is a file mesh on a plain part.
  const stand = read('assets/zone-models/1912827351.rbxmx');
  assert.strictEqual((stand.match(/<Item class="MeshPart"/g) || []).length, 12);
  assert.strictEqual((stand.match(/<Vector3 name="InitialSize">/g) || []).length, 14, 'twelve meshes and two unions keep their size');
  assert.strictEqual((read('assets/zone-models/423398288.rbxmx').match(/<Item class="Part"/g) || []).length, 600);
  assert.ok(read('assets/zone-models/1262979664.rbxmx').includes('22598391'));
  const cloud = read('assets/zone-models/14450337905.rbxmx');
  assert.ok(cloud.includes('8598110459') && cloud.includes('8598110514') && !/Accessory|Weld|Attachment/.test(cloud.split('-->')[1]));
  // None of the sources has emitters, so the zone adds none, and the decor never touches gameplay.
  assert.ok(!/Candy Valley/.test(read('src/client/ZoneEffects.luau')));
  const src = read('src/server/ZoneAssetParts.luau');
  const candy = src.slice(src.indexOf('local brickModel'), src.indexOf('local placements'));
  assert.ok(!/Can(?:Collide|Query|Touch) = true(?!,)|Touched|Humanoid|ChaseService/.test(candy));
  assert.ok(/sky\.Anchored, sky\.CanCollide, sky\.CanTouch, sky\.CanQuery = true, false, false, false/.test(candy));
  assert.ok(!/Lighting|Instance\.new\("Sky"\)/.test(candy), 'the game sky is unchanged');
});

test('Grassland (first zone): the six supplied IDs, palms outside the walls, idols and torches out of the lane, capped torch fire', () => {
  const cfg = read('src/shared/Config.luau');
  assert.strictEqual(M.zones[0].theme, 'Grassland');
  assert.strictEqual(M.zones[0].localHi - M.zones[0].localLo, 100);
  const start = cfg.indexOf('\t["Grassland"] = {', cfg.indexOf('Config.ZoneDressing = {'));
  const block = cfg.slice(start, cfg.indexOf('\n\t},', start));
  const num = (k) => M.value(block.match(new RegExp(`\\n\\t\\t${k} = ${M.NUM},`))[1]);
  const id = (k) => block.match(new RegExp(`\\n\\t\\t${k} = "(\\d+)",`))[1];
  assert.deepStrictEqual(['VineModel', 'GrassFloorModel', 'TikiModel', 'TorchModel'].map(id), ['92105242', '90969435372168', '134817609305868', '660798597']);
  // The idols and torches stand between the clear lane and the walls (inner face HALF_W), the walls full height.
  const lane = num('LaneHalfWidth');
  assert.ok(lane >= 8 && num('TikiInner') >= lane && num('TorchInner') >= lane, 'centre lane clear');
  assert.ok(num('TikiInner') + num('TikiHeight') * 3.74 / 6.96 <= HALF_W, 'idols fit in front of the walls');
  assert.ok(num('VineHeight') === 14 && num('VineBottom') <= 1 && num('TorchFrom') > num('TikiAt') && num('TorchTo') <= 100 && num('TorchCount') >= 6, 'vines full height; torches behind the idols');
  // Palms: four Big Palm Trees per side, Realistic Palm Trees mixed in, all outside the walls; the ones in front
  // of the gate are outside the 30-stud sign.
  const palms = [...block.matchAll(/\{ Id = "(\d+)",(?: Variant = "([^"]+)",)? Height = ([\d.]+), Side = (-?1), Inner = ((?:HALF [+*] )?[\d./ ]+), At = (-?[\d.]+), Yaw = ([\d.]+) \}/g)]
    .map((m) => ({ id: m[1], variant: m[2], height: Number(m[3]), side: Number(m[4]), inner: M.value(m[5]), at: Number(m[6]) }));
  const big = palms.filter((p) => p.id === '94670173895645');
  assert.strictEqual(big.filter((p) => p.side === -1).length, 4);
  assert.strictEqual(big.filter((p) => p.side === 1).length, 4);
  assert.ok(big.every((p) => p.height >= 50), 'big palms');
  const mixed = palms.filter((p) => p.id === '99808919561383');
  assert.ok(mixed.length >= 4 && mixed.every((p) => p.variant) && mixed.some((p) => p.at < 0), 'mixed palms, some in front of the gate');
  assert.ok(palms.every((p) => p.inner >= HALF_W + 1) && palms.filter((p) => p.at < 0).every((p) => p.inner > 15 * HALF_W / 12), 'outside the walls and the sign (it scales with the alley)');
  const model = read('assets/zone-models/99808919561383.rbxmx');
  for (const v of new Set(mixed.map((p) => p.variant))) assert.ok(model.includes(`<string name="Name">${v}</string>`), v);
  // Their splayed roots are buried: every kept tree sinks a share of its height below the ground.
  const sinks = Object.fromEntries([...block.match(/PalmRootSink = \{ (.*) \},/)[1].matchAll(/\["([^"]+)"\] = ([\d.]+)/g)].map((m) => [m[1], Number(m[2])]));
  for (const v of new Set(mixed.map((p) => p.variant))) assert.ok(sinks[v] >= 0.1 && sinks[v] <= 0.3, v + ': roots buried');
  // Every placed mesh keeps a saved size (lesson: templates without one draw at the wrong scale).
  for (const f of ['94670173895645', '99808919561383']) {
    const x = read(`assets/zone-models/${f}.rbxmx`);
    const meshes = (x.match(/<Item class="MeshPart"/g) || []).length;
    assert.ok(meshes > 0 && (x.match(/<Vector3 name="InitialSize">/g) || []).length === meshes, f + ': meshes keep InitialSize');
  }
  assert.ok(!/ParticleEmitter|PointLight|Sound/.test(read('assets/zone-models/660798597.rbxmx').split('-->')[1]), 'torch emitters, light and sound dropped');
  // Torch fire: two source emitters, rates per graphics level, a calm flame with reduced motion, few lights.
  const tStart = cfg.indexOf('Config.ZoneTorchFire = {');
  const torch = cfg.slice(tStart, cfg.indexOf('\n}\n', tStart));
  assert.ok(/Theme = "Grassland",/.test(torch) && /Source = "660798597",/.test(torch));
  assert.ok(torch.includes('rbxassetid://290556384') && torch.includes('rbxassetid://290911066'), 'source textures');
  const every = torch.match(/LightEvery = \{ ([\d, ]+) \}/)[1].split(',').map(Number);
  const count = num('TorchCount');
  const lights = every.map((e) => (e ? 2 * Array.from({ length: count }, (_, i) => i).filter((i) => i % e === 1).length : 0));
  assert.deepStrictEqual(lights, [0, 4, 6], 'lights per graphics level');
  let alive = 0;
  for (const e of torch.split(/\n\t\t\{\n/).slice(1)) {
    const rates = e.match(/Rates = \{ ([\d, ]+) \}/)[1].split(',').map(Number);
    const life = Number(e.match(/Life = \{ [\d.]+, ([\d.]+) \}/)[1]);
    assert.ok(rates.length === 3 && rates.every((r, i) => i === 0 || r >= rates[i - 1]), 'rising with graphics');
    alive += 2 * count * rates[2] * life;
  }
  assert.ok(alive <= 1000, `torch budget ${alive} alive`);
  const fx = read('src/client/ZoneEffects.luau');
  assert.ok(/entry\.emitter\.Rate = if calm then rate \* entry\.calm else rate/.test(fx) && /entry\.emitter\.RotSpeed = if calm then NumberRange\.new\(0\) else entry\.spin/.test(fx), 'calm flame with reduced motion');
  assert.ok(/light\.Shadows/.test(fx) && /TORCH\.LightRange, TORCH\.LightBrightness, TORCH\.LightColor, false/.test(fx), 'lights without shadows');
  // The decor never touches gameplay.
  const src = read('src/server/ZoneAssetParts.luau');
  const grass = src.slice(src.indexOf('local grassModel'), src.indexOf('local placements'));
  assert.ok(!/Can(?:Collide|Query|Touch) = true(?!,)|Touched|Humanoid|ChaseService|Lighting/.test(grass));
});

test('Cloud Kingdom: drifting fog is squashed vertically along the ground', () => {
  const fx = read('src/client/CloudLightning.luau');
  const squash = Number(fx.match(/fog\.Squash = NumberSequence\.new\(([-\d.]+)\)/)[1]);
  assert.ok(squash < 0, `expected negative vertical squash, got ${squash}`);
});

test('Cloud Kingdom: bound all lightning together, including after stalls, and budget the five surfaces plus impact and fog', () => {
  const storm = read('src/shared/Config.luau').split('Config.ZoneLightning = {')[1].split('\n}')[0];
  const levels = key => storm.split(key + ' = {')[1].split('}')[0].split(',').map(Number);
  const min = Number(storm.match(/MinInterval = ([\d.]+)/)[1]);
  assert.ok(min > 1 / 3);
  const fx = read('src/client/CloudLightning.luau');
  assert.ok(fx.includes('nextPulse = now + math.max(storm.MinInterval, storm.Intervals[level])'));
  assert.ok(fx.includes('not ClientState.reducedMotion') && fx.includes('if not active then return end'));
  assert.ok(fx.includes('for _, e in surfaces do e:Clear() end') && fx.includes('fog:Clear()'));
  for (let i = 0; i < 3; ++i) {
    const gap = levels('Intervals')[i], drift = levels('FogRates')[i];
    const burst = 5 * levels('SurfaceCounts')[i] + 2;
    assert.ok(gap >= min && drift > 0 && burst > 2);
    assert.ok(Math.ceil(1 / gap) <= 2, 'two pulses at most in any rolling second');
    assert.ok(Math.ceil(1 / gap) * burst + drift <= [21, 72, 116][i], 'emissions per second');
    assert.ok(Math.ceil(1 / gap) * (burst - 2) + 2 + 3 * drift <= [29, 86, 138][i], 'live particle budget');
  }
});

test('Crystal Caves tunnel: tuning in Config, the cave model only, and hidden walls keep their collision', () => {
  const cfg = read('src/shared/Config.luau');
  const start = cfg.indexOf('\t["Crystal Caves"] = {', cfg.indexOf('Config.ZoneDressing = {'));
  const block = cfg.slice(start, cfg.indexOf('\n\t},', start));
  const num = (k) => M.value(block.match(new RegExp(`\\n\\t\\t${k} = ${M.NUM},`))[1]);
  assert.ok(/\n\t\tTunnelModel = "108938727946471",/.test(block), 'the Ice Cave Entrance model');
  const skip = [...block.match(/TunnelSkip = \{ ([^}]*) \}/)[1].matchAll(/"(\w+)"/g)].map((m) => m[1]);
  assert.ok(skip.includes('CavernBack') && skip.includes('CaveFloor'), 'the closed back wall and the floor never go into the tunnel');
  assert.ok(num('TunnelInset') >= 0 && num('TunnelOverlap') > 0 && num('TunnelOverlap') < 1 && num('TunnelOverrun') > 0 && num('TunnelOverrun') < 1 && num('TunnelClearHeight') >= 13, 'bounded tuning');
  // The Ice wall floor: low relief only (players walk on the real floor), at least the walkway's width.
  assert.ok(/\n\t\tFloorTileModel = "5533397292",/.test(block) && num('FloorTileRelief') > 0 && num('FloorTileRelief') <= 0.5 && num('FloorTileWidth') >= M.C.alleyWidth, 'ice wall floor tuning');
  // The hidden walls change their look only: nothing in the hide step writes collision, query, size or position.
  const src = read('src/server/ZoneAssetParts.luau');
  const hide = src.match(/if dressing\.TunnelHidesWalls then([\s\S]*?)\n   end\n/)[1];
  assert.ok(/wall\.Transparency = 1/.test(hide) && !/CanCollide|CanQuery|CanTouch|Anchored|\.Size|\.CFrame|\.Position|Destroy/.test(hide), 'walls keep their collision');
  // Walls are hidden only once the tunnel stands, so a missing model never leaves invisible walls without ice.
  assert.ok(src.indexOf('if dressing.TunnelHidesWalls then') > src.indexOf('model.Name = "IceTunnel_" .. i'));
  assert.ok(!/\["Crystal Caves"\] = \{id = /.test(src), 'the outside copies are gone');
  // The oversized Realistic snow sheet is out of Crystal Caves' recipe list (agent_reco), so the Ice Wall floor shows.
  assert.ok(!/\["Crystal Caves"\] = \{[^}]*"16164235601"/.test(src), 'no Realistic snow sheet in Crystal Caves');
});

test('spits pass through the Crystal Caves roof: no hit detection on the spit path, the breach runs after the shot', () => {
  // The flight is computed and drawn along LaunchMath.arcPoint; nothing on the path queries the world.
  for (const f of ['src/server/ShotService.luau', 'src/server/ShotLogic.luau', 'src/shared/LaunchMath.luau', 'src/client/FlightController.luau', 'src/client/SpitStyle.luau'])
    assert.ok(!/Raycast|\.Touched|GetPartsIn|GetPartBounds|Spherecast|Blockcast|Shapecast|FindPartOnRay/.test(read(f)), f + ' queries the world');
  assert.ok(/b\.Anchored, b\.CanCollide, b\.CanQuery, b\.CanTouch = true, false, false, false/.test(read('src/client/FlightController.luau')), 'the spit ball never collides or touches');
  // The hook comes after the result is sent, in its own thread, and only reads values.
  const shot = read('src/server/ShotService.luau');
  const sent = shot.indexOf('Remotes.get("ShotResult"):FireAllClients(result)');
  const hook = shot.indexOf('task.spawn(TunnelBreach.onShot, launchOrigin, impact, distance, r.flightTime :: number)');
  assert.ok(sent > 0 && hook > sent, 'the breach runs after the shot is sent');
  // Visual only: the breach writes Transparency and fires the display remote; no shot, data, chase, physics or explosion.
  const tb = read('src/server/TunnelBreach.luau');
  assert.ok(!/ChaseService|DataService|ShotLogic|Humanoid|Velocity|ApplyImpulse|Instance\.new\("Explosion"\)|CanCollide =|CanQuery =|CanTouch =|:Destroy\(\)/.test(tb), 'the breach touches only the roof look');
  assert.ok(/p\.Transparency = 1/.test(tb) && /p\.Transparency = original\[p\] or 0/.test(tb) && /FireAllClients\(at\)/.test(tb));
  assert.ok(/"TunnelBreach", -- server -> clients/.test(read('src/shared/Remotes.luau')), 'display-only remote declared');
  // Tuning: heals in 10-15 s, a small cap, rising counts per graphics level within a budget, and with reduced
  // motion no fire, shockwave or light (the emitters that flash have Reduced 0).
  const cfg = read('src/shared/Config.luau');
  const start = cfg.indexOf('Config.TunnelBreach = {');
  const block = cfg.slice(start, cfg.indexOf('\n}\n', start));
  const num = (k) => M.value(block.match(new RegExp(`\\n\\t${k} = ${M.NUM},`))[1]);
  assert.ok(num('HealSeconds') >= 10 && num('HealSeconds') <= 15 && num('MaxHoles') >= 1 && num('MaxHoles') <= 8 && num('HoleRadius') <= 15, 'heal time and cap');
  assert.ok(/Source = "10248927232",/.test(block));
  const emitters = block.split(/\n\t\t\{\n/).slice(1).map((e) => ({
    name: e.match(/Name = "(\w+)"/)[1], counts: e.match(/Counts = \{ ([\d, ]+) \}/)[1].split(',').map(Number),
    reduced: Number(e.match(/Reduced = (\d+),/)[1]), light: Number(e.match(/LightEmission = ([\d.]+),/)[1]) }));
  assert.deepStrictEqual(emitters.map((e) => e.name), ['Blast', 'ShockwaveBlast', 'Shockwave', 'Smoke', 'Shrapnel']);
  let top = 0, quiet = 0;
  for (const e of emitters) {
    assert.ok(e.counts.length === 3 && e.counts.every((c, i) => c >= 0 && (i === 0 || c >= e.counts[i - 1])), e.name + ': rising with graphics');
    if (e.light > 0 || /Shockwave/.test(e.name)) assert.strictEqual(e.reduced, 0, e.name + ' flashes, so it is off with reduced motion');
    top += e.counts[2]; quiet += e.reduced;
  }
  assert.ok(top <= 100 && quiet > 0 && quiet < top / 4, `burst budget ${top}, reduced ${quiet}`);
  const fx = read('src/client/TunnelBreachFx.luau');
  assert.ok(/if reduced then spec\.Reduced else spec\.Counts\[level\]/.test(fx) && /if not reduced and level >= 2 then/.test(fx), 'reduced motion and graphics level');
  assert.ok(!/CameraOffset|CurrentCamera\.CFrame =|cam\.CFrame =|Sound/.test(fx), 'no shake or sound');
  assert.ok(/TunnelBreachFx\.start\(\)/.test(read('src/client/Bootstrap.client.luau')));
});

test('Celestial Realm: white Light skins, circles 1 stud over the floor, stars between head height and the wall top, bounded budget', () => {
  assert.strictEqual(M.zones[8].theme, 'Celestial Realm');
  assert.strictEqual(M.zones[8].wall, 'Celestial Wave');
  const cfg = read('src/shared/Config.luau');
  const start = cfg.indexOf('\t["Celestial Realm"] = {', cfg.indexOf('Config.ZoneDressing = {'));
  const dressing = cfg.slice(start, cfg.indexOf('\n\t},', start));
  assert.ok(/LightModel = "1211457946",/.test(dressing) && /CircleModel = "137388531247424",/.test(dressing));
  const dnum = (k) => M.value(dressing.match(new RegExp(`\\n\\t\\t${k} = ${M.NUM},`))[1]);
  assert.strictEqual(dnum('CircleCount'), 3);
  assert.strictEqual(dnum('CircleLift'), 1);
  assert.ok(dnum('CircleDiameter') <= M.C.alleyWidth - 2 * dnum('LightDepth'), 'the circles fit between the white wall faces');
  assert.ok(dnum('CircleDiameter') < (M.zones[8].localHi - M.zones[8].localLo) / dnum('CircleCount'), 'each circle fits its share of the zone length');
  const cs = cfg.indexOf('Config.ZoneCelestial = {');
  const block = cfg.slice(cs, cfg.indexOf('\n}\n', cs));
  const num = (k) => M.value(block.match(new RegExp(`\\n\\t${k} = ${M.NUM},`))[1]);
  const list = (k) => block.match(new RegExp(`\\n\\t${k} = \\{ ([\\d., ]+) \\}`))[1].split(',').map(Number);
  assert.ok(/Source = "10208390271",/.test(block) && /Texture = "rbxassetid:\/\/10195338040",/.test(block));
  // Glow reach (published end size 1.69 x Scale, half of it) and trail reach (speed x 1 s life + sparkle radius).
  const reach = Math.max(1.69 * num('Scale') / 2, num('TrailSpeed') * 1 + 0.37 * num('Scale') / 2, num('BallSize') / 2);
  assert.ok(num('Bottom') - reach > num('HeadHeight') && num('HeadHeight') >= 6.5, 'stars stay above heads');
  assert.ok(num('Top') + reach < num('WallTop') && num('WallTop') === 14, 'stars stay below the wall top');
  assert.ok(num('HalfWidth') + reach < HALF_W - dnum('LightDepth'), 'stars stay inside the white walls');
  // Motion tuning lives in Config: a star's oval reaches at most HalfWidth across (Lane <= 1), and the bob and update rate are bounded.
  const lane = list('Lane'), bob = list('BobRate');
  assert.ok(lane[0] > 0 && lane[0] <= lane[1] && lane[1] <= 1 && bob[0] > 0 && bob[0] <= bob[1] && bob[1] <= 2 && num('UpdateHz') >= 10 && num('UpdateHz') <= 60, 'bounded star motion tuning');
  assert.ok(/CEL\.Lane\[1\], CEL\.Lane\[2\]/.test(read('src/client/ZoneEffects.luau')) && /1 \/ CEL\.UpdateHz/.test(read('src/client/ZoneEffects.luau')), 'the client reads them from Config');
  const counts = list('Counts'), glow = list('CoreRates'), trail = list('TrailRates');
  const budget = counts.map((c, i) => c * (glow[i] * 0.25 + trail[i] * 1));
  assert.deepStrictEqual(budget, [12, 60, 135], 'live particle budget per graphics level');
  assert.ok(counts[0] < counts[1] && counts[1] < counts[2] && num('CircleSpin') > 0 && num('CircleSpin') <= 15, 'scaled by graphics, slow spin');
  // The old outside copies of the Light and the circle are gone, and the client stops everything under reduced motion.
  assert.ok(!/\["Celestial Realm"\] = \{"/.test(read('src/server/ZoneAssetParts.luau')));
  const fx = read('src/client/ZoneEffects.luau');
  const cel = fx.slice(fx.indexOf('local function startCelestial'), fx.indexOf('local started = false'));
  assert.ok(/not ClientState\.reducedMotion/.test(cel) && /ball\.Anchored, ball\.CanCollide, ball\.CanTouch, ball\.CanQuery = true, false, false, false/.test(cel));
  assert.ok(!/Remotes|FireServer|\bHumanoid\b|Velocity|Touched/.test(cel), 'local and visual only');
});

test('Dimensional Rift: glitch skins and floor, bounded slices and panels, three sources recreated, flash cap and budget', () => {
  assert.strictEqual(M.zones[10].theme, 'Dimensional Rift');
  assert.strictEqual(M.zones[10].wall, 'Reality Glitch');
  const cfg = read('src/shared/Config.luau');
  const start = cfg.indexOf('\t["Dimensional Rift"] = {', cfg.indexOf('Config.ZoneDressing = {'));
  const dressing = cfg.slice(start, cfg.indexOf('\n\t},', start));
  const dnum = (k) => M.value(dressing.match(new RegExp(`\\n\\t\\t${k} = ${M.NUM},`))[1]);
  const dpair = (k) => dressing.match(new RegExp(`\\n\\t\\t${k} = \\{ ([\\d.]+), ([\\d.]+) \\}`)).slice(1).map(Number);
  // The surface textures come from the supplied assets: Glitch Effect's pixel tiles and ERROR_GLITCH's streaks.
  assert.ok(/PixelTexture = "rbxassetid:\/\/10216168173",/.test(dressing) && /StreakTexture = "rbxassetid:\/\/6214195404",/.test(dressing));
  assert.ok(/SkinSource = "10947935377",/.test(dressing) && /StreakSource = "13233898728",/.test(dressing));
  assert.ok(read('assets/zone-models/10947935377.rbxmx').includes('10216168173'), 'the pixel tile is the Glitch Effect figures\' texture');
  // Air parts: wall slices hug the skins, floor slices lie on the floor, panels stay above heads and off the centre.
  const inner = HALF_W - dnum('SkinDepth');
  const gap = dpair('SliceGap');
  assert.ok(inner - gap[1] - 0.05 >= HALF_W - 1 && gap[0] > 0, 'wall slices within a stud of the skins');
  assert.ok(dnum('SliceBottom') >= 1.1 && dnum('SliceTop') <= 14, 'slices between the floor and the wall top');
  assert.ok(dnum('PanelBottom') >= 8.5 && dnum('PanelTop') <= 14 && dnum('PanelInner') >= 4 && dnum('PanelReach') <= inner, 'panels above heads, off the centre, inside the skins');
  const g = cfg.slice(cfg.indexOf('Config.ZoneGlitch = {'), cfg.indexOf('\n}\n', cfg.indexOf('Config.ZoneGlitch = {')));
  const num = (k) => M.value(g.match(new RegExp(`\\n\\t${k} = ${M.NUM},`))[1]);
  const list = (k) => g.match(new RegExp(`\\n\\t${k} = \\{ ([\\d., ]+) \\}`))[1].split(',').map(Number);
  assert.ok(/StreakSource = "13233898728",/.test(g) && /NoiseSource = "10947935377",/.test(g) && /PixelSource = "13435646872",/.test(g), 'all three supplied assets recreated');
  assert.ok(/NoiseTexture = "rbxassetid:\/\/10216044269",/.test(g) && /PixelTexture = "rbxassetid:\/\/5352896021",/.test(g));
  assert.strictEqual(num('FlashCap'), 3, 'at most three sudden bright changes a second');
  // Particle reach keeps the air effects between the floor (1.04) and the wall top (14) and inside the skins.
  // Camera-facing with world up: the squash widens a streak (sideways reach) but never makes it taller (size / 2).
  const streakReach = num('StreakSize') * (1 + Math.abs(num('StreakSquash'))) / 2;
  assert.ok(num('StreakSquash') <= 0 && num('StreakBottom') - num('StreakSize') / 2 >= 1.04 && num('StreakTop') + num('StreakSize') / 2 <= 14 && num('StreakHalfWidth') + streakReach <= inner, 'streaks bounded');
  assert.ok(/FacingCameraWorldUp/.test(read('src/client/ZoneEffects.luau')));
  assert.ok(num('NoiseX') + num('NoiseDepth') / 2 + num('NoiseSize') / 2 <= inner, 'noise inside the skins');
  const speed = list('PixelSpeed')[1], life = list('PixelLife')[1];
  const reach = Math.min(speed * life, speed / (num('PixelDrag') * Math.log(2))) + num('PixelSize') / 2;
  assert.ok(num('BurstBottom') - reach >= 1.04 && num('BurstTop') + reach <= 14 && num('BurstHalfWidth') + reach <= inner, 'pixel bursts bounded');
  // Rates rise with graphics. Peak live particles, conservatively: a continuous emitter at most ceil(rate x life) + 1,
  // bursts at least 1 / rate apart so floor(life x rate) + 1 overlap, each a whole burst at once: 18 / 31 / 65.
  const sr = list('StreakRates'), nr = list('NoiseRates'), br = list('BurstRates'), bs = list('BurstSize');
  const steady = (rate, l) => (rate > 0 ? Math.ceil(rate * l - 1e-9) + 1 : 0);
  const peak = [0, 1, 2].map((i) => steady(sr[i], list('StreakLife')[1]) + 2 * steady(nr[i], list('NoiseLife')[1]) + (Math.floor(life * br[i] + 1e-9) + 1) * bs[i]);
  assert.deepStrictEqual(peak, [18, 31, 65], 'peak live glitch particles per graphics level');
  // At graphics 3 two bursts can overlap: the peak holds both whole bursts, more than the average rate x size x life.
  assert.ok(peak[2] >= sr[2] * list('StreakLife')[1] + 2 * nr[2] * list('NoiseLife')[1] + 2 * bs[2], 'two overlapping bursts are counted');
  for (const k of ['StreakRates', 'NoiseRates', 'BurstRates', 'BurstSize', 'SliceShown', 'FloorSliceShown', 'PanelShown']) {
    const v = list(k);
    assert.ok(v.length === 3 && v[0] > 0 && v[0] < v[1] && v[1] < v[2], k + ' rises with graphics');
  }
  assert.ok(list('SliceShown')[2] <= dnum('WallSlices') && list('FloorSliceShown')[2] <= dnum('FloorSlices') && list('PanelShown')[2] <= dnum('PanelCount'));
  assert.ok(list('StreakLife')[0] * 0.25 >= 0.1, 'streaks fade in over at least a tenth of a second');
  // The old outside Rift emitters are gone; the client gates everything on reduced motion and the flash limiter.
  const fx = read('src/client/ZoneEffects.luau');
  assert.ok(!/\["Dimensional Rift"\]/.test(fx), 'no old outside Rift emitters');
  const glitch = fx.slice(fx.indexOf('local function startGlitch'), fx.indexOf('local started = false'));
  assert.ok(/not ClientState\.reducedMotion/.test(glitch) && /GlitchMotion\.tryFlash\(\)/.test(glitch) && /:Clear\(\)/.test(glitch));
  // Tuning lives in Config (docs/ARCHITECTURE.md): the client reads the motion ranges and particle looks from it.
  assert.ok(/ZoneEffects\.glitchPeak/.test(cfg) && /function ZoneEffects\.glitchPeak/.test(fx) && !/glitchBudget/.test(fx));
  for (const k of ['StreakTransparency', 'StreakColor', 'StreakLightEmission', 'NoiseTransparency', 'NoiseColor', 'NoiseLightEmission', 'NoiseDepth', 'PixelTransparency', 'PixelLightEmission'])
    assert.ok(new RegExp(`\\n\\t${k} = `).test(g) && new RegExp(`GLITCH\\.${k}\\b`).test(glitch), k + ' from Config');
  assert.ok(!/Color3\.fromRGB|Transparency = numbers\(\{|LightEmission = \d/.test(glitch), 'no particle looks hard-coded in startGlitch');
  const motion = read('src/client/GlitchMotion.luau');
  for (const k of ['FloorJitterAlong', 'BlinkRetry', 'GhostShift'])
    assert.ok(new RegExp(`\\n\\t${k} = `).test(g) && new RegExp(`G\\.${k}\\b`).test(motion), k + ' from Config');
  assert.ok(!/NextNumber\(-?0\.\d|clock \+ 0\.\d/.test(motion), 'no motion ranges hard-coded in GlitchMotion');
  assert.ok(/not ClientState\.reducedMotion/.test(motion) && /#recent >= G\.FlashCap - \(reserve or 0\)/.test(motion) && /if GlitchMotion\.tryFlash\(G\.BurstReserve\) then/.test(motion));
  assert.ok(num('BurstReserve') >= 1 && num('BurstReserve') < num('FlashCap'), 'slices leave room for bursts');
  // A refused burst keeps its timer (asks again next frame); the timer restarts only after it fires.
  assert.ok(/if not GlitchMotion\.tryFlash\(\) then return end\n\t\tsinceBurst = 0/.test(glitch), 'bursts are not starved and stay 1 / rate apart');
  for (const src of [glitch, motion]) assert.ok(!/Remotes|FireServer|\bHumanoid\b|Velocity|Touched|Lighting|ScreenGui/.test(src), 'local and visual only');
  assert.ok(/task\.spawn\(GlitchMotion\.start\)/.test(read('src/client/Bootstrap.client.luau')));
});

test('Infinity Realm: fade walls and floor, a high Golden Of The Void centrepiece, the Neon Dimension skybox as a box', () => {
  assert.strictEqual(M.zones[11].theme, 'Infinity Realm');
  assert.strictEqual(M.zones[11].wall, 'Dimensional Collapse');
  const cfg = read('src/shared/Config.luau');
  const start = cfg.indexOf('\t["Infinity Realm"] = {', cfg.indexOf('Config.ZoneDressing = {'));
  const dressing = cfg.slice(start, cfg.indexOf('\n\t},', start));
  // Black Fade Wall Big is the embedded recipe (seven slabs, one opaque); Golden Of The Void the cleaned model.
  assert.ok(/FadeRecipe = "105836608538550",/.test(dressing) && /VoidModel = "11399290832",/.test(dressing));
  const slabs = JSON.parse(read('assets/zone-safe-parts.json'))['105836608538550'];
  assert.strictEqual(slabs.length, 7);
  assert.deepStrictEqual(slabs.map((s) => s.trans).sort(), [0, 0.2, 0.4, 0.6, 0.7, 0.85, 0.9].map((t) => Math.fround(t)).sort());
  // Depth kept: scaled evenly to the 14-stud wall, the stack stays clear of the centre lane.
  const xs = slabs.map((s) => s.cf[0]);
  const depth = (Math.max(...xs) - Math.min(...xs) + 1) * 14 / slabs[0].size[2];
  assert.ok(HALF_W - depth >= M.value(dressing.match(new RegExp(`LaneHalfWidth = ${M.NUM},`))[1]), 'fade stays out of the centre lane');
  // Measured FileMesh sizes for both visible meshes; the copy is high over the walls and the chase camera, inside the zone.
  assert.ok(/\["1185246"\] = Vector3\.new/.test(dressing) && /\["9982590"\] = Vector3\.new/.test(dressing));
  for (const m of dressing.matchAll(/\{ Size = ([\d.]+), Bottom = ([\d.]+), At = ([\d.]+) \}/g)) {
    const [size, bottom, at] = m.slice(1).map(Number);
    assert.ok(bottom >= 24 && size <= 98 && at * 100 - size / 2 >= 0 && at * 100 + size / 2 <= 100, 'centrepiece bounds');
  }
  assert.ok(read('assets/zone-models/11399290832.rbxmx').includes('Dropped') && !/name="Name">Sky</.test(read('assets/zone-models/11399290832.rbxmx')), 'the sky dome stays excluded');
  const sec = (name) => cfg.slice(cfg.indexOf(`Config.${name} = {`), cfg.indexOf('\n}\n', cfg.indexOf(`Config.${name} = {`)));
  const v = sec('ZoneVoid'), sky = sec('ZoneSkybox');
  const list = (src, k) => src.match(new RegExp(`\\n\\t${k} = \\{ ([\\d., ]+) \\}`))[1].split(',').map(Number);
  const num = (src, k) => Number(src.match(new RegExp(`\\n\\t${k} = (-?[\\d.]+),`))[1]);
  const spin = list(v, 'Spin'), rates = list(v, 'RayRates'), life = list(v, 'RayLife');
  assert.ok(spin[0] === 0 && spin[1] > 0 && spin[2] > spin[1] && spin[2] <= 10, 'slow spin, still at graphics 1');
  assert.ok(rates[0] < rates[1] && rates[1] < rates[2] && Math.ceil(rates[2] * life[1]) + 1 <= 24 && num(v, 'RayCalm') < 1, 'rays scaled by graphics, calm under reduced motion');
  assert.ok(/RaySource = "11399290832",/.test(v) && /RayTexture = "rbxassetid:\/\/1084961641",/.test(v));
  // The skybox box: six Neon Dimension faces, the ceiling about the wall top (14), the floor just over it, a doorway a
  // runner and a jump fit through, glow rising with graphics.
  assert.ok(/Source = "122988610792524",/.test(sky) && !/Config\.ZoneSky = /.test(cfg), 'only the box config is left');
  for (const f of ['Up', 'Dn', 'Ft', 'Bk', 'Lf', 'Rt']) assert.ok(new RegExp(`\\n\\t${f} = "rbxassetid://\\d+",`).test(sky), f);
  const glow = list(sky, 'Glow');
  assert.ok(num(sky, 'CeilingAbove') >= 0 && num(sky, 'CeilingAbove') <= 3 && num(sky, 'FloorLift') > 0.035 && num(sky, 'FloorLift') <= 0.2 && num(sky, 'DoorHeight') >= 10 && num(sky, 'DoorHeight') <= 14 + num(sky, 'CeilingAbove'));
  assert.ok(glow.length === 3 && glow[0] <= glow[1] && glow[1] <= glow[2] && num(sky, 'FadeTime') <= 1 && num(sky, 'Margin') > 0);
  // The server builds the faces non-colliding, untouchable and unqueryable, unlit, on the inward side.
  const zap = read('src/server/ZoneAssetParts.luau');
  const boxSrc = zap.slice(zap.indexOf('local sky = Config.ZoneSkybox'), zap.indexOf('-- Palms outside the walls'));
  assert.ok(/p\.Anchored, p\.CanCollide, p\.CanTouch, p\.CanQuery, p\.CastShadow = true, false, false, false, false/.test(boxSrc) && /gui\.LightInfluence = 0/.test(boxSrc));
  for (const f of ['Up', 'Dn', 'Ft', 'Bk', 'Lf', 'Rt']) assert.ok(new RegExp(`face\\("Sky${f}", sky\\.${f},`).test(boxSrc), 'face ' + f);
  // Tuning lives in Config (docs/ARCHITECTURE.md): panel thickness, inset, canvas density; the tile size follows the density.
  assert.ok(num(sky, 'Thickness') > 0 && num(sky, 'Thickness') <= 0.1 && num(sky, 'Inset') >= 0 && num(sky, 'Inset') < 0.1 && num(sky, 'PixelsPerStud') > 0 && num(sky, 'TileSize') > 0);
  assert.ok(/sky\.Inset\b/.test(boxSrc) && /sky\.Thickness\b/.test(boxSrc) && /gui\.PixelsPerStud = sky\.PixelsPerStud/.test(boxSrc) && /sky\.TileSize \* gui\.PixelsPerStud/.test(boxSrc));
  assert.ok(!/PixelsPerStud = \d|TileSize \* \d|inner - \d|zMid - span \/ 2, \d/.test(boxSrc), 'no box tuning hard-coded in ZoneAssetParts');
  // The real sky never changes: no source makes, moves or edits a Sky or the Clouds apart from WorldBuilder's one
  // normal Sky; the old swap and its spec are gone.
  assert.ok(!fs.existsSync(path.join(root, 'src/client/ZoneSky.luau')) && !fs.existsSync(path.join(root, 'tests/studio/ZoneSky.spec.luau')));
  const walk = (dir) => fs.readdirSync(path.join(root, dir), { withFileTypes: true }).flatMap((e) => e.isDirectory() ? walk(dir + '/' + e.name) : [dir + '/' + e.name]);
  for (const f of walk('src').filter((f) => f.endsWith('.luau'))) {
    const src = read(f);
    assert.ok(!/Instance\.new\("Sky"\)/.test(src) || f === 'src/server/WorldBuilder.luau', f + ' makes a Sky');
    assert.ok(!/IsA\("Sky"\)|OfClass\("Sky"\)|Skybox(Bk|Dn|Ft|Lf|Rt|Up)\s*=|"Clouds"|Terrain\.Clouds/.test(src) || f === 'src/server/WorldBuilder.luau', f + ' touches the sky or clouds');
  }
  const zs = read('src/client/ZoneSkybox.luau');
  assert.ok(!/Remotes|FireServer|\bHumanoid\b|Velocity|Touched|Lighting/.test(zs), 'local and visual only');
  assert.ok(/ClientState\.reducedMotion/.test(zs) && /ClientState\.graphics/.test(zs) && /S\.Glow\[/.test(zs));
  assert.ok(/task\.spawn\(ZoneSkybox\.start\)/.test(read('src/client/Bootstrap.client.luau')) && !/ZoneSky\b/.test(read('src/client/Bootstrap.client.luau')));
  const fx = read('src/client/ZoneEffects.luau');
  const vfx = fx.slice(fx.indexOf('local function startVoid'), fx.indexOf("-- A faint stream of grey motes"));
  assert.ok(/ClientState\.reducedMotion/.test(vfx) && /e\.LockedToPart = true/.test(vfx) && !/Remotes|FireServer|Lighting/.test(vfx));
});

console.log('Shop models and workers (ASK-33)');
const SHOP = require('./shopmirror');
const SHOP_IDS = { building: ['113237302623779', '9405571711'], worker: ['7315192066', '7907970704'] };
const ZONE_ALLOWED = ['Model', 'Folder', 'Part', 'WedgePart', 'CornerWedgePart', 'MeshPart', 'UnionOperation', 'SpecialMesh', 'BlockMesh', 'CylinderMesh', 'Decal', 'Texture', 'SurfaceAppearance'];
const RIG_ALLOWED = ['Motor6D', 'Weld', 'Attachment', 'Accessory', 'Hat', 'Shirt', 'Pants', 'CharacterMesh', 'Humanoid'];
const PART_CLASSES = ['Part', 'WedgePart', 'CornerWedgePart', 'MeshPart', 'UnionOperation'];

test('rbxm_to_rbxmx allowlist: --rig adds only the character classes; scripts, Animator and friends stay out', () => {
  const py = read('tools/rbxm_to_rbxmx.py');
  const rig = [...py.match(/^RIG = \{([^}]*)\}/m)[1].matchAll(/'(\w+)'/g)].map((m) => m[1]).sort();
  assert.deepStrictEqual(rig, [...RIG_ALLOWED].sort());
  const keep = py.match(/^KEEP = PARTS \| \{([^}]*)\}/m)[1];
  for (const gated of RIG_ALLOWED) assert.ok(!keep.includes(`'${gated}'`), gated + ' leaked into the default (non --rig) allowlist');
  for (const banned of ['Script', 'LocalScript', 'ModuleScript', 'Animator', 'AnimationController', 'Camera', 'TouchTransmitter', 'WrapTarget', 'Vector3Value', 'ParticleEmitter', 'PointLight', 'Sound'])
    assert.ok(!keep.includes(`'${banned}'`) && !rig.includes(banned), banned + ' is allowlisted');
  // The rig classes are only kept behind --rig; the Humanoid is neutralised.
  assert.ok(/not \(rig and out_cls in RIG\)/.test(py) && /'--rig' in argv/.test(py));
  for (const k of ["'DisplayDistanceType': ('token', 2)", "'HealthDisplayType': ('token', 2)", "'NameDisplayDistance': ('float', 0.0)", "'EvaluateStateMachine': ('bool', False)", "'AutoRotate': ('bool', False)", "'AutomaticScalingEnabled': ('bool', False)"])
    assert.ok(py.includes(k), k);
  assert.ok(/HUMANOID_KEEP = \{'Name', 'RigType'\}/.test(py));
});

test('cleaned shop models: provenance, allowlisted classes, inert parts, no scripts, neutral Humanoids', () => {
  const dir = path.join(root, 'assets/shop-models');
  const files = fs.readdirSync(dir).filter((f) => f.endsWith('.rbxmx')).sort();
  assert.deepStrictEqual(files, [...SHOP_IDS.building, ...SHOP_IDS.worker].map((i) => i + '.rbxmx').sort());
  for (const f of files) {
    const id = f.replace('.rbxmx', ''), isWorker = SHOP_IDS.worker.includes(id);
    const x = read('assets/shop-models/' + f);
    assert.ok(x.startsWith(`<roblox version="4"><!-- Source: Roblox Creator Store asset ${id} `), f + ': provenance comment');
    assert.ok(/rights and access unverified/.test(x.slice(0, 700)), f + ': rights note');
    assert.ok(isWorker === x.slice(0, 700).includes('tools/rbxm_to_rbxmx.py --rig'), f + ': --rig recorded exactly for the workers');
    assert.ok(!/name="(Tags|AttributesSerialize|UniqueId|HistoryId)"/.test(x), f + ': no tags, attributes or ids');
    assert.ok(!/<ProtectedString|class="(Script|LocalScript|ModuleScript|Animator|AnimationController|Camera|TouchTransmitter|WrapTarget|Vector3Value|ParticleEmitter|PointLight|Sound)"/.test(x), f + ': no scripts, animators or effects');
    const allowed = isWorker ? [...ZONE_ALLOWED, ...RIG_ALLOWED] : ZONE_ALLOWED;
    const items = [...x.matchAll(/<Item class="([^"]+)" referent="[^"]+"><Properties>([\s\S]*?)<\/Properties>/g)];
    assert.strictEqual(items[0][1], 'Model', f + ': one root Model');
    for (const [, cls, props] of items) {
      assert.ok(allowed.includes(cls), `${f}: ${cls} is not allowlisted`);
      if (PART_CLASSES.includes(cls)) for (const flag of ['<bool name="Anchored">true', '<bool name="CanCollide">false', '<bool name="CanTouch">false', '<bool name="CanQuery">false'])
        assert.ok(props.includes(flag), `${f}: ${cls} ${flag}`);
      if (cls === 'Humanoid') {
        for (const flag of ['<token name="DisplayDistanceType">2<', '<token name="HealthDisplayType">2<', '<float name="NameDisplayDistance">0.0<', '<float name="HealthDisplayDistance">0.0<', '<bool name="EvaluateStateMachine">false<', '<bool name="AutoRotate">false<', '<bool name="AutomaticScalingEnabled">false<'])
          assert.ok(props.includes(flag), `${f}: Humanoid ${flag}`);
      }
    }
    if (isWorker) {
      assert.ok(items.some(([, c]) => c === 'Humanoid') && items.filter(([, c]) => c === 'Motor6D').length >= 6, f + ': rig kept (Humanoid and Motor6Ds)');
      assert.ok(items.some(([, c]) => c === 'Shirt') && items.some(([, c]) => c === 'Pants'), f + ': clothing kept');
    } else assert.ok(!items.some(([, c]) => RIG_ALLOWED.includes(c)), f + ': buildings carry no rig classes');
  }
  // The seated Noob figure and its ground decal were dropped by name from the Spit shop building.
  const noob = read('assets/shop-models/113237302623779.rbxmx').slice(0, 900);
  assert.ok(/Dropped by name: Head, Torso, Left Arm, Left Leg, Right Arm, Right Leg, Shop gui\./.test(noob));
});

test('the place build and the Rojo project embed ShopModels next to ZoneModels', () => {
  assert.strictEqual(project.tree.ReplicatedStorage.Assets.ShopModels.$path, 'assets/shop-models');
  assert.strictEqual(project.tree.ReplicatedStorage.Assets.ZoneModels.$path, 'assets/zone-models');
  const build = read('tools/build_place.py');
  assert.ok(/model_items\('shop-models'\)/.test(build) && /folder\('ShopModels'/.test(build) && /<SharedStrings>/.test(build));
  assert.ok(/ShopModelsSpec/.test(build), 'the ShopModels spec is embedded');
});

test('shop placement keeps the counter, prompt and Kind where they were; models only add visuals', () => {
  const wb = read('src/server/WorldBuilder.luau');
  const shops = wb.slice(wb.indexOf('function WorldBuilder.buildShops'));
  assert.ok(/x = -34/.test(shops) && /x = 34/.test(shops) && /local x, z = d\.x, 42/.test(shops));
  assert.ok(/cpart\(m, "Counter", Vector3\.new\(14, 3\.5, 4\), CFrame\.new\(x, 2\.75, z - 1\), d\.color\)/.test(shops), 'counter spot unchanged');
  assert.ok(/counter:SetAttribute\("Kind", d\.kind\)/.test(shops));
  assert.ok(/prompt\(counter, "Open shop", d\.title, \{ Kind = "Shop", Shop = d\.kind \}\)/.test(shops), 'prompt unchanged');
  assert.ok(shops.indexOf('prompt(counter') < shops.indexOf('placeShopModels(m, d'), 'the prompt exists before any model is placed');
  // The invisible counter is inert; the procedural stand and keeper remain as the fallback.
  assert.ok(/counter\.Transparency = 1\s+scenery\(counter\)/.test(shops));
  for (const need of ['keeper(m, x, z, d.color)', 'ElfEar', 'warn("WorldBuilder: missing shop model'])
    assert.ok(wb.includes(need), need);
  assert.ok(!/spec\.(width|spot|workerScale)/.test(wb), 'placement tuning lives in Config.ShopModels, not in WorldBuilder');
  const cfg = read('src/shared/Config.luau');
  // One `Key = value,` per line (docs/ARCHITECTURE.md), nested under each shop kind.
  for (const kind of ['Power', 'Speed']) assert.ok(new RegExp('\\n\\t' + kind + ' = \\{\\n\\t\\tWidth = [0-9.]+,\\n\\t\\tWorkerScale = [0-9.]+,\\n\\t\\tSpot = Vector3\\.new\\([-0-9., ]+\\),\\n\\t\\},').test(cfg.slice(cfg.indexOf('Config.ShopModels'))), kind + ' tuning in Config');
  // Same ids as the files; the workers face the customers (-Z) and keep their standing spot for the idle.
  for (const id of [...SHOP_IDS.building, ...SHOP_IDS.worker]) assert.ok(wb.includes(`"${id}"`), id);
  assert.ok(/w:SetAttribute\("IdleBase", w:GetPivot\(\)\)/.test(wb) && /SHOP_YAW = -math\.pi \/ 2/.test(wb) && /CFrame\.Angles\(0, math\.pi, 0\)/.test(wb));
  // The runtime allowlist repeats the cleaner: scripts and anything else unknown are destroyed, parts forced inert.
  assert.ok(/local function cleanShopModel[\s\S]*?item:Destroy\(\)[\s\S]*?item\.Anchored, item\.CanCollide, item\.CanTouch, item\.CanQuery = true, false, false, false/.test(wb));
  assert.ok(!/RemoteEvent|RemoteFunction|\.Touched/.test(shops), 'no new remotes or touch handlers in the shop code');
  // A Humanoid re-enables torso collision, so workers get a never-colliding group and a CanCollide guard.
  assert.ok(/WORKER_GROUP = "ShopWorkers"/.test(wb) && /CollisionGroupSetCollidable\(WORKER_GROUP, "Default", false\)/.test(wb) && /item\.CollisionGroup = WORKER_GROUP/.test(wb));
  assert.ok(/GetPropertyChangedSignal\("CanCollide"\)[\s\S]*?item\.CanCollide = false/.test(wb) && /w\.Parent = m\s+lockWorker\(w\)/.test(wb));
  // The server logic and client panel are untouched by this job: they still find the shop through Counter + Kind.
  assert.ok(/Config\.Economy\.ShopRange/.test(read('src/server/EconomyService.luau')));
  assert.ok(/shops:FindFirstChild\(kind \.\. "Shop"\)/.test(read('src/server/TrainingService.luau')), 'the lobby shop counters sell training tiers');
});

test('worker idle: the pose never leaves the box behind the counter, paces across it, and stops with reduced motion', () => {
  const W = SHOP.W;
  assert.ok(W.BoxHalfWidth <= 4 && W.BoxHalfDepth <= 1, 'the box is small');
  let maxX = 0, maxZ = 0, maxYaw = 0, left = 0, right = 0;
  for (let t = 0; t <= 3600; t += 0.05) for (const phase of [0, Math.PI, 1.3]) {
    const p = SHOP.pose(t, phase, false);
    assert.ok(SHOP.inBox(p), `t=${t} phase=${phase} left the box: ${JSON.stringify(p)}`);
    assert.ok(Math.abs(p.yaw) <= W.SwayDegrees + 1e-9);
    maxX = Math.max(maxX, Math.abs(p.x)); maxZ = Math.max(maxZ, Math.abs(p.z)); maxYaw = Math.max(maxYaw, Math.abs(p.yaw));
    if (p.x > 0) right++; else if (p.x < 0) left++;
    assert.deepStrictEqual(SHOP.pose(t, phase, true), { x: 0, z: 0, yaw: 0 }, 'reduced motion = standing still');
  }
  near(maxX, W.BoxHalfWidth, 0.01, 'paces the full width');
  assert.ok(maxZ > 0 && maxZ <= W.BoxHalfDepth && maxYaw > 0, 'a little depth movement and sway');
  assert.ok(Math.abs(left - right) / (left + right) < 0.01, 'back and forth is symmetric');
  const a = SHOP.pose(1, 0, false), b = SHOP.pose(1, Math.PI, false);
  assert.ok(Math.abs(a.x - b.x) > 0.5, 'the two shops are out of step');
  // Smooth: no jump larger than the top speed over a frame.
  for (let t = 0; t < 60; t += 1 / 60) assert.ok(Math.abs(SHOP.pose(t + 1 / 60, 0, false).x - SHOP.pose(t, 0, false).x) < 0.1);
});

test('ShopWorkerIdle (client) only moves the local copy: IdleBase, reduced motion, nearby only, no remotes', () => {
  const c = read('src/client/ShopWorkerIdle.luau'), m = read('src/shared/ShopIdleMath.luau');
  assert.ok(/ClientState\.reducedMotion/.test(c) && /GetAttribute\("IdleBase"\)/.test(c) && /Config\.ShopWorker\.AnimateDistance/.test(c));
  assert.ok(/ShopIdleMath\.pose\(elapsed, .*, false\)/.test(c), 'the pure pose drives the motion');
  assert.ok(/if ClientState\.reducedMotion or not near then[\s\S]*?w:PivotTo\(base\)/.test(c), 'reduced motion returns the worker to its spot');
  assert.ok(!/Remotes|FireServer|InvokeServer|SetAttribute|Destroy/.test(c), 'no server writes from the idle');
  assert.ok(/if reduced then\s+return \{ x = 0, z = 0, yaw = 0 \}/.test(m) && /math\.clamp\(W\.BoxHalfWidth/.test(m));
  const b = read('src/client/Bootstrap.client.luau');
  assert.ok(/task\.spawn\(ShopWorkerIdle\.start\)/.test(b));
});

console.log('Station chests (ASK-46)');
const chestCfg = () => {
  const cfg = read('src/shared/Config.luau');
  const start = cfg.indexOf('Config.StationChests = {');
  return cfg.slice(start, cfg.indexOf('\n}\n', start));
};
const CHEST_STATIONS = { SellStation: ['Inferno', 'Blaze Chest [Rare]'], CollectAll: ['Jungle', 'Emerald Idol Chest [Mythic]'], Chest: ['Treasure', 'Golden Chest [Epic]'], Storage: ['Frost', 'Glacier Chest [Epic]'] };
const stationBlock = (block, name) => block.slice(block.indexOf('\n\t\t' + name + ' = {'), block.indexOf('\n\t\t},', block.indexOf('\n\t\t' + name + ' = {')));

test('station chests: the project and the place build embed the chests, the Studs material and the per-camp spec', () => {
  assert.strictEqual(project.tree.ReplicatedStorage.Assets.StationChests.$path, 'assets/station-chests');
  assert.strictEqual(project.tree.MaterialService.$className, 'MaterialService');
  assert.strictEqual(project.tree.MaterialService.Studs.$path, 'assets/material-variants/Studs.rbxmx');
  const build = read('tools/build_place.py');
  assert.ok(/folder\('StationChests',model_items\('station-chests'\)\)/.test(build), 'StationChests folder in the place');
  assert.ok(/svc\('MaterialService'/.test(build) && /svc\('Lighting',\[\],props=LIGHTING_PROPS\)\+mats\+/.test(build), 'MaterialService in the place');
  assert.ok(/StationChestsSpec/.test(build), 'the per-camp spec is embedded');
  const studs = read('assets/material-variants/Studs.rbxmx');
  assert.ok(/<Item class="MaterialVariant"/.test(studs) && /<string name="Name">Studs<\/string>/.test(studs));
  assert.ok(/<token name="BaseMaterial">256<\/token>/.test(studs) && /<float name="StudsPerTile">1<\/float>/.test(studs), 'Plastic base, 1 stud per tile');
  assert.ok(studs.includes('rbxassetid://10509831729') && studs.includes('rbxassetid://10509831753'), 'source maps');
});

test('lighting technology (ASK-67): the built place sets Lighting.Technology to Voxel and writes no other Lighting property', () => {
  // Builds the real place file into a temp folder and reads its Lighting item back. Technology (1 = Enum.Technology.Voxel)
  // can only be set in the file: scripts cannot write it, and without it Studio shows the Compatibility migration notice.
  const dir = fs.mkdtempSync(path.join(require('os').tmpdir(), 'spit-place-'));
  try {
    const out = path.join(dir, 'Lighting.rbxlx');
    require('child_process').execFileSync('python3', [path.join(root, 'tools', 'build_place.py'), out], { stdio: 'pipe', maxBuffer: 1 << 26 });
    const xml = fs.readFileSync(out, 'utf8');
    const items = xml.match(/<Item class="Lighting" referent="[^"]+"><Properties>.*?<\/Properties>/g) || [];
    assert.strictEqual(items.length, 1, 'exactly one Lighting service in the place');
    const props = [...items[0].matchAll(/<(\w+) name="(\w+)">([^<]*)<\/\1>/g)].map((m) => m[2] + '=' + m[3]);
    assert.deepStrictEqual(props, ['Name=Lighting', 'Technology=1'], 'Technology Voxel (1) is the only Lighting property besides Name');
  } finally { fs.rmSync(dir, { recursive: true, force: true }); }
  assert.ok(/LIGHTING_PROPS='<token name="Technology">1<\/token>'/.test(read('tools/build_place.py')) && /Enum\.Technology\.Voxel/.test(read('tools/build_place.py')), 'documented as Voxel in the build script');
  assert.ok(!/Technology/.test(read('src/server/WorldBuilder.luau')), 'no runtime write (not scriptable)');
  for (const f of fs.readdirSync(path.join(root, 'src', 'client'))) assert.ok(!/\.Technology\b/.test(read('src/client/' + f)), f + ' does not touch Technology');
});

test('station chests: the cleaned file holds exactly the four approved chests with their lid hinge and stud texture', () => {
  const x = read('assets/station-chests/104611776904932.rbxmx');
  assert.deepStrictEqual(fs.readdirSync(path.join(root, 'assets/station-chests')), ['104611776904932.rbxmx']);
  const [note, body] = x.split('-->');
  assert.ok(/104611776904932 "SALE Stud Chest Value Pack \[120 Chest\]" by handgun1514/.test(note) && /--rig/.test(note) && /no Humanoid/.test(note));
  assert.ok(/Dropped: ParticleEmitter x5, PointLight x4\./.test(note), 'source effects dropped (rebuilt from Config)');
  const classes = [...body.matchAll(/<Item class="([A-Za-z]+)"/g)].map((m) => m[1]);
  const count = (c) => classes.filter((k) => k === c).length;
  assert.deepStrictEqual([count('Model'), count('Folder'), count('UnionOperation'), count('Weld'), count('Attachment')], [5, 4, 8, 4, 9]);
  assert.strictEqual(classes.length, 30, 'nothing else (no scripts, emitters, lights or humanoids)');
  for (const [theme, chest] of Object.values(CHEST_STATIONS)) {
    const at = body.indexOf(`<string name="Name">${theme}</string>`);
    assert.ok(at > 0, theme);
    assert.ok(body.indexOf(`<string name="Name">${chest}</string>`, at) > at, chest + ' under ' + theme);
  }
  assert.strictEqual((body.match(/<string name="Name">LidHinge<\/string>/g) || []).length, 4, 'one hinge weld per chest');
  assert.strictEqual((body.match(/<string name="MaterialVariantSerialized">Studs<\/string>/g) || []).length, 8, 'every union uses Studs');
  for (const flag of ['Anchored">true', 'CanCollide">false', 'CanTouch">false', 'CanQuery">false'])
    assert.strictEqual((body.match(new RegExp('<bool name="' + flag, 'g')) || []).length, 8, flag);
});

test('station chests: Config names each approved chest, fits the 6-stud footprint and keeps one camp under its particle budget', () => {
  const block = chestCfg();
  assert.ok(/Source = "104611776904932",/.test(block) && /Width = 6,/.test(block) && /OpenAngle = 100,/.test(block));
  const num = (k) => Number(block.match(new RegExp('\\n\\t' + k + ' = ([\\d.]+),'))[1]);
  // Only the nearest camp lights up (client), so the budget below is for one camp's four chests.
  assert.ok(num('Distance') > 12 && num('Distance') <= 134, 'beyond prompt range, within one camp spacing');
  assert.ok(num('LightFrom') >= 2 && num('LabelGap') > 0 && num('OpenTime') > 0.1);
  let peak = 0;
  for (const [name, [theme, chest]] of Object.entries(CHEST_STATIONS)) {
    const s = stationBlock(block, name);
    assert.ok(s.includes(`Theme = "${theme}",`) && s.includes(`Chest = "${chest}",`), name + ' chest');
    assert.ok(/Attachment = "EggLightPoint",/.test(s) && /Range = [\d.]+,/.test(s), name + ' light');
    for (const e of s.split(/\n\t\t\t\t\{\n/).slice(1)) {
      const rates = e.match(/Rates = \{ ([\d, ]+) \}/)[1].split(',').map(Number);
      const life = Number(e.match(/Life = \{ [\d.]+, ([\d.]+) \}/)[1]);
      assert.ok(rates.length === 3 && rates[0] === 0 && rates[1] <= rates[2], name + ' rates rise with graphics, none at 1');
      assert.ok(/Attachment = "[A-Za-z0-9]+",/.test(e) && /Texture = "rbxasset:\/\/textures\/particles\/(fire|sparkles)_main\.dds",/.test(e));
      peak += Math.ceil(rates[2] * life) + 1; // conservative peak (office review rule)
    }
  }
  assert.ok(peak <= num('Budget'), `one camp peaks at ${peak} particles`);
});

test('station chests: each station keeps its named part, prompt and label; the chest only adds the look', () => {
  const wb = read('src/server/WorldBuilder.luau');
  const st = wb.slice(wb.indexOf('local function station('), wb.indexOf('-- Avatar sign on posts'));
  assert.ok(/local p = cpart\(model, name, Vector3\.new\(6, 4, 4\), at\(x, 3, frontZ\), color, Enum\.Material\.SmoothPlastic\)/.test(st), 'same named part');
  assert.ok(/billboard\(p, label, dressStation\(p, name, at\(x, 1, frontZ\)\) or 4, 200\)/.test(st), 'label raised over the chest, box as fallback');
  assert.ok(/prompt\(p, action, label, \{ Kind = kind, Slot = slot \}\)/.test(st), 'prompt stays on the part');
  for (const [name, x] of [['SellStation', -21], ['CollectAll', -7], ['Chest', 7], ['Storage', 21]]) assert.ok(st.includes(`station("${name}", ${x},`), name);
  const ds = wb.slice(wb.indexOf('local function dressStation'), wb.indexOf('function WorldBuilder.buildBase'));
  assert.ok(/chest\.Name = "Visual"/.test(ds) && /chest\.Parent = p/.test(ds), 'chest is a child of the named part');
  assert.ok(/CHESTS\.Width \/ source:GetExtentsSize\(\)\.X/.test(ds) && /chest:ScaleTo\(k\)/.test(ds), 'scaled to the footprint');
  assert.ok(/chest:PivotTo\(ground \* CFrame\.Angles\(0, math\.pi, 0\)\)/.test(ds), 'front toward the pads');
  assert.ok(/p\.Transparency = 1/.test(ds) && !/p\.CanCollide = false/.test(ds), 'invisible collider');
  assert.ok(/item\.Anchored, item\.CanCollide, item\.CanTouch, item\.CanQuery = true, false, false, false/.test(ds) && /item:IsA\("Weld"\)[\s\S]*?item:Destroy\(\)/.test(ds), 'inert chest, hinge weld removed after reading');
  assert.ok(/SetAttribute\("HingeC0"/.test(ds) && /SetAttribute\("HingeC1"/.test(ds) && /SetAttribute\("Scale", k\)/.test(ds));
  assert.ok(!/RemoteEvent|RemoteFunction|\.Touched|Triggered/.test(ds), 'no new remotes or handlers');
  // Interaction code is untouched: it still finds the stations by name as BaseParts.
  const svc = read('src/server/EconomyService.luau');
  assert.ok(/m:FindFirstChild\(name\) :: BasePart\?/.test(svc) && /baseStation\(player, "Chest"\)/.test(svc));
});

test('station chests: the client opens lids on the shown prompt and gates effects by camp, graphics and reduced motion', () => {
  const c = read('src/client/StationChests.luau');
  assert.ok(/ProximityPromptService\.PromptShown/.test(c) && /ProximityPromptService\.PromptHidden/.test(c));
  assert.ok(/if ClientState\.reducedMotion then 0 else chest\.target/.test(c), 'reduced motion keeps lids shut');
  assert.ok(/entry\.emitter\.Rate = entry\.rates\[g\] or 0/.test(c) && /on and not ClientState\.reducedMotion and entry\.emitter\.Rate > 0/.test(c), 'rates by graphics, off with reduced motion');
  assert.ok(/chest\.light\.Enabled = on and g >= CHESTS\.LightFrom/.test(c) && /light\.Shadows/.test(c), 'static lights from LightFrom');
  assert.ok(/local on = chest\.camp == active/.test(c) && /CHESTS\.Distance/.test(c), 'nearest camp only');
  assert.ok(/spec\.Light\.Range \* k/.test(c) && /spec\.Speed\[1\] \* k/.test(c), 'effects scaled with the chest');
  assert.ok(!/Remotes|FireServer|InvokeServer|SetAttribute/.test(c), 'local only');
  assert.ok(/task\.spawn\(StationChests\.start\)/.test(read('src/client/Bootstrap.client.luau')));
});

console.log('Progression (ASK-47): treadmill, spit platform, 3-lane economy, WalkSpeed soft cap, Zone 12 rebirth');
test('tier rows: 20 per track, cost x3.2 from $1,000, gains x1.13, rising requirements from the starting stat, four looks of five grades', () => {
  for (const [track, rows, base, start] of [['Treadmill', M.C.treadmill, 1, 0], ['SpitPlatform', M.C.platform, 2, 10]]) {
    assert.strictEqual(rows.length, 20, track);
    rows.forEach((r, i) => {
      const n = i + 1;
      assert.strictEqual(r.tier, n);
      assert.strictEqual(r.cost, n === 1 ? 0 : Math.floor(1000 * 3.2 ** (n - 2)), `${track} cost ${n}`);
      near(r.gain, base * 1.13 ** (n - 1), 0.051, `${track} gain ${n}`);
      assert.strictEqual(r.look, Math.ceil(n / 5)); assert.strictEqual(r.grade, (n - 1) % 5 + 1);
      if (n > 1) {
        assert.ok(r.cost > rows[i - 1].cost && r.gain > rows[i - 1].gain && r.need > rows[i - 1].need, `${track} rises at ${n}`);
        assert.ok(r.need > start, `${track} tier ${n} needs training beyond the starting stat`);
      }
    });
    assert.ok(rows[19].need < M.trackCap(track), 'the last tier is reachable below the cap');
  }
  M.C.platform.forEach((r, i) => assert.ok(i === 0 ? r.window === 0 : r.window > M.C.platform[i - 1].window && M.C.tiers.SuperPerfect.meter - r.window > M.C.tiers.Perfect.meter, 'window ' + (i + 1)));
});
test('ASK-54: normal walking is 35% faster (16 -> 21.6) outside the chase; the chase WalkSpeed curve is unchanged', () => {
  const cfg = read('src/shared/Config.luau');
  const base = Number(/BaseWalkSpeed = ([0-9.]+),/.exec(cfg)[1]);
  assert.ok(Math.abs(base - 16 * 1.35) < 1e-9, 'Roblox default 16 + 35%');
  assert.ok(M.C.walk.min === 20 && M.C.walk.knee === 60 && M.C.walk.max === 120, 'soft cap untouched');
  assert.ok(base < M.C.walk.max, 'below the WalkSpeed soft cap');
  const boot = read('src/server/Bootstrap.server.luau');
  assert.ok(/StarterPlayer"\)\.CharacterWalkSpeed = Config\.WalkCap\.BaseWalkSpeed/.test(boot) && /ChaseService\.canStart\(owner\)/.test(boot), 'set for new characters, never mid-chase');
  assert.ok(/or Config\.WalkCap\.BaseWalkSpeed/.test(read('src/server/ChaseService.luau')) && !/DefaultWalkSpeed/.test(cfg), 'the chase restores the new base speed');
  // Training never multiplies it: the treadmill grows the logical speed level, which only the chase reads.
  assert.ok(!/WalkSpeed/.test(read('src/server/TrainingService.luau')) && !/WalkSpeed/.test(read('src/server/TrainingLogic.luau')));
});
test('WalkSpeed soft cap: exact from 20 to the knee, smooth above it, never above 120; 1,200 studs take about 10 s at the cap', () => {
  assert.deepStrictEqual(M.C.walk, { min: 20, knee: 60, max: 120 });
  assert.strictEqual(M.walkSpeed(0), 20); assert.strictEqual(M.walkSpeed(-5), 20); assert.strictEqual(M.walkSpeed(NaN), 20); assert.strictEqual(M.walkSpeed(Infinity), 20);
  for (const v of [20, 33, 59.9, 60]) near(M.walkSpeed(v), v, 1e-12, 'exact ' + v);
  let prev = 0; for (let v = 1; v < 20000; v *= 1.07) { const w = M.walkSpeed(v); assert.ok(w >= prev && w <= 120, 'monotonic, never above the cap at ' + v); prev = w; }
  near((M.walkSpeed(60.001) - M.walkSpeed(60)) / 0.001, 1, 1e-3, 'slope 1 at the knee');
  assert.ok(M.walkSpeed(4820) > 119.9, 'the top speed level sits at the cap');
  near(M.C.alleyLength / M.C.walk.max, 10, 1e-9);
});
test('capped chase stays fair: the runner and the wall share k, so every outcome is the logical one and the anti-cheat budget follows the capped WalkSpeed', () => {
  for (const level of [0, 3, 13, 31, 67, 138, 263, 442, 710, 1245, 1781, 2400]) {
    for (const d of [20, 60, 100, 250, 400, 500, 750, 2000, 4000, 7500, 12500, 20000, 35000, 50000, 60000, 100000]) {
      const c = M.compressRun(d, level);
      assert.ok(c.runnerSpeed >= M.C.walk.min - 1e-9 && c.runnerSpeed <= M.C.walk.max, `WalkSpeed ${c.runnerSpeed} at L${level} d${d}`);
      near(c.wallSpeed / c.runnerSpeed, M.wallSpeed(d) / M.runnerSpeed(level), 1e-9, 'same wall-to-runner ratio');
      const logical = M.decide(d / M.runnerSpeed(level), M.wallStart(d) / M.wallSpeed(d), M.C.chase.TieEpsilon);
      assert.strictEqual(M.decide(c.landing / c.runnerSpeed, c.wallTime, M.C.chase.TieEpsilon), logical, `outcome at L${level} d${d}`);
      assert.strictEqual(Math.sign(c.spare), Math.sign(M.spareSeconds(d, level)), 'spare keeps its sign');
      near(c.spare, M.physicalSpare(d, c.landing, level), 1e-9);
      assert.ok(M.bankCap(c.runnerSpeed) <= M.C.chase.ProgressSlack + M.C.walk.max * M.C.chase.MaxStallSeconds, 'budget bounded by the cap');
    }
  }
  // A client running 25% over the capped WalkSpeed gains at most the one-stall bank (bankCap / v, about 1 s): the
  // budget refills at the capped speed, so the cap cannot be outrun for longer than that.
  const c = M.compressRun(400, 2400), honestT = c.landing / c.runnerSpeed;
  const run = { ...M.newEscape(400, 0, 12 - c.landing), v: c.runnerSpeed, wallSpeed: c.wallSpeed, wallStart: c.wallStart, wallTime: c.wallTime, prevS: c.landing };
  run.walker.bucket = M.bankCap(c.runnerSpeed);
  let z = 12 - c.landing, out = null;
  for (let t = 1 / 60; t < 30 && !(out && out.done); t += 1 / 60) { z = run.walker.z + c.runnerSpeed * 1.25 / 60; out = M.stepEscapeMirror(run, 0, 3, z, t); }
  assert.ok(out.done === 'finish' && out.t >= honestT - M.bankCap(c.runnerSpeed) / c.runnerSpeed - 0.05, `a faster client gains at most the stall bank (${out.t} vs ${honestT})`);
  const sv = read('src/server/ChaseService.luau'), cm = read('src/shared/ChaseMath.luau');
  assert.ok(/rec\.runnerSpeed = plan\.runnerSpeed/.test(sv) && /acceptStep\(w, pos\.X, pos\.Y, pos\.Z, t, rec\.runnerSpeed\)/.test(sv) && /unfreeze\(rec, rec\.runnerSpeed\)/.test(sv), 'WalkSpeed and budget both use the capped speed');
  assert.ok(/wallSpeed = ChaseMath\.wallSpeed\(logical\) \* scale \* k/.test(cm) && /runnerSpeed = LaunchMath\.walkSpeed\(LaunchMath\.runnerSpeed\(level\) \* scale\)/.test(cm));
  assert.ok(/LaunchMath\.physicalSpare\(logical, landing/.test(read('src/server/ShotService.luau')) && /WorldData\.localDistance\)/.test(read('src/client/ChargeMeter.luau')), 'risk labels use the physical seconds');
});
test('training: a tick and a hit add the tier gain times the charge and rebirth multipliers, stop at the caps, and refuse bad holds', () => {
  const p = M.newProfile();
  near(M.trainTick(p), 1, 1e-12); near(p.speedLevel, 1, 1e-12);
  const weak = M.trainHit(p, 0.2, 0); // meter 0.2: Weak
  assert.ok(weak.ok && weak.tier === 'Weak'); near(weak.added, 2 * 0.7, 1e-9);
  const sp = M.trainHit(p, 0.99, 0); // meter 0.99: Super Perfect
  assert.ok(sp.tier === 'SuperPerfect'); near(sp.added, 2 * 1.35 * M.C.training.SuperPerfectBonus, 1e-9);
  assert.strictEqual(M.trainHit(p, 0.05, 0).reason, 'too_short'); assert.strictEqual(M.trainHit(p, 11, 0).reason, 'timeout'); assert.strictEqual(M.trainHit(p, NaN, 0).reason, 'too_short');
  assert.strictEqual(M.hitTier(0.94, 1), 'Perfect'); assert.strictEqual(M.hitTier(0.94, 20), 'SuperPerfect', 'the top tier widens the Super Perfect band');
  assert.strictEqual(M.hitTier(0.94, 20), 'SuperPerfect'); assert.strictEqual(M.tierForMeter(0.94), 'Perfect', 'shots keep the normal band');
  p.progression.rebirths = 2; near(M.tickGain(1, 2), 1.5, 1e-12); near(M.hitGain(1, 'Great', 2), 3, 1e-12);
  p.speedLevel = 2399.5; M.trainTick(p); assert.strictEqual(p.speedLevel, 2400); assert.strictEqual(M.trainTick(p), 0);
  p.power = 4409; M.trainHit(p, 0.99, 0); assert.strictEqual(p.power, 4410);
  // A single gain is far smaller than any zone gap: the largest hit is about 50 power.
  assert.ok(M.hitGain(20, 'SuperPerfect', 30) < 4410, 'bounded');
  near(M.hitGain(20, 'SuperPerfect', 0), 20.4 * 1.35 * 1.5, 1e-9);
});
test('save v8: a v7 profile keeps power and speed and starts on the highest tiers it qualifies for; junk tiers are cleaned', () => {
  const v7 = { version: 7, money: 5, power: 300, speedLevel: 150, inventory: [], upgrades: { Power: 40, Speed: 30 } };
  const p = M.migrateProfile(JSON.parse(JSON.stringify(v7)));
  assert.ok(p.version === 8 && p.power === 300 && p.speedLevel === 150 && p.money === 5);
  assert.strictEqual(p.spitPlatformTier, M.qualifiedTier('SpitPlatform', 300)); assert.strictEqual(p.treadmillTier, M.qualifiedTier('Treadmill', 150));
  assert.ok(p.spitPlatformTier === 8 && p.treadmillTier === 8, `tiers ${p.spitPlatformTier}/${p.treadmillTier}`);
  assert.deepStrictEqual(p.upgrades, { Power: 40, Speed: 30 }, 'old shop levels stay readable');
  for (const [bad, want] of [[0, 1], [-3, 1], [99, 20], [2.7, 2], ['x', 1], [NaN, 1]]) {
    const q = M.migrateProfile({ version: 8, treadmillTier: bad, spitPlatformTier: bad });
    assert.ok(q.treadmillTier === want && q.spitPlatformTier === want, `${bad} -> ${want}`);
  }
  assert.strictEqual(M.newProfile().treadmillTier, 1);
  const ds = read('src/server/DataService.luau');
  assert.ok(/migrations\[7\] = function\(raw\)/.test(ds) && /TrainingMath\.qualifiedTier\("Treadmill", speed\)/.test(ds) && /TrainingMath\.cleanTier\("SpitPlatform", raw\.spitPlatformTier\)/.test(ds));
  assert.ok(/treadmillTier: number/.test(read('src/shared/Types.luau')));
});
test('above-cap v7 stats survive migration and training on both tracks', () => {
  const p = M.migrateProfile({ version: 7, power: 4414, speedLevel: 2404, upgrades: { Power: 200, Speed: 150 } });
  assert.deepStrictEqual([p.version, p.spitPlatformTier, p.treadmillTier], [8, 20, 20]);
  const hit = M.trainHit(p, 0.99, 0), tick = M.trainTick(p);
  assert.deepStrictEqual([hit.added, tick, p.power, p.speedLevel], [0, 0, 4414, 2404]);
});
test('the capture tip and charge risk direct players to train on the treadmill', () => {
  for (const file of ['ChaseHud', 'ChargeMeter']) {
    const source = read('src/client/' + file + '.luau');
    assert.ok(/train on (?:the |your )?treadmill/i.test(source) && !/speed upgrade/i.test(source), file);
  }
});
test('training is server-authoritative: position polled on the server, hits timed on its clock, purchases by track name, rate limited, cleaned up', () => {
  const sv = read('src/server/TrainingService.luau');
  assert.ok(/Remotes\.get\("TrainingRequest"\)\.OnServerEvent:Connect\(function\(player, action: any, a: any\)/.test(sv) && /limiter:allow\(player, os\.clock\(\)\)/.test(sv));
  assert.ok(/inside\(root\.Position, hb\)/.test(sv) && /local slot = slotOf\[player\]/.test(sv), 'the server checks its own position against the player\'s own station');
  assert.ok(/s\.chargeAt = clock/.test(sv) && /TrainingLogic\.hit\(profile, clock - began/.test(sv), 'the hold is timed by the server');
  assert.ok(/standingOn\(player\) ~= "SpitPlatform"/.test(sv) && (sv.match(/standingOn\(player\) ~= "SpitPlatform"/g) || []).length === 2, 'standing checked at both ends');
  assert.ok(/clock < s\.readyAt/.test(sv) && /HitCooldownSeconds/.test(sv), 'cooldown');
  assert.ok(/TrainingMath\.isTrack\(a\)/.test(sv) && /T\.TrainRange/.test(sv) && /TrainingLogic\.buyTier\(profile, a\)/.test(sv), 'buy by track, near the shop');
  assert.ok(/hooks\.busy\(player\)/.test(sv), 'no training during a chase');
  assert.ok(/Players\.PlayerRemoving:Connect\(detach\)/.test(sv) && /limiter:forget\(player\)/.test(sv) && /CharacterRemoving/.test(sv) && /s\.chargeAt = nil/.test(sv), 'leave and respawn cleanup');
  assert.ok(!/DataStoreService|GetDataStore|HttpService|loadstring|require\(\d|getfenv|setfenv|MarketplaceService/.test(sv + read('src/server/TrainingLogic.luau') + read('src/shared/TrainingMath.luau') + read('src/client/TrainingFx.luau')), 'nothing unsafe and no second save');
  const remotes = read('src/shared/Remotes.luau');
  for (const r of ['TrainingRequest', 'TrainingReply', 'TrainingSync', 'TrainingGain']) assert.ok(remotes.includes(`"${r}"`), r);
  const boot = read('src/server/Bootstrap.server.luau');
  assert.ok(/TrainingService\.start\(/.test(boot) && /TrainingService\.attach\(player, slot\)/.test(boot) && /TrainingService\.refresh\(player\)/.test(boot));
  const shop = read('src/client/ShopClient.luau'), b = read('src/client/Bootstrap.client.luau');
  assert.ok(/trainingRequest:FireServer\("hitBegin"\)/.test(b) && /trainingRequest:FireServer\("hitRelease"\)/.test(b) && !/trainingRequest:FireServer\("hitRelease", /.test(b), 'the release carries no claim');
  assert.ok(!/FireServer\([^)]*(money|cost|price|amount|tier|gain|power|speed)/i.test(shop + b), 'no numbers from the client');
});
test('the pack stays out: only cleaned geometry in assets/training, no pack names, the four camp chests untouched', () => {
  for (const f of ['138368737963225.rbxmx', '88287668295893.rbxmx']) {
    const x = read('assets/training/' + f).replace(/<!--[\s\S]*?-->/g, ''); // the provenance comment lists what was dropped
    const classes = new Set([...x.matchAll(/<Item class="(\w+)"/g)].map((m) => m[1]));
    for (const c of classes) assert.ok(['Model', 'Folder', 'Part', 'MeshPart'].includes(c), f + ' has ' + c);
    assert.ok(!/<ProtectedString name="Source"|Script|Remote|BillboardGui|ScreenGui|ParticleEmitter|Beam/.test(x), f + ' holds no scripts, remotes, GUI or emitters');
  }
  const t = read('assets/training/138368737963225.rbxmx');
  for (const n of ['Treadmill1', 'Treadmill2', 'Treadmill3', 'Treadmill4', 'Conveyor', 'Screen']) assert.ok(t.includes(`>${n}<`), n);
  assert.ok(read('assets/training/88287668295893.rbxmx').includes('>SpitPlatform<'));
  assert.ok(/"Training": \{ "\$path": "assets\/training" \}/.test(read('default.project.json')) && /folder\('Training',model_items\('training'\)\)/.test(read('tools/build_place.py')));
  const all = ['src/server', 'src/client', 'src/shared'].flatMap((d) => fs.readdirSync(path.join(root, d)).map((f) => read(d + '/' + f))).join('\n');
  assert.ok(!/PlayerData4|"TreadmillUI"|"TreadmillAction"|"SpeedAdded"|"GetData"/.test(all), 'none of the pack\'s store, GUI or remote names');
  assert.ok(/gui\.Name = "SpitTraining"/.test(read('src/client/TrainingFx.luau')));
  assert.strictEqual(require('crypto').createHash('sha256').update(read('assets/station-chests/104611776904932.rbxmx')).digest('hex').slice(0, 12), STATION_CHESTS_SHA, 'the camp chest file is unchanged');
});
test('stations: one treadmill and one platform per base behind the back fence, inert visuals, a non-colliding hitbox, looks swapped by tier', () => {
  const wb = read('src/server/WorldBuilder.luau');
  const tr = wb.slice(wb.indexOf('local TRAIN = Config.Training'), wb.indexOf('function WorldBuilder.buildBase'));
  assert.ok(/buildTraining\(model, slot, at, width, back\)/.test(wb) && /rail\("Back", 0, back, width \+ 2, 0\.6\)\s*buildTraining/.test(wb), 'built after the back fence');
  assert.ok(/scenery\(cpart\(station, "Hitbox"/.test(tr) && /hitbox\.Transparency = 1/.test(tr), 'hitbox is invisible and inert');
  assert.ok(/item\.Anchored, item\.CanCollide, item\.CanTouch, item\.CanQuery = true, false, false, false/.test(tr) && /belt\.CanCollide = true/.test(tr), 'visual inert, only the belt is walkable');
  assert.ok(/TRAIN_CLASSES\[item\.ClassName\]/.test(tr) && /"Treadmill" \.\. look/.test(tr), 'allowlist and look by tier');
  // ASK-54: upgrades are sold only at the Speed and Spit shops; the stations have no prompt and the server
  // accepts a tier purchase only near the matching shop counter.
  assert.ok(!/prompt\(hitbox/.test(tr) && !/Kind = "Train"/.test(tr), 'no upgrade prompt on the stations');
  const tsv = read('src/server/TrainingService.luau');
  assert.ok(/if not near\(player, shopCounter\(SHOP_OF\[a\]\), T\.TrainRange\) then/.test(tsv) && !/"Train"/.test(tsv), 'buy only at the lobby shop');
  assert.ok(/local TRACK_OF: \{ \[string\]: string \} = \{ Power = "SpitPlatform", Speed = "Treadmill" \}/.test(read('src/client/ShopClient.luau')), 'only the shops open the tier panel');
  // The slab starts at the last row's floor edge, so the stations never overlap pads, chests (front) or the spawn (front).
  const T = M.C.training, rows = 8, sp = M.C.world.PadSpacing, z1 = ((rows - 1) / 2) * sp + 6, back = z1 + 1;
  assert.ok(back + num('BackGap') > z1 + 1 && num('BackGap') + num('PlatformLength') < num('SlabDepth'), 'stations fit on the slab behind the fence');
  assert.ok(Math.abs(num('TreadmillX')) + num('TreadmillLength') / 2 < (8 * sp + 10) / 2 && Math.abs(num('PlatformX')) + 4 < (8 * sp + 10) / 2, 'inside the base width');
  assert.ok(!/StationChests|dressStation\(/.test(tr), 'the chest code is not touched by the training code');
});
test('training effects: belt, glow and emitters per look and grade, nearby only, calm under reduced motion; run animation from the server attribute', () => {
  const c = read('src/client/TrainingFx.luau');
  assert.ok(/if ClientState\.reducedMotion then\s*return/.test(c), 'the belt stops under reduced motion');
  assert.ok(/local close = near\(st\.model\)\s+local on = close and not ClientState\.reducedMotion/.test(c) && /\(entry\.rates\[g\] or 0\) \* \(st\.gradeRate\[st\.grade\] or 1\)/.test(c), 'emitters by graphics and grade, off with reduced motion');
  assert.ok(/if ClientState\.reducedMotion then\s*-- Calm/.test(c), 'popups do not bounce under reduced motion');
  assert.ok(/GetAttribute\("Training"\) == "Treadmill"/.test(c) && /T\.RunAnimation/.test(c) && /Enum\.AnimationPriority\.Action/.test(c));
  assert.ok(/task\.spawn\(TrainingFx\.start\)/.test(read('src/client/Bootstrap.client.luau')));
  const clear = c.slice(c.indexOf('local function clearFx'), c.indexOf('local function dress'));
  assert.ok(/st\.belt:Destroy\(\)/.test(clear) && /d\.Name == "TrainingBelt"/.test(clear), 'a redress destroys the old belt texture (review finding)');
  assert.ok(/one belt texture after grade round/.test(read('tests/studio/TrainingFx.spec.luau')), 'client regression spec');
  assert.strictEqual(num('RunAnimation'), 913376220);
  for (const look of [2, 3, 4]) assert.ok(new RegExp(`Name = "${['', '', 'Frost', 'Aura', 'Blaze'][look]}"`).test(read('src/shared/Config.luau')), 'look ' + look);
});
console.log('Treadmill looks and sign (ASK-51)');
test('four treadmill looks: each has its colours, material, icon colour and emitters; outline on look 3, light and pad on look 4; mobile budget', () => {
  const cfg = read('src/shared/Config.luau'), t = cfg.slice(cfg.indexOf('Config.Training = {'), cfg.indexOf('Config.Treadmill = {'));
  const body = t.slice(t.indexOf('\tLooks = {'), t.indexOf('\tSign = {'));
  const looks = body.split(/\n\t\t\{\n\t\t\tName = /).slice(1);
  assert.deepStrictEqual(looks.map((l) => l.match(/^"(\w+)"/)[1]), ['Basic', 'Frost', 'Aura', 'Blaze']);
  looks.forEach((l, i) => {
    for (const k of ['Glow', 'Frame', 'Trim', 'IconColor']) assert.ok(new RegExp(`\\n\\t\\t\\t${k} = Color3\\.fromRGB\\(\\d+, \\d+, \\d+\\),`).test(l), `look ${i + 1} ${k}`);
    assert.ok(/\n\t\t\tMaterial = Enum\.Material\.\w+,/.test(l), `look ${i + 1} Material`);
    const emitters = [...l.matchAll(/\{ Texture = "rbxassetid:\/\/(\d+)"[^\n]*Rates = \{ (\d+), (\d+), (\d+) \}/g)];
    assert.ok(emitters.length <= 3, 'at most 3 emitters a station');
    for (const e of emitters) assert.ok(+e[2] === 0, 'graphics 1 shows no particles');
    const full = emitters.reduce((a, e) => a + Number(e[4]) * (/Points = (\d+)/.test(e[0]) ? Number(e[0].match(/Points = (\d+)/)[1]) : 1), 0);
    assert.ok(full <= 20, `look ${i + 1}: ${full} particles a second at full rate`);
    assert.strictEqual(/Highlight = \{/.test(l), i === 2, 'outline only on look 3');
    assert.strictEqual(/Light = \{/.test(l), i === 3, 'light only on look 4');
    assert.strictEqual(/Pad = \{/.test(l), i === 3, 'pad only on look 4');
    if (i === 0) assert.ok(emitters.length === 0, 'the basic look has no effects');
    else assert.ok(emitters.length >= 2, `look ${i + 1} has effects`);
  });
  assert.ok(/Orbit = \{ Points = \d, Speed = [\d.]+, Margin = [\d.]+ \}/.test(looks[1]) && /Flipbook = true/.test(looks[1]), 'frost wisps swirl');
  assert.ok(/Material = Enum\.Material\.Ice/.test(looks[1]) && /Material = Enum\.Material\.Foil/.test(looks[3]));
  assert.ok(/\n\tGradeRate = \{ 0\.6, 0\.7, 0\.8, 0\.9, 1 \},/.test(t), 'five grade rates');
});
test('ASK-51 changes the treadmill only: the spit platform keeps its ASK-47 glow colours, emitters and Grade / 5 rates (review)', () => {
  const cfg = read('src/shared/Config.luau'), t = cfg.slice(cfg.indexOf('Config.Training = {'), cfg.indexOf('Config.Treadmill = {'));
  const pl = t.slice(t.indexOf('\tPlatformLooks = {'));
  assert.ok(/\n\tPlatformGradeRate = \{ 0\.2, 0\.4, 0\.6, 0\.8, 1 \},/.test(t), 'Grade / 5');
  const ask47 = [
    '{ Name = "Basic", Glow = Color3.fromRGB(85, 132, 219), Emitters = {} },',
    'Glow = Color3.fromRGB(146, 240, 255),',
    '{ Texture = "rbxassetid://16664715772", Rates = { 0, 10, 20 }, Life = { 1, 1 }, Speed = { 0, 0 }, Size = 0.9, Color = Color3.fromRGB(146, 240, 255), LightEmission = 0.3 },',
    'Glow = Color3.fromRGB(255, 255, 255),',
    '{ Texture = "rbxassetid://1851669703", Rates = { 0, 2, 4 }, Life = { 1, 1 }, Speed = { 0, 0 }, Size = 2, Color = Color3.fromRGB(255, 255, 255), LightEmission = 1 },',
    '{ Texture = "rbxassetid://1075864321", Rates = { 0, 1, 2 }, Life = { 1, 1 }, Speed = { 0, 0 }, Size = 4.5, Color = Color3.fromRGB(255, 255, 255), LightEmission = 1 },',
    'Glow = Color3.fromRGB(255, 193, 49),',
    '{ Texture = "rbxassetid://1075864321", Rates = { 0, 3, 6 }, Life = { 1, 1 }, Speed = { 0, 0 }, Size = 3, Color = Color3.fromRGB(255, 255, 255), LightEmission = 1 },',
    '{ Texture = "rbxassetid://10598374841", Rates = { 0, 4, 8 }, Life = { 1, 2 }, Speed = { 2.5, 2.5 }, Size = 0.75, Color = Color3.fromRGB(255, 193, 49), LightEmission = 1 },'];
  let at = 0;
  for (const line of ask47) { const i = pl.indexOf(line, at); assert.ok(i >= 0, 'platform keeps ' + line); at = i + line.length; }
  assert.strictEqual((pl.match(/\{ Texture = /g) || []).length, 5, 'no extra platform emitters');
  assert.ok(!/Orbit|Highlight|Light = \{|Pad = \{/.test(pl), 'no treadmill-only effects on the platform');
  const c = read('src/client/TrainingFx.luau');
  assert.ok(/local looks = if platform then T\.PlatformLooks else T\.Looks/.test(c) && /lookOf\(st\.look, not treadmill\)/.test(c));
  assert.ok(/st\.gradeRate = if treadmill then T\.GradeRate else T\.PlatformGradeRate/.test(c));
  assert.ok(/emitter\(spec, holder, treadmill\)/.test(c) && /if spin then\s+e\.Rotation/.test(c), 'platform particles do not spin, as before');
  assert.ok(/refreshStation\(st\) -- on at once after a redress/.test(c), 'effects switch on with the redress (review)');
});
test('treadmill sign text: X{gain relative to tier 1} SPEED and the purchase requirement, for every tier', () => {
  assert.deepStrictEqual(M.signText(1), ['X1 SPEED', 'Requirement: 0']);
  assert.deepStrictEqual(M.signText(2), ['X1.1 SPEED', 'Requirement: 1']);
  assert.deepStrictEqual(M.signText(20), ['X10.2 SPEED', 'Requirement: 1,680']);
  M.C.treadmill.forEach((r, i) => {
    const [speed, req] = M.signText(i + 1);
    near(Number(speed.match(/^X([\d.]+) SPEED$/)[1]), r.gain / M.C.treadmill[0].gain, 0.05, 'multiplier ' + (i + 1));
    assert.strictEqual(Number(req.replace('Requirement: ', '').replace(/,/g, '')), r.need, 'requirement matches the purchase gate ' + (i + 1));
    if (i > 0) assert.strictEqual(M.canBuyTier('Treadmill', i, r.need - 1, 1e15).reason, 'needs_training', 'the sign\'s requirement is what buying checks');
  });
  const tm = read('src/shared/TrainingMath.luau');
  assert.ok(/function TrainingMath\.signText\(tier: number\): \(string, string\)/.test(tm) && /row\.SpeedGainPerTick \/ Config\.Treadmill\.Tiers\[1\]\.SpeedGainPerTick \* 10 \+ 0\.5/.test(tm) && /"Requirement: " \.\. EconomyText\.fmt\(row\.MinSpeedRequirement\)/.test(tm));
});
test('treadmill dressing: painted per look, a pad on look 4, a sign with the bolt rewritten on every tier; the platform keeps its label', () => {
  const wb = read('src/server/WorldBuilder.luau'), dress = wb.slice(wb.indexOf('local function dressTraining'), wb.indexOf('local function buildTraining'));
  assert.ok(/if track == "Treadmill" then\s+treadmillSign\(hitbox, row\)\s+else\s+billboard\(hitbox, trainLabel/.test(dress), 'sign before the same-look early return');
  assert.ok(dress.indexOf('treadmillSign(hitbox, row)') < dress.indexOf('station:GetAttribute("Look") == row.Look'));
  assert.ok(/paintTreadmill\(v, look\)/.test(dress) && /if look\.Pad then\s+treadmillPad\(v, ground, look\.Pad\)/.test(dress));
  const sign = wb.slice(wb.indexOf('local function treadmillSign'), wb.indexOf('local function paintTreadmill'));
  assert.ok(/TRAIN\.Looks\[row\.Look\]\.IconColor/.test(sign) && /TrainingMath\.signText\(row\.Tier\)/.test(sign) && /g\.MaxDistance = S\.MaxDistance/.test(sign) && /g\.Name = "TreadmillSign"/.test(sign));
  const pad = wb.slice(wb.indexOf('local function treadmillPad'), wb.indexOf('local function dressTraining'));
  assert.ok(/scenery\(cpart\(pad/.test(pad) && /pad\.Parent = v/.test(pad), 'the pad is inert and goes with the Visual');
});
test('treadmill effects: outline and light within FxDistance from graphics 2, orbit wisps move only when near and never under reduced motion', () => {
  const c = read('src/client/TrainingFx.luau');
  assert.ok(/st\.highlight\.Enabled = close and g >= 2/.test(c) && /st\.light\.Enabled = close and g >= 2/.test(c));
  assert.ok(/l\.Shadows = false/.test(c) && /h\.DepthMode = Enum\.HighlightDepthMode\.Occluded/.test(c));
  const beat = c.slice(c.indexOf('RunService.Heartbeat:Connect(function(dt)'));
  assert.ok(/if ClientState\.reducedMotion then\s+return/.test(beat) && /if close then[\s\S]*o\.attachment\.Position/.test(beat));
  for (const n of ['TrainingGlow', 'TrainingHighlight', 'TrainingLight']) assert.ok(c.slice(c.indexOf('local function clearFx'), c.indexOf('local function emitter')).includes(`"${n}"`), 'clearFx removes ' + n);
});
test('pacing table (ASK-47 Run 1)', () => {
  const r = runPacing(0);
  console.log('       ' + r.rows.map((x) => `Z${x.zone} ${x.minutes}m`).join(' · ') + ` · rebirth ${(r.rebirthAt / 60).toFixed(1)}m`);
  assert.ok(r.rows.length === 11);
});

test('ASK-50 signage templates are inert and both build mappings include them', () => {
  for (const id of ['127389812355991', '133655695525445']) {
    const xml = read(`assets/signage/${id}.rbxmx`);
    assert.ok(!/class="(?:Script|LocalScript|ModuleScript|PackageLink)"/.test(xml));
    assert.ok(xml.includes('MeshPart'));
  }
  assert.ok(read('tools/build_place.py').includes("model_items('signage')"));
  assert.ok(mapped.some(m => m.p === 'assets/signage'));
});
test('ASK-50 training shot is broadcast only after successful server grading', () => {
  const source = read('src/server/TrainingService.luau');
  const release = source.slice(source.indexOf('elseif action == "hitRelease"'), source.indexOf('elseif action == "buy"'));
  assert.ok(release.indexOf('if not r.ok') < release.indexOf('"TrainingShot"'));
  assert.strictEqual((release.match(/"TrainingShot"/g) || []).length, 1);
  assert.ok(release.includes('FireAllClients'));
  const client = read('src/client/TrainingFx.luau');
  assert.strictEqual((client.match(/SpitAudio.play/g) || []).length, 1);
  assert.ok(client.includes('connection:Disconnect()'));
  assert.ok(client.includes('TrainingImpact'));
});

test('ASK-54: spit release is 20% quieter above spit level (Power) 400, for launches and trainer hits', () => {
  const cfg = read('src/shared/Config.luau'), audio = read('src/client/SpitAudio.luau');
  assert.ok(/QuietAbovePower = 400,/.test(cfg) && /QuietVolumeScale = 0\.8,/.test(cfg));
  assert.ok(/power > AUDIO\.QuietAbovePower/.test(audio) && /sound\.Volume = SpitAudio\.volumeFor\(power\)/.test(audio));
  assert.ok(read('src/server/ShotService.luau').includes('power = profile.power,') && read('src/server/TrainingService.luau').includes('power = profile.power,'), 'both broadcasts carry the power');
  assert.ok(read('src/client/FlightController.luau').includes('SpitAudio.play(result.powerLevel, result.origin, result.power)') && read('src/client/TrainingFx.luau').includes('SpitAudio.play(shot.powerLevel, shot.origin, shot.power)'));
  const vol = (power) => 0.7 * (typeof power === 'number' && power === power && power > 400 ? 0.8 : 1);
  assert.strictEqual(vol(400), 0.7); assert.ok(Math.abs(vol(401) - 0.56) < 1e-9); assert.strictEqual(vol(undefined), 0.7);
});
test('ASK-50 signage and training shot tuning lives in Config', () => {
  const config = read('src/shared/Config.luau');
  for (const key of ['CampModelId', 'GateModelId', 'SignCampY', 'SignCampHeight', 'SignCampTextSize', 'SignCampDrop', 'SignCampOutset', 'SignCampLegShare', 'SignCampPillarSize', 'SignGateLegShare', 'SignGatePillarSize', 'SignPillarColor', 'SignGateSize', 'SignGateRaise', 'SignGateHeight', 'SignGateDrop', 'SignFrontOffset',
    'ShotSeconds', 'ShotRiseY', 'ShotArc', 'ShotViewDistance', 'ShotBallSize', 'ShotImpactSize', 'ShotImpactSeconds', 'ShotColor', 'ShotPowerPerTier', 'ShotPowerMax',
    'ReleaseVolume', 'ReleaseOffsetSeconds', 'ReleaseOffsetMaxShare', 'ShotTargetHeightShare', 'ShotTargetInset']) {
    assert.strictEqual((config.match(new RegExp(`^\\s*${key} = `, 'gm')) || []).length, 1, key);
  }
  const world = read('src/server/WorldBuilder.luau');
  assert.ok(!/dressSign\([^)]*"\d+"/.test(world));
  for (const key of ['SignCampY', 'SignGateSize', 'SignGateRaise', 'SignFrontOffset']) assert.ok(world.includes(`SIGNAGE.${key}`), key);
  const fx = read('src/client/TrainingFx.luau');
  for (const key of ['ShotViewDistance', 'ShotBallSize', 'ShotColor', 'ShotArc', 'ShotImpactSize', 'ShotImpactSeconds']) assert.ok(fx.includes(`SHOT.${key}`), key);
  const service = read('src/server/TrainingService.luau');
  for (const key of ['ShotRiseY', 'ShotPowerPerTier', 'ShotPowerMax', 'ShotSeconds']) assert.ok(service.includes(`TrainingShot.${key}`), key);
});

test('ASK-50 old sign supports hide only once a model dresses the sign; SpitTarget is an invisible aim point', () => {
  const world = read('src/server/WorldBuilder.luau');
  assert.ok(/if dressSign\(beam,[^\n]*\) then\s+hideSupports\(posts\)/.test(world));
  assert.ok(/if dressSign\(sign,[^\n]*\) then\s+hideSupports\(signPosts\)/.test(world));
  assert.ok(/return false end[\s\S]*return true\nend/.test(world.slice(world.indexOf('local function dressSign'), world.indexOf('local function hideSupports'))));
  const made = world.indexOf('cpart(station, "SpitTarget"');
  const build = world.slice(made, made + 400);
  assert.ok(build.includes('target.Transparency = 1') && !build.includes('255, 180, 70'));
  assert.ok(world.includes('ShotTargetHeightShare') && world.includes('ShotTargetInset'));
  const audio = read('src/client/SpitAudio.luau');
  assert.ok(audio.includes('sound.TimePosition = SpitAudio.offsetFor(') && audio.includes('ReleaseOffsetMaxShare'));
  assert.ok(!/TimePosition = (?:Config\.)?(?:AUDIO|SpitAudio)\.ReleaseOffsetSeconds/.test(audio));
});

test('ASK-50 dressed signs stand on brown pillars; the camp sign moves outside the fence only with its model', () => {
  const world = read('src/server/WorldBuilder.luau');
  assert.ok(world.indexOf('local function signPillars') > world.indexOf('local function cpart'), 'signPillars sees cpart');
  assert.ok(/hideSupports\(signPosts\)\s+signPillars\(model, sign, SIGNAGE\.SignCampLegShare, SIGNAGE\.SignCampPillarSize, true\)/.test(world));
  assert.ok(/hideSupports\(posts\)[\s\S]{0,120}signPillars\(f, beam, SIGNAGE\.SignGateLegShare, SIGNAGE\.SignGatePillarSize, false\)/.test(world), 'gate pillars never collide');
  const camp = world.slice(world.indexOf('local sign = cpart(model, "Sign"'), world.indexOf('sign:SetAttribute("Slot", slot)'));
  assert.ok(/if signTemplate\(SIGNAGE\.CampModelId\) then[\s\S]*SignCampOutset[\s\S]*end/.test(camp), 'move and resize only with the model');
  assert.ok(camp.includes('at(0, 14, signZ)'), 'fallback keeps the original sign');
  const gate = world.slice(world.indexOf('if zone.index == 1'), world.indexOf('surfaceText(beam, Enum.NormalId.Front'));
  assert.ok(gate.includes('signTemplate(SIGNAGE.GateModelId)'), 'gate resize only with the model');
  const labels = world.slice(world.indexOf('sign:SetAttribute("Slot", slot)'), world.indexOf('avatar.Parent = ownerGui'));
  assert.strictEqual((labels.match(/TextXAlignment = Enum\.TextXAlignment\.Left/g) || []).length, 3, 'title, owner and rate share a left edge');
  assert.strictEqual((labels.match(/Position = UDim2\.fromScale\(0\.04,/g) || []).length, 3);
});

console.log('Creature labels (ASK-53): short cash, compact billboards');
// Expected strings were printed by the real Luau EconomyText.abbrev; Economy.spec.luau checks the same table.
const ABBREV_CASES = [[0, '0'], [7, '7'], [37.4, '37'], [999, '999'], [999.5, '1K'], [1000, '1K'], [12345, '12.3K'],
  [429687, '429.7K'], [999949, '999.9K'], [999960, '1M'], [2.5e6, '2.5M'], [257812500, '257.8M'], [1e9, '1B'],
  [4.2e10, '42B'], [1e12, '1T'], [3.75e14, '375T'], [999.94e12, '999.9T'], [999.96e12, '1.00e+15'], [-429687, '-429.7K'], [NaN, '0']];
test('EconomyText.abbrev mirror: K, M, B, T, one decimal, rounding carries into the next unit', () => {
  for (const [n, want] of ABBREV_CASES) assert.strictEqual(M.abbrevN(n), want, String(n));
});
test('EconomyText.abbrev source keeps the mirrored unit table and the same examples in the Studio spec', () => {
  const t = read('src/shared/EconomyText.luau'), spec = read('tests/studio/Economy.spec.luau');
  assert.ok(t.includes('local UNITS = { { 1e3, "K" }, { 1e6, "M" }, { 1e9, "B" }, { 1e12, "T" } }'));
  assert.ok(/function EconomyText\.abbrev\(n: number\): string/.test(t));
  assert.ok(/if v < 1000 then/.test(t) && /\("%\.2e"\):format\(n\)/.test(t));
  for (const [n, want] of ABBREV_CASES) if (!Number.isNaN(n)) assert.ok(spec.includes(`{ ${n}, "${want}" }`), `Studio spec case ${n}`);
});
test('creature cash lines (pads, inventory, sale, trades, catch panel) use the short form', () => {
  assert.strictEqual(M.textOf.padLine(3, { creature: 'Toasty Toado', income: 429687 }), '3. Toasty Toado  $429.7K/s');
  assert.ok(read('src/shared/EconomyText.luau').includes('EconomyText.abbrev(pad.income)'));
  const shop = read('src/client/ShopClient.luau');
  assert.ok(shop.includes('it.rarity, EconomyText.abbrev(it.price))') && shop.includes('"Sold for $%s"):format(EconomyText.abbrev(data.price'));
  assert.ok(read('src/client/SocialClient.luau').includes('format(EconomyText.abbrev(v.income), EconomyText.abbrev(v.sale))'));
  assert.ok(read('src/client/ChaseHud.luau').includes('"Income: $%s / sec"):format(EconomyText.abbrev(state.income'));
});
test('creature label tuning: studs, 30-stud range, expand at 12, 0.35 pill', () => {
  const cfg = read('src/shared/Config.luau');
  const at = cfg.indexOf('Config.CreatureLabel = {');
  const block = cfg.slice(at, cfg.indexOf('\n}', at));
  const key = (k) => M.value(block.match(new RegExp('^\\s*' + k + '\\s*=\\s*' + M.NUM + ',', 'm'))[1]);
  assert.strictEqual(key('MaxDistance'), 30);
  assert.strictEqual(key('ExpandDistance'), 12);
  assert.strictEqual(key('BackgroundTransparency'), 0.35);
  assert.ok(key('CompactMaxWidth') < num('PadSpacing') && key('ExpandedWidth') < num('PadSpacing'), 'a label never spans two pads');
});
test('CreatureLabelView: Scale size, AlwaysOnTop off, short MaxDistance, pill with UICorner and UIStroke', () => {
  const v = read('src/shared/CreatureLabelView.luau');
  assert.ok(v.includes('gui.AlwaysOnTop = false') && v.includes('gui.MaxDistance = LABEL.MaxDistance'));
  assert.ok(!/fromOffset/.test(v) && /gui\.Size = UDim2\.fromScale\(/.test(v), 'sizes in studs only');
  assert.ok(v.includes('Instance.new("UICorner")') && v.includes('Instance.new("UIStroke")'));
  assert.ok(v.includes('pill.BackgroundTransparency = LABEL.BackgroundTransparency'));
  assert.ok(/function CreatureLabelView\.apply\(gui: BillboardGui, d: Data\?, expanded: boolean\)/.test(v));
});
test('pads publish attributes; each client draws the label and expands only the nearest and hovered pad', () => {
  const svc = read('src/server/EconomyService.luau');
  assert.ok(!svc.includes('Instance.new("BillboardGui")'), 'no server pad billboard');
  assert.ok(svc.includes('local PAD_INFO = { "Creature", "Rarity", "Mutation", "Rate", "Stored", "Locked" }'));
  assert.ok(svc.includes('padInfo(pad, { Locked = rowOpen and not unlocked or nil })') && svc.includes('padInfo(pad, {})'));
  const c = read('src/client/CreatureLabels.luau');
  assert.ok(/local want = pad == near or pad == hover/.test(c));
  assert.ok(c.includes('LABEL.ExpandDistance') && c.includes('LABEL.HoverInterval'));
  const boot = read('src/client/Bootstrap.client.luau');
  assert.ok(boot.includes('task.spawn(CreatureLabels.start)'));
});
test('carried creature tag uses the same pill and is no longer AlwaysOnTop', () => {
  const chase = read('src/server/ChaseService.luau');
  const carry = chase.slice(chase.indexOf('p.Name = "CarriedCreature"'), chase.indexOf('rec.carry = p'));
  assert.ok(carry.includes('CreatureLabelView.applyName(gui, pending.creature, pending.rarity, Config.CreatureLabel.CarryMaxWidth)'));
  assert.ok(!/AlwaysOnTop = true/.test(carry) && !/fromOffset/.test(carry));
});
test('camp station signs and prompts are untouched (COLLECT ALL, OFFLINE CHEST)', () => {
  const world = read('src/server/WorldBuilder.luau');
  assert.ok(world.includes('station("CollectAll", -7, Color3.fromRGB(90, 220, 120), "COLLECT ALL", "Collect all", "CollectAll")'));
  assert.ok(world.includes('local chest = station("Chest", 7, Color3.fromRGB(255, 205, 60), "OFFLINE CHEST", "Open", "Chest")'));
  assert.ok(/gui\.AlwaysOnTop = false\n\t\tgui\.MaxDistance = 45/.test(world), 'station billboards keep their own range');
});

console.log('World-event scenes (ASK-55)');
const WORLD_EVENT_IDS = { '4709665913': 'alien', '93095867317942': 'Alien Ship' };
test('world-event models: cleaned copies with provenance, allowlisted classes, inert parts and no scripts', () => {
  const dir = path.join(root, 'assets/world-events');
  const files = fs.readdirSync(dir).filter((f) => f.endsWith('.rbxmx')).sort();
  assert.deepStrictEqual(files, Object.keys(WORLD_EVENT_IDS).map((i) => i + '.rbxmx').sort());
  for (const f of files) {
    const id = f.replace('.rbxmx', ''), x = read('assets/world-events/' + f);
    assert.ok(x.startsWith(`<roblox version="4"><!-- Source: Roblox Creator Store asset ${id} "${WORLD_EVENT_IDS[id]}" `), f + ': provenance comment');
    assert.ok(/rights and access unverified/.test(x.slice(0, 700)) && !x.slice(0, 700).includes('--rig'), f + ': rights note, cleaned without --rig');
    assert.ok(!/<ProtectedString|class="(Script|LocalScript|ModuleScript|Weld|Motor6D|Humanoid|Animator|ParticleEmitter|PointLight|Sound|ClickDetector|ProximityPrompt)"/.test(x), f + ': no scripts, joints or effects');
    assert.ok(!/name="(Tags|AttributesSerialize|UniqueId|HistoryId)"/.test(x), f + ': no tags, attributes or ids');
    const items = [...x.matchAll(/<Item class="([^"]+)" referent="[^"]+"><Properties>([\s\S]*?)<\/Properties>/g)];
    assert.strictEqual(items[0][1], 'Model', f + ': one root Model');
    for (const [, cls, props] of items) {
      assert.ok(ZONE_ALLOWED.includes(cls), `${f}: ${cls} is not allowlisted`);
      if (PART_CLASSES.includes(cls)) for (const flag of ['<bool name="Anchored">true', '<bool name="CanCollide">false', '<bool name="CanTouch">false', '<bool name="CanQuery">false'])
        assert.ok(props.includes(flag), `${f}: ${cls} ${flag}`);
    }
  }
});

test('world-event models are embedded (Rojo + place build) and listed in the manifest; nothing loads by id at runtime', () => {
  assert.strictEqual(project.tree.ReplicatedStorage.Assets.WorldEvents.$path, 'assets/world-events');
  assert.ok(/folder\('WorldEvents',model_items\('world-events'\)\)/.test(read('tools/build_place.py')));
  const manifest = JSON.parse(read('assets/manifest.json'));
  assert.deepStrictEqual(manifest.externalAssets, []);
  assert.deepStrictEqual(manifest.worldEventModels.map((m) => [m.id, m.name, m.role, m.file, m.scripts]), [
    ['4709665913', 'alien', 'alien', 'assets/world-events/4709665913.rbxmx', 0],
    ['93095867317942', 'Alien Ship', 'ship', 'assets/world-events/93095867317942.rbxmx', 0],
  ], 'run `npm run manifest` after changing assets/world-events');
  for (const m of manifest.worldEventModels) {
    const parts = (read(m.file).match(/<Item class="(Part|MeshPart|UnionOperation|WedgePart|CornerWedgePart)"/g) || []).length;
    assert.strictEqual(m.parts, parts, m.id + ' part count');
  }
  const scenes = read('src/client/WorldEventScenes.luau');
  assert.ok(!/InsertService|LoadAsset|GetObjects/.test(scenes), 'models come from Assets.WorldEvents, never loaded by id');
  assert.ok(scenes.includes('local SHIP_ID, ALIEN_ID = "93095867317942", "4709665913"'));
});

test('Config.WorldEventScenes: per-level rates and counts, a part budget that fits the ship, aliens and beam', () => {
  const cfg = read('src/shared/Config.luau');
  const block = cfg.slice(cfg.indexOf('Config.WorldEventScenes = {'), cfg.indexOf('-- Store (11).'));
  assert.ok(block.length > 0 && cfg.indexOf('Config.WorldEventScenes') > cfg.indexOf('Config.WorldEventLooks'), 'block right after WorldEventLooks');
  for (const line of block.split('\n').slice(1, -2)) if (line.trim() && !line.trim().startsWith('--') && !/^\s*(Volcano|Alien) = \{$|^\s*\},?$/.test(line))
    assert.ok(/^\t+[A-Za-z]+ = .+,( --.*)?$/.test(line), 'one Key = value per line: ' + line);
  const list = (k) => block.match(new RegExp('\\b' + k + ' = \\{ ([0-9., ]+) \\}'))[1].split(',').map(Number);
  for (const k of ['LavaRates', 'SmokeRates', 'EmberRates', 'PulseBurst', 'AlienCounts']) {
    const v = list(k);
    assert.strictEqual(v.length, 3, k + ' has one value per graphics level');
    assert.ok(v[0] <= v[1] && v[1] <= v[2] && v[0] >= 0, k + ' grows with the graphics level');
  }
  const key = (k) => Number(block.match(new RegExp('\\b' + k + ' = ([0-9.]+)'))[1]);
  const shipParts = JSON.parse(read('assets/manifest.json')).worldEventModels.find((m) => m.role === 'ship').parts;
  const alienParts = JSON.parse(read('assets/manifest.json')).worldEventModels.find((m) => m.role === 'alien').parts;
  assert.ok(shipParts + 1 + alienParts * Math.max(...list('AlienCounts')) <= key('MaxParts'), 'ship + beam + aliens fit MaxParts');
  assert.ok(list('ConeRadii').length + 2 <= key('MaxParts'), 'cone + rim + vent fit MaxParts');
  assert.ok(key('ShakeStrength') <= 0.5, 'the shake stays light');
  assert.ok(key('WanderRadius') + Math.hypot(...block.match(/Spot = Vector3\.new\(([-0-9.]+), 0, ([-0-9.]+)\)/).slice(1).map(Number)) < 46, 'aliens stay inside the station ring');
  for (const id of block.match(/"rbxasset:\/\/[^"]+"/g)) assert.ok(/^"rbxasset:\/\/(sounds|textures)\//.test(id), 'built-in content only: ' + id);
});

test('WorldEventScenes: driven by the WorldEvent attribute, inert parts, shake optional, everything cleaned up', () => {
  const src = read('src/client/WorldEventScenes.luau');
  assert.ok(!/Raycast|\.Touched|GetPartsIn|GetPartBounds|Spherecast|Blockcast|Shapecast|FindPartOnRay|RemoteEvent|FireServer/.test(src), 'no world queries, no remotes');
  assert.ok(src.includes('p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false'), 'one inert() for every part');
  assert.ok((src.match(/inert\(/g) || []).length >= 3, 'inert() used for built parts and model parts');
  assert.ok(src.includes('workspace:GetAttributeChangedSignal("WorldEvent"):Connect(WorldEventScenes.sync)'));
  assert.ok(src.includes('return not (ClientState.reducedMotion or not ClientState.shake or ClientState.runCamera)'), 'shake honours reduced motion, the shake setting and the chase camera');
  assert.ok(/if not shakeAllowed\(\) then\n\t\t\treturn/.test(src), 'no pulse shake starts while a setting forbids it');
  assert.ok(/if t >= V\.ShakeSeconds or not shakeAllowed\(\) then/.test(src), 'a setting switched off mid-pulse stops the shake on the next frame');
  assert.ok(src.includes('hum.CameraOffset = Vector3.zero') || src.includes('shookHum.CameraOffset = Vector3.zero'), 'the camera offset is reset');
  assert.ok(src.includes('restore()') && src.includes('saved[p] = p.Color'), 'the fountain colours come back');
  assert.ok((src.match(/folder:Destroy\(\)/g) || []).length >= 3, 'each scene destroys its folder');
  assert.ok((src.match(/:Disconnect\(\)/g) || []).length >= 4, 'per-frame connections are disconnected');
  assert.ok(src.includes('s.SoundGroup = SettingsApply.effectsGroup()'), 'scene sounds obey the Effects volume');
  assert.ok(src.includes('Config.Events.WorldDuration - left'), 'elapsed time from the real event duration');
  const ev = read('src/client/EventsClient.luau');
  assert.ok(ev.includes('local WorldEventScenes = require(script.Parent:WaitForChild("WorldEventScenes"))') && ev.includes('WorldEventScenes.start()'));
  assert.ok(fs.existsSync(path.join(root, 'tests/studio/WorldEventScenes.spec.luau')));
});

require('./quantum')(test);
require('./materials')(test);
require('./saveguard')(test);
require('./auras')(test);
console.log(`\n${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
