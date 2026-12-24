'use strict';
// JS mirror of src/shared/SocialMath.luau and src/server/SocialLogic.luau. Constants are parsed from
// Config.luau so they cannot drift; tests/studio/Social.spec.luau runs the real Luau modules.
const fs = require('fs');
const path = require('path');
const M = require('./mirror');

const cfg = fs.readFileSync(path.join(__dirname, '..', '..', 'src/shared/Config.luau'), 'utf8');
const sblock = cfg.slice(cfg.indexOf('Config.Social = {'), cfg.indexOf('\n}\n', cfg.indexOf('Config.Social = {')));
const sn = (k) => { const m = sblock.match(new RegExp('^\\s*' + k + ' = (-?[0-9.]+),', 'm')); if (!m) throw new Error('Config.Social lacks ' + k); return Number(m[1]); };
const ss = (k) => { const m = sblock.match(new RegExp('^\\s*' + k + ' = "([^"]*)",', 'm')); if (!m) throw new Error('Config.Social lacks ' + k); return m[1]; };
const S = Object.fromEntries(['InviteSeconds', 'TradeIdleSeconds', 'TradeCountdownSeconds', 'MaxOffer', 'TransferTimeoutSeconds', 'MailboxMax', 'GiftCooldownSeconds', 'TradeLogMax',
  'DoneKeepSeconds', 'SessionPollSeconds', 'SweepSeconds', 'VisitCooldownSeconds', 'FriendsLuckPerFriend', 'FriendsLuckCap', 'BoardTop', 'BoardRefreshSeconds', 'BoardScoreMax', 'SocialRateCount', 'SocialRateWindow'].map((k) => [k, sn(k)]));
S.AlertServerRarity = ss('AlertServerRarity'); S.AlertGlobalRarity = ss('AlertGlobalRarity');
S.Boards = [...sblock.matchAll(/\{ Id = "(\w+)", Name = "([^"]+)", Stat = "(\w+)" \}/g)].map((m) => ({ id: m[1], name: m[2], stat: m[3] }));

const clone = (x) => JSON.parse(JSON.stringify(x));
const fail = (reason) => ({ ok: false, reason });
const rarityIndex = (n) => { const i = M.C.rarity.findIndex((r) => r.name === n); return i < 0 ? 0 : i + 1; };

// ---- SocialMath ----
function blockReason(p, item) {
  if (item.reserved !== undefined) return 'reserved';
  if (item.favorite) return 'favorite';
  if (item.locked || item.exclusive) return 'locked';
  if (item.placed || Object.values(p.placements).includes(item.id)) return 'placed';
  return null;
}
const itemView = (it) => ({ id: it.id, creature: it.creature, rarity: it.rarity, mutation: it.mutation || 'Normal', income: M.itemIncome(it.rarity, it.mutation), sale: M.sellPrice(it.rarity, it.mutation) });
function alertLevel(r) { const i = rarityIndex(r); if (!i) return null; if (i >= rarityIndex(S.AlertGlobalRarity)) return 'global'; if (i >= rarityIndex(S.AlertServerRarity)) return 'server'; return null; }
const friendsLuck = (n) => (!Number.isFinite(n) || n <= 0 ? 0 : Math.min(S.FriendsLuckCap, S.FriendsLuckPerFriend * Math.floor(n)));
function stats(p, income) {
  const r = p.records;
  return { power: p.power, speed: p.speedLevel, longestSpit: r.longestSpit, lifetimeMoney: r.lifetimeMoney, income, rebirths: p.progression.totalRebirths, discoveries: Object.keys(p.discovered).length,
    escapes: r.escapes, bestStreak: r.bestStreak, runs: r.escapes + r.captures, tradeActions: r.trades + r.gifts, trades: r.trades, gifts: r.gifts, visitsMade: r.visitsMade, visitsReceived: r.visitsReceived };
}
const boardScore = (v) => (!Number.isFinite(v) || v <= 0 ? 0 : Math.min(S.BoardScoreMax, Math.floor(v)));
function rank(entries, n) { return [...entries].sort((a, b) => (a.score !== b.score ? b.score - a.score : a.userId - b.userId)).slice(0, n); }
function merge(stored, live, n) {
  const by = new Map();
  for (const list of [stored, live]) for (const e of list) { const c = by.get(e.userId); if (!c || e.score > c.score) by.set(e.userId, { ...e }); }
  return rank([...by.values()], n);
}
const boardById = (id) => S.Boards.find((b) => b.id === id) || null;

// ---- SocialLogic ----
const findItem = (p, id) => { if (typeof id !== 'string') return [null, null]; const i = p.inventory.findIndex((x) => x.id === id); return i < 0 ? [null, null] : [p.inventory[i], i]; };
const capacity = (p) => M.storageCapacity(p.upgrades.Storage || 0) + M.storeHook.storage(p);
const hasRoomFor = (p, leaving, arriving) => arriving <= leaving || p.inventory.length - leaving + arriving <= capacity(p);
function transact(p, fn) {
  const backup = clone(p);
  try { return fn(); } catch (e) { for (const k of Object.keys(p)) delete p[k]; Object.assign(p, backup); return fail('failed'); }
}
function checkAchievements(p, st, now) {
  const out = [];
  for (const a of M.C.achievements) if (p.achievements[a.id] === undefined && (st[a.stat] || 0) >= a.goal) { p.achievements[a.id] = now; p.money += a.reward; out.push({ id: a.id, name: a.name, reward: a.reward, title: a.title }); }
  return out;
}
function visit(v, t) { if (!t.social.visitsOpen) return fail('closed'); v.records.visitsMade++; t.records.visitsReceived++; return { ok: true }; }

const partnerOf = (s, uid) => (uid === s.a ? s.b : s.a);
const isLive = (s) => ['invited', 'open', 'countdown'].includes(s.state);
function invite(id, from, to, fromId, toId, now) {
  if (fromId === toId) return [null, 'self'];
  if (!from.social.tradeOptIn || !to.social.tradeOptIn) return [null, 'not_opted_in'];
  return [{ id, a: fromId, b: toId, state: 'invited', startedAt: now, touchedAt: now, rev: 0, offers: { [fromId]: [], [toId]: [] }, approved: { [fromId]: false, [toId]: false }, countdownEnd: 0 }, null];
}
const close = (s, reason) => { s.state = 'closed'; s.reason = reason; return { ok: true, closed: reason }; };
function accept(s, uid, now) { if (s.state !== 'invited' || uid !== s.b) return fail('not_invited'); if (now - s.startedAt > S.InviteSeconds) return close(s, 'expired'); s.state = 'open'; s.touchedAt = now; return { ok: true }; }
function decline(s, uid) { if (s.state !== 'invited' || uid !== s.b) return fail('not_invited'); return close(s, 'declined'); }
function cancel(s, uid, reason) { if (!isLive(s) || (uid !== s.a && uid !== s.b)) return fail('not_live'); return close(s, reason || 'cancelled'); }
function changed(s, now) { s.rev++; s.approved[s.a] = false; s.approved[s.b] = false; s.countdownEnd = 0; s.state = 'open'; s.touchedAt = now; }
function offerProblem(p, ids) {
  if (ids.length > S.MaxOffer) return 'too_many';
  const seen = new Set();
  for (const id of ids) {
    if (seen.has(id)) return 'duplicate'; seen.add(id);
    const [item] = findItem(p, id); if (!item) return 'unknown_item';
    const why = blockReason(p, item); if (why) return why;
  }
  return null;
}
const hasTradeOffer = (s, uid, p) => s.offers[uid].some(id => p.inventory.some(it => it.id === id));
function setOffer(s, uid, p, ids, now) {
  if ((s.state !== 'open' && s.state !== 'countdown') || (uid !== s.a && uid !== s.b)) return fail('not_open');
  if (!Array.isArray(ids)) return fail('bad_offer');
  for (const id of ids) if (typeof id !== 'string' || id.length > 64) return fail('bad_offer');
  const why = offerProblem(p, ids); if (why) return fail(why);
  s.offers[uid] = [...ids]; changed(s, now); return { ok: true, rev: s.rev };
}
function approve(s, uid, rev, now) {
  if (s.state !== 'open' || (uid !== s.a && uid !== s.b)) return fail('not_open');
  if (rev !== s.rev) return fail('changed');
  if (s.offers[s.a].length === 0 && s.offers[s.b].length === 0) return fail('empty');
  s.approved[uid] = true; s.touchedAt = now;
  if (s.approved[s.a] && s.approved[s.b]) { s.state = 'countdown'; s.countdownEnd = now + S.TradeCountdownSeconds; }
  return { ok: true, countdown: s.state === 'countdown' };
}
function unapprove(s, uid, now) { if ((s.state !== 'open' && s.state !== 'countdown') || (uid !== s.a && uid !== s.b)) return fail('not_open'); s.approved[uid] = false; s.countdownEnd = 0; s.state = 'open'; s.touchedAt = now; return { ok: true }; }
function tick(s, now) {
  if (s.state === 'invited' && now - s.startedAt > S.InviteSeconds) { close(s, 'expired'); return 'expired'; }
  if ((s.state === 'open' || s.state === 'countdown') && now - s.touchedAt > S.TradeIdleSeconds) { close(s, 'idle'); return 'idle'; }
  if (s.state === 'countdown' && now >= s.countdownEnd) return 'ready';
  return null;
}
function validate(s, pa, pb) {
  const ia = s.offers[s.a], ib = s.offers[s.b];
  let why = offerProblem(pa, ia); if (why) return { ok: false, reason: why, side: s.a };
  why = offerProblem(pb, ib); if (why) return { ok: false, reason: why, side: s.b };
  if (!hasRoomFor(pa, ia.length, ib.length)) return { ok: false, reason: 'no_room', side: s.a };
  if (!hasRoomFor(pb, ib.length, ia.length)) return { ok: false, reason: 'no_room', side: s.b };
  return { ok: true };
}
function prepare(p, spec, now) {
  if (typeof spec.txn !== 'string' || spec.txn === '') return fail('bad_txn');
  if (p.trades.done[spec.txn] !== undefined || p.transfers[spec.txn] !== undefined) return fail('repeat');
  const why = offerProblem(p, spec.give); if (why) return fail(why);
  if (spec.deliver === 'mailbox') { if (p.mailbox.length + spec.get.length > S.MailboxMax) return fail('mailbox_full'); }
  else if (!hasRoomFor(p, spec.give.length, spec.get.length)) return fail('no_room');
  for (const id of spec.give) { const [item] = findItem(p, id); if (item) item.reserved = spec.txn; }
  p.transfers[spec.txn] = { txn: spec.txn, partner: spec.partner, kind: spec.kind, give: [...spec.give], get: clone(spec.get), deliver: spec.deliver, note: spec.note, fromName: spec.fromName, state: 'prepared', at: now };
  return { ok: true };
}
function decide(p, txn, now) {
  const t = p.transfers[txn]; if (!t) return fail('unknown');
  if (t.state === 'decided') return { ok: true };
  if (now - t.at > S.TransferTimeoutSeconds) return fail('too_late');
  t.state = 'decided'; return { ok: true };
}
function rollback(p, txn) {
  const t = p.transfers[txn]; if (!t) return fail('unknown');
  if (t.state === 'decided') return fail('decided');
  for (const id of t.give) { const [item] = findItem(p, id); if (item && item.reserved === txn) delete item.reserved; }
  delete p.transfers[txn]; return { ok: true };
}
function received(it) { const c = clone(it); delete c.placed; delete c.favorite; delete c.reserved; delete c.locked; return c; }
function apply(p, txn, ctx) {
  if (p.trades.done[txn] !== undefined) return { ok: true, already: true };
  const t = p.transfers[txn]; if (!t) return fail('unknown');
  return transact(p, () => {
    for (const id of t.give) {
      const [, i] = findItem(p, id); if (i !== null) p.inventory.splice(i, 1);
      for (const k of Object.keys(p.placements)) if (p.placements[k] === id) delete p.placements[k];
    }
    const names = [];
    for (const it of t.get) {
      const item = received(it); names.push(item.creature);
      if (t.deliver === 'mailbox') p.mailbox.push({ id: ctx.newId(), from: t.partner, fromName: t.fromName, item, note: t.note, at: ctx.now });
      else { p.inventory.push(item); M.discover(p, item, ctx.now); }
    }
    if (ctx.fault) ctx.fault();
    p.trades.done[txn] = ctx.now; delete p.transfers[txn];
    if (t.kind === 'trade') p.records.trades++; else if (t.give.length > 0) p.records.gifts++;
    p.trades.log.push({ txn, kind: t.kind, partner: t.partner, gave: t.give.length, got: names, at: ctx.now });
    while (p.trades.log.length > S.TradeLogMax) p.trades.log.shift();
    for (const k of Object.keys(p.trades.done)) if (ctx.now - p.trades.done[k] > S.DoneKeepSeconds) delete p.trades.done[k];
    return { ok: true, got: t.get.length, gave: t.give.length };
  });
}
function stateIn(partner, txn) {
  if (!partner) return 'unknown';
  if (partner.trades.done[txn] !== undefined) return 'applied';
  const t = partner.transfers[txn]; return t ? t.state : 'gone';
}
function lookupState(online, onlineReadOnly, peeked, txn) {
  if (online && !onlineReadOnly) return stateIn(online, txn);
  if (peeked === false) return 'unknown';
  if (peeked === null || peeked === undefined) return 'gone';
  return stateIn(peeked, txn);
}
function reconcileAction(p, txn, partnerState, now) {
  const t = p.transfers[txn]; if (!t) return 'none';
  if (t.state === 'decided' || partnerState === 'decided' || partnerState === 'applied') return 'apply';
  if (partnerState === 'unknown') return 'wait';
  if (now - t.at > S.DoneKeepSeconds) return 'wait';
  if (now - t.at > S.TransferTimeoutSeconds) return 'rollback';
  return 'wait';
}
function reconcile(p, lookup, ctx) {
  const out = {};
  for (const txn of Object.keys(p.transfers)) {
    const t = p.transfers[txn];
    const action = reconcileAction(p, txn, lookup(t.partner, txn), ctx.now);
    if (action === 'apply') out[txn] = apply(p, txn, ctx).ok ? 'applied' : 'failed';
    else if (action === 'rollback') { rollback(p, txn); out[txn] = 'rolledback'; }
    else out[txn] = 'waiting';
  }
  return out;
}
function claim(p, entryId, ctx) {
  if (typeof entryId !== 'string') return fail('unknown_mail');
  const index = p.mailbox.findIndex((m) => m.id === entryId);
  if (index < 0) return fail('unknown_mail');
  if (p.inventory.length >= capacity(p)) return fail('storage_full');
  return transact(p, () => {
    const [entry] = p.mailbox.splice(index, 1);
    const item = received(entry.item); p.inventory.push(item); M.discover(p, item, ctx.now);
    if (ctx.fault) ctx.fault();
    return { ok: true, item };
  });
}

module.exports = { S, blockReason, itemView, alertLevel, friendsLuck, stats, boardScore, rank, merge, boardById, checkAchievements, visit, partnerOf, isLive, invite, accept, decline, cancel, offerProblem, hasTradeOffer, setOffer,
  approve, unapprove, tick, validate, prepare, decide, rollback, apply, stateIn, lookupState, reconcileAction, reconcile, claim, capacity, rarityIndex };
