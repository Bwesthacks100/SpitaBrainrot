'use strict';
// JS mirror of src/shared/EventsMath.luau, src/server/EventsLogic.luau and BonusLogic.luau. Tables are
// parsed from Config.luau so they cannot drift; tests/studio/Events.spec.luau runs the real modules.
const fs = require('fs');
const path = require('path');
const M = require('./mirror');

const cfg = fs.readFileSync(path.join(__dirname, '..', '..', 'src/shared/Config.luau'), 'utf8');
const block = (header) => { const i = cfg.indexOf(header); if (i < 0) throw new Error('Config lacks ' + header); return cfg.slice(i, cfg.indexOf('\n}\n', i)); };
// `{ K = v, K2 = "s" }` lines -> objects (numbers and strings only)
const entries = (header) => [...block(header).matchAll(/^\t\{ (.+) \},?$/gm)].map((m) => Object.fromEntries([...m[1].matchAll(/(\w+) = ("[^"]*"|-?[0-9.]+)/g)].map((x) => [x[1], x[2][0] === '"' ? x[2].slice(1, -1) : Number(x[2])])));
const eblock = block('Config.Events = {');
const E = Object.fromEntries([...eblock.matchAll(/^\t(\w+) = (-?[0-9.]+),/gm)].map((m) => [m[1], Number(m[2])]));
const T = {
  login: entries('Config.LoginRewards = {'), playtime: entries('Config.PlaytimeRewards = {'), daily: entries('Config.DailyMissions = {'), weekly: entries('Config.WeeklyMissions = {'),
  packs: entries('Config.Packs = {'), calendar: entries('Config.CalendarRewards = {'), seasons: entries('Config.Seasons = {'), weekend: entries('Config.WeekendRotation = {'), world: entries('Config.WorldEvents = {'),
};
const clone = (x) => JSON.parse(JSON.stringify(x));
const fail = (reason, extra) => ({ ok: false, reason, ...(extra || {}) });

// ---- EventsMath ----
const defaults = () => ({ chestAt: 0, login: { day: -1, streak: 0 }, playtime: { day: -1, seconds: 0, claimed: {} }, missions: { day: -1, week: -1, daily: [], weekly: [], base: {}, wbase: {}, claimed: {} },
  calendar: { start: -1, claimed: {} }, returning: { accounted: 0, ready: false }, world: { seconds: {}, claimed: {} } });
const isObj = (x) => x !== null && typeof x === 'object' && !Array.isArray(x);
function clean(raw) {
  const d = defaults();
  if (!isObj(raw.events)) raw.events = d;
  const ev = raw.events;
  if (typeof ev.chestAt !== 'number' || !Number.isFinite(ev.chestAt)) ev.chestAt = 0;
  for (const [k, v] of Object.entries(d)) if (isObj(v)) {
    if (!isObj(ev[k])) ev[k] = v;
    else for (const [k2, v2] of Object.entries(v)) if (typeof v2 !== typeof ev[k][k2] || Array.isArray(v2) !== Array.isArray(ev[k][k2])) ev[k][k2] = v2;
  }
  if (!isObj(raw.cosmetics)) raw.cosmetics = {};
}
const dayOf = (t) => Math.floor(t / E.DaySeconds);
const weekday = (day) => (((day + 4) % 7) + 7) % 7;
const weekOf = (day) => Math.floor((day + 3) / 7);
function civil(day) {
  const z = day + 719468, era = Math.floor(z / 146097), doe = z - era * 146097;
  const yoe = Math.floor((doe - Math.floor(doe / 1460) + Math.floor(doe / 36524) - Math.floor(doe / 146096)) / 365);
  let y = yoe + era * 400; const doy = doe - (365 * yoe + Math.floor(yoe / 4) - Math.floor(yoe / 100));
  const mp = Math.floor((5 * doy + 2) / 153), d = doy - Math.floor((153 * mp + 2) / 5) + 1, m = mp < 10 ? mp + 3 : mp - 9;
  if (m <= 2) y += 1;
  return [y, m, d];
}
function daysFromCivil(y, m, d) {
  if (m <= 2) y -= 1;
  const era = Math.floor(y / 400), yoe = y - era * 400, doy = Math.floor((153 * (m + (m > 2 ? -3 : 9)) + 2) / 5) + d - 1;
  return era * 146097 + yoe * 365 + Math.floor(yoe / 4) - Math.floor(yoe / 100) + doy - 719468;
}
function easter(y) {
  const a = y % 19, b = Math.floor(y / 100), c = y % 100, d = Math.floor(b / 4), e = b % 4, f = Math.floor((b + 8) / 25), g = Math.floor((b - f + 1) / 3);
  const h = (19 * a + b - d - g + 15) % 30, i = Math.floor(c / 4), k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7, m = Math.floor((a + 11 * h + 22 * l) / 451);
  return [Math.floor((h + l - 7 * m + 114) / 31), ((h + l - 7 * m + 114) % 31) + 1];
}
const mmdd = (s) => Number(s.slice(0, 2)) * 100 + Number(s.slice(3, 5));
function season(day) {
  const [y, m, d] = civil(day), x = m * 100 + d;
  for (const s of T.seasons) {
    if (s.Easter) { const [em, ed] = easter(y); const e = daysFromCivil(y, em, ed); if (day >= e - s.Before && day <= e + s.After) return s; }
    else { const from = mmdd(s.From), to = mmdd(s.To); if ((from <= to && x >= from && x <= to) || (from > to && (x >= from || x <= to))) return s; }
  }
  return null;
}
const weekend = (day) => { const w = weekday(day); if (w !== 6 && w !== 0) return null; return T.weekend[weekOf(day) % T.weekend.length]; };
function bonus(t) {
  const day = dayOf(t), out = { income: 0, luck: 0, mutation: 0, names: [] };
  for (const s of [season(day), weekend(day)]) if (s) { out.income += s.Income; out.luck += s.Luck; out.mutation += s.Mutation; out.names.push(s.Name); }
  return out;
}
const hash = (n) => (n * 2654435761) % 4294967296;
const slotOf = (t) => Math.floor(t / E.WorldPeriod);
function eventOf(slot) {
  const def = T.world[hash(slot) % T.world.length];
  const room = E.WorldPeriod - E.WorldDuration - E.WorldWarnSeconds;
  const startsAt = slot * E.WorldPeriod + E.WorldWarnSeconds + (hash(slot + 7919) % room);
  return { slot, id: def.Id, def, startsAt, endsAt: startsAt + E.WorldDuration };
}
function activeEvent(t) { const ev = eventOf(slotOf(t)); return t >= ev.startsAt && t < ev.endsAt ? ev : null; }
function upcoming(t) { const slot = slotOf(t), ev = eventOf(slot); return t < ev.startsAt ? ev : eventOf(slot + 1); }
const loginReward = (streak) => T.login[(streak - 1) % T.login.length];
const claimedCount = (cal) => Object.keys(cal.claimed).length;
function calendarStale(cal, today) {
  if (cal.start < 0) return true;
  const index = today - cal.start + 1;
  return index > E.CalendarDays + E.CalendarRecoveryDays || (index > E.CalendarDays && Object.keys(cal.claimed).length > 0 && claimedCount(cal) >= E.CalendarDays);
}
function calendarStatus(cal, today, d) {
  if (cal.claimed[String(d)] !== undefined) return 'claimed';
  const index = today - cal.start + 1;
  if (d > index) return 'locked'; if (d === index) return 'today'; if (index - d > E.CalendarRecoveryDays) return 'expired'; return 'missed';
}
const calendarReward = (d) => T.calendar.find((r) => r.Day === d) || null;
function pick(pool, key, count) {
  const out = [], used = new Set(); let h = hash(key + 1); const n = Math.min(count, pool.length);
  while (out.length < n) { const i = h % pool.length; if (!used.has(i)) { used.add(i); out.push(pool[i]); } h = hash(h + 104729); }
  return out;
}
const missionById = (id) => [...T.daily, ...T.weekly].find((m) => m.Id === id) || null;

// ---- BonusLogic ----
const B = { world: { income: 1, luck: 0, mutation: 0 }, season: { income: 0, luck: 0, mutation: 0 } };
const setWorld = (income, luck, mutation) => { B.world = { income, luck, mutation }; };
const setSeason = (income, luck, mutation) => { B.season = { income, luck, mutation }; };
const clearBonus = () => { setWorld(1, 0, 0); setSeason(0, 0, 0); };
const bonusIncome = () => B.world.income * (1 + B.season.income);
const bonusLuck = () => B.world.luck + B.season.luck;
const bonusMutation = () => B.world.mutation + B.season.mutation;

// ---- EventsLogic ----
function transact(p, fn) { const backup = clone(p); try { return fn(); } catch (e) { for (const k of Object.keys(p)) delete p[k]; Object.assign(p, backup); return fail('failed'); } }
function grant(p, r, ctx) {
  const out = { money: 0, shards: 0, items: [], cosmetic: null, pack: null };
  const rate = M.totalRate(p);
  const money = Math.max(r.Money || 0, Math.floor((r.Seconds || 0) * rate));
  p.money += money; out.money = money;
  let shards = r.Shards || 0, subShards = 0;
  if (r.Pack) for (const pk of T.packs) if (pk.Id === r.Pack) { const sub = grant(p, { Money: pk.Money, Seconds: pk.Seconds, Shards: pk.Shards }, ctx); out.money += sub.money; subShards += sub.shards; out.pack = pk.Name; }
  if (r.Cosmetic) { p.cosmetics[r.Cosmetic] = true; out.cosmetic = r.Cosmetic; }
  const give = (name, mutation, exclusive) => {
    const e = M.entryOf(name); if (!e) throw new Error('unknown creature ' + name);
    const item = { id: ctx.newId(), creature: e.name, rarity: e.rarity, distance: 0, acquired: ctx.now };
    if (mutation) item.mutation = mutation; if (exclusive) item.exclusive = true;
    p.inventory.push(item); M.discover(p, item, ctx.now); out.items.push({ creature: e.name, mutation: mutation || 'Normal' });
  };
  if (r.Creature) give(r.Creature, r.Mutation, false);
  if (r.Exclusive) { const id = M.slug(r.Exclusive); if (p.progression.claimed[id]) shards += E.ExclusiveRepeatShards; else { p.progression.claimed[id] = true; give(r.Exclusive, null, true); } }
  p.progression.shards += shards; out.shards = shards + subShards;
  return out;
}
function payout(p, r, ctx, extra, mark) {
  return transact(p, () => { if (mark) mark(); const got = grant(p, r, ctx); if (ctx.fault) ctx.fault(); return { ok: true, reward: got, ...extra }; });
}
// A stamp more than a whole period in the future is damage and frees the chest; a few seconds of skew does not (ASK-60).
const chestWait = (p, now) => (p.events.chestAt > now + E.ChestSeconds ? 0 : Math.max(0, p.events.chestAt + E.ChestSeconds - now));
function chest(p, ctx) {
  const wait = chestWait(p, ctx.now);
  if (wait > 0) return fail('wait', { wait });
  return payout(p, { Money: E.ChestMoney, Seconds: E.ChestIncomeSeconds }, ctx, {}, () => { p.events.chestAt = ctx.now; });
}
function loginState(p, now) {
  const day = dayOf(now), l = p.events.login, claimed = l.day === day, alive = l.day === day - 1 || claimed, streak = alive ? l.streak : 0;
  return { claimed, streak, next: claimed ? streak : streak + 1 };
}
function login(p, ctx) {
  const day = dayOf(ctx.now), l = p.events.login;
  if (loginState(p, ctx.now).claimed) return fail('claimed');
  const streak = l.day === day - 1 ? l.streak + 1 : 1;
  return payout(p, loginReward(streak), ctx, { streak, position: ((streak - 1) % T.login.length) + 1 }, () => { p.events.login.day = day; p.events.login.streak = streak; });
}
function rollPlaytime(pt, day) { if (pt.day !== day) { pt.day = day; pt.seconds = 0; pt.claimed = {}; } }
function addPlaytime(p, seconds, now) { if (!Number.isFinite(seconds) || seconds <= 0) return; const pt = p.events.playtime; rollPlaytime(pt, dayOf(now)); pt.seconds += Math.min(seconds, E.PlaytimeCreditMax); }
function claimPlaytime(p, id, ctx) {
  const pt = p.events.playtime; rollPlaytime(pt, dayOf(ctx.now));
  const r = T.playtime.find((x) => x.Id === id); if (!r) return fail('unknown');
  if (pt.claimed[r.Id] !== undefined) return fail('claimed'); if (pt.seconds < r.Minutes * 60) return fail('not_yet');
  return payout(p, r, ctx, {}, () => { p.events.playtime.claimed[r.Id] = ctx.now; });
}
const baseFor = (stats, list) => Object.fromEntries(list.map((m) => [m.Stat, stats[m.Stat] || 0]));
function rollMissions(p, stats, now) {
  const m = p.events.missions, day = dayOf(now), week = weekOf(day);
  if (m.day !== day) { const picked = pick(T.daily, day, E.MissionDailyCount); m.day = day; m.daily = picked.map((x) => x.Id); m.base = baseFor(stats, picked); for (const x of picked) delete m.claimed[x.Id]; }
  if (m.week !== week) { const picked = pick(T.weekly, week, E.MissionWeeklyCount); m.week = week; m.weekly = picked.map((x) => x.Id); m.wbase = baseFor(stats, picked); for (const x of picked) delete m.claimed[x.Id]; }
}
function missionList(p, stats, now) {
  rollMissions(p, stats, now); const m = p.events.missions, out = [];
  for (const kind of ['daily', 'weekly']) {
    const base = kind === 'daily' ? m.base : m.wbase;
    for (const id of kind === 'daily' ? m.daily : m.weekly) {
      const def = missionById(id); if (!def) continue;
      const progress = Math.min(def.Goal, Math.max(0, (stats[def.Stat] || 0) - (base[def.Stat] || 0)));
      out.push({ kind, id, name: def.Name, goal: def.Goal, progress, ready: progress >= def.Goal, claimed: m.claimed[id] !== undefined, reward: def });
    }
  }
  return out;
}
function claimMission(p, id, stats, ctx) {
  const mi = missionList(p, stats, ctx.now).find((x) => x.id === id); if (!mi) return fail('unknown');
  if (mi.claimed) return fail('claimed'); if (!mi.ready) return fail('not_yet');
  return payout(p, mi.reward, ctx, {}, () => { p.events.missions.claimed[id] = ctx.now; });
}
function calendarOpen(p, now) { const cal = p.events.calendar, today = dayOf(now); if (calendarStale(cal, today)) { cal.start = today; cal.claimed = {}; } return cal; }
function calendarView(p, now) {
  const cal = calendarOpen(p, now), today = dayOf(now), days = [];
  for (let d = 1; d <= E.CalendarDays; d++) days.push({ day: d, status: calendarStatus(cal, today, d), reward: calendarReward(d), date: cal.start + d - 1 });
  return { index: today - cal.start + 1, days, start: cal.start };
}
function claimCalendar(p, day, ctx) {
  if (typeof day !== 'number' || day !== Math.floor(day) || day < 1 || day > E.CalendarDays) return fail('bad_day');
  const cal = calendarOpen(p, ctx.now), status = calendarStatus(cal, dayOf(ctx.now), day);
  if (status !== 'today' && status !== 'missed') return fail(status);
  const reward = calendarReward(day); if (!reward) return fail('bad_day');
  const key = String(day);
  return payout(p, reward, ctx, { day, recovered: status === 'missed' }, () => { p.events.calendar.claimed[key] = ctx.now; });
}
function checkReturn(p, now) {
  const r = p.events.returning, last = p.lastLogout;
  if (!Number.isFinite(last) || last <= 0 || r.accounted === last) return r.ready;
  r.accounted = last; if (now - last >= E.ReturnDays * E.DaySeconds) r.ready = true; return r.ready;
}
function claimReturn(p, ctx) {
  const r = p.events.returning; if (!r.ready) return fail('nothing');
  return payout(p, { Money: E.ReturnMoney, Seconds: E.ReturnIncomeSeconds, Shards: E.ReturnShards }, ctx, {}, () => { p.events.returning.ready = false; });
}
function worldTick(p, slot, dt) { if (Number.isFinite(dt) && dt > 0) { const w = p.events.world, k = String(slot); if (w.claimed[k] === undefined) w.seconds[k] = (w.seconds[k] || 0) + Math.min(dt, E.PlaytimeCreditMax); } }
function worldSettle(p, ctx) {
  const w = p.events.world, paid = [];
  for (const slot of Object.keys(w.seconds).map(Number).sort((a, b) => a - b)) {
    const k = String(slot), ev = eventOf(slot);
    if (ctx.now >= ev.endsAt) {
      const seconds = w.seconds[k];
      if (w.claimed[k] === undefined && seconds >= E.WorldMinSeconds) {
        const res = payout(p, ev.def, ctx, { slot, id: ev.id, name: ev.def.Name }, () => { p.events.world.claimed[k] = ctx.now; delete p.events.world.seconds[k]; });
        if (res.ok) paid.push(res);
      } else delete w.seconds[k];
    }
  }
  const keys = Object.keys(w.claimed).sort((a, b) => Number(a) - Number(b));
  if (keys.length > E.WorldClaimedKeep) for (let i = 0; i < keys.length - E.WorldClaimedKeep; i++) delete w.claimed[keys[i]];
  return paid;
}
const packOf = (id) => T.packs.find((p) => p.Id === id) || null;
const moneyText = (r) => `$${r.Money || 0}+` + (r.Seconds ? ` (or ${Math.floor(r.Seconds / 60)} min of income)` : '');
function rewardParts(r) {
  const out = [];
  if (r.Pack) { const p = packOf(r.Pack); if (p) out.push({ icon: '🎁', text: `${p.Name}: ${[moneyText(p), ...(p.Shards ? [p.Shards + ' shards'] : [])].join(', ')}` }); }
  if (r.Money || r.Seconds) out.push({ icon: '💰', text: moneyText(r) });
  if (r.Shards) out.push({ icon: '💎', text: r.Shards + ' shards' });
  if (r.Cosmetic) out.push({ icon: '🎨', text: (r.Label || r.Cosmetic) + ' x1' });
  if (r.Creature) out.push({ icon: '🐾', text: (r.Mutation ? r.Mutation + ' ' : '') + r.Creature + ' x1' });
  if (r.Exclusive) out.push({ icon: '⭐', text: r.Exclusive + ' x1 (exclusive)' });
  return out;
}
const rewardText = (r) => rewardParts(r).map((p) => p.icon + ' ' + p.text).join('  ');

// Mirror of EventsService.refreshBonuses: the season/weekend bonus is applied from the clock and the player
// attributes are rewritten whenever luck or mutation changed (also while a world event runs).
const svc = { last: '', attrs: { luck: null, mutation: null }, refreshes: 0 };
function refreshBonuses(t) {
  const b = bonus(t); setSeason(b.income, b.luck, b.mutation);
  const sig = bonusLuck().toFixed(6) + '|' + bonusMutation().toFixed(6);
  if (sig !== svc.last) { svc.last = sig; svc.attrs = { luck: bonusLuck(), mutation: bonusMutation() }; svc.refreshes++; return true; }
  return false;
}
function serviceWorld(ev) { if (ev) setWorld(ev.def.Income, ev.def.Luck, ev.def.Mutation); else setWorld(1, 0, 0); svc.last = bonusLuck().toFixed(6) + '|' + bonusMutation().toFixed(6); svc.attrs = { luck: bonusLuck(), mutation: bonusMutation() }; }

M.bonusHook.income = bonusIncome;

// ---- EventsService (ASK-60): snapshot, one reply per request, rate limit, profile modes ----
// `entry` mirrors a DataService entry: { profile, mode } with mode 'saved' | 'studio_memory' | 'readonly' | 'loading'.
const ACTIONS = new Set(['sync', 'chest', 'login', 'playtime', 'mission', 'calendar', 'returning']);
const canClaimMode = (mode) => mode === 'saved' || mode === 'studio_memory';
function snapshot(entry, stats, now) {
  if (!entry || !entry.profile) return null;
  const p = entry.profile, canClaim = canClaimMode(entry.mode);
  const login = loginState(p, now), missions = missionList(p, stats, now), play = playtimeState(p, now), cal = calendarView(p, now), wait = chestWait(p, now);
  let claimable = (wait === 0 ? 1 : 0) + (login.claimed ? 0 : 1) + (p.events.returning.ready ? 1 : 0);
  for (const m of missions) if (m.ready && !m.claimed) claimable++;
  for (const r of play.rewards) if (r.ready && !r.claimed) claimable++;
  for (const d of cal.days) if (d.status === 'today' || d.status === 'missed') claimable++;
  return { now, mode: entry.mode, canClaim, chestWait: wait, login, playtime: play, missions, calendar: cal, returning: p.events.returning.ready, claimable: canClaim ? claimable : 0 };
}
function makeService() {
  const replies = [], syncs = [];
  const limiter = (count) => { const buckets = new Map(); return (key, t) => { const b = buckets.get(key); if (!b || t - b.start >= E.EventsRateWindow) { buckets.set(key, { start: t, n: 1 }); return true; } if (b.n >= count) return false; b.n++; return true; }; };
  const allow = limiter(E.EventsRateCount), notice = limiter(1); // one "rate" reply per player per window
  const reply = (action, ok, reason, data) => { const r = { action, ok, reason: reason || null, data: data || null }; replies.push(r); return r; };
  function handle(entry, action, a, stats, c) {
    if (action === 'sync') { syncs.push(snapshot(entry, stats, c.now)); return { action, ok: true, reason: null }; }
    const usable = entry && entry.profile && canClaimMode(entry.mode) ? entry.profile : null;
    if (!usable) { syncs.push(snapshot(entry, stats, c.now)); return reply(action, false, entry && entry.mode === 'readonly' ? 'readonly' : 'no_profile'); }
    const r = action === 'chest' ? chest(usable, c) : action === 'login' ? login(usable, c) : action === 'playtime' ? claimPlaytime(usable, a, c)
      : action === 'mission' ? claimMission(usable, a, stats, c) : action === 'calendar' ? claimCalendar(usable, a, c) : claimReturn(usable, c);
    syncs.push(snapshot(entry, stats, c.now)); // after a refusal too
    return reply(action, r.ok, r.reason, r);
  }
  function request(entry, action, a, stats, c, clockSeconds) {
    const name = typeof action === 'string' ? action.slice(0, 32) : '?';
    if (!allow(entry, clockSeconds)) { if (name !== 'sync' && notice(entry, clockSeconds)) return reply(name, false, 'rate'); return { action: name, ok: false, reason: 'rate', silent: true }; }
    if (typeof action !== 'string' || !ACTIONS.has(action)) return reply(name, false, 'bad_request');
    return handle(entry, action, a, stats, c);
  }
  return { handle, request, replies, syncs };
}
function playtimeState(p, now) {
  const pt = p.events.playtime; rollPlaytime(pt, dayOf(now));
  return { seconds: pt.seconds, rewards: T.playtime.map((r) => ({ id: r.Id, minutes: r.Minutes, ready: pt.seconds >= r.Minutes * 60, claimed: pt.claimed[r.Id] !== undefined, reward: r })) };
}

module.exports = { E, T, defaults, clean, dayOf, weekday, weekOf, civil, daysFromCivil, easter, season, weekend, bonus, hash, slotOf, eventOf, activeEvent, upcoming, loginReward, calendarStale, calendarStatus, calendarReward,
  pick, missionById, setWorld, setSeason, clearBonus, bonusIncome, bonusLuck, bonusMutation, grant, chestWait, chest, loginState, login, addPlaytime, claimPlaytime, rollMissions, missionList, claimMission,
  calendarOpen, calendarView, claimCalendar, checkReturn, claimReturn, worldTick, worldSettle, rewardText, rewardParts, refreshBonuses, serviceWorld, svc, snapshot, makeService, playtimeState, canClaimMode };
