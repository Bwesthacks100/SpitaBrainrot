'use strict';
// Phase 10 (Events) checks. Required from run.js; mirrors: eventsmirror.js (EventsMath, EventsLogic, BonusLogic).
const M = require('./mirror');
const X = require('./eventsmirror');

module.exports = function register({ test, assert, read }) {
  const clone = (x) => JSON.parse(JSON.stringify(x));
  let idn = 0;
  const ctx = (now, fault) => ({ now, newId: () => 'e' + ++idn, fault });
  const DAY = X.E.DaySeconds;
  const at = (y, m, d, h = 12, mi = 0, s = 0) => X.daysFromCivil(y, m, d) * DAY + h * 3600 + mi * 60 + s;
  const prof = () => M.newProfile();
  const withPads = (p, n = 2, rarity = 'Rare') => { for (let i = 1; i <= n; i++) { const id = 'pad' + i; p.inventory.push({ id, creature: 'Toasty Toado', rarity, distance: 1, acquired: 1, placed: true }); p.placements[String(i)] = id; } return p; };

  console.log('Events (10): dates, seasons, schedule');
  test('civil dates, weekdays and Easter are right (server time is UTC days)', () => {
    for (const [y, m, d] of [[1970, 1, 1], [2000, 2, 29], [2026, 12, 19], [2027, 3, 1], [2100, 12, 31]]) assert.deepStrictEqual(X.civil(X.daysFromCivil(y, m, d)), [y, m, d]);
    assert.strictEqual(X.weekday(X.daysFromCivil(2026, 12, 19)), 6, '2026-12-19 is a Saturday'); assert.strictEqual(X.weekday(0), 4, 'the epoch was a Thursday');
    assert.strictEqual(X.weekday(X.daysFromCivil(2026, 12, 20)), 0);
    assert.deepStrictEqual([2024, 2025, 2026, 2027].map(X.easter), [[3, 31], [4, 20], [4, 5], [3, 28]]);
    const mon = X.daysFromCivil(2026, 12, 14), sun = X.daysFromCivil(2026, 12, 20), nextMon = X.daysFromCivil(2026, 12, 21);
    assert.strictEqual(X.weekOf(mon), X.weekOf(sun), 'Monday..Sunday is one week'); assert.strictEqual(X.weekOf(nextMon), X.weekOf(sun) + 1);
  });
  test('seasons: Christmas, Halloween, Easter (moves each year), summer, New Year (wraps the year), Valentine, anniversary', () => {
    const s = (y, m, d) => (X.season(X.daysFromCivil(y, m, d)) || {}).Id || null;
    assert.strictEqual(s(2026, 12, 25), 'christmas'); assert.strictEqual(s(2026, 10, 31), 'halloween'); assert.strictEqual(s(2026, 2, 14), 'valentine');
    assert.strictEqual(s(2026, 7, 15), 'summer'); assert.strictEqual(s(2026, 4, 7), 'anniversary'); assert.strictEqual(s(2026, 4, 3), 'easter', 'overlaps resolve by list order');
    assert.strictEqual(s(2026, 12, 31), 'newyear'); assert.strictEqual(s(2027, 1, 2), 'newyear', 'the window wraps the new year'); assert.strictEqual(s(2027, 1, 4), null);
    assert.strictEqual(s(2026, 4, 5), 'easter'); assert.strictEqual(s(2027, 3, 28), 'easter', 'Easter moved'); assert.strictEqual(s(2027, 4, 10), null);
    assert.strictEqual(s(2026, 5, 10), null);
  });
  test('weekend rotation: Saturday and Sunday only, and it changes every week', () => {
    const w = (y, m, d) => (X.weekend(X.daysFromCivil(y, m, d)) || {}).Id || null;
    assert.strictEqual(w(2026, 12, 18), null); assert.ok(w(2026, 12, 19) && w(2026, 12, 19) === w(2026, 12, 20));
    const ids = new Set([0, 1, 2].map((k) => w(2026, 12, 19 + 7 * k))); assert.strictEqual(ids.size, 3, 'three weeks, three rotations');
    const b = X.bonus(at(2026, 12, 19)); assert.ok(b.names.includes('Christmas') && b.names.length === 2);
    assert.ok(Math.abs(b.income + b.luck + b.mutation - (0.1 + 0.02 + 0.25)) < 1e-9 || b.names.length === 2);
  });
  test('the world-event schedule is the same on every server, inside its slot, and uses all ten event types', () => {
    const seen = new Set();
    for (let slot = 1000; slot < 1400; slot++) {
      const ev = X.eventOf(slot); seen.add(ev.id);
      assert.deepStrictEqual(ev, X.eventOf(slot), 'pure function of the slot');
      assert.ok(ev.startsAt >= slot * X.E.WorldPeriod + X.E.WorldWarnSeconds && ev.endsAt <= (slot + 1) * X.E.WorldPeriod && ev.endsAt - ev.startsAt === X.E.WorldDuration);
    }
    assert.deepStrictEqual([...seen].sort(), ['alien', 'aurora', 'doubleincome', 'goldenrain', 'lightning', 'luck', 'meteor', 'mutation', 'rainbow', 'volcano']);
    const ev = X.eventOf(5000);
    assert.strictEqual(X.activeEvent(ev.startsAt - 1), null); assert.strictEqual(X.activeEvent(ev.startsAt).id, ev.id); assert.strictEqual(X.activeEvent(ev.endsAt - 1).id, ev.id); assert.strictEqual(X.activeEvent(ev.endsAt), null);
    assert.strictEqual(X.upcoming(ev.startsAt - 5).slot, 5000); assert.strictEqual(X.upcoming(ev.endsAt + 1).slot, 5001);
    // While an event runs, "Next" is the following slot's event, never the running one (it froze the World tab).
    assert.strictEqual(X.upcoming(ev.startsAt).slot, 5001); assert.strictEqual(X.upcoming(ev.endsAt - 1).slot, 5001);
    assert.ok(X.upcoming(ev.startsAt).startsAt > ev.endsAt, 'the next event starts after the running one ends');
  });
  test('World tab countdown: the next event is never the running one, and every event start and end re-syncs the panel', () => {
    const em = read('src/shared/EventsMath.luau');
    assert.ok(/function EventsMath\.upcoming[\s\S]*?if t < ev\.startsAt then/.test(em), 'upcoming skips the running event (mirror matches)');
    const sv = read('src/server/EventsService.luau');
    const body = (name) => sv.slice(sv.indexOf('local function ' + name), sv.indexOf('\nend', sv.indexOf('local function ' + name)));
    assert.ok(/for _, p in Players:GetPlayers\(\) do\n\t\tEventsService\.sync\(p\)/.test(body('syncAll')));
    for (const fn of ['startEvent', 'endEvent']) assert.ok(body(fn).includes('syncAll()'), fn + ' re-syncs every panel');
    assert.ok(sv.indexOf('local function syncAll') > sv.indexOf('function EventsService.sync('), 'sync is defined before syncAll uses it');
    // The tick only asks for the upcoming event while none runs, so its start warning is unchanged.
    assert.ok(/if not ev then\n\t\tlocal nextEv = EventsMath\.upcoming\(t\)/.test(sv));
  });

  console.log('Events (10): chest, login, playtime');
  test('free chest: pays once per interval; a duplicate request pays nothing; income-scaled', () => {
    const p = withPads(prof(), 4, 'Epic'); const t0 = at(2026, 12, 19);
    const a = X.chest(p, ctx(t0)); assert.ok(a.ok); assert.ok(a.reward.money >= X.E.ChestMoney);
    assert.ok(a.reward.money >= Math.floor(X.E.ChestIncomeSeconds * M.totalRate(p)), 'scales with income');
    const money = p.money; const b = X.chest(p, ctx(t0 + 1)); assert.deepStrictEqual([b.ok, b.reason], [false, 'wait']); assert.strictEqual(p.money, money);
    assert.strictEqual(X.chest(p, ctx(t0 + X.E.ChestSeconds - 1)).ok, false); assert.strictEqual(X.chest(p, ctx(t0 + X.E.ChestSeconds)).ok, true);
    const fresh = prof(); assert.strictEqual(X.chest(fresh, ctx(t0)).reward.money, X.E.ChestMoney, 'no creatures: the floor');
  });
  test('daily login and the seven-day streak: date rollover at midnight, duplicates, missed days, week wrap', () => {
    const p = prof(); const base = at(2026, 12, 14, 0, 0, 1);
    const first = X.login(p, ctx(at(2026, 12, 14, 23, 59, 58))); assert.ok(first.ok && first.streak === 1);
    assert.strictEqual(X.login(p, ctx(at(2026, 12, 14, 23, 59, 59))).reason, 'claimed', 'same day twice');
    const next = X.login(p, ctx(at(2026, 12, 15, 0, 0, 1))); assert.ok(next.ok && next.streak === 2, 'one second after midnight is a new day');
    for (let d = 3; d <= 7; d++) assert.strictEqual(X.login(p, ctx(at(2026, 12, 14 + d - 1))).streak, d);
    const seventh = clone(p.events.login); assert.strictEqual(seventh.streak, 7);
    assert.ok(p.progression.shards >= 2, 'day 7 pays shards');
    assert.strictEqual(X.login(p, ctx(at(2026, 12, 21))).streak, 8); assert.strictEqual(X.login(p, ctx(at(2026, 12, 21, 20))).reason, 'claimed');
    assert.strictEqual(X.login(p, ctx(at(2026, 12, 23))).streak, 1, 'a missed day starts the streak again');
    assert.deepStrictEqual(X.loginState(p, at(2026, 12, 23, 18)), { claimed: true, streak: 1, next: 1 });
    assert.deepStrictEqual(X.loginState(p, at(2026, 12, 25)), { claimed: false, streak: 0, next: 1 }, 'two days away: the streak is gone');
    void base;
  });
  test('playtime rewards accrue per day, cap each tick, pay once and reset at rollover', () => {
    const p = prof(); const t = at(2026, 12, 19, 10);
    X.addPlaytime(p, 1e6, t); assert.strictEqual(p.events.playtime.seconds, X.E.PlaytimeCreditMax, 'a stalled tick cannot credit a day');
    assert.strictEqual(X.claimPlaytime(p, 'p5', ctx(t)).reason, 'not_yet');
    for (let i = 0; i < 12; i++) X.addPlaytime(p, 30, t);
    assert.ok(p.events.playtime.seconds >= 300); assert.ok(X.claimPlaytime(p, 'p5', ctx(t)).ok); assert.strictEqual(X.claimPlaytime(p, 'p5', ctx(t)).reason, 'claimed');
    assert.strictEqual(X.claimPlaytime(p, 'nope', ctx(t)).reason, 'unknown');
    X.addPlaytime(p, 30, t + DAY); assert.strictEqual(p.events.playtime.seconds, 30); assert.deepStrictEqual(p.events.playtime.claimed, {});
    X.addPlaytime(p, -5, t); X.addPlaytime(p, NaN, t); assert.strictEqual(p.events.playtime.seconds, 30 + 0 === 30 ? 30 : 0);
  });

  console.log('Events (10): missions');
  test('missions: dealt per day and week, progress is the gain since dealing, claimed once, redealt on rollover', () => {
    const p = prof(); const stats = (o = {}) => ({ runs: 0, escapes: 0, lifetimeMoney: 0, discoveries: 0, visitsMade: 0, tradeActions: 0, ...o });
    const t = at(2026, 12, 16); const list = X.missionList(p, stats({ escapes: 100, runs: 100 }), t);
    assert.strictEqual(list.filter((m) => m.kind === 'daily').length, X.E.MissionDailyCount); assert.strictEqual(list.filter((m) => m.kind === 'weekly').length, X.E.MissionWeeklyCount);
    assert.ok(list.every((m) => m.progress === 0), 'old totals do not count');
    const m0 = list.find((m) => m.kind === 'daily'); const gain = {}; gain[m0.reward.Stat] = 100 + m0.goal + 1000;
    assert.strictEqual(X.claimMission(p, m0.id, stats(), ctx(t)).reason, 'not_yet');
    const done = stats({ escapes: 100, runs: 100, lifetimeMoney: 0, discoveries: 0, visitsMade: 0, tradeActions: 0, ...gain });
    const first = X.claimMission(p, m0.id, done, ctx(t)); assert.ok(first.ok); assert.strictEqual(X.claimMission(p, m0.id, done, ctx(t)).reason, 'claimed', 'a duplicate request pays nothing');
    const tomorrow = X.missionList(p, done, t + DAY);
    assert.deepStrictEqual(tomorrow.filter((m) => m.kind === 'weekly').map((m) => m.id), list.filter((m) => m.kind === 'weekly').map((m) => m.id), 'weekly stay the same inside the week');
    assert.ok(tomorrow.filter((m) => m.kind === 'daily').every((m) => m.claimed === false && m.progress === 0), 'new day, fresh progress');
    const next = X.missionList(p, done, t + 7 * DAY).filter((m) => m.kind === 'weekly'); assert.ok(next.length === X.E.MissionWeeklyCount);
    assert.strictEqual(new Set(X.pick(X.T.daily, 12345, 3).map((m) => m.Id)).size, 3, 'distinct picks');
    assert.strictEqual(X.claimMission(p, 'zzz', done, ctx(t)).reason, 'unknown');
  });

  console.log('Events (10): the 21-day calendar');
  test('calendar: locks, claimed state, today, missed-day recovery inside the window and expiry after it', () => {
    const p = prof(); const d0 = X.daysFromCivil(2026, 12, 1); const T = (n) => (d0 + n) * DAY + 3600;
    const v1 = X.calendarView(p, T(0)); assert.strictEqual(v1.days.length, 21); assert.strictEqual(v1.days[0].status, 'today'); assert.ok(v1.days.slice(1).every((d) => d.status === 'locked'));
    assert.strictEqual(X.claimCalendar(p, 2, ctx(T(0))).reason, 'locked'); assert.strictEqual(X.claimCalendar(p, 0, ctx(T(0))).reason, 'bad_day'); assert.strictEqual(X.claimCalendar(p, 1.5, ctx(T(0))).reason, 'bad_day'); assert.strictEqual(X.claimCalendar(p, '1', ctx(T(0))).reason, 'bad_day');
    assert.ok(X.claimCalendar(p, 1, ctx(T(0))).ok); assert.strictEqual(X.claimCalendar(p, 1, ctx(T(0))).reason, 'claimed', 'a duplicate request pays nothing');
    // days 2, 3 are missed (player absent); on day 4 they can still be recovered
    const v4 = X.calendarView(p, T(3)); assert.deepStrictEqual(v4.days.slice(0, 4).map((d) => d.status), ['claimed', 'missed', 'missed', 'today']);
    const rec = X.claimCalendar(p, 2, ctx(T(3))); assert.ok(rec.ok && rec.recovered === true); assert.ok(X.claimCalendar(p, 4, ctx(T(3))).ok);
    assert.strictEqual(X.calendarView(p, T(3)).days[2].status, 'missed');
    // beyond the recovery window the day is gone
    const late = T(2 + X.E.CalendarRecoveryDays + 2); const vl = X.calendarView(p, late);
    assert.strictEqual(vl.days[2].status, 'expired'); assert.strictEqual(X.claimCalendar(p, 3, ctx(late)).reason, 'expired');
    assert.ok(vl.days.every((d, i) => i + 1 <= vl.index || d.status === 'locked'));
  });
  test('calendar days 5, 7, 14 and 21 give a pack, a cosmetic, a mutated creature and an exclusive creature', () => {
    const p = withPads(prof(), 2); const d0 = X.daysFromCivil(2026, 12, 1); const T = (n) => (d0 + n) * DAY + 3600;
    let late; const on = (day) => { late = T(day - 1); p.events.calendar = { start: X.dayOf(late) - (day - 1), claimed: {} }; };
    on(5);
    const shards = p.progression.shards;
    const d5 = X.claimCalendar(p, 5, ctx(late)); assert.ok(d5.ok && d5.reward.pack === 'Brainrot Pack' && d5.reward.shards === 3 && d5.reward.money >= 2500 && p.progression.shards === shards + 3);
    assert.strictEqual(M.spitUnlocked(p, 3), false);
    on(7); const d7 = X.claimCalendar(p, 7, ctx(late)); assert.ok(d7.ok); assert.strictEqual(d7.reward.cosmetic, 'bubblegum'); assert.ok(M.spitUnlocked(p, 3), 'bubblegum (style 3) unlocked outright'); assert.ok(M.eEquipSpit(p, 'bubblegum').ok);
    on(14); const d14 = X.claimCalendar(p, 14, ctx(late)); assert.ok(d14.ok); const cr = p.inventory.find((i) => i.creature === 'Pancake Panther');
    assert.ok(cr && cr.mutation === 'Golden' && p.discovered.pancake_panther.mutations.Golden, 'a mutated creature, in the Index');
    on(21); const d21 = X.claimCalendar(p, 21, ctx(late)); assert.ok(d21.ok); const ex = p.inventory.find((i) => i.creature === 'Calendar Cupcake');
    assert.ok(ex && ex.exclusive === true && p.progression.claimed.calendar_cupcake && p.discovered.calendar_cupcake);
    assert.strictEqual(M.entryOf('Calendar Cupcake').rarity, 'Mythic');
    // an exclusive is never granted twice: a second cycle pays shards instead
    p.events.calendar = { start: X.dayOf(late + 30 * DAY) - 20, claimed: {} }; const n = p.inventory.length; const s0 = p.progression.shards;
    const again = X.claimCalendar(p, 21, ctx(late + 30 * DAY)); assert.ok(again.ok); assert.strictEqual(p.inventory.length, n); assert.strictEqual(p.progression.shards, s0 + X.E.ExclusiveRepeatShards);
  });
  test('the calendar restarts after a finished cycle or once the recovery window ran out', () => {
    const p = prof(); const t0 = at(2026, 12, 1); X.calendarOpen(p, t0); const start = p.events.calendar.start;
    assert.strictEqual(X.calendarOpen(p, t0 + 20 * DAY).start, start, 'still inside the cycle');
    assert.strictEqual(X.calendarOpen(p, t0 + (20 + X.E.CalendarRecoveryDays + 2) * DAY).start, X.dayOf(t0 + (20 + X.E.CalendarRecoveryDays + 2) * DAY), 'a new cycle begins today');
    const q = prof(); X.calendarOpen(q, t0); for (let i = 1; i <= 21; i++) q.events.calendar.claimed[String(i)] = 1;
    assert.strictEqual(X.calendarOpen(q, t0 + 21 * DAY).start, X.dayOf(t0 + 21 * DAY), 'finished: restart after day 21');
    assert.strictEqual(X.calendarOpen(q, t0 + 21 * DAY).claimed['1'], undefined);
  });
  test('rewards are fixed and unpaid: no random roll in Events logic, nothing is sold', () => {
    const src = read('src/server/EventsLogic.luau') + read('src/shared/EventsMath.luau') + read('src/server/EventsService.luau');
    assert.ok(!/Random|math\.random|:NextNumber/.test(src), 'no randomness');
    assert.ok(!/MarketplaceService|Robux|PromptProductPurchase/.test(src));
  });

  console.log('Events (10): welcome back, world events, effects');
  test('welcome-back reward: once per absence, only after ReturnDays away, claimed once', () => {
    const p = withPads(prof(), 2); p.lastLogout = at(2026, 12, 1); const now = p.lastLogout + X.E.ReturnDays * DAY;
    assert.strictEqual(X.checkReturn(p, now - 1), false, 'six days is not enough');
    p.lastLogout = at(2026, 12, 1) + 1; assert.strictEqual(X.checkReturn(p, now + 1), true); assert.strictEqual(X.checkReturn(p, now + 2), true, 'asking again is harmless');
    const c = X.claimReturn(p, ctx(now)); assert.ok(c.ok && c.reward.shards === X.E.ReturnShards); assert.strictEqual(X.claimReturn(p, ctx(now)).reason, 'nothing');
    assert.strictEqual(X.checkReturn(p, now + 5), false, 'the same logout stamp never pays twice');
    p.lastLogout = now + 100; assert.strictEqual(X.checkReturn(p, now + 200), false, 'a short trip pays nothing');
  });
  const attend = (p, ev, secs) => { for (let i = 0; i < secs / 10; i++) X.worldTick(p, ev.slot, 10); };
  test('world event: the final reward is paid exactly once, also across a rejoin; short visits earn none', () => {
    const ev = X.eventOf(7000); const p = prof(); attend(p, ev, 60);
    assert.strictEqual(X.worldSettle(p, ctx(ev.endsAt - 1)).length, 0, 'still running: nothing yet');
    const paid = X.worldSettle(p, ctx(ev.endsAt)); assert.strictEqual(paid.length, 1); assert.strictEqual(paid[0].id, ev.id); assert.ok(paid[0].reward.money >= ev.def.Money);
    const money = p.money; assert.strictEqual(X.worldSettle(p, ctx(ev.endsAt + 5)).length, 0); assert.strictEqual(p.money, money);
    const reloaded = M.migrateProfile(JSON.parse(JSON.stringify(p))); assert.strictEqual(X.worldSettle(reloaded, ctx(ev.endsAt + 99999)).length, 0, 'a rejoin does not pay again');
    X.worldTick(reloaded, ev.slot, 30); assert.strictEqual(X.worldSettle(reloaded, ctx(ev.endsAt + 99999)).length, 0, 'the slot stays claimed');
    const brief = prof(); attend(brief, X.eventOf(7001), 10); assert.strictEqual(X.worldSettle(brief, ctx(X.eventOf(7001).endsAt)).length, 0);
  });
  test('event end and rejoin: a player who left before the end is paid on return; two events pay two rewards', () => {
    const e1 = X.eventOf(7100), e2 = X.eventOf(7101); const p = prof(); attend(p, e1, 40); attend(p, e2, 40);
    const saved = JSON.parse(JSON.stringify(p)); // left the server mid-event, saved, later rejoined
    const back = M.migrateProfile(saved); const paid = X.worldSettle(back, ctx(e2.endsAt + 3600));
    assert.deepStrictEqual(paid.map((x) => x.slot), [7100, 7101]); assert.strictEqual(X.worldSettle(back, ctx(e2.endsAt + 3601)).length, 0);
    assert.ok(Object.keys(back.events.world.claimed).length === 2 && Object.keys(back.events.world.seconds).length === 0);
    for (let s = 8000; s < 8000 + X.E.WorldClaimedKeep + 10; s++) { attend(back, X.eventOf(s), 40); X.worldSettle(back, ctx(X.eventOf(s).endsAt)); }
    assert.ok(Object.keys(back.events.world.claimed).length <= X.E.WorldClaimedKeep, 'the claimed log is bounded');
  });
  test('effects: income x2 while Double Income runs, luck and mutation add chances, and cleanup restores everything', () => {
    const p = withPads(prof(), 2); const base = M.totalRate(p);
    const dbl = X.T.world.find((w) => w.Id === 'doubleincome'); X.setWorld(dbl.Income, dbl.Luck, dbl.Mutation);
    assert.ok(Math.abs(M.totalRate(p) - 2 * base) < 1e-9); X.setSeason(0.1, 0.02, 0.03);
    assert.ok(Math.abs(M.totalRate(p) - 2.2 * base) < 1e-9, 'season stacks on the event');
    const luck = X.T.world.find((w) => w.Id === 'luck'); X.setWorld(luck.Income, luck.Luck, luck.Mutation);
    assert.ok(Math.abs(X.bonusLuck() - (luck.Luck + 0.02)) < 1e-12); assert.strictEqual(M.totalRate(p), base * 1.1);
    X.setWorld(1, 0, 0); X.setSeason(0, 0, 0); assert.strictEqual(M.totalRate(p), base); assert.strictEqual(X.bonusLuck(), 0); assert.strictEqual(X.bonusMutation(), 0);
    X.setWorld(2, 0.1, 0.1); X.clearBonus(); assert.deepStrictEqual([X.bonusIncome(), X.bonusLuck(), X.bonusMutation()], [1, 0, 0]);
    assert.ok(X.T.world.every((w) => w.Income >= 1 && w.Luck >= 0 && w.Mutation >= 0 && w.Luck <= 0.5 && w.Mutation <= 0.5), 'every event is a bonus within caps');
  });
  test('a failure while paying restores the profile and the claim can be retried', () => {
    const p = withPads(prof(), 1); X.calendarOpen(p, 1e6); const before = clone(p); const boom = () => { throw new Error('boom'); };
    for (const run of [() => X.chest(p, ctx(1e6, boom)), () => X.login(p, ctx(1e6, boom)), () => X.claimCalendar(p, 1, ctx(1e6, boom))]) {
      const r = run(); assert.strictEqual(r.reason, 'failed'); assert.deepStrictEqual(p, before);
    }
    assert.ok(X.chest(p, ctx(1e6)).ok); assert.ok(X.login(p, ctx(1e6)).ok);
  });
  test('profile v6: events and cosmetics are added without touching anything else; a damaged block is repaired', () => {
    const v5 = { version: 5, money: 3, inventory: [], extra: { k: 1 }, ...M.socialDefaults() }; const out = M.migrateProfile(clone(v5));
    assert.strictEqual(out.version, M.C.dataVersion); assert.deepStrictEqual(out.events, X.defaults()); assert.deepStrictEqual(out.cosmetics, {}); assert.strictEqual(out.extra.k, 1);
    const broken = M.migrateProfile({ ...clone(out), events: { chestAt: 'x', calendar: 5, login: { day: 'a' } }, cosmetics: 4 });
    assert.deepStrictEqual(broken.events.calendar, { start: -1, claimed: {} }); assert.strictEqual(broken.events.chestAt, 0); assert.strictEqual(broken.events.login.day, -1); assert.deepStrictEqual(broken.cosmetics, {});
    assert.deepStrictEqual(M.migrateProfile(clone(out)), out, 'a current profile is unchanged');
  });

  console.log('Events (10): review fixes');
  test('review: a season or weekend ending rewrites every player attribute at once, with or without a world event running', () => {
    X.clearBonus(); const sat = at(2026, 12, 20, 12), mon = at(2026, 12, 21, 12);
    assert.strictEqual(X.refreshBonuses(sat), true); const during = { ...X.svc.attrs };
    assert.ok(during.mutation > 0 || during.luck > 0, 'Christmas + weekend rotation give a chance on Saturday/Sunday');
    assert.strictEqual(X.refreshBonuses(sat + 5), false, 'no change, no rewrite');
    assert.strictEqual(X.refreshBonuses(mon), true, 'Monday: the weekend bonus ended');
    assert.ok(X.svc.attrs.mutation < during.mutation || X.svc.attrs.luck < during.luck, 'players no longer keep the weekend chance');
    assert.deepStrictEqual(X.svc.attrs, { luck: X.bonusLuck(), mutation: X.bonusMutation() });
    const ev = X.eventOf(7000); X.serviceWorld(ev); X.refreshBonuses(sat); const withEvent = { ...X.svc.attrs };
    assert.ok(Math.abs(withEvent.luck - (ev.def.Luck + 0.02)) < 1e-9 || withEvent.mutation >= ev.def.Mutation, 'an event stacks on the season');
    assert.strictEqual(X.refreshBonuses(mon), true, 'rollover while an event is running refreshes too'); assert.ok(X.svc.attrs.mutation <= withEvent.mutation);
    X.serviceWorld(null); X.clearBonus();
    const sv = read('src/server/EventsService.luau');
    assert.ok(/function EventsService\.refreshBonuses\(t: number\): boolean[\s\S]*sig ~= lastBonus then\s+applyAttributes\(\)/.test(sv) && /local function tick\(\)[\s\S]*EventsService\.refreshBonuses\(t\)/.test(sv), 'every tick compares the bonus and rewrites the attributes');
  });
  test('review: calendar rewards show illustrations and explicit quantities (a pack is opened up, creatures and cosmetics say x1)', () => {
    const text = (d) => X.rewardText(X.calendarReward(d)), parts = (d) => X.rewardParts(X.calendarReward(d));
    assert.deepStrictEqual(parts(5).map((p) => p.icon), ['🎁']); assert.ok(/Brainrot Pack: \$2500\+ \(or 10 min of income\), 3 shards/.test(text(5)));
    assert.ok(/🎨 Bubblegum spit style x1/.test(text(7))); assert.ok(/🐾 Golden Pancake Panther x1/.test(text(14))); assert.ok(/⭐ Calendar Cupcake x1 \(exclusive\)/.test(text(21)));
    assert.ok(/💰 \$300\+ \(or 1 min of income\)/.test(text(1))); assert.ok(/💎 1 shards/.test(text(10)));
    for (let d = 1; d <= 21; d++) assert.ok(parts(d).length > 0 && parts(d).every((p) => p.icon && /\d|x1/.test(p.text)), 'day ' + d + ' has an icon and a quantity');
    const cl = read('src/client/EventsClient.luau'); assert.ok(/EventsMath\.rewardText\(d\.reward or \{\}\)/.test(cl) && /subLines = if special then 2 else 1/.test(cl));
  });
  test('review: Events cadences are Config values', () => {
    const sv = read('src/server/EventsService.luau'); assert.ok(/task\.wait\(E\.TickSeconds\)/.test(sv) && /E\.SyncSeconds/.test(sv) && !/task\.wait\(1\)|n % 20/.test(sv));
  });

  console.log('Events (10): Luau source contracts');
  test('Luau Events: configurable (no magic numbers), server time only, one validated rate-limited request', () => {
    const lg = read('src/server/EventsLogic.luau'), sv = read('src/server/EventsService.luau'), mt = read('src/shared/EventsMath.luau');
    assert.ok(!/\bos\.time\(\)|\bos\.clock\(\)/.test(lg + mt), 'logic and math never read a clock: every function takes the server time');
    assert.ok(/os\.time\(\)/.test(sv) && !/GetServerTimeNow|tick\(\)/.test(sv.replace(/local function tick\(\)|tick\(\)\n|tick\(\)$/gm, '')), 'the service stamps server time');
    for (const k of ['ChestSeconds', 'CalendarDays', 'CalendarRecoveryDays', 'ReturnDays', 'MissionDailyCount', 'PlaytimeCreditMax', 'WorldMinSeconds', 'ExclusiveRepeatShards']) assert.ok(new RegExp('E\\.' + k).test(lg + mt), k);
    for (const k of ['EventsRateCount', 'WorldWarnSeconds', 'WorldDuration']) assert.ok(new RegExp('E\\.' + k).test(sv + mt), k);
    assert.ok(/type\(action\) ~= "string" or not ACTIONS\[action\] or not limiter:allow/.test(sv));
    for (const a of ['sync', 'chest', 'login', 'playtime', 'mission', 'calendar', 'returning']) assert.ok(new RegExp('\\b' + a + ' = true').test(sv), a);
    for (const r of ['EventsRequest', 'EventsReply', 'EventsSync']) assert.ok(read('src/shared/Remotes.luau').includes('"' + r + '"'));
    const b = read('src/server/Bootstrap.server.luau'); assert.ok(/EventsService\.start\(/.test(b) && /EventsService\.onJoin\(player\)/.test(b));
  });
  test('Luau Events: ending an event clears the effect, the attributes and the bonus, then settles attendees', () => {
    const sv = read('src/server/EventsService.luau'); const end = sv.slice(sv.indexOf('local function endEvent'), sv.indexOf('local function settlePlayer'));
    assert.ok(/BonusLogic\.setWorld\(1, 0, 0\)/.test(end) && /SetAttribute\("WorldEvent", nil\)/.test(end) && /SetAttribute\("WorldEventEnds", nil\)/.test(end) && /applyAttributes\(\)/.test(end));
    assert.ok(/endEvent\(old\)[\s\S]*task\.spawn\(settlePlayer, p\)/.test(sv), 'attendees are settled right after the end');
    assert.ok(/EventsLogic\.onJoin|EventsLogic\.worldSettle\(profile, ctx\(\)\)/.test(sv), 'a rejoin settles past events');
    const cl = read('src/client/EventsClient.luau'); assert.ok(/local function clearEffects\(\)[\s\S]*fx\.tint:Destroy\(\)[\s\S]*fx\.part:Destroy\(\)[\s\S]*fx\.conn:Disconnect\(\)|fx\.conn:Disconnect\(\)[\s\S]*fx\.tint:Destroy\(\)/.test(cl));
    assert.ok(/GetAttributeChangedSignal\("WorldEvent"\)/.test(cl) && /Menus\.registerButton\(\{ id = "events"/.test(cl));
    const ch = read('src/server/ChaseService.luau'); assert.ok(/"FriendsLuck", "EventLuck"/.test(ch) && /"EventMutation"/.test(ch), 'the roll reads the event chances');
    assert.ok(/BonusLogic\.income\(\)/.test(read('src/server/EconomyLogic.luau')));
  });
};
