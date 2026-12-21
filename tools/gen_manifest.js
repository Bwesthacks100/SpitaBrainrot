'use strict';
// Writes assets/manifest.json from the roster mirror: one entry per creature with its recipe signature.
// Every model is built from parts by CreatureModel.luau (no external asset ids), so the manifest is
// the list of finished models. `npm test` fails when the file drifts from Config/WorldData.
const fs = require('fs');
const path = require('path');
const M = require('../tests/node/mirror');
const out = {
  generator: 'tools/gen_manifest.js',
  source: 'src/shared/WorldData.luau (recipes) + src/shared/CreatureModel.luau (builder)',
  externalAssets: [],
  creatures: M.roster.map((e) => ({ id: e.id, name: e.name, rarity: e.rarity, tier: e.tier, income: e.income, sale: e.sale, signature: e.signature, idle: e.idle, carry: e.carry, sound: e.sound, icon: e.icon })),
  exclusive: M.exclusive.map((e) => ({ id: e.id, name: e.name, rarity: e.rarity, tier: e.tier, income: e.income, sale: e.sale, signature: e.signature, idle: e.idle, carry: e.carry, sound: e.sound, icon: e.icon })),
};
const file = path.join(__dirname, '..', 'assets', 'manifest.json');
fs.writeFileSync(file, JSON.stringify(out, null, 1) + '\n');
console.log(file, out.creatures.length);
