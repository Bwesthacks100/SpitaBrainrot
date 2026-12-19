'use strict';
// JS mirror of src/shared/LaunchMath.luau and src/server/ShotLogic.luau.
// It is NOT the Luau code running; run.js parses Config.luau so the constants cannot drift,
// and tests/studio/*.spec.luau run the real modules inside Studio (pending).
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..', '..');
const cfgSrc = fs.readFileSync(path.join(root, 'src/shared/Config.luau'), 'utf8');

function num(key) {
  const m = cfgSrc.match(new RegExp('^\\s*' + key + '\\s*=\\s*(-?[0-9.]+),', 'm'));
  if (!m) throw new Error('Config.luau is missing numeric key ' + key);
  return Number(m[1]);
}
function tier(name) {
  const m = cfgSrc.match(new RegExp('^\\s*' + name + ' = \\{ Multiplier = ([0-9.]+), Meter = ([0-9.]+)', 'm'));
  if (!m) throw new Error('Config.luau is missing tier ' + name);
  return { multiplier: Number(m[1]), meter: Number(m[2]) };
}

const ORDER = ['Weak', 'Good', 'Great', 'Perfect', 'SuperPerfect'];
const C = {
  B: Object.fromEntries(
    ['StartPower', 'BaseDistance', 'PowerReference', 'PowerExponent', 'WallBase', 'WallPerDistance',
      'RunnerBase', 'RunnerPerLevel', 'LeadMin', 'LeadFraction'].map((k) => [k, num(k)])),
  tiers: Object.fromEntries(ORDER.map((n) => [n, tier(n)])),
  risk: { comfortable: num('ComfortableSpare'), close: num('CloseSpare'), dangerous: num('DangerousSpare') },
  shot: Object.fromEntries(['MeterPeriod', 'MinHoldSeconds', 'MaxChargeSeconds', 'TimestampTolerance',
    'CooldownSeconds', 'MaxDistance', 'PadRadius', 'PadSlack', 'MinTime'].map((k) => [k, k === 'MinTime' ? 0 : num(k)])),
  flight: { MinTime: num('MinTime'), MaxTime: num('MaxTime'), TimePerStud: num('TimePerStud') },
  rarity: [...cfgSrc.matchAll(/\{ Bound = ([0-9.]+|math\.huge), Name = "(\w+)" \}/g)]
    .map((m) => ({ bound: m[1] === 'math.huge' ? Infinity : Number(m[1]), name: m[2] })),
};

const meterValue = (t, p = C.shot.MeterPeriod) => { const ph = (t % p) / p; return ph < 0.5 ? ph * 2 : 2 - ph * 2; };
const tierForMeter = (m) => ORDER.reduce((r, n) => (m >= C.tiers[n].meter ? n : r), 'Weak');
const distance = (power, charge) => C.B.BaseDistance * Math.pow(power / C.B.PowerReference, C.B.PowerExponent) * charge;
const wallSpeed = (d) => C.B.WallBase + C.B.WallPerDistance * d;
const runnerSpeed = (lvl) => C.B.RunnerBase + C.B.RunnerPerLevel * lvl;
const lead = (d) => Math.max(C.B.LeadMin, C.B.LeadFraction * d);
const spareSeconds = (d, lvl) => (d + lead(d)) / wallSpeed(d) - d / runnerSpeed(lvl);
const riskLabel = (s) => (s >= C.risk.comfortable ? 'comfortable' : s >= C.risk.close ? 'close' : s >= C.risk.dangerous ? 'dangerous' : 'upgrade');
const rarityFor = (d) => (C.rarity.find((r) => d <= r.bound) || C.rarity[C.rarity.length - 1]).name;
const flightTime = (d) => Math.max(C.flight.MinTime, Math.min(C.flight.MaxTime, C.flight.MinTime + d * C.flight.TimePerStud));
const isOnPad = (x, z, px, pz, slack) => Number.isFinite(x) && Number.isFinite(z) &&
  (x - px) ** 2 + (z - pz) ** 2 <= (C.shot.PadRadius + slack) ** 2;
function predict(power, level, meter) {
  const t = tierForMeter(meter);
  const d = Math.min(distance(power, C.tiers[t].multiplier), C.shot.MaxDistance);
  const spare = spareSeconds(d, level);
  return { tier: t, distance: d, spare, risk: riskLabel(spare), rarity: rarityFor(d) };
}

// ShotLogic mirror
const newState = () => ({ session: null, cooldownUntil: 0 });
function begin(st, now, onPad) {
  if (st.session) return { ok: false, reason: 'busy' };
  if (now < st.cooldownUntil) return { ok: false, reason: 'cooldown' };
  if (!onPad) return { ok: false, reason: 'out_of_pad' };
  st.session = { startedAt: now };
  return { ok: true };
}
function cancel(st) { const had = !!st.session; st.session = null; return had; }
function release(st, now, claimed, onPad, power, level) {
  if (!st.session) return { ok: false, reason: 'not_charging' };
  const elapsed = now - st.session.startedAt;
  st.session = null;
  if (typeof claimed !== 'number' || !Number.isFinite(claimed) || Math.abs(claimed - elapsed) > C.shot.TimestampTolerance) return { ok: false, reason: 'bad_timestamp' };
  if (elapsed > C.shot.MaxChargeSeconds) return { ok: false, reason: 'timeout' };
  if (elapsed < C.shot.MinHoldSeconds) return { ok: false, reason: 'too_short' };
  if (!onPad) return { ok: false, reason: 'out_of_pad' };
  const p = predict(power, level, meterValue(elapsed));
  const ft = flightTime(p.distance);
  st.cooldownUntil = now + ft + C.shot.CooldownSeconds;
  return { ok: true, tier: p.tier, distance: p.distance, flightTime: ft };
}

// ---- ChaseMath mirror (src/shared/ChaseMath.luau) ----
C.chase = Object.fromEntries(['CountdownSeconds', 'RevealSeconds', 'WallSpawnOffset', 'WallWidth',
  'TieEpsilon', 'ProgressSlack', 'MaxStallSeconds', 'SpeedTolerance', 'RegionHalfWidth', 'RegionMaxY', 'CaptureSeconds', 'ShakeDistance', 'ProximityDistance', 'ClaimRateCount']
  .map((k) => [k, num(k)]));
C.alleyWidth = num('AlleyWidth');
C.safeLineZ = num('SafeLineZ');
C.dataVersion = num('Version');
C.creatures = Object.fromEntries([...cfgSrc.matchAll(/^\s*(\w+) = \{ ((?:"[^"]+",? ?)+)\},$/gm)]
  .map((m) => [m[1], [...m[2].matchAll(/"([^"]+)"/g)].map((x) => x[1])]));
C.income = Object.fromEntries([...cfgSrc.matchAll(/^\t(\w+) = (\d+),$/gm)]
  .filter((m) => C.rarity.some((r) => r.name === m[1])).map((m) => [m[1], Number(m[2])]));
const style = [...cfgSrc.matchAll(/^\t(\w+) = \{ Wall = "([^"]+)", Color/gm)];
C.wallNames = Object.fromEntries(style.map((m) => [m[1], m[2]]));

const wallSpeedFor = (landing) => wallSpeed(landing); // depends on distance only, never on level
const wallStart = (landing) => landing + lead(landing) + C.chase.WallSpawnOffset;
const wallPos = (start, speed, t) => start - speed * Math.max(t, 0);
const wallCrossTime = (start, speed, line) => (start - line) / speed;
const gapOf = (wallS, runnerS) => wallS - runnerS;
const progress = (s, landing) => (landing <= 0 ? 1 : Math.min(1, Math.max(0, 1 - s / landing)));
function crossingTime(s0, t0, s1, t1, line) {
  if (s0 <= line || s1 > line) return null;
  const span = s0 - s1;
  return span <= 0 ? t1 : t0 + (t1 - t0) * ((s0 - line) / span);
}
const decide = (tr, tw, eps) => (tr <= tw + eps ? 'success' : 'captured');
const isCaught = (gap, w, eps) => gap < -w * eps;
// Mirror of ChaseMath.acceptStep: leaky movement budget against the last ACCEPTED position.
const bankCap = (speed) => C.chase.ProgressSlack + speed * C.chase.MaxStallSeconds;
function acceptStep(w, x, y, z, t, speed) {
  const c = C.chase;
  const cap = bankCap(speed);
  const allowance = w.bucket + speed * c.SpeedTolerance * Math.max(t - w.t, 0);
  w.bucket = Math.min(allowance, cap);
  w.t = t;
  if (![x, y, z].every(Number.isFinite)) return false;
  if (Math.abs(x) > c.RegionHalfWidth || y > c.RegionMaxY || y < -10) return false;
  const d = Math.hypot(x - w.x, z - w.z);
  if (d > allowance) return false;
  w.bucket = Math.min(allowance - d, cap); w.x = x; w.y = y; w.z = z;
  return true;
}
// Mirror of stepEscape's decision core. `home` is the safe line z; s = (home - z) in alley terms
// (Forward is -Z, so s = -(z - homeZ)... positions farther down the alley have smaller z).
const alongZ = (z) => C.safeLineZ - z;
function stepEscapeMirror(rec, x, y, z, t) {
  if (!acceptStep(rec.walker, x, y, z, t, rec.v)) { /* server reverts the avatar to walker */ }
  const s = alongZ(rec.walker.z);
  const crossed = crossingTime(rec.prevS, rec.prevT, s, t, 0);
  rec.prevS = s; rec.prevT = t;
  if (crossed !== null) return { done: 'finish', t: crossed, s };
  const wallS = wallPos(rec.wallStart, rec.wallSpeed, t);
  if (isCaught(gapOf(wallS, s), rec.wallSpeed, C.chase.TieEpsilon) || t > rec.wallTime + C.chase.TieEpsilon) return { done: 'captured', s };
  return { done: null, s };
}
function newEscape(landing, level, impactZ) {
  const wallSpeed_ = wallSpeed(landing), start = wallStart(landing);
  return { v: runnerSpeed(level), wallSpeed: wallSpeed_, wallStart: start, wallTime: wallCrossTime(start, wallSpeed_, 0),
    walker: { x: 0, y: 3, z: impactZ, bucket: bankCap(runnerSpeed(level)), t: 0 }, prevS: landing, prevT: 0 };
}
// Mirror of ChaseService.enterPhase position effects (Reveal at origin, Countdown/Escape at impact).
function applyPhaseEntry(pos, phase, origin, impact) {
  return phase === 'Reveal' ? origin : (phase === 'Countdown' || phase === 'Escape') ? impact : pos;
}
function placeItem(profile, id) {
  if (typeof id !== 'string') return false;
  const it = profile.inventory.find((i) => i.id === id);
  if (!it || it.placed) return false;
  it.placed = true; return true;
}
const suggestion = (landing, level) => (spareSeconds(landing * 0.5, level) < C.risk.dangerous ? 'speed' : 'shorter');
const pickCreature = (rarity, roll) => {
  const list = C.creatures[rarity];
  return list[Math.min(list.length, Math.floor(Math.min(Math.max(roll, 0), 0.999999) * list.length) + 1) - 1];
};
const proximity = (gap, range) => (gap >= range ? 0 : Math.min(1, Math.max(0, 1 - Math.max(gap, 0) / range)));

// ---- RunLogic mirror (src/server/RunLogic.luau) ----
const NEXT = {
  Idle: ['Charging'], Charging: ['Idle', 'Flight'], Flight: ['Reveal'], Reveal: ['Countdown'],
  Countdown: ['Escape'], Escape: ['Resolved'], Resolved: ['Charging', 'Idle'],
};
const canMove = (from, to) => (NEXT[from] || []).includes(to);
const isLive = (s) => ['Flight', 'Reveal', 'Countdown', 'Escape'].includes(s.phase);
const newRun = () => ({ phase: 'Idle', runId: 0, nextRunId: 1, pending: null, outcome: null, landAt: 0, revealEnd: 0, escapeAt: 0 });
function beginRun(s) {
  if (!canMove(s.phase, 'Charging')) return { ok: false, reason: 'busy' };
  s.phase = 'Charging'; s.runId = s.nextRunId++; s.pending = null; s.outcome = null;
  return { ok: true, runId: s.runId };
}
function cancelRun(s) { if (s.phase !== 'Charging') return false; s.phase = 'Idle'; return true; }
function launchRun(s, pending, now, flight) {
  if (!canMove(s.phase, 'Flight')) return false;
  s.phase = 'Flight'; s.pending = pending; s.landAt = now + flight;
  s.revealEnd = s.landAt + C.chase.RevealSeconds; s.escapeAt = s.revealEnd + C.chase.CountdownSeconds;
  return true;
}
function advance(s, now) {
  const entered = [];
  for (;;) {
    if (s.phase === 'Flight' && now >= s.landAt) s.phase = 'Reveal';
    else if (s.phase === 'Reveal' && now >= s.revealEnd) s.phase = 'Countdown';
    else if (s.phase === 'Countdown' && now >= s.escapeAt) s.phase = 'Escape';
    else break;
    entered.push(s.phase);
  }
  return entered;
}
function resolve(s, runId, outcome) {
  if (runId !== s.runId) return { ok: false, reason: 'stale_run' };
  if (s.phase === 'Resolved') return { ok: false, reason: 'already_resolved' };
  if (outcome === 'aborted') { if (!isLive(s)) return { ok: false, reason: 'not_live' }; }
  else if (s.phase !== 'Escape') return { ok: false, reason: 'not_escaping' };
  s.phase = 'Resolved'; s.outcome = outcome;
  return { ok: true, outcome };
}
function settle(s, profile, runId, outcome) {
  const r = resolve(s, runId, outcome);
  if (!r.ok) return { ok: false, reason: r.reason };
  const pending = s.pending; s.pending = null;
  let awarded = null;
  if (outcome === 'success' && pending && !profile.inventory.some((i) => i.id === pending.id)) {
    profile.inventory.push(pending); awarded = pending;
  }
  return { ok: true, outcome, awarded };
}
function finishRun(s, profile, runId, tr, tw) {
  if (s.phase !== 'Escape' && s.phase !== 'Resolved') return { ok: false, reason: 'not_escaping' };
  return settle(s, profile, runId, decide(tr, tw, C.chase.TieEpsilon));
}
const clearCooldown = (st) => { st.cooldownUntil = 0; };

// ---- DataService migration mirror ----
function migrateProfile(raw) {
  if (raw === null || typeof raw !== 'object') return null;
  const v = raw.version;
  if (typeof v !== 'number' || !Number.isFinite(v) || v > C.dataVersion) return null;
  for (let n = v; n < C.dataVersion; n++) {
    if (n === 1 && (raw.inventory === null || typeof raw.inventory !== 'object')) raw.inventory = [];
    raw.version = n + 1;
  }
  const base = { money: 0, power: C.B.StartPower, speedLevel: 0, bestDistance: 0, settings: { reducedCameraMotion: false }, lastLogout: 0, inventory: [] };
  for (const [k, val] of Object.entries(base)) if (raw[k] === undefined) raw[k] = JSON.parse(JSON.stringify(val));
  if (typeof raw.settings !== 'object' || raw.settings === null) raw.settings = { reducedCameraMotion: false };
  if (typeof raw.inventory !== 'object' || raw.inventory === null) raw.inventory = [];
  return raw;
}

module.exports = {
  wallSpeedFor, wallStart, wallPos, wallCrossTime, gapOf, progress, crossingTime, decide, isCaught,
  suggestion, pickCreature, proximity, bankCap, applyPhaseEntry, acceptStep, stepEscapeMirror, newEscape, placeItem, canMove, isLive, newRun, beginRun, cancelRun, launchRun, advance, resolve,
  settle, finishRun, clearCooldown, migrateProfile, C, ORDER, meterValue, tierForMeter, distance, wallSpeed, runnerSpeed, lead, spareSeconds,
  riskLabel, rarityFor, isOnPad, predict, newState, begin, cancel, release, flightTime };
