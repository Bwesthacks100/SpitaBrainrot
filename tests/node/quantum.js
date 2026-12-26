'use strict';
const assert = require('assert');
const fs = require('fs');
const S = require('./storemirror');
module.exports = test => {
 test('Quantum catalog: disabled real-ID placeholders and requested setup prices', () => {
   for (const [key, price] of [['quantum',1499],['tier_1',149],['tier_3',359],['tier_4',449]]) {
     const p = S.product(key); assert.equal(p.TargetPrice,price); assert.equal(p.Enabled,false); assert.equal(p.Id,undefined);
   }
 });
 test('paid skips bypass stats, repeat, deduplicate, and retain delayed overflow', () => {
   const p = {treadmillTier:18,money:0,speedLevel:0,store:S.defaults()};
   const x = S.product('tier_4'); const old = {...x}; const verified = S.K.RulesVerified;
   try {
     x.Enabled = true; x.Id = -999; S.K.RulesVerified = 1;
     assert.equal(S.canPrompt(p,x),false);
     const r = id => S.processReceipt(p,{ProductId:-999,PurchaseId:id},{eligible:true,now:1});
     assert.equal(r('a').decision,'granted'); assert.equal(p.treadmillTier,20); assert.equal(p.store.pendingTiers,2);
     assert.equal(r('a').duplicate,true); assert.equal(p.store.pendingTiers,2);
     r('b'); assert.equal(p.store.pendingTiers,6); assert.equal(p.money,0); assert.equal(p.speedLevel,0);
     p.treadmillTier=1; S.deliverTiers(p); assert.equal(p.treadmillTier,7); assert.equal(p.store.pendingTiers,0);
   } finally { Object.keys(x).forEach(k=>delete x[k]); Object.assign(x,old); S.K.RulesVerified=verified; }
 });
 test('Quantum static asset contains only audited inert geometry', () => {
   const s=fs.readFileSync('assets/training/Quantum.rbxmx','utf8');
   assert.deepEqual([...s.matchAll(/class="(.*?)"/g)].map(m=>m[1]),['Model','MeshPart']);
   assert(s.includes('85641064724594')); assert(!s.includes('Script')); assert(s.includes('name="CanCollide">false'));
 });
 test('both shops share actual-price offers, reset disclosure and rotating preview', () => {
   const s=fs.readFileSync('src/client/QuantumOffers.luau','utf8');
   assert(s.includes('GetProductInfoAsync')); assert(s.includes('RenderStepped')); assert(s.includes('Confirm'));
   for(const file of ['ShopClient','StoreClient']) assert(fs.readFileSync(`src/client/${file}.luau`,'utf8').includes('Offers.render'));
   for(const k of ['tier_1','tier_3','tier_4']) assert(S.product(k).Desc.includes('RESET on rebirth'));
 });
};
