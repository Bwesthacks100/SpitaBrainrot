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
  for (const x of m[1].matchAll(/(\w+) = ("[^"]*"|-?[0-9.]+|nil|true|false)/g)) {
    const v = x[2]; if (v === 'nil') continue; // a nil field is simply absent, as in Luau
    o[x[1]] = v === 'true' ? true : v === 'false' ? false : v[0] === '"' ? v.slice(1, -1) : Number(v);
  }
  return o;
});
const clone = (x) => JSON.parse(JSON.stringify(x));
const clock = { now: () => 1000 };
const defaults = () => ({ owned: {}, timed: {}, receipts: {}, pendingTiers: 0 });
const product = (key) => PRODUCTS.find((p) => p.Key === key) || null;
const productById = (id) => (typeof id !== 'number' || !Number.isFinite(id) ? null : PRODUCTS.find((p) => p.Id !== undefined && p.Id === id) || null);
function availability(p) { if (!p.Enabled) return [false, 'disabled']; if (p.Id === undefined) return [false, 'no_id']; if (K.RulesVerified !== 1) return [false, 'unverified']; return [true, null]; }
const owns = (p, key) => !!p.store && p.store.owned[key] === true;
const timedLeft = (p, key, now) => { const t = p.store ? p.store.timed[key] : undefined; return t && t > now ? t - now : 0; };
const pass = (p, effect) => PRODUCTS.find((x) => x.Effect === effect && x.Kind === 'pass' && owns(p, x.Key)) || null;
function income(p) {
  const now = clock.now(); let m = 1;
  const money = pass(p, 'money'); if (money) m *= money.Value;
  if (pass(p, 'vip')) m *= 1 + K.VipIncome;
  for (const x of PRODUCTS) if (x.Effect === 'timedIncome' && timedLeft(p, x.Key, now) > 0) m *= x.Value;
  return m;
}
const power = (p) => { const x = pass(p, 'power'); return x ? x.Value : 1; };
function speed(p) { const now = clock.now(); let m = 1; const x = pass(p, 'speed'); if (x) m *= x.Value; for (const t of PRODUCTS) if (t.Effect === 'timedSpeed' && timedLeft(p, t.Key, now) > 0) m *= t.Value; return m; }
const storageBonus = (p) => { const x = pass(p, 'storage'); return x ? x.Value : 0; };
const slotBonus = (p) => { const x = pass(p, 'slots'); return x ? x.Value : 0; };
const offlineBonus = (p) => { const x = pass(p, 'offline'); return x ? x.Value : 0; };
const autoCollect = (p) => pass(p, 'autocollect') !== null;
const isVip = (p) => pass(p, 'vip') !== null;
function syncPass(p, key, byPlatform) {
  const x = product(key); if (!x || x.Kind !== 'pass') return { ok: false, decision: 'none', reason: 'unknown_product' };
  const [ok, why] = availability(x); if (!ok) return { ok: false, decision: 'none', reason: why };
  if (byPlatform) p.store.owned[x.Key] = true; else delete p.store.owned[x.Key];
  if (byPlatform && x.Effect === 'cosmetic') p.cosmetics[x.Value] = true;
  return { ok: true, decision: 'none' };
}
const notProcessed = (reason) => ({ ok: false, decision: 'not_processed', reason });
function applyProduct(p, x, now) {
  if (x.Effect === 'treadmillTier') { p.store.pendingTiers = (p.store.pendingTiers || 0) + x.Value; deliverTiers(p); }
  else if (x.Effect === 'cash') p.money += x.Money;
  else if (x.Effect === 'timedIncome' || x.Effect === 'timedSpeed') { const start = Math.max(now, p.store.timed[x.Key] || 0); p.store.timed[x.Key] = Math.min(start + x.Seconds, now + K.TimedBoostMaxSeconds); }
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
function snapshot(p, now) { return PRODUCTS.map((x) => { const [ok, why] = availability(x); return { key: x.Key, name: x.Name, desc: describe(x), kind: x.Kind, available: ok, reason: why, owned: owns(p, x.Key), timedLeft: timedLeft(p, x.Key, now) }; }); }

M.storeHook.income = income; M.storeHook.slots = slotBonus; M.storeHook.storage = storageBonus; M.storeHook.offline = offlineBonus;

module.exports = { describe, K, PRODUCTS, clock, defaults, product, productById, availability, income, power, speed, storageBonus, slotBonus, offlineBonus, autoCollect, isVip, syncPass, processReceipt, promptFinished, snapshot };

function deliverTiers(p) { const n = Math.min(p.store.pendingTiers || 0, 20 - p.treadmillTier); p.treadmillTier += n; p.store.pendingTiers -= n; }
module.exports.deliverTiers = deliverTiers;
module.exports.quantum = p => pass(p, 'quantum') ? 2 : 1;
module.exports.canPrompt = (p, x) => !!p && (x.Effect !== 'treadmillTier' || (!(p.store.pendingTiers || 0) && p.treadmillTier + x.Value <= 20));
