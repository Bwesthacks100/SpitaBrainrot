'use strict';
// JS mirror of src/server/StoreLogic.luau. The catalog is parsed from Config.luau (Id = nil stays nil);
// tests/studio/Store.spec.luau runs the real module.
const fs = require('fs');
const path = require('path');
const M = require('./mirror');

const cfg = fs.readFileSync(path.join(__dirname, '..', '..', 'src/shared/Config.luau'), 'utf8');
const block = (h) => { const i = cfg.indexOf(h); return cfg.slice(i, cfg.indexOf('\n}\n', i)); };
const K = Object.fromEntries([...block('Config.Store = {').matchAll(/^\t(\w+) = (-?[0-9.]+),/gm)].map((m) => [m[1], Number(m[2])]));
const PRODUCTS = [...block('Config.Products = {').matchAll(/^\t\{ (.+) \},?$/gm)].map((m) => {
  const o = {};
  let row = m[1]; // nested tables first, so their Effect/Key fields do not leak into the product
  row = row.replace(/(Includes|Needs|Unless) = \{ ([^}]*) \}/g, (_, f, l) => { o[f] = [...l.matchAll(/"([^"]*)"/g)].map((q) => q[1]); return ''; });
  row = row.replace(/Styles = \{ ([^}]*) \}/, (_, l) => { o.Styles = [...l.matchAll(/"([^"]*)"/g)].map((q) => q[1]); return ''; });
  row = row.replace(/Grants = \{ (.*) \}, TargetPrice/, (_, l) => { o.Grants = [...l.matchAll(/\{ ([^}]*) \}/g)].map((q) => Object.fromEntries([...q[1].matchAll(/(\w+) = ("[^"]*"|-?[0-9.]+)/g)].map((x) => [x[1], x[2][0] === '"' ? x[2].slice(1, -1) : Number(x[2])]))); return 'TargetPrice'; });
  for (const x of row.matchAll(/(\w+) = ("[^"]*"|-?[0-9.]+|nil|true|false)/g)) {
    const v = x[2]; if (v === 'nil') continue; // a nil field is simply absent, as in Luau
    o[x[1]] = v === 'true' ? true : v === 'false' ? false : v[0] === '"' ? v.slice(1, -1) : Number(v);
  }
  return o;
});
const clone = (x) => JSON.parse(JSON.stringify(x));
const clock = { now: () => 1000 };
const defaults = () => ({ owned: {}, timed: {}, receipts: {}, granted: {}, pendingTiers: 0 });
const product = (key) => PRODUCTS.find((p) => p.Key === key) || null;
const productById = (id) => (typeof id !== 'number' || !Number.isFinite(id) ? null : PRODUCTS.find((p) => p.Id !== undefined && p.Id === id) || null);
function availability(p) { if (!p.Enabled) return [false, 'disabled']; if (p.Id === undefined) return [false, 'no_id']; if (K.RulesVerified !== 1) return [false, 'unverified']; return [true, null]; }
const owns = (p, key) => !!p.store && p.store.owned[key] === true;
const timerOf = (x) => x.Timer || x.Key;
const grantTimer = (g) => { const x = product(g.Key); return x ? timerOf(x) : g.Key; };
const timedLeft = (p, key, now) => { const t = p.store ? p.store.timed[key] : undefined; return t && t > now ? t - now : 0; };
const has = (p, key) => owns(p, key) || PRODUCTS.some((b) => b.Includes && owns(p, b.Key) && b.Includes.includes(key));
const pass = (p, effect) => PRODUCTS.find((x) => x.Effect === effect && x.Kind === 'pass' && has(p, x.Key)) || null;
const stylesOf = (x) => [...(x.Effect === 'cosmetic' ? [x.Value] : x.Styles || []), ...(x.Includes || []).map(product).filter((i) => i && i.Effect === 'cosmetic').map((i) => i.Value)];
function cosmetics(p) { const out = []; for (const x of PRODUCTS) if (x.Kind === 'pass' && has(p, x.Key)) for (const id of stylesOf(x)) if (!out.includes(id)) out.push(id); return out; }
const earnedFree = (id) => M.CALENDAR_COSMETICS.includes(id);
const lockedWithoutFlag = (p, id) => { const i = M.SPIT_IDS.indexOf(id) + 1; if (i === 0) return false; if (M.PAID_SPIT_IDS.includes(id)) return true; return i > 1 && p.bestDistance <= M.zones[i - 2].upper; };
function applyGrants(p, x) {
  for (const g of x.Grants || []) {
    const flag = x.Key + '/' + g.Key;
    if (!p.store.granted[flag]) {
      const now = clock.now(); const t = grantTimer(g); const start = Math.max(now, p.store.timed[t] || 0); p.store.timed[t] = Math.min(start + g.Seconds, now + K.TimedBoostMaxSeconds);
      p.store.granted[flag] = true;
    }
  }
}
function income(p) {
  const now = clock.now(); let m = 1;
  const money = pass(p, 'money'); if (money) m *= money.Value;
  if (pass(p, 'vip')) m *= 1 + K.VipIncome;
  const seen = new Set(); for (const x of PRODUCTS) { const t = timerOf(x); if (x.Effect === 'timedIncome' && !seen.has(t) && timedLeft(p, t, now) > 0) { seen.add(t); m *= x.Value; } }
  return m;
}
const power = (p) => { const x = pass(p, 'power'); return x ? x.Value : 1; };
function speed(p) { const now = clock.now(); let m = 1; const x = pass(p, 'speed'); if (x) m *= x.Value; const seen = new Set(); for (const t of PRODUCTS) { const k = timerOf(t); if (t.Effect === 'timedSpeed' && !seen.has(k) && timedLeft(p, k, now) > 0) { seen.add(k); m *= t.Value; } } return m; }
const storageBonus = (p) => { const x = pass(p, 'storage'); return x ? x.Value : 0; };
const slotBonus = (p) => { const x = pass(p, 'slots'); return x ? x.Value : 0; };
const offlineBonus = (p) => { const x = pass(p, 'offline'); return x ? x.Value : 0; };
const autoCollect = (p) => pass(p, 'autocollect') !== null;
const isVip = (p) => pass(p, 'vip') !== null;
function syncPass(p, key, byPlatform) {
  const x = product(key); if (!x || x.Kind !== 'pass') return { ok: false, decision: 'none', reason: 'unknown_product' };
  const [ok, why] = availability(x); if (!ok) return { ok: false, decision: 'none', reason: why };
  if (!p.store.granted) p.store.granted = {};
  if (byPlatform) p.store.owned[x.Key] = true; else delete p.store.owned[x.Key];
  if (byPlatform) { for (const id of cosmetics(p)) p.cosmetics[id] = true; applyGrants(p, x); }
  else { const still = cosmetics(p); for (const id of stylesOf(x)) if (!still.includes(id) && !earnedFree(id)) { delete p.cosmetics[id]; if (p.spit === id && lockedWithoutFlag(p, id)) p.spit = 'basic'; } }
  return { ok: true, decision: 'none' };
}
const notProcessed = (reason) => ({ ok: false, decision: 'not_processed', reason });
function applyProduct(p, x, now) {
  if (x.Effect === 'treadmillTier') { p.store.pendingTiers = (p.store.pendingTiers || 0) + x.Value; deliverTiers(p); }
  else if (x.Effect === 'cash') p.money += x.Money;
  else if (x.Effect === 'timedIncome' || x.Effect === 'timedSpeed') { const t = timerOf(x); const start = Math.max(now, p.store.timed[t] || 0); p.store.timed[t] = Math.min(start + x.Seconds, now + K.TimedBoostMaxSeconds); }
  else throw new Error('not a developer-product effect');
}
function processReceipt(p, info, ctx) {
  if (info === null || typeof info !== 'object' || typeof info.PurchaseId !== 'string' || info.PurchaseId === '' || info.PurchaseId.length > 128) return notProcessed('bad_receipt');
  if (p === null || p === undefined) return notProcessed('no_profile');
  const logged = p.store.receipts[info.PurchaseId];
  if (logged !== undefined) return { ok: true, decision: 'granted', duplicate: true, key: logged.key };
  if (!ctx.eligible) return notProcessed('ineligible');
  const x = productById(info.ProductId); if (!x) return notProcessed('unknown_product');
  const [ok, why] = availability(x); if (!ok) return notProcessed(why || 'unavailable');
  if (x.Kind !== 'product') return notProcessed('not_a_product');
  const backup = clone(p);
  try { applyProduct(p, x, ctx.now); p.store.receipts[info.PurchaseId] = { key: x.Key, at: ctx.now }; if (ctx.fault) ctx.fault(); }
  catch (e) { for (const k of Object.keys(p)) delete p[k]; Object.assign(p, backup); return notProcessed('failed'); }
  return { ok: true, decision: 'granted', duplicate: false, key: x.Key };
}
const promptFinished = (_p, _key, purchased) => ({ ok: purchased, decision: 'none', reason: purchased ? null : 'cancelled' });
const describe = (x) => x.Desc.split('{value}').join(String(x.Value));
function snapshot(p, now) { return PRODUCTS.map((x) => { const [ok, why] = availability(x); const parts = x.Includes ? x.Includes.map((k) => ({ key: k, name: product(k) ? product(k).Name : k, owned: has(p, k) })) : undefined; return { parts, hidden: !canPrompt(p, x), key: x.Key, name: x.Name, desc: describe(x), kind: x.Kind, available: ok, reason: why, styles: x.Styles, owned: owns(p, x.Key), timedLeft: timedLeft(p, timerOf(x), now) }; }); }
// StoreLogic.clean: an entry named after a product that now uses a shared timer is folded into it (later end wins).
function foldTimers(raw) { for (const x of PRODUCTS) { const old = raw.store.timed[x.Key]; if (x.Timer && x.Timer !== x.Key && old !== undefined) { if (typeof old === 'number' && Number.isFinite(old)) raw.store.timed[x.Timer] = Math.max(raw.store.timed[x.Timer] || 0, old); delete raw.store.timed[x.Key]; } } }

M.storeHook.income = income; M.storeHook.slots = slotBonus; M.storeHook.storage = storageBonus; M.storeHook.offline = offlineBonus;

module.exports = { cosmetics, has, describe, K, PRODUCTS, clock, defaults, product, productById, availability, income, power, speed, storageBonus, slotBonus, offlineBonus, autoCollect, isVip, syncPass, processReceipt, promptFinished, snapshot, foldTimers, timerOf };

function deliverTiers(p) { const n = Math.min(p.store.pendingTiers || 0, 20 - p.treadmillTier); p.treadmillTier += n; p.store.pendingTiers -= n; }
module.exports.deliverTiers = deliverTiers;
module.exports.quantum = p => pass(p, 'quantum') ? 2 : 1;
const hasAll = (p, keys) => keys.every((k) => has(p, k));
function canPrompt(p, x) {
  if (!p) return false;
  if (x.Includes && hasAll(p, x.Includes)) return false;
  if (x.Needs && !hasAll(p, x.Needs)) return false;
  if (x.Unless && hasAll(p, x.Unless)) return false;
  return x.Effect !== 'treadmillTier' || (!(p.store.pendingTiers || 0) && p.treadmillTier + x.Value <= 20);
}
module.exports.canPrompt = canPrompt;

// Mirror of src/shared/StoreRow.luau
module.exports.rowVisible = (p) => !(p.hidden && p.parts);
module.exports.rowSub = (p, why) => {
  let sub = p.desc;
  if (p.parts) sub += '  -  includes: ' + p.parts.map((x) => (x.owned ? x.name + ' (owned)' : x.name)).join(', ');
  if (p.owned) sub += '  -  owned'; else if (p.timedLeft > 0) sub += `  -  ${Math.ceil(p.timedLeft / 60)} min left`; else if (!p.available) sub += '  -  ' + why;
  return sub;
};
