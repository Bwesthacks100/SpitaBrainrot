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
    ['StartPower', 'StartSpeedLevel', 'BaseDistance', 'PowerReference', 'PowerExponent', 'WallBase', 'WallPerDistance',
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
    profile.inventory.push(pending); awarded = pending;
  }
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
C.econ = Object.fromEntries(['OfflineRate', 'OfflineCapHours', 'StarterIncome', 'PadStoreSeconds', 'MaxTickSeconds', 'StartStorage',
  'ShopRange', 'StationRange', 'PadColumns', 'PadSpacing', 'RateLimitCount', 'PowerCurve', 'SpeedCurve', 'LuckCap', 'BaseMutationChance', 'MutationCap', 'WalkRateCount', 'WalkRateWindow'].map((k) => [k, num(k)]));
C.econ.slots = nums(cfgSrc.match(/Slots = \{ ([0-9, ]+) \}/)[1]);
C.econ.bulk = nums(cfgSrc.match(/BulkSteps = \{ ([0-9, ]+) \}/)[1]);
C.econ.sell = Object.fromEntries([...block('Config.Economy = {').matchAll(/^\t\t(\w+) = (\d+),$/gm)].map((m) => [m[1], Number(m[2])]));
C.upgrades = Object.fromEntries([...block('Config.Upgrades = {').matchAll(/^\t(\w+) = \{ Base = ([0-9.]+), Growth = ([0-9.]+), MaxLevel = (\d+), Step = ([0-9.]+) \},$/gm)]
  .map((m) => [m[1], { base: Number(m[2]), growth: Number(m[3]), max: Number(m[4]), step: Number(m[5]) }]));
C.mutations = Object.fromEntries([...block('Config.Mutations = {').matchAll(/^\t(\w+) = (\d+),$/gm)].map((m) => [m[1], Number(m[2])]));
C.zones = [...cfgSrc.matchAll(/\{ Name = "(\w+)", Theme = "([^"]+)", Local = (\d+) \},/g)].map((m) => ({ name: m[1], theme: m[2], local: Number(m[3]) }));
C.world = Object.fromEntries(['PadColumns', 'PadSpacing', 'IdleAnimateDistance', 'PlazaRadius', 'BaseRingRadius', 'BaseRingOffsetDegrees', 'SpawnSlots', 'MaxPlayers'].map((k) => [k, num(k)]));

// ---- EconomyMath mirror (src/shared/EconomyMath.luau) ----
const KINDS = ['Power', 'Speed', 'Luck', 'Offline', 'Storage', 'Base', 'Mutation', 'Assist', 'Income'];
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
const effectiveRate = (r) => Math.max(r, C.econ.StarterIncome);
const timeToFirstUpgrades = (rate) => ({ power: upgradeCost('Power', 0) / effectiveRate(rate), speed: upgradeCost('Speed', 0) / effectiveRate(rate) });
const dailyEstimate = (rate, offRate) => ({ perDay: offlineAmount(rate, 86400, offRate, offlineCapSeconds()), capHours: C.econ.OfflineCapHours });

// ---- EconomyLogic mirror (src/server/EconomyLogic.luau) ----
const newProfile = () => ({ version: C.dataVersion, money: 0, power: C.B.StartPower, speedLevel: 0, bestDistance: 0, settings: require('./uimirror').settingsDefaults(), tutorial: require('./uimirror').tutorialDefault(),
  lastLogout: 0, inventory: [], placements: {}, padCash: {}, baseLevel: 1, upgrades: {}, offline: { accounted: 0, pending: 0, away: 0, claimedAt: 0 }, spit: 'basic' });
const eFail = (reason) => ({ ok: false, reason });
const eSlots = (p) => slotCount(p.baseLevel);
const eFind = (p, id) => { if (typeof id !== 'string') return [null, null]; const i = p.inventory.findIndex((x) => x.id === id); return i < 0 ? [null, null] : [p.inventory[i], i]; };
const ePad = (p, pad) => (typeof pad === 'number' && Number.isFinite(pad) && pad === Math.floor(pad) && pad >= 1 && pad <= eSlots(p) ? pad : null);
const padOfItem = (p, id) => Object.keys(p.placements).find((k) => p.placements[k] === id) || null;
const firstFree = (p) => { for (let i = 1; i <= eSlots(p); i++) if (p.placements[String(i)] === undefined) return i; return null; };
const itemAt = (p, pad) => { const id = p.placements[String(pad)]; return id ? eFind(p, id)[0] : null; };
const padRate = (p, pad) => { const it = itemAt(p, pad); return it ? itemIncome(it.rarity, it.mutation) * incomeMultiplier(p.upgrades.Income || 0) : 0; };
const totalRate = (p) => { const a = []; for (let i = 1; i <= eSlots(p); i++) a.push(padRate(p, i)); return baseTotal(a); };
function ePlace(p, itemId, pad) {
  const [item] = eFind(p, itemId);
  if (!item) return eFail('unknown_item');
  if (padOfItem(p, item.id)) return eFail('already_placed');
  let target;
  if (pad === undefined || pad === null) { target = firstFree(p); if (!target) return eFail('base_full'); }
  else { target = ePad(p, pad); if (!target) return eFail('bad_pad'); if (p.placements[String(target)] !== undefined) return eFail('pad_taken'); }
  p.placements[String(target)] = item.id; item.placed = true;
  return { ok: true, pad: target };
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
  p.money += cash; delete p.padCash[k]; delete p.placements[k];
  const [item] = eFind(p, id); if (item) item.placed = false;
  return { ok: true, collected: cash };
}
function eCollect(p, pad) {
  const pd = ePad(p, pad);
  if (!pd) return eFail('bad_pad');
  const k = String(pd), cash = p.padCash[k] || 0;
  if (p.placements[k] === undefined || cash <= 0) return eFail('nothing');
  p.money += cash; delete p.padCash[k];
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
  const price = sellPrice(item.rarity, item.mutation);
  const k = padOfItem(p, item.id);
  if (k) { p.money += p.padCash[k] || 0; delete p.padCash[k]; delete p.placements[k]; }
  p.inventory.splice(index, 1); p.money += price;
  return { ok: true, price };
}
function eBuyUpgrade(p, kind, request) {
  if (typeof kind !== 'string' || !C.upgrades[kind]) return eFail('bad_kind');
  const level = kind === 'Base' ? p.baseLevel - 1 : (p.upgrades[kind] || 0);
  const plan = planUpgrade(kind, level, p.money, request);
  if (!plan.ok) return eFail(plan.reason || 'unaffordable');
  p.money -= plan.cost;
  if (kind === 'Base') p.baseLevel = plan.newLevel + 1;
  p.upgrades[kind] = plan.newLevel;
  if (kind === 'Power') p.power += powerFor(plan.newLevel) - powerFor(level);
  else if (kind === 'Speed') p.speedLevel += speedFor(plan.newLevel) - speedFor(level);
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
  if (total < C.econ.StarterIncome) p.money += (C.econ.StarterIncome - total) * dt;
  return total;
}
const eOfflineRate = (p) => offlineRateFor(p.upgrades.Offline || 0);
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
  p.money += amount; off.pending = 0; off.claimedAt = now;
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
// Mirror of the Power/Speed rows of EconomyLogic.snapshot: the real stat plus the level delta.
function upgradeView(p, kind) {
  const level = kind === 'Base' ? p.baseLevel - 1 : (p.upgrades[kind] || 0), atMax = level >= C.upgrades[kind].max;
  if (kind === 'Power') return { current: p.power, next: atMax ? null : p.power + powerFor(level + 1) - powerFor(level) };
  if (kind === 'Speed') return { current: p.speedLevel, next: atMax ? null : p.speedLevel + speedFor(level + 1) - speedFor(level) };
  return { current: null, next: null };
}
const spitUnlocked = (p, i) => i <= 1 || p.bestDistance > zonesRaw()[i - 2].upper;
const zonesRaw = () => zones;
function eEquipSpit(p, id) {
  if (typeof id !== 'string') return eFail('bad_value');
  const i = SPIT_IDS.indexOf(id);
  if (i < 0) return eFail('bad_value');
  if (!spitUnlocked(p, i + 1)) return eFail('locked');
  p.spit = id; return { ok: true, spit: id };
}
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
const textOf = {
  header: (s) => `Cash $${fmtN(s.money || 0)}  |  Base $${fmtN(s.rate || 0)}/s`,
  storage: (s) => `Stored creatures  (${s.storage.used} / ${s.storage.capacity})`,
  estimate: (s) => `Away for a day you would earn about $${fmtN(s.offline.estimate.perDay)}.\n${s.offline.estimate.explain}`,
  padLine: (i, pad) => (pad ? `${i}. ${pad.creature}  $${fmtN(pad.income)}/s` : `${i}. (empty)`),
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
    raw.version = n + 1;
  }
  if (raw.tutorial === undefined && ((Array.isArray(raw.inventory) && raw.inventory.length > 0) || (typeof raw.bestDistance === 'number' && raw.bestDistance > 0))) raw.tutorial = require('./uimirror').veteran();
  const base = newProfile(); delete base.version;
  for (const [k, val] of Object.entries(base)) if (raw[k] === undefined) raw[k] = JSON.parse(JSON.stringify(val));
  raw.settings = require('./uimirror').settingsClean(raw.settings);
  raw.tutorial = require('./uimirror').tutorialClean(raw.tutorial);
  if (typeof raw.inventory !== 'object' || raw.inventory === null) raw.inventory = [];
  for (const k of ['placements', 'padCash', 'upgrades']) if (typeof raw[k] !== 'object' || raw[k] === null) raw[k] = {};
  if (typeof raw.offline !== 'object' || raw.offline === null) raw.offline = { accounted: 0, pending: 0, away: 0, claimedAt: 0 };
  for (const [k, val] of Object.entries({ accounted: 0, pending: 0, away: 0, claimedAt: 0 })) if (typeof raw.offline[k] !== 'number') raw.offline[k] = val;
  if (!Number.isFinite(raw.baseLevel)) raw.baseLevel = 1;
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
function compressRun(logical, level) {
  const landing = localDistance(logical), scale = logical > 0 ? Math.min(1, landing / logical) : 1;
  return { landing, scale, wallSpeed: wallSpeed(logical) * scale, wallStart: wallStart(logical) * scale, runnerSpeed: runnerSpeed(level) * scale };
}

module.exports = {
  wallSpeedFor, wallStart, wallPos, wallCrossTime, gapOf, progress, crossingTime, decide, isCaught,
  suggestion, pickCreature, proximity, bankCap, applyPhaseEntry, acceptStep, stepEscapeMirror, newEscape, placeItem, canMove, isLive, newRun, beginRun, cancelRun, launchRun, advance, resolve,
  settle, finishRun, clearCooldown, migrateProfile, C,
  luckChance, mutationChance, assistBonus, hasRoom, MUTATIONS, pickMutation, nextRarity, rollOutcome, upgradeView, IDLES, CARRY_KEYS, SOUND_KEYS,
  eSnapshotLite, textOf, KINDS, speedFor, spitUnlocked, eEquipSpit, SPIT_IDS, mutationFactor, itemIncome, sellPrice, baseTotal, slotCount, incomeMultiplier, offlineRateFor, storageCapacity, powerFor, upgradeCost, planUpgrade,
  offlineCapSeconds, offlineAmount, effectiveRate, timeToFirstUpgrades, dailyEstimate, newProfile, ePlace, eSwap, eUnplace, eCollect, eCollectAll,
  eFavorite, eSell, eBuyUpgrade, eAccrue, eAccountOffline, eClaimOffline, totalRate, padRate, slug, recipeFor, signature, roster, zones, zoneFor,
  localDistance, padLocal, baseRows, compressRun, ORDER, meterValue, tierForMeter, distance, wallSpeed, runnerSpeed, lead, spareSeconds,
  riskLabel, rarityFor, isOnPad, predict, newState, begin, cancel, release, flightTime };
