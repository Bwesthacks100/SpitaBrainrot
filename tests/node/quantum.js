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
 test('Quantum look recolours the existing treadmill and loads no external asset', () => {
   const s=fs.readFileSync('src/shared/QuantumVisual.luau','utf8');
   assert(s.includes('Treadmill1')); assert(s.includes('function QuantumVisual.restore')); assert(s.includes('belt.Size.X'));
   assert(!/InsertService|LoadAsset|rbxassetid/.test(s));
   assert(!fs.existsSync('assets/training/Quantum.rbxmx'));
 });
 test('both shops share actual-price offers, reset disclosure and rotating preview', () => {
   const s=fs.readFileSync('src/client/QuantumOffers.luau','utf8');
   assert(s.includes('GetProductInfoAsync') && s.includes('function Offers.fetchPrice')); assert(s.includes('RenderStepped')); assert(s.includes('Confirm'));
   for(const file of ['ShopClient','StoreClient']) assert(fs.readFileSync(`src/client/${file}.luau`,'utf8').includes('Offers.render'));
   for(const k of ['tier_1','tier_3','tier_4']) assert(S.product(k).Desc.includes('RESET on rebirth'));
 });
 test('preview camera fits the bounding sphere of the turning model', () => {
   const s=fs.readFileSync('src/client/QuantumOffers.luau','utf8');
   assert(s.includes('camera.FieldOfView = PREVIEW_FOV') && s.includes('size.Magnitude / 2 / math.sin(math.rad(PREVIEW_FOV / 2))'));
   assert(fs.existsSync('tests/studio/QuantumShops.spec.luau'));
 });
 test('Quantum text follows the offer Value: no hard-coded multiplier in the Desc, the snapshot or the nameplate', () => {
   const q = S.product('quantum');
   assert(q.Desc.includes('{value}') && !/\b2x\b/.test(q.Desc));
   assert(S.describe(q).includes(`${q.Value}x treadmill`));
   const old = q.Value; try { q.Value = 3; assert(S.describe(q).includes('3x treadmill') && !S.describe(q).includes('2x')); } finally { q.Value = old; }
   const logic = fs.readFileSync('src/server/StoreLogic.luau', 'utf8'); assert(logic.includes('desc = StoreLogic.describe(p)'));
   const wb = fs.readFileSync('src/server/WorldBuilder.luau', 'utf8'); assert(!/PERMANENT · 2x/.test(wb) && wb.includes('LEVEL GAIN"):format(gain)'));
 });
};
