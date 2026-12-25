'use strict';
// Writes assets/manifest.json from the roster mirror: one entry per creature with its recipe signature.
// Every model is built from parts by CreatureModel.luau (no external asset ids), so the manifest is
// the list of finished models. `npm test` fails when the file drifts from Config/WorldData.
const fs = require('fs');
const path = require('path');
const M = require('../tests/node/mirror');
// World-event scene models (ASK-55): Creator Store assets cleaned by tools/rbxm_to_rbxmx.py into assets/world-events and
// embedded in the place as ReplicatedStorage.Assets.WorldEvents. Nothing is loaded by id at runtime, so externalAssets stays empty.
const WORLD_EVENT_MODELS = [
  { id: '4709665913', name: 'alien', creator: 'vegetanija2', event: 'alien', role: 'alien' },
  { id: '93095867317942', name: 'Alien Ship', creator: 'Tristanwitchboy', event: 'alien', role: 'ship' },
];
const worldEventModels = WORLD_EVENT_MODELS.map((e) => {
  const file = 'assets/world-events/' + e.id + '.rbxmx';
  const x = fs.readFileSync(path.join(__dirname, '..', file), 'utf8');
  const parts = (x.match(/<Item class="(Part|MeshPart|UnionOperation|WedgePart|CornerWedgePart)"/g) || []).length;
  return { ...e, file, folder: 'ReplicatedStorage.Assets.WorldEvents', parts, scripts: 0 };
});
const out = {
  generator: 'tools/gen_manifest.js',
  source: 'src/shared/WorldData.luau (recipes) + src/shared/CreatureModel.luau (builder)',
  externalAssets: [],
  creatures: M.roster.map((e) => ({ id: e.id, name: e.name, rarity: e.rarity, tier: e.tier, income: e.income, sale: e.sale, signature: e.signature, idle: e.idle, carry: e.carry, sound: e.sound, icon: e.icon })),
  worldEventModels,
  exclusive: M.exclusive.map((e) => ({ id: e.id, name: e.name, rarity: e.rarity, tier: e.tier, income: e.income, sale: e.sale, signature: e.signature, idle: e.idle, carry: e.carry, sound: e.sound, icon: e.icon })),
};
const file = path.join(__dirname, '..', 'assets', 'manifest.json');
fs.writeFileSync(file, JSON.stringify(out, null, 1) + '\n');
console.log(file, out.creatures.length);
