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

module.exports = { C, ORDER, meterValue, tierForMeter, distance, wallSpeed, runnerSpeed, lead, spareSeconds,
  riskLabel, rarityFor, isOnPad, predict, newState, begin, cancel, release, flightTime };
