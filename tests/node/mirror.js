'use strict';
// JS mirror of src/shared/LaunchMath.luau and src/server/ShotLogic.luau.
// It is NOT the Luau code running; run.js parses Config.luau so the constants cannot drift,
// and tests/studio/*.spec.luau run the real modules inside Studio (pending).
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..', '..');
const cfgSrc = fs.readFileSync(path.join(root, 'src/shared/Config.luau'), 'utf8');

// A Config number: a literal, or plain arithmetic on World.AlleyWidth or its half (the HALF local, ASK-52).
// NUM is the regex source for either (no commas: a derived value ends at the first one); value() evaluates it.
const alleyWidthOf = (src) => Number(src.match(/^\s*AlleyWidth\s*=\s*([0-9.]+),/m)[1]);
const NUM = '(-?[0-9.]+|[^,\\n]*?\\b(?:HALF|Config\\.World\\.AlleyWidth)\\b[^,\\n]*)';
function value(expr, src = cfgSrc) {
  const w = alleyWidthOf(src);
  const e = String(expr).replace(/Config\.World\.AlleyWidth/g, String(w)).replace(/\bHALF\b/g, String(w / 2));
  if (!/^[-+*/().0-9\s]+$/.test(e)) throw new Error('Config value is not plain arithmetic: ' + expr);
  return Number(Function('"use strict"; return (' + e + ');')());
}
function num(key) {
  const m = cfgSrc.match(new RegExp('^\\s*' + key + '\\s*=\\s*' + NUM + ',', 'm'));
  if (!m) throw new Error('Config.luau is missing numeric key ' + key);
  return value(m[1]);
}
function tier(name) {
  const m = cfgSrc.match(new RegExp('^\\s*' + name + ' = \\{ Multiplier = ([0-9.]+), Meter = ([0-9.]+)', 'm'));
  if (!m) throw new Error('Config.luau is missing tier ' + name);
  return { multiplier: Number(m[1]), meter: Number(m[2]) };
}

const ORDER = ['Weak', 'Good', 'Great', 'Perfect', 'SuperPerfect'];
const C = {
  B: Object.fromEntries(
    ['StartPower', 'StartSpeedLevel', 'BaseDistance', 'PowerReference', 'PowerExponent', 'WallBase', 'WallPerDistance',
      'RunnerBase', 'RunnerPerLevel', 'LeadMin', 'LeadFraction'].map((k) => [k, num(k)])),
  tiers: Object.fromEntries(ORDER.map((n) => [n, tier(n)])),
  risk: { comfortable: num('ComfortableSpare'), close: num('CloseSpare'), dangerous: num('DangerousSpare') },
  shot: Object.fromEntries(['MeterPeriod', 'MinHoldSeconds', 'MaxChargeSeconds', 'TimestampTolerance',
    'CooldownSeconds', 'MaxDistance', 'PadWallGap', 'PadDepth', 'PadSlack', 'MinTime'].map((k) => [k, k === 'MinTime' ? 0 : num(k)])),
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
// LaunchMath.padSpec / isOnPad / launchOrigin (ASK-54: a rectangle almost as wide as the hallway).
const padHalfX = () => num('AlleyWidth') / 2 - C.shot.PadWallGap;
const padHalfZ = () => C.shot.PadDepth / 2;
const isOnPad = (x, z, px, pz, slack) => Number.isFinite(x) && Number.isFinite(z) &&
  Math.abs(x - px) <= padHalfX() + slack && Math.abs(z - pz) <= padHalfZ() + slack;
const launchOriginX = (x, px) => Math.min(px + padHalfX(), Math.max(px - padHalfX(), x));
// WalkSpeed soft cap (LaunchMath.walkSpeed / compression / capFactor / physicalSpare).
C.walk = { min: num('WalkMin'), knee: num('WalkKnee'), max: num('WalkMax') };
function walkSpeed(v) {
  const W = C.walk;
  if (!Number.isFinite(v) || v <= W.min) return W.min;
  if (v <= W.knee) return v;
  const room = W.max - W.knee;
  return W.knee + room * (1 - Math.exp(-(v - W.knee) / room));
}
const compression = (logical, landing) => (logical > 0 ? Math.min(1, landing / logical) : 1);
const capFactor = (logical, landing, level) => { const v = runnerSpeed(level) * compression(logical, landing); return v > 0 ? walkSpeed(v) / v : 1; };
const physicalSpare = (logical, landing, level) => spareSeconds(logical, level) / capFactor(logical, landing, level);
function predict(power, level, meter, localOf) {
  const t = tierForMeter(meter);
  const d = Math.min(distance(power, C.tiers[t].multiplier), C.shot.MaxDistance);
  const spare = localOf ? physicalSpare(d, localOf(d), level) : spareSeconds(d, level);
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
function release(st, now, claimed, onPad, power, level, assist) {
  if (!st.session) return { ok: false, reason: 'not_charging' };
  const elapsed = now - st.session.startedAt;
  st.session = null;
  if (typeof claimed !== 'number' || !Number.isFinite(claimed) || Math.abs(claimed - elapsed) > C.shot.TimestampTolerance) return { ok: false, reason: 'bad_timestamp' };
  if (elapsed > C.shot.MaxChargeSeconds) return { ok: false, reason: 'timeout' };
  if (elapsed < C.shot.MinHoldSeconds) return { ok: false, reason: 'too_short' };
  if (!onPad) return { ok: false, reason: 'out_of_pad' };
  const p = predict(power, level, Math.min(1, meterValue(elapsed) + (assist || 0)));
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
C.alleyLength = num('AlleyLength');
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
    profile.inventory.push(pending); discover(profile, pending, 0); awarded = pending;
  }
  noteRun(profile, outcome, awarded);
  return { ok: true, outcome, awarded };
}
function finishRun(s, profile, runId, tr, tw) {
  if (s.phase !== 'Escape' && s.phase !== 'Resolved') return { ok: false, reason: 'not_escaping' };
  return settle(s, profile, runId, decide(tr, tw, C.chase.TieEpsilon));
}
const clearCooldown = (st) => { st.cooldownUntil = 0; };

// ---- Economy config (parsed from Config.luau so it cannot drift) ----
const block = (header) => { const i = cfgSrc.indexOf(header); const j = cfgSrc.indexOf('\n}\n', i); return cfgSrc.slice(i, j); };
const nums = (txt) => txt.split(',').map((x) => Number(x.trim())).filter((x) => !Number.isNaN(x));
C.ui = require('./uimirror');
C.econ = Object.fromEntries(['OfflineRate', 'OfflineCapHours', 'PadStoreSeconds', 'MaxTickSeconds', 'StartStorage',
  'ShopRange', 'StationRange', 'PadColumns', 'PadSpacing', 'RateLimitCount', 'PowerCurve', 'SpeedCurve', 'LuckCap', 'BaseMutationChance', 'MutationCap', 'WalkRateCount', 'WalkRateWindow'].map((k) => [k, num(k)]));
C.econ.slots = nums(cfgSrc.match(/Slots = \{ ([0-9, ]+) \}/)[1]);
C.econ.bulk = nums(cfgSrc.match(/BulkSteps = \{ ([0-9, ]+) \}/)[1]);
C.econ.sell = Object.fromEntries([...block('Config.Economy = {').matchAll(/^\t\t(\w+) = (\d+),$/gm)].map((m) => [m[1], Number(m[2])]));
C.upgrades = Object.fromEntries([...block('Config.Upgrades = {').matchAll(/^\t(\w+) = \{ Base = ([0-9.]+), Growth = ([0-9.]+), MaxLevel = (\d+), Step = ([0-9.]+) \},$/gm)]
  .map((m) => [m[1], { base: Number(m[2]), growth: Number(m[3]), max: Number(m[4]), step: Number(m[5]) }]));
C.mutations = Object.fromEntries([...block('Config.Mutations = {').matchAll(/^\t(\w+) = (\d+),$/gm)].map((m) => [m[1], Number(m[2])]));
C.zones = [...cfgSrc.matchAll(/\{ Name = "(\w+)", Theme = "([^"]+)", Local = (\d+) \},/g)].map((m) => ({ name: m[1], theme: m[2], local: Number(m[3]) }));
C.world = Object.fromEntries(['PadColumns', 'PadSpacing', 'IdleAnimateDistance', 'PlazaRadius', 'BaseRingRadius', 'BaseRingOffsetDegrees', 'SpawnSlots', 'MaxPlayers'].map((k) => [k, num(k)]));

const pblock = (h) => block(h);
C.prog = Object.fromEntries([...pblock('Config.Progression = {').matchAll(/^\t(\w+) = (-?[0-9.]+),/gm)].map((m) => [m[1], Number(m[2])]));
// Training (Config.Training / Config.Treadmill / Config.SpitPlatform), ASK-47.
C.training = Object.fromEntries(['TrainTickSeconds', 'TrainPollSeconds', 'HitCooldownSeconds', 'HitMaxHoldSeconds', 'SuperPerfectBonus', 'MaxSpeedLevel', 'MaxPower', 'TrainRange', 'TrainRateCount', 'TrainRateWindow'].map((k) => [k, num(k)]));
C.treadmill = [...block('Config.Treadmill = {').matchAll(/\{ Tier = (\d+), CashCost = (\d+), MinSpeedRequirement = (\d+), SpeedGainPerTick = ([0-9.]+), Look = (\d), Grade = (\d) \},/g)]
  .map((m) => ({ tier: +m[1], cost: +m[2], need: +m[3], gain: +m[4], look: +m[5], grade: +m[6] }));
C.platform = [...block('Config.SpitPlatform = {').matchAll(/\{ Tier = (\d+), CashCost = (\d+), MinPowerRequirement = (\d+), PowerGainPerHit = ([0-9.]+), SuperWindow = ([0-9.]+), Look = (\d), Grade = (\d) \},/g)]
  .map((m) => ({ tier: +m[1], cost: +m[2], need: +m[3], gain: +m[4], window: +m[5], look: +m[6], grade: +m[7] }));
C.perks = Object.fromEntries([...pblock('Config.Perks = {').matchAll(/^\t(\w+) = \{ Cost = ([0-9.]+), Growth = ([0-9.]+), MaxLevel = (\d+), Step = ([0-9.]+) \},$/gm)].map((m) => [m[1], { cost: Number(m[2]), growth: Number(m[3]), max: Number(m[4]), step: Number(m[5]) }]));
C.achievements = [...cfgSrc.matchAll(/\{ Id = "(\w+)", Name = "([^"]+)", Stat = "(\w+)", Goal = (\d+), Reward = (\d+)(?:, Title = "([^"]+)")? \}/g)]
  .map((m) => ({ id: m[1], name: m[2], stat: m[3], goal: Number(m[4]), reward: Number(m[5]), title: m[6] }));
C.titles = [...pblock('Config.Titles = {').matchAll(/\{ Name = "([^"]+)", Rebirths = (\d+), Prestige = (\d+) \}/g)].map((m) => ({ name: m[1], rebirths: Number(m[2]), prestige: Number(m[3]) }));
C.effects = [...pblock('Config.RebirthEffects = {').matchAll(/\{ Id = "(\w+)", Rebirths = (\d+), Prestige = (\d+) \}/g)].map((m) => ({ id: m[1], rebirths: Number(m[2]), prestige: Number(m[3]) }));
C.exclusive = [...pblock('Config.Exclusive = {').matchAll(/\{ Name = "([^"]+)", Rarity = "(\w+)", Rebirths = (\d+), Prestige = (\d+) \}/g)].map((m) => ({ name: m[1], rarity: m[2], rebirths: Number(m[3]), prestige: Number(m[4]) }));

// ---- EconomyMath mirror (src/shared/EconomyMath.luau) ----
const KINDS = ['Luck', 'Offline', 'Storage', 'Base', 'Mutation', 'Assist', 'Income']; // Power and Speed are trained (ASK-47)
const mutationFactor = (m) => (typeof C.mutations[m || 'Normal'] === 'number' ? C.mutations[m || 'Normal'] : 1);
const itemIncome = (rarity, m) => (typeof C.income[rarity] === 'number' ? C.income[rarity] * mutationFactor(m) : 0);
const sellPrice = (rarity, m) => (typeof C.econ.sell[rarity] === 'number' ? C.econ.sell[rarity] * mutationFactor(m) : 0);
const baseTotal = (incomes) => incomes.reduce((a, b) => a + b, 0);
const slotCount = (lvl) => C.econ.slots[Math.floor(Math.min(Math.max(lvl, 1), C.econ.slots.length)) - 1];
const incomeMultiplier = (l) => 1 + C.upgrades.Income.step * l;
const offlineRateFor = (l) => Math.min(1, C.econ.OfflineRate + C.upgrades.Offline.step * l);
const storageCapacity = (l) => C.econ.StartStorage + C.upgrades.Storage.step * l;
const powerFor = (l) => C.B.StartPower + C.upgrades.Power.step * l + C.econ.PowerCurve * l * l;
const speedFor = (l) => C.B.StartSpeedLevel + C.upgrades.Speed.step * l + C.econ.SpeedCurve * l * l;
const upgradeCost = (kind, level) => (!C.upgrades[kind] || level < 0 ? Infinity : Math.floor(C.upgrades[kind].base * Math.pow(C.upgrades[kind].growth, level)));
function planUpgrade(kind, level, money, request) {
  const none = (reason) => ({ ok: false, reason, count: 0, cost: 0, newLevel: level });
  const s = C.upgrades[kind];
  if (!s) return none('bad_kind');
  if (!Number.isFinite(money) || money < 0 || !Number.isFinite(level) || level < 0) return none('bad_state');
  let want;
  if (request === 'MAX') want = s.max;
  else if (typeof request === 'number' && C.econ.bulk.includes(request)) want = request;
  else return none('bad_count');
  const room = s.max - level;
  if (room <= 0) return none('max_level');
  want = Math.min(want, room);
  let count = 0, cost = 0;
  while (count < want) { const c = upgradeCost(kind, level + count); if (cost + c > money) break; cost += c; count++; }
  if (count === 0 || (request !== 'MAX' && count < want)) return none('unaffordable');
  return { ok: true, count, cost, newLevel: level + count };
}
const offlineCapSeconds = () => C.econ.OfflineCapHours * 3600;
const offlineAmount = (rate, away, offRate, cap) => (!Number.isFinite(rate) || !Number.isFinite(away) || rate <= 0 || away <= 0 ? 0 : rate * offRate * Math.min(away, cap));
const effectiveRate = (r) => r;
const timeToFirstUpgrades = (rate) => ({ power: C.platform[1].cost / effectiveRate(rate), speed: C.treadmill[1].cost / effectiveRate(rate) });
const dailyEstimate = (rate, offRate) => ({ perDay: offlineAmount(rate, 86400, offRate, offlineCapSeconds()), capHours: C.econ.OfflineCapHours });

// ---- Social fields (SocialMath.defaults / clean, SocialLogic.noteRun) ----
const socialDefaults = () => ({ records: { lifetimeMoney: 0, escapes: 0, captures: 0, winStreak: 0, bestStreak: 0, longestSpit: 0, trades: 0, gifts: 0, visitsMade: 0, visitsReceived: 0 },
  achievements: {}, mailbox: [], transfers: {}, trades: { done: {}, log: [] }, social: { tradeOptIn: false, visitsOpen: true } });
const isObj = (x) => x !== null && typeof x === 'object' && !Array.isArray(x);
function socialClean(raw) {
  const d = socialDefaults();
  if (!isObj(raw.records)) raw.records = d.records;
  for (const [k, v] of Object.entries(d.records)) if (typeof raw.records[k] !== 'number' || !Number.isFinite(raw.records[k])) raw.records[k] = v;
  if (!isObj(raw.achievements)) raw.achievements = d.achievements;
  if (!Array.isArray(raw.mailbox)) raw.mailbox = d.mailbox;
  if (!isObj(raw.transfers)) raw.transfers = d.transfers;
  if (!isObj(raw.trades)) raw.trades = d.trades;
  if (!isObj(raw.trades.done)) raw.trades.done = {};
  if (!Array.isArray(raw.trades.log)) raw.trades.log = [];
  if (!isObj(raw.social)) raw.social = d.social;
  if (typeof raw.social.tradeOptIn !== 'boolean') raw.social.tradeOptIn = false;
  if (typeof raw.social.visitsOpen !== 'boolean') raw.social.visitsOpen = true;
}
function noteRun(p, outcome, item) {
  const r = p.records; if (!r) return;
  if (outcome === 'success') { r.escapes++; r.winStreak++; r.bestStreak = Math.max(r.bestStreak, r.winStreak); if (item) r.longestSpit = Math.max(r.longestSpit, item.distance); }
  else if (outcome === 'captured') { r.captures++; r.winStreak = 0; }
}
function storeClean(raw) {
  if (!isObj(raw.store)) raw.store = { owned: {}, timed: {}, receipts: {}, granted: {} };
  for (const k of ['owned', 'timed', 'receipts', 'granted']) if (!isObj(raw.store[k])) raw.store[k] = {};
}
const earned = (p, amount) => { if (p.records && amount > 0) p.records.lifetimeMoney += amount; };

// ---- EconomyLogic mirror (src/server/EconomyLogic.luau) ----
const defaultProgression = () => ({ rebirths: 0, totalRebirths: 0, bestRebirths: 0, prestige: 0, shards: 0, perks: {}, title: C.titles[0].name, claimed: {}, txn: '', fuseTxn: '' });
const newProfile = () => ({ version: C.dataVersion, money: 0, power: C.B.StartPower, speedLevel: 0, treadmillTier: 1, spitPlatformTier: 1, bestDistance: 0, settings: require('./uimirror').settingsDefaults(), tutorial: require('./uimirror').tutorialDefault(), progression: defaultProgression(), discovered: {},
  lastLogout: 0, inventory: [], placements: {}, padCash: {}, baseLevel: 1, upgrades: {}, offline: { accounted: 0, pending: 0, away: 0, claimedAt: 0 }, spit: 'basic', spitSeen: {}, ...socialDefaults(), events: require('./eventsmirror').defaults(), cosmetics: {}, store: { owned: {}, timed: {}, receipts: {}, granted: {} } });
const eFail = (reason) => ({ ok: false, reason });
const eSlots = (p) => Math.min(C.econ.slots[C.econ.slots.length - 1], slotCount(p.baseLevel) + storeHook.slots(p));
const eFind = (p, id) => { if (typeof id !== 'string') return [null, null]; const i = p.inventory.findIndex((x) => x.id === id); return i < 0 ? [null, null] : [p.inventory[i], i]; };
const ePad = (p, pad) => (typeof pad === 'number' && Number.isFinite(pad) && pad === Math.floor(pad) && pad >= 1 && pad <= eSlots(p) ? pad : null);
const padOfItem = (p, id) => Object.keys(p.placements).find((k) => p.placements[k] === id) || null;
const firstFree = (p) => { for (let i = 1; i <= eSlots(p); i++) if (p.placements[String(i)] === undefined) return i; return null; };
const itemAt = (p, pad) => { const id = p.placements[String(pad)]; return id ? eFind(p, id)[0] : null; };
const bonusHook = { income: () => 1 };
const storeHook = { income: () => 1, slots: () => 0, storage: () => 0, offline: () => 0 };
const padRate = (p, pad) => { const it = itemAt(p, pad); return it ? itemIncome(it.rarity, it.mutation) * incomeMultiplier(p.upgrades.Income || 0) * (p.progression ? permanentMultiplier(p.progression.rebirths, p.progression.prestige) : 1) * bonusHook.income() * storeHook.income(p) : 0; };
const totalRate = (p) => { const a = []; for (let i = 1; i <= eSlots(p); i++) a.push(padRate(p, i)); return baseTotal(a); };
function ePlace(p, itemId, pad) {
  const [item] = eFind(p, itemId);
  if (!item) return eFail('unknown_item');
  if (padOfItem(p, item.id)) return eFail('already_placed');
  if (item.reserved) return eFail('reserved');
  let target;
  if (pad === undefined || pad === null) { target = firstFree(p); if (!target) return eFail('base_full'); }
  else { target = ePad(p, pad); if (!target) return eFail('bad_pad'); if (p.placements[String(target)] !== undefined) return eFail('pad_taken'); }
  p.placements[String(target)] = item.id; item.placed = true;
  return { ok: true, pad: target };
}
// EconomyLogic.equipBest (ASK-54): strongest creatures (money/s) onto the pads; weaker ones back to storage.
function eEquipBest(p) {
  const slots = eSlots(p);
  let fixed = 0;
  const cands = [];
  for (const it of p.inventory) { if (it.reserved) { if (padOfItem(p, it.id)) fixed++; } else cands.push(it); }
  const rate = (it) => itemIncome(it.rarity, it.mutation);
  cands.sort((x, y) => (rate(y) - rate(x)) || ((padOfItem(p, y.id) ? 1 : 0) - (padOfItem(p, x.id) ? 1 : 0)) || (x.id < y.id ? -1 : x.id > y.id ? 1 : 0));
  const keep = new Set(cands.slice(0, Math.max(0, slots - fixed)).map((it) => it.id));
  const removed = [], placed = [];
  let banked = 0;
  for (let i = 1; i <= slots; i++) {
    const id = p.placements[String(i)];
    const [it] = id ? eFind(p, id) : [];
    if (it && !it.reserved && !keep.has(it.id)) { banked += eUnplace(p, i).collected || 0; removed.push(it.id); }
  }
  for (const it of cands) if (keep.has(it.id) && !padOfItem(p, it.id) && ePlace(p, it.id).ok) placed.push(it.id);
  if (!placed.length && !removed.length) return eFail('already_best');
  return { ok: true, placed, removed, collected: banked };
}
function eSwap(p, a, b) {
  const pa = ePad(p, a), pb = ePad(p, b);
  if (!pa || !pb) return eFail('bad_pad');
  if (pa === pb) return eFail('same_pad');
  const ka = String(pa), kb = String(pb);
  const ia = p.placements[ka], ib = p.placements[kb];
  if (ia === undefined && ib === undefined) return eFail('empty');
  const set = (o, k, v) => { if (v === undefined) delete o[k]; else o[k] = v; };
  set(p.placements, ka, ib); set(p.placements, kb, ia);
  const ca = p.padCash[ka], cb = p.padCash[kb];
  set(p.padCash, ka, cb); set(p.padCash, kb, ca);
  return { ok: true };
}
function eUnplace(p, pad) {
  const pd = ePad(p, pad);
  if (!pd) return eFail('bad_pad');
  const k = String(pd), id = p.placements[k];
  if (!id) return eFail('empty');
  const cash = p.padCash[k] || 0;
  p.money += cash; earned(p, cash); delete p.padCash[k]; delete p.placements[k];
  const [item] = eFind(p, id); if (item) item.placed = false;
  return { ok: true, collected: cash };
}
function eCollect(p, pad) {
  const pd = ePad(p, pad);
  if (!pd) return eFail('bad_pad');
  const k = String(pd), cash = p.padCash[k] || 0;
  if (p.placements[k] === undefined || cash <= 0) return eFail('nothing');
  p.money += cash; earned(p, cash); delete p.padCash[k];
  return { ok: true, collected: cash };
}
function eCollectAll(p) {
  let total = 0;
  for (let i = 1; i <= eSlots(p); i++) { const r = eCollect(p, i); if (r.ok) total += r.collected; }
  return total <= 0 ? eFail('nothing') : { ok: true, collected: total };
}
function eFavorite(p, id, on) {
  const [item] = eFind(p, id);
  if (!item) return eFail('unknown_item');
  if (typeof on !== 'boolean') return eFail('bad_value');
  item.favorite = on; return { ok: true, favorite: on };
}
function eSell(p, id) {
  const [item, index] = eFind(p, id);
  if (!item) return eFail('unknown_item');
  if (item.favorite) return eFail('favorite');
  if (item.reserved) return eFail('reserved');
  const price = sellPrice(item.rarity, item.mutation);
  const k = padOfItem(p, item.id);
  if (k) { p.money += p.padCash[k] || 0; earned(p, p.padCash[k] || 0); delete p.padCash[k]; delete p.placements[k]; }
  p.inventory.splice(index, 1); p.money += price; earned(p, price);
  return { ok: true, price };
}
function eBuyUpgrade(p, kind, request) {
  if (typeof kind !== 'string' || !KINDS.includes(kind)) return eFail('bad_kind');
  const level = kind === 'Base' ? p.baseLevel - 1 : (p.upgrades[kind] || 0);
  const plan = planUpgrade(kind, level, p.money, request);
  if (!plan.ok) return eFail(plan.reason || 'unaffordable');
  p.money -= plan.cost;
  if (kind === 'Base') p.baseLevel = plan.newLevel + 1;
  p.upgrades[kind] = plan.newLevel;
  return { ok: true, count: plan.count, cost: plan.cost, level: plan.newLevel };
}
function eAccrue(p, dt) {
  if (!Number.isFinite(dt) || dt <= 0) return 0;
  dt = Math.min(dt, C.econ.MaxTickSeconds);
  let total = 0;
  for (let i = 1; i <= eSlots(p); i++) {
    const rate = padRate(p, i);
    if (rate > 0) { const k = String(i); p.padCash[k] = Math.min(rate * C.econ.PadStoreSeconds, (p.padCash[k] || 0) + rate * dt); total += rate; }
  }
  return total;
}
const eOfflineRate = (p) => Math.min(1, offlineRateFor(p.upgrades.Offline || 0) + storeHook.offline(p));
function eAccountOffline(p, now) {
  const off = p.offline, last = p.lastLogout;
  if (!Number.isFinite(last) || last <= 0 || off.accounted === last) return eFail('nothing');
  const away = Math.max(0, now - last), rate = totalRate(p), cap = offlineCapSeconds();
  const gained = offlineAmount(rate, away, eOfflineRate(p), cap), ceiling = offlineAmount(rate, cap, eOfflineRate(p), cap);
  off.pending = Math.max(off.pending, Math.min(off.pending + gained, ceiling)); off.away = away; off.accounted = last;
  return { ok: true, pending: off.pending, away, capped: away > cap };
}
function eClaimOffline(p, now) {
  const off = p.offline;
  if (off.pending <= 0) return eFail('nothing');
  const amount = off.pending, away = off.away;
  p.money += amount; earned(p, amount); off.pending = 0; off.claimedAt = now;
  return { ok: true, amount, away, cappedSeconds: Math.min(away, offlineCapSeconds()) };
}

// ---- Effects with consumers (EconomyMath luck / mutation / assist / storage) ----
const luckChance = (l) => Math.min(C.econ.LuckCap, C.upgrades.Luck.step * l);
const mutationChance = (l) => Math.min(C.econ.MutationCap, C.econ.BaseMutationChance + C.upgrades.Mutation.step * l);
const assistBonus = (l) => C.upgrades.Assist.step * l;
const hasRoom = (owned, storageLevel) => owned < storageCapacity(storageLevel);
const MUTATIONS = ['Golden', 'Diamond', 'Frozen', 'Toxic', 'Electric', 'Lava', 'Rainbow', 'Galaxy', 'Glitched', 'Celestial'];
function pickMutation(roll) {
  const total = MUTATIONS.reduce((a, n) => a + 1 / mutationFactor(n), 0);
  let x = Math.min(Math.max(roll, 0), 0.999999) * total;
  for (const n of MUTATIONS) { x -= 1 / mutationFactor(n); if (x < 0) return n; }
  return MUTATIONS[MUTATIONS.length - 1];
}
const nextRarity = (r) => { const i = C.rarity.findIndex((x) => x.name === r); return i >= 0 && C.rarity[i + 1] ? C.rarity[i + 1].name : null; };
function rollOutcome(zone, luckLevel, mutLevel, r1, r2, r3) {
  let rarity = zone, jackpot = false;
  const up = nextRarity(zone);
  if (up && r1 < luckChance(luckLevel)) { rarity = up; jackpot = true; }
  return { rarity, mutation: r2 < mutationChance(mutLevel) ? pickMutation(r3) : null, jackpot };
}
const spitUnlocked = (p, i) => i <= 1 || (p.cosmetics && p.cosmetics[SPIT_IDS[i - 1]]) || (!PAID_SPIT_IDS.includes(SPIT_IDS[i - 1]) && zonesRaw()[i - 2] !== undefined && p.bestDistance > zonesRaw()[i - 2].upper);
const zonesRaw = () => zones;
function eEquipSpit(p, id) {
  if (typeof id !== 'string') return eFail('bad_value');
  const i = SPIT_IDS.indexOf(id);
  if (i < 0) return eFail('bad_value');
  if (!spitUnlocked(p, i + 1)) return eFail('locked');
  p.spit = id; return { ok: true, spit: id };
}
const PAID_SPIT_IDS = [...fs.readFileSync(path.join(root, 'src/shared/WorldData.luau'), 'utf8').matchAll(/\{ id = "(\w+)", name = "[^"]+", color[^\n]*paid = true/g)].map((x) => x[1]);
const CALENDAR_COSMETICS = [...fs.readFileSync(path.join(root, 'src/shared/Config.luau'), 'utf8').matchAll(/Day = \d+, Cosmetic = "(\w+)"/g)].map((x) => x[1]);
const SPIT_IDS = [...fs.readFileSync(path.join(root, 'src/shared/WorldData.luau'), 'utf8').matchAll(/\{ id = "(\w+)", name = "[^"]+", color/g)].map((m) => m[1]);

// Mirror of the fields of EconomyLogic.snapshot that the base manager shows, and of EconomyText.
function eSnapshotLite(p) {
  const pads = {};
  for (let i = 1; i <= eSlots(p); i++) { const it = itemAt(p, i); if (it) pads[String(i)] = { creature: it.creature, income: padRate(p, i) }; }
  const rate = totalRate(p);
  return { money: p.money, rate, slots: eSlots(p), pads, storage: { used: p.inventory.length, capacity: storageCapacity(p.upgrades.Storage || 0) },
    offline: { estimate: { perDay: offlineAmount(rate, 86400, eOfflineRate(p), offlineCapSeconds()), explain: `You earn ${Math.floor(eOfflineRate(p) * 100 + 0.5)}% of your rate while away, for at most ${C.econ.OfflineCapHours} hours per trip.` } } };
}
const fmtN = (n) => (n >= 1e12 ? n.toExponential(2) : String(Math.floor(n + 0.5)).replace(/\B(?=(\d{3})+(?!\d))/g, ','));
// EconomyText.abbrev: K, M, B, T with one decimal (".0" dropped); whole numbers under 1000.
function abbrevN(n) {
  if (Number.isNaN(n)) return '0';
  if (n < 0) return '-' + abbrevN(-n);
  const whole = Math.floor(n + 0.5);
  if (whole < 1000) return String(whole);
  for (const [scale, unit] of [[1e3, 'K'], [1e6, 'M'], [1e9, 'B'], [1e12, 'T']]) {
    const v = Math.floor((n / scale) * 10 + 0.5) / 10;
    if (v < 1000) return (Number.isInteger(v) ? String(v) : v.toFixed(1)) + unit;
  }
  return n.toExponential(2); // "1.50e+15", the same as Luau's %.2e for these exponents
}
const textOf = {
  header: (s) => `Cash $${fmtN(s.money || 0)}  |  Base $${fmtN(s.rate || 0)}/s`,
  storage: (s) => `Stored creatures  (${s.storage.used} / ${s.storage.capacity})`,
  estimate: (s) => `Away for a day you would earn about $${fmtN(s.offline.estimate.perDay)}.\n${s.offline.estimate.explain}`,
  padLine: (i, pad) => (pad ? `${i}. ${pad.creature}  $${abbrevN(pad.income)}/s` : `${i}. (empty)`),
};

// ---- DataService migration mirror ----
function migrateProfile(raw) {
  if (raw === null || typeof raw !== 'object') return null;
  const v = raw.version;
  if (typeof v !== 'number' || !Number.isFinite(v) || v > C.dataVersion) return null;
  for (let n = v; n < C.dataVersion; n++) {
    if (n === 1 && (raw.inventory === null || typeof raw.inventory !== 'object')) raw.inventory = [];
    if (n === 2) {
      raw.placements = raw.placements && typeof raw.placements === 'object' ? raw.placements : {};
      raw.padCash = raw.padCash && typeof raw.padCash === 'object' ? raw.padCash : {};
      raw.baseLevel = Number.isFinite(raw.baseLevel) ? raw.baseLevel : 1;
      raw.upgrades = raw.upgrades && typeof raw.upgrades === 'object' ? raw.upgrades : {};
      raw.offline = raw.offline && typeof raw.offline === 'object' ? raw.offline : { accounted: 0, pending: 0, away: 0, claimedAt: 0 };
      let k = 0;
      if (Array.isArray(raw.inventory)) for (const it of raw.inventory) {
        if (it && it.placed === true) { if (k < C.econ.slots[0]) { k++; raw.placements[String(k)] = it.id; } else it.placed = false; }
      }
    }
    if (n === 3) {
      raw.progression = raw.progression && typeof raw.progression === 'object' ? raw.progression : defaultProgression();
      raw.discovered = raw.discovered && typeof raw.discovered === 'object' ? raw.discovered : {};
      if (Array.isArray(raw.inventory)) for (const it of raw.inventory) {
        const e = it && typeof it === 'object' ? entryOf(it.creature) : null;
        if (!e) continue;
        const rec = raw.discovered[e.id] || (raw.discovered[e.id] = { first: typeof it.acquired === 'number' ? it.acquired : 0, mutations: {} });
        rec.mutations[it.mutation || 'Normal'] = true;
      }
    }
    if (n === 4) {
      socialClean(raw);
      if (Array.isArray(raw.inventory)) for (const it of raw.inventory) if (it && typeof it.distance === 'number' && Number.isFinite(it.distance)) raw.records.longestSpit = Math.max(raw.records.longestSpit, it.distance);
    }
    if (n === 5) require('./eventsmirror').clean(raw);
    if (n === 6) storeClean(raw);
    if (n === 7) {
      raw.treadmillTier = qualifiedTier('Treadmill', Number.isFinite(raw.speedLevel) ? raw.speedLevel : C.B.StartSpeedLevel);
      raw.spitPlatformTier = qualifiedTier('SpitPlatform', Number.isFinite(raw.power) ? raw.power : C.B.StartPower);
    }
    raw.version = n + 1;
  }
  if (raw.tutorial === undefined && ((Array.isArray(raw.inventory) && raw.inventory.length > 0) || (typeof raw.bestDistance === 'number' && raw.bestDistance > 0))) raw.tutorial = require('./uimirror').veteran();
  const base = newProfile(); delete base.version;
  for (const [k, val] of Object.entries(base)) if (raw[k] === undefined) raw[k] = JSON.parse(JSON.stringify(val));
  socialClean(raw); require('./eventsmirror').clean(raw); storeClean(raw);
  raw.settings = require('./uimirror').settingsClean(raw.settings);
  raw.tutorial = require('./uimirror').tutorialClean(raw.tutorial);
  if (raw.progression === null || typeof raw.progression !== 'object') raw.progression = defaultProgression();
  for (const [k, val] of Object.entries(defaultProgression())) if (typeof raw.progression[k] !== typeof val) raw.progression[k] = val;
  if (raw.discovered === null || typeof raw.discovered !== 'object') raw.discovered = {};
  if (typeof raw.inventory !== 'object' || raw.inventory === null) raw.inventory = [];
  for (const k of ['placements', 'padCash', 'upgrades']) if (typeof raw[k] !== 'object' || raw[k] === null) raw[k] = {};
  if (typeof raw.offline !== 'object' || raw.offline === null) raw.offline = { accounted: 0, pending: 0, away: 0, claimedAt: 0 };
  for (const [k, val] of Object.entries({ accounted: 0, pending: 0, away: 0, claimedAt: 0 })) if (typeof raw.offline[k] !== 'number') raw.offline[k] = val;
  if (!Number.isFinite(raw.baseLevel)) raw.baseLevel = 1;
  raw.treadmillTier = cleanTier('Treadmill', raw.treadmillTier);
  raw.spitPlatformTier = cleanTier('SpitPlatform', raw.spitPlatformTier);
  return raw;
}

// ---- WorldData mirror (src/shared/WorldData.luau) ----
const slug = (name) => name.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$/g, '');
const BODY = ['Ball', 'Block', 'Cylinder'], HEAD = BODY, FEATURE = ['none', 'horns', 'ears', 'antenna', 'fins', 'crown'], LEGS = ['two', 'four', 'wheels'];
const RADIX = [3, 4, 3, 6, 3, 2];
function recipeFor(n, tier) {
  let rest = n; const d = [];
  for (const r of RADIX) { d.push(rest % r); rest = Math.floor(rest / r); }
  return { body: BODY[d[0]], bodyScale: [1, 2, 3, 4][d[1]], head: HEAD[d[2]], feature: FEATURE[d[3]], legs: LEGS[d[4]], tail: d[5] === 1,
    hue: (n * 0.61803398875) % 1, sat: 0.45 + 0.04 * tier, val: 0.95 - 0.015 * tier };
}
const signature = (r) => `${r.body}${r.bodyScale}.${r.head}.${r.feature}.${r.legs}.${r.tail ? 'T' : '-'}`;
const IDLES = ['bob', 'sway', 'hop', 'spin', 'pulse', 'wobble'], CARRY_KEYS = ['small', 'normal', 'big'], SOUND_KEYS = ['ping', 'snap', 'splash', 'jump', 'thud'];
const roster = []; { let n = 0; C.rarity.forEach((rule, i) => { for (const name of C.creatures[rule.name]) {
  const recipe = recipeFor(n, i + 1);
  roster.push({ id: slug(name), name, rarity: rule.name, tier: i + 1, index: n + 1, income: C.income[rule.name], sale: C.econ.sell[rule.name], recipe, signature: signature(recipe),
    idle: IDLES[n % IDLES.length], carry: CARRY_KEYS[n % CARRY_KEYS.length], sound: SOUND_KEYS[i % SOUND_KEYS.length], icon: 'viewport:' + slug(name) });
  n++; } }); }
const zones = []; { let lower = 0, localLo = 0; C.rarity.forEach((rule, i) => {
  zones.push({ index: i + 1, rarity: rule.name, theme: C.zones[i].theme, wall: C.wallNames[rule.name], lower, upper: rule.bound, localLo, localHi: localLo + C.zones[i].local });
  lower = rule.bound; localLo += C.zones[i].local; }); }
const zoneFor = (d) => zones.find((z) => d <= z.upper) || zones[zones.length - 1];
function localDistance(d) {
  if (Number.isNaN(d) || d <= 0) return 0;
  const z = zoneFor(d), span = z.localHi - z.localLo;
  const frac = z.upper === Infinity ? 1 - 1 / (1 + (d - z.lower) / z.lower) : (d - z.lower) / (z.upper - z.lower);
  return z.localLo + span * frac;
}
const padLocal = (index, slots) => { const cols = C.world.PadColumns, row = Math.floor((index - 1) / cols), col = (index - 1) % cols;
  const rowsTotal = Math.ceil(slots / cols), sp = C.world.PadSpacing; return { x: (col - (cols - 1) / 2) * sp, z: (row - (rowsTotal - 1) / 2) * sp }; };
const baseRows = (slots) => Math.ceil(slots / C.world.PadColumns);
// Compression applied to a run (ChaseService.onLaunch): same times in seconds, fewer physical studs.
// ChaseMath.runPlan: compression, then the WalkSpeed cap factor k on the runner AND the wall.
function runPlan(logical, landing, level) {
  const scale = compression(logical, landing), k = capFactor(logical, landing, level);
  const ws = wallSpeed(logical) * scale * k, start = wallStart(logical) * scale;
  return { scale, k, runnerSpeed: walkSpeed(runnerSpeed(level) * scale), wallSpeed: ws, wallStart: start, wallTime: wallCrossTime(start, ws, 0), spare: spareSeconds(logical, level) / k };
}
function compressRun(logical, level) {
  const landing = localDistance(logical);
  return { landing, ...runPlan(logical, landing, level) };
}

// ---- Exclusive creatures (WorldData.exclusive) ----
const exclusive = C.exclusive.map((ex, k) => {
  const n = roster.length + k, tier = C.rarity.findIndex((r) => r.name === ex.rarity) + 1, recipe = recipeFor(n, tier);
  return { id: slug(ex.name), name: ex.name, rarity: ex.rarity, tier, index: n + 1, income: C.income[ex.rarity], sale: C.econ.sell[ex.rarity], recipe, signature: signature(recipe),
    idle: IDLES[n % IDLES.length], carry: CARRY_KEYS[n % CARRY_KEYS.length], sound: SOUND_KEYS[(tier - 1) % SOUND_KEYS.length], icon: 'viewport:' + slug(ex.name), exclusive: true };
});
function entryOf(idOrName) { return roster.find((e) => e.id === idOrName || e.id === slug(idOrName)) || exclusive.find((e) => e.id === idOrName || e.id === slug(idOrName)) || null; }

// ---- ProgressionMath mirror (src/shared/ProgressionMath.luau) ----
const PR = C.prog;
const rarityIndex = (name) => C.rarity.findIndex((r) => r.name === name) + 1;
const rebirthMoney = (done) => Math.floor(PR.RebirthMoneyBase * PR.RebirthMoneyGrowth ** done);
function rebirthZone() {
  const i = Math.min(Math.max(PR.RebirthZone, 1), C.rarity.length);
  return { index: i, rarity: C.rarity[i - 1].name, theme: C.zones[i - 1].theme, lower: i > 1 ? C.rarity[i - 2].bound : 0 };
}
const zoneCaught = (items) => items.some((it) => it.exclusive !== true && typeof it.distance === 'number' && it.distance > rebirthZone().lower);
const permanentMultiplier = (rebirths, prestige) => (1 + PR.IncomePerRebirth * rebirths) * (1 + PR.PrestigeIncomePerLevel * prestige);
const shardsFor = (done) => PR.ShardsBase + PR.ShardsPerRebirth * done;
const perkCost = (id, level) => (!C.perks[id] || level >= C.perks[id].max ? null : Math.floor(C.perks[id].cost * C.perks[id].growth ** level));
const perkEffect = (id, level) => (C.perks[id] ? C.perks[id].step * level : 0);
const unlockedOf = (list, best, prestige) => list.filter((e) => best >= e.rebirths && prestige >= e.prestige);
const titlesFor = (best, prestige) => unlockedOf(C.titles, best, prestige).map((t) => t.name);
const achievementTitles = (ach) => C.achievements.filter((a) => a.title && ach && ach[a.id] !== undefined).map((a) => a.title);
const titlesOf = (p) => [...titlesFor(p.progression.bestRebirths, p.progression.prestige), ...achievementTitles(p.achievements)];
const effectFor = (best, prestige) => { const l = unlockedOf(C.effects, best, prestige); return l.length ? l[l.length - 1].id : null; };
const exclusivesFor = (best, prestige) => unlockedOf(C.exclusive, best, prestige);
const LADDER = ['Normal', ...MUTATIONS];
const nextMutation = (m) => { const i = LADDER.indexOf(m || 'Normal'); return i >= 0 && i + 1 < LADDER.length ? LADDER[i + 1] : null; };
const machineCostFor = (sale) => Math.max(PR.MachineMinCost, Math.floor(PR.MachineCostFactor * sale));
function machineOdds() {
  const total = MUTATIONS.reduce((a, n) => a + 1 / mutationFactor(n), 0);
  return [{ name: 'Nothing', chance: PR.MachineFailChance }, ...MUTATIONS.map((n) => ({ name: n, chance: (1 - PR.MachineFailChance) * (1 / mutationFactor(n)) / total }))];
}
const machineRoll = (r) => (r < PR.MachineFailChance ? null : pickMutation((r - PR.MachineFailChance) / (1 - PR.MachineFailChance)));

// ---- ProgressionLogic mirror (src/server/ProgressionLogic.luau) ----
function discover(profile, item, now) {
  const e = entryOf(item.creature);
  if (!e) return false;
  if (!profile.discovered) profile.discovered = {};
  let rec = profile.discovered[e.id]; const isNew = !rec;
  if (!rec) { rec = { first: now, mutations: {} }; profile.discovered[e.id] = rec; }
  rec.mutations[item.mutation || 'Normal'] = true;
  return isNew;
}
function indexSummary(p) {
  let found = 0, mut = 0, exFound = 0;
  for (const e of roster) { const r = p.discovered[e.id]; if (r) { found++; mut += Object.keys(r.mutations).length; } }
  for (const e of exclusive) if (p.discovered[e.id]) exFound++;
  return { found, total: roster.length, exclusiveFound: exFound, exclusiveTotal: exclusive.length, mutationsFound: mut };
}
const progIncomeMultiplier = (p) => (p.progression ? permanentMultiplier(p.progression.rebirths, p.progression.prestige) : 1);
const luckLevels = (p) => (p.progression ? PR.LuckLevelsPerRebirth * p.progression.rebirths + perkEffect('Lucky', p.progression.perks.Lucky || 0) : 0);
const potentialRate = (incomes, slots, incomeMult, permanent) => [...incomes].sort((a, b) => b - a).slice(0, slots).reduce((a, b) => a + b, 0) * incomeMult * permanent;
function goalState(done, money, zoneMet, potential = 0) {
  const z = rebirthZone(), floor = Math.floor(potential * PR.RebirthPaceSeconds), need = Math.max(rebirthMoney(done), floor);
  const mm = money >= need;
  return { money: need, zone: z.theme, rarity: z.rarity, moneyMet: mm, zoneMet, met: mm && zoneMet && done < PR.RebirthMaxCount, floor };
}
const tradeLocked = (p) => p.inventory.some((it) => it.reserved !== undefined && it.reserved !== null) || (p.transfers && Object.keys(p.transfers).length > 0);
const goals = (p) => goalState(p.progression.rebirths, p.money, zoneCaught(p.inventory),
  potentialRate(p.inventory.map((i) => itemIncome(i.rarity, i.mutation)), slotCount(p.baseLevel), incomeMultiplier(p.upgrades.Income || 0), progIncomeMultiplier(p)));
const clone = (o) => JSON.parse(JSON.stringify(o));
function transact(p, fn) {
  const backup = clone({ money: p.money, power: p.power, speedLevel: p.speedLevel, pending: p.offline.pending, treadmillTier: p.treadmillTier, spitPlatformTier: p.spitPlatformTier,
    padCash: p.padCash, upgrades: p.upgrades, progression: p.progression, inventory: p.inventory, discovered: p.discovered, placements: p.placements });
  try { return fn(); } catch (e) {
    p.money = backup.money; p.power = backup.power; p.speedLevel = backup.speedLevel; p.offline.pending = backup.pending;
    p.treadmillTier = backup.treadmillTier; p.spitPlatformTier = backup.spitPlatformTier;
    for (const k of ['padCash', 'upgrades', 'progression', 'discovered', 'placements']) { for (const x of Object.keys(p[k])) delete p[k][x]; Object.assign(p[k], backup[k]); }
    p.inventory.length = 0; p.inventory.push(...backup.inventory);
    return { ok: false, reason: 'failed' };
  }
}
function grantExclusives(p, ctx) {
  const pr = p.progression, granted = [];
  for (const ex of exclusivesFor(pr.bestRebirths, pr.prestige)) {
    const id = slug(ex.name);
    if (!pr.claimed[id]) {
      const item = { id: ctx.newId(), creature: ex.name, rarity: ex.rarity, distance: 0, acquired: ctx.now, exclusive: true };
      p.inventory.push(item); discover(p, item, ctx.now); pr.claimed[id] = true; granted.push(ex.name);
    }
  }
  return granted;
}
const lossOf = (p, creatures) => ({ money: p.money, padCash: Object.values(p.padCash).reduce((a, b) => a + b, 0), offlinePending: p.offline.pending,
  power: p.power, speed: p.speedLevel, treadmillTier: p.treadmillTier, spitPlatformTier: p.spitPlatformTier, creatures: creatures ? p.inventory.filter((i) => i.exclusive !== true).length : 0 });
const rebirthLossIds = (p) => p.inventory.filter(it => it.exclusive !== true).map(it => it.id).sort();
function rebirthPreview(p) {
  const pr = p.progression, g = goals(p), after = pr.rebirths + 1, best = Math.max(pr.bestRebirths, after), locked = tradeLocked(p);
  return { ok: g.met && !locked, reason: pr.rebirths >= PR.RebirthMaxCount ? 'max' : !g.met ? 'goals' : locked ? 'trade_locked' : undefined, goals: g, lose: lossOf(p, true),
    gain: { incomeBefore: permanentMultiplier(pr.rebirths, pr.prestige), incomeAfter: permanentMultiplier(after, pr.prestige),
      trainingBefore: 1 + PR.TrainingPerRebirth * pr.rebirths, trainingAfter: 1 + PR.TrainingPerRebirth * after, luckLevels: PR.LuckLevelsPerRebirth, shards: shardsFor(pr.rebirths),
      exclusives: exclusivesFor(best, pr.prestige).filter((ex) => !pr.claimed[slug(ex.name)]).map((ex) => ex.name), effect: effectFor(best, pr.prestige), startCash: perkEffect('StartCash', pr.perks.StartCash || 0) } };
}
function applyReset(p) {
  const pr = p.progression;
  p.money = perkEffect('StartCash', pr.perks.StartCash || 0);
  for (const k of Object.keys(p.padCash)) delete p.padCash[k];
  p.offline.pending = 0; delete p.upgrades.Power; delete p.upgrades.Speed;
  p.power = C.B.StartPower; p.speedLevel = C.B.StartSpeedLevel;
  p.treadmillTier = 1; p.spitPlatformTier = 1;
}
function resetCreatures(p) {
  const kept = new Set(p.inventory.filter((i) => i.exclusive === true).map((i) => i.id));
  for (let i = p.inventory.length - 1; i >= 0; i--) if (!kept.has(p.inventory[i].id)) p.inventory.splice(i, 1);
  for (const [pad, id] of Object.entries(p.placements)) if (!kept.has(id)) delete p.placements[pad];
}
const badTxn = (txn, last) => (typeof txn !== 'string' || txn === '' ? { ok: false, reason: 'bad_txn' } : last === txn ? { ok: false, reason: 'repeat' } : null);
function rebirth(p, txn, ctx, previewIds) {
  const pr = p.progression, bad = badTxn(txn, pr.txn);
  if (bad) return bad;
  if (pr.rebirths >= PR.RebirthMaxCount) return { ok: false, reason: 'max' };
  const ids = rebirthLossIds(p);
  if (ids.length !== previewIds.length || ids.some((id, i) => id !== previewIds[i])) return { ok: false, reason: 'inventory_changed' };
  if (!goals(p).met) return { ok: false, reason: 'goals' };
  if (tradeLocked(p)) return { ok: false, reason: 'trade_locked' };
  return transact(p, () => {
    const done = pr.rebirths, shards = shardsFor(done);
    applyReset(p); resetCreatures(p);
    pr.rebirths = done + 1; pr.totalRebirths += 1; pr.bestRebirths = Math.max(pr.bestRebirths, pr.rebirths); pr.shards += shards; pr.txn = txn;
    const granted = grantExclusives(p, ctx);
    if (ctx.fault) ctx.fault();
    return { ok: true, rebirths: pr.rebirths, shards, exclusives: granted };
  });
}
function prestigePreview(p) {
  const pr = p.progression, can = PR.PrestigeEnabled === 1 && pr.rebirths >= PR.PrestigeRebirths;
  return { ok: can, reason: can ? undefined : (PR.PrestigeEnabled === 1 ? 'goals' : 'disabled'), need: PR.PrestigeRebirths, have: pr.rebirths, lose: { ...lossOf(p, false), rebirths: pr.rebirths, shards: pr.shards },
    gain: { incomeBefore: permanentMultiplier(pr.rebirths, pr.prestige), incomeAfter: permanentMultiplier(0, pr.prestige + 1), shards: PR.PrestigeShardBonus,
      exclusives: exclusivesFor(pr.bestRebirths, pr.prestige + 1).filter((ex) => !pr.claimed[slug(ex.name)]).map((ex) => ex.name) } };
}
function prestige(p, txn, ctx) {
  const pr = p.progression, bad = badTxn(txn, pr.txn);
  if (bad) return bad;
  if (PR.PrestigeEnabled !== 1) return { ok: false, reason: 'disabled' };
  if (pr.rebirths < PR.PrestigeRebirths) return { ok: false, reason: 'goals' };
  return transact(p, () => {
    applyReset(p); // prestige keeps creatures and pads
    pr.rebirths = 0; pr.prestige += 1; pr.shards = PR.PrestigeShardBonus; pr.txn = txn;
    const granted = grantExclusives(p, ctx);
    if (ctx.fault) ctx.fault();
    return { ok: true, prestige: pr.prestige, exclusives: granted };
  });
}
function buyPerk(p, id) {
  if (typeof id !== 'string' || !Object.prototype.hasOwnProperty.call(C.perks, id)) return { ok: false, reason: 'bad_perk' };
  const pr = p.progression, level = pr.perks[id] || 0, cost = perkCost(id, level);
  if (cost === null) return { ok: false, reason: 'max_level' };
  if (pr.shards < cost) return { ok: false, reason: 'unaffordable' };
  pr.shards -= cost; pr.perks[id] = level + 1;
  return { ok: true, level: level + 1, cost };
}
function setTitle(p, name) {
  if (typeof name !== 'string') return { ok: false, reason: 'bad_title' };
  const pr = p.progression;
  if (titlesOf(p).includes(name)) { pr.title = name; return { ok: true, title: name }; }
  return { ok: false, reason: 'locked' };
}
const machineCostOf = (item) => machineCostFor(sellPrice(item.rarity, null));
function machine(p, itemId, roll, ctx) {
  const [item] = eFind(p, itemId);
  if (!item) return { ok: false, reason: 'unknown_item' };
  if (item.reserved) return { ok: false, reason: 'reserved' };
  if (typeof roll !== 'number' || !Number.isFinite(roll) || roll < 0 || roll >= 1) return { ok: false, reason: 'bad_roll' };
  const cost = machineCostOf(item);
  if (p.money < cost) return { ok: false, reason: 'unaffordable' };
  return transact(p, () => {
    p.money -= cost;
    const before = item.mutation || 'Normal', rolled = machineRoll(roll);
    let after = before, outcome = 'nothing';
    if (rolled) {
      discover(p, { creature: item.creature, mutation: rolled }, ctx.now);
      if (mutationFactor(rolled) > mutationFactor(before)) { item.mutation = rolled; after = rolled; outcome = 'upgraded'; } else outcome = 'kept';
    }
    if (ctx.fault) ctx.fault();
    return { ok: true, cost, before, rolled, after, outcome };
  });
}
function fusePlan(p, ids) {
  if (!Array.isArray(ids) || ids.length !== PR.FuseCount) return { ok: false, reason: 'bad_count' };
  const seen = new Set(); let first = null;
  for (const id of ids) {
    const [item] = eFind(p, id);
    if (!item) return { ok: false, reason: 'unknown_item' };
    if (seen.has(item.id)) return { ok: false, reason: 'duplicate' };
    seen.add(item.id);
    if (item.reserved) return { ok: false, reason: 'reserved' };
    if (item.favorite) return { ok: false, reason: 'favorite' };
    if (padOfItem(p, item.id)) return { ok: false, reason: 'placed' };
    if (first && (item.creature !== first.creature || (item.mutation || 'Normal') !== (first.mutation || 'Normal'))) return { ok: false, reason: 'mismatch' };
    first = first || item;
  }
  const to = nextMutation(first.mutation);
  if (!to) return { ok: false, reason: 'max_mutation' };
  return { ok: true, creature: first.creature, rarity: first.rarity, from: first.mutation || 'Normal', to, count: ids.length };
}
function fuse(p, ids, txn, ctx) {
  const pr = p.progression, bad = badTxn(txn, pr.fuseTxn);
  if (bad) return bad;
  const plan = fusePlan(p, ids);
  if (!plan.ok) return plan;
  return transact(p, () => {
    const base = eFind(p, ids[0])[0];
    const output = { id: '', creature: base.creature, rarity: base.rarity, distance: base.distance, acquired: ctx.now, mutation: plan.to };
    for (const id of ids) p.inventory.splice(eFind(p, id)[1], 1);
    if (ctx.fault) ctx.fault();
    output.id = ctx.newId(); p.inventory.push(output); discover(p, output, ctx.now); pr.fuseTxn = txn;
    return { ok: true, output, from: plan.from, to: plan.to };
  });
}

// ---- TrainingMath / TrainingLogic mirror (src/shared/TrainingMath.luau, src/server/TrainingLogic.luau) ----
const trackRows = (track) => (track === 'Treadmill' ? C.treadmill : track === 'SpitPlatform' ? C.platform : null);
const cleanTier = (track, t) => (Number.isFinite(t) ? Math.min(Math.max(Math.floor(t), 1), Math.max(1, trackRows(track).length)) : 1);
const tierRow = (track, t) => trackRows(track)[cleanTier(track, t) - 1];
const trackCap = (track) => (track === 'Treadmill' ? C.training.MaxSpeedLevel : C.training.MaxPower);
const trainingMultiplier = (rebirths) => 1 + PR.TrainingPerRebirth * Math.max(0, rebirths);
const tickGain = (t, rebirths) => tierRow('Treadmill', t).gain * trainingMultiplier(rebirths);
function hitTier(meter, t) {
  const m = Math.min(Math.max(meter, 0), 1);
  if (m >= C.tiers.SuperPerfect.meter - tierRow('SpitPlatform', t).window) return 'SuperPerfect';
  return tierForMeter(m);
}
const hitGain = (t, chargeTier, rebirths) => tierRow('SpitPlatform', t).gain * (C.tiers[chargeTier] ? C.tiers[chargeTier].multiplier : C.tiers.Weak.multiplier) * (chargeTier === 'SuperPerfect' ? C.training.SuperPerfectBonus : 1) * trainingMultiplier(rebirths);
function trainAdd(track, stat, gain) {
  const cap = trackCap(track);
  if (stat >= cap) return [stat, 0];
  const after = Math.min(cap, Math.max(stat, stat + gain));
  return [after, after - stat];
}
function canBuyTier(track, t, stat, money) {
  const rows = trackRows(track);
  if (!rows) return { ok: false, reason: 'bad_track', cost: 0, need: 0 };
  const next = rows[t]; // rows are 1-based tiers: rows[t] is tier t + 1
  if (!next) return { ok: false, reason: 'max_level', cost: 0, need: 0 };
  if (!Number.isFinite(stat) || !Number.isFinite(money)) return { ok: false, reason: 'bad_state', cost: next.cost, need: next.need };
  if (stat < next.need) return { ok: false, reason: 'needs_training', cost: next.cost, need: next.need };
  if (money < next.cost) return { ok: false, reason: 'unaffordable', cost: next.cost, need: next.need };
  return { ok: true, cost: next.cost, need: next.need };
}
function qualifiedTier(track, stat) {
  const rows = trackRows(track);
  if (!rows || !Number.isFinite(stat)) return 1;
  let best = 1; rows.forEach((r, i) => { if (stat >= r.need) best = i + 1; });
  return best;
}
// The treadmill sign's lines (TrainingMath.signText, ASK-51): the gain relative to tier 1 to one decimal and the requirement.
function signText(t) {
  const row = tierRow('Treadmill', t), n = Math.floor(row.gain / C.treadmill[0].gain * 10 + 0.5) / 10;
  const x = n % 1 === 0 ? String(Math.floor(n)) : n.toFixed(1);
  return [`X${x} SPEED`, 'Requirement: ' + (row.need >= 1e12 ? row.need.toExponential(2) : String(Math.floor(row.need + 0.5)).replace(/\B(?=(\d{3})+(?!\d))/g, ','))];
}
const tierOf = (p, track) => cleanTier(track, track === 'Treadmill' ? p.treadmillTier : p.spitPlatformTier);
const rebirthsOf = (p) => (p.progression && Number.isFinite(p.progression.rebirths) ? p.progression.rebirths : 0);
function trainTick(p) { const [after, added] = trainAdd('Treadmill', p.speedLevel, tickGain(tierOf(p, 'Treadmill'), rebirthsOf(p))); p.speedLevel = after; return added; }
function trainHit(p, elapsed, assist) {
  if (!Number.isFinite(elapsed) || elapsed < C.shot.MinHoldSeconds) return { ok: false, reason: 'too_short' };
  if (elapsed > C.training.HitMaxHoldSeconds) return { ok: false, reason: 'timeout' };
  const t = tierOf(p, 'SpitPlatform'), meter = Math.min(1, meterValue(elapsed) + Math.max(0, Number.isFinite(assist) ? assist : 0));
  const chargeTier = hitTier(meter, t), [after, added] = trainAdd('SpitPlatform', p.power, hitGain(t, chargeTier, rebirthsOf(p)));
  p.power = after;
  return { ok: true, tier: chargeTier, meter, added, total: after };
}
function buyTier(p, track) {
  if (!trackRows(track)) return { ok: false, reason: 'bad_track' };
  const t = tierOf(p, track), stat = track === 'Treadmill' ? p.speedLevel : p.power, check = canBuyTier(track, t, stat, p.money);
  if (!check.ok) return { ok: false, reason: check.reason, cost: check.cost, need: check.need };
  p.money -= check.cost;
  if (track === 'Treadmill') p.treadmillTier = t + 1; else p.spitPlatformTier = t + 1;
  return { ok: true, track, tier: t + 1, cost: check.cost };
}

module.exports = {
  walkSpeed, compression, capFactor, physicalSpare, runPlan, trackRows, cleanTier, tierRow, trackCap, trainingMultiplier, tickGain, hitTier, hitGain, trainAdd, canBuyTier, qualifiedTier, signText, trainTick, trainHit, buyTier, tradeLocked,
  exclusive, entryOf, rarityIndex, rebirthMoney, rebirthZone, zoneCaught, permanentMultiplier, shardsFor, perkCost, perkEffect, titlesFor, effectFor, exclusivesFor, LADDER, nextMutation, machineCostFor, machineOdds, machineRoll,
  goalState, potentialRate, discover, indexSummary, progIncomeMultiplier, luckLevels, goals, rebirthLossIds, rebirthPreview, rebirth, prestigePreview, prestige, buyPerk, setTitle, machineCostOf, machine, fusePlan, fuse, defaultProgression, transact,
  wallSpeedFor, wallStart, wallPos, wallCrossTime, gapOf, progress, crossingTime, decide, isCaught,
  suggestion, pickCreature, proximity, bankCap, applyPhaseEntry, acceptStep, stepEscapeMirror, newEscape, placeItem, canMove, isLive, newRun, beginRun, cancelRun, launchRun, advance, resolve,
  settle, finishRun, clearCooldown, migrateProfile, C, bonusHook, storeHook, eOfflineRate, socialDefaults, socialClean, noteRun, earned, titlesOf, achievementTitles,
  luckChance, mutationChance, assistBonus, hasRoom, MUTATIONS, pickMutation, nextRarity, rollOutcome, IDLES, CARRY_KEYS, SOUND_KEYS,
  eSnapshotLite, textOf, abbrevN, KINDS, speedFor, spitUnlocked, eEquipSpit, SPIT_IDS, PAID_SPIT_IDS, CALENDAR_COSMETICS, mutationFactor, itemIncome, sellPrice, baseTotal, slotCount, incomeMultiplier, offlineRateFor, storageCapacity, powerFor, upgradeCost, planUpgrade,
  offlineCapSeconds, offlineAmount, effectiveRate, timeToFirstUpgrades, dailyEstimate, newProfile, ePlace, eSwap, eUnplace, eCollect, eCollectAll,
  eFavorite, eSell, eBuyUpgrade, eEquipBest, eAccrue, eAccountOffline, eClaimOffline, totalRate, padRate, slug, recipeFor, signature, roster, zones, zoneFor,
  localDistance, padLocal, baseRows, compressRun, ORDER, meterValue, tierForMeter, distance, wallSpeed, runnerSpeed, lead, spareSeconds,
  riskLabel, rarityFor, isOnPad, padHalfX, padHalfZ, launchOriginX, predict, newState, begin, cancel, release, flightTime, NUM, value };
