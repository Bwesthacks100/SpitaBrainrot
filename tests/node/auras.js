'use strict';
// ASK-62 rarity auras: the Config.RarityAura table, its budget, a JS mirror of the client's nearest-N pick and source
// contracts of src/client/RarityAuras.luau. tests/studio/RarityAuras.spec.luau proves the same on a live client.
const assert = require('assert');
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..', '..');
const read = (p) => fs.readFileSync(path.join(root, p), 'utf8');
const cfg = () => read('src/shared/Config.luau');
const block = (name) => {
  const src = cfg();
  const start = src.indexOf(`Config.${name} = {`);
  assert.ok(start > 0, 'Config.' + name);
  return src.slice(start, src.indexOf('\n}\n', start));
};
const code = (src) => src.replace(/--[^\n]*/g, ''); // Luau without comments

const ROW = /^\t(\w+) = \{ Enabled = (true|false), Color = Config\.RarityStyle\.(\w+)\.Color, Intensity = ([\d.]+), Brightness = ([\d.]+), Range = ([\d.]+), Rate = ([\d.]+), Size = ([\d.]+), Speed = ([\d.]+), Highlight = (true|false), Outline = ([\d.]+) \},/;
const rarities = () => [...block('Rarity').matchAll(/Name = "(\w+)"/g)].map((m) => m[1]);
function rows() {
  const out = [];
  for (const line of block('RarityAura').split('\n').slice(1)) {
    const m = line.match(ROW);
    assert.ok(m, 'one row per line in the expected shape: ' + line);
    out.push({ name: m[1], enabled: m[2] === 'true', style: m[3], intensity: +m[4], brightness: +m[5], range: +m[6], rate: +m[7], size: +m[8], speed: +m[9], highlight: m[10] === 'true', outline: +m[11] });
  }
  return out;
}
function styleColor(name) {
  const m = block('RarityStyle').match(new RegExp(`\\n\\t${name} = \\{[^\\n]*Color = Color3\\.fromRGB\\((\\d+), (\\d+), (\\d+)\\)`));
  assert.ok(m, 'RarityStyle.' + name);
  return [+m[1], +m[2], +m[3]];
}
function tuning() {
  const t = {};
  for (const m of block('RarityAuraTuning').matchAll(/\n\t(\w+) = ([\d.]+),/g)) t[m[1]] = +m[2];
  return t;
}

// Mirror of RarityAuras.update: enabled rarity, within AuraMaxDistance (+ AuraKeepMargin for one already shown), the
// local character's carried creature at distance 0, nearest first, at most AuraMaxCount; none below AuraLightGraphics.
function pick(creatures, enabled, t, graphics) {
  if (graphics < t.AuraLightGraphics) return new Set();
  const c = creatures
    .filter((x) => enabled[x.rarity])
    .map((x) => ({ x, d: x.mine ? 0 : x.dist }))
    .filter(({ x, d }) => d <= t.AuraMaxDistance + (x.shown ? t.AuraKeepMargin : 0))
    .sort((a, b) => a.d - b.d);
  return new Set(c.slice(0, t.AuraMaxCount).map(({ x }) => x.id));
}

module.exports = (test) => {
  console.log('Rarity auras (ASK-62)');

  test('rarity aura: one row per Config.Rarity tier, in tier order, each using its own RarityStyle colour', () => {
    const r = rows();
    assert.deepStrictEqual(r.map((x) => x.name), rarities());
    assert.strictEqual(r.length, 12);
    for (const x of r) assert.strictEqual(x.style, x.name, x.name + ' reuses Config.RarityStyle.' + x.name + '.Color');
    assert.deepStrictEqual(styleColor('Godly'), [255, 245, 120], 'Godly is light yellow');
    assert.deepStrictEqual(styleColor('Divine'), [255, 240, 220], 'Divine is soft white');
  });

  test('rarity aura: Godly and every tier above it are on, Common to Mythic are off', () => {
    const on = rows().filter((x) => x.enabled).map((x) => x.name);
    assert.deepStrictEqual(on, ['Godly', 'Secret', 'Divine', 'Cosmic', 'Eternal', 'Transcendent']);
    const names = rarities();
    for (const x of rows()) assert.strictEqual(x.enabled, names.indexOf(x.name) >= names.indexOf('Godly'), x.name);
  });

  test('rarity aura: intensity rises with every tier and the strength never drops', () => {
    const r = rows();
    for (let i = 0; i < r.length; i++) {
      const x = r[i];
      assert.ok(x.intensity > 0 && x.intensity <= 1, x.name + ' intensity in (0, 1]');
      assert.ok(x.outline >= 0 && x.outline < 1, x.name + ' outline transparency in [0, 1)');
      assert.ok(x.brightness > 0 && x.range > 0 && x.rate > 0 && x.size > 0 && x.speed > 0, x.name + ' positive values');
      if (i === 0) continue;
      const p = r[i - 1];
      assert.ok(x.intensity > p.intensity, `${x.name} intensity ${x.intensity} > ${p.name} ${p.intensity}`);
      assert.ok(x.brightness * x.intensity > p.brightness * p.intensity, x.name + ' glows brighter');
      assert.ok(x.rate * x.intensity > p.rate * p.intensity, x.name + ' emits more');
      for (const k of ['range', 'size', 'speed']) assert.ok(x[k] >= p[k], `${x.name} ${k}`);
      assert.ok(x.outline <= p.outline, x.name + ' outline at least as strong');
    }
    for (const x of r) if (x.enabled) assert.ok(x.highlight, x.name + ' (on) has the outline');
  });

  test('rarity aura budget: unique keys, Highlight limit, graphics 1 off, graphics 2 lighter, reduced motion', () => {
    const t = tuning();
    const keys = ['AuraMaxDistance', 'AuraKeepMargin', 'AuraMaxCount', 'AuraInterval', 'AuraLightGraphics', 'AuraParticleGraphics', 'AuraOutlineGraphics', 'AuraFullGraphics', 'AuraLowGraphicsRate', 'AuraReducedMotionRate', 'AuraReducedMotionSpeed', 'AuraFill', 'AuraMaxRange', 'AuraLifeMin', 'AuraLifeMax', 'AuraPeakAt', 'AuraPeakTransparency'];
    assert.deepStrictEqual(Object.keys(t), keys);
    const src = cfg();
    for (const k of keys) assert.strictEqual(src.match(new RegExp('^\\s*' + k + '\\s*=', 'gm')).length, 1, k + ' is unique in Config');
    assert.ok(t.AuraMaxCount >= 1 && t.AuraMaxCount <= 31, 'Roblox draws at most 31 Highlights');
    assert.ok(t.AuraMaxDistance > 0 && t.AuraKeepMargin >= 0 && t.AuraInterval > 0 && t.AuraInterval <= 1);
    assert.strictEqual(t.AuraLightGraphics, 2, 'graphics 1 has no aura');
    assert.ok(t.AuraParticleGraphics >= t.AuraLightGraphics && t.AuraOutlineGraphics >= t.AuraLightGraphics);
    assert.strictEqual(t.AuraFullGraphics, 3);
    assert.ok(t.AuraLowGraphicsRate > 0 && t.AuraLowGraphicsRate < 1, 'graphics 2 emits fewer particles');
    assert.ok(t.AuraReducedMotionRate >= 0 && t.AuraReducedMotionRate < 1 && t.AuraReducedMotionSpeed >= 0 && t.AuraReducedMotionSpeed < 1);
    assert.ok(t.AuraFill > 0 && t.AuraFill <= 1, 'the aura part stays inside the bounding box (label heights unchanged)');
    assert.ok(t.AuraMaxRange > 0 && t.AuraMaxRange <= 60, 'PointLight.Range limit');
    assert.ok(t.AuraLifeMin > 0 && t.AuraLifeMin <= t.AuraLifeMax && t.AuraPeakAt > 0 && t.AuraPeakAt < 1);
  });

  test('rarity aura pick (mirror): enabled only, distance limit, nearest AuraMaxCount, carried at 0, keep margin, graphics 1', () => {
    const t = tuning();
    const enabled = Object.fromEntries(rows().map((x) => [x.name, x.enabled]));
    const many = Array.from({ length: t.AuraMaxCount + 6 }, (_, i) => ({ id: 'g' + i, rarity: 'Godly', dist: 5 + i }));
    const extra = [
      { id: 'common', rarity: 'Common', dist: 1 },
      { id: 'celestialCommon', rarity: 'Common', dist: 1, mutation: 'Celestial' },
      { id: 'far', rarity: 'Divine', dist: t.AuraMaxDistance + 1 },
      { id: 'mine', rarity: 'Divine', dist: 1e6, mine: true },
    ];
    const got = pick([...many, ...extra], enabled, t, 3);
    assert.strictEqual(got.size, t.AuraMaxCount);
    assert.ok(got.has('mine'), 'the creature on your own head always counts');
    assert.ok(!got.has('common') && !got.has('celestialCommon'), 'off rarities never glow, whatever the mutation');
    assert.ok(!got.has('far'));
    for (let i = 0; i < t.AuraMaxCount - 1; i++) assert.ok(got.has('g' + i), 'nearest kept: g' + i);
    assert.ok(!got.has('g' + (t.AuraMaxCount - 1)), 'the 13th nearest gives way to the carried one');
    const edge = { id: 'edge', rarity: 'Godly', dist: t.AuraMaxDistance + t.AuraKeepMargin / 2 };
    assert.ok(!pick([edge], enabled, t, 3).has('edge'), 'not shown yet: outside the limit');
    assert.ok(pick([{ ...edge, shown: true }], enabled, t, 3).has('edge'), 'already shown: kept inside the margin');
    assert.strictEqual(pick(many, enabled, t, 1).size, 0, 'graphics 1: none');
    assert.strictEqual(pick(many, enabled, t, 2).size, t.AuraMaxCount, 'graphics 2: still the glow');
  });

  test('rarity aura source: keyed off Rarity, no creature colour/material writes, outline only, every number from Config', () => {
    const src = read('src/client/RarityAuras.luau');
    const c = code(src);
    assert.ok(src.startsWith('--!strict'));
    assert.ok(c.includes('GetAttribute("Rarity")') && c.includes('GetAttribute("CreatureId")'));
    assert.ok(!c.includes('Mutation'), 'the mutation never picks the aura');
    assert.ok(!/\.Material\b/.test(c), 'never writes a material');
    const colorWrites = [...c.matchAll(/([\w.]+)\.Color\s*=[^=]/g)].map((m) => m[1]);
    assert.deepStrictEqual(colorWrites.sort(), ['a.light', 'a.particles'], 'only the aura light and particles get a colour');
    assert.ok(c.includes('h.FillTransparency = 1'), 'the Highlight is an outline, never a fill over the creature');
    assert.ok(c.includes('Enum.HighlightDepthMode.Occluded'), 'no outline through walls');
    assert.ok(/a\.part\.Size = size \* T\.AuraFill/.test(c) && c.includes('GetBoundingBox()'), 'sized from the model bounding box');
    const numbers = [...c.matchAll(/(?<![\w.])(\d+(?:\.\d+)?)(?![\w.])/g)].map((m) => m[1]);
    assert.deepStrictEqual([...new Set(numbers)].sort(), ['0', '1', '2'], 'tuning numbers live in Config.RarityAuraTuning');
    assert.ok(!/Alley|Quantum|Store|DataService|Offers/.test(c), 'no alley, store or data code');
  });

  test('rarity aura source: the per-tick check allocates nothing and cleans up', () => {
    const c = code(read('src/client/RarityAuras.luau'));
    const update = c.slice(c.indexOf('function RarityAuras.update()'), c.indexOf('function RarityAuras.refresh()'));
    assert.ok(update.includes('table.clear(candidates)'), 'reuses the candidate list');
    assert.ok(!/Instance\.new|\{\s*\}|\.new\(|function\s*\(/.test(update.replace(/attach\(e\)|detach\(e\)/g, '')), 'no instances, tables or closures in the check');
    assert.ok(update.includes('table.sort(candidates, byDistance)'), 'one shared comparator');
    assert.ok(!update.includes('GetPivot') && update.includes('root.Position'), 'distance from the cached root part (GetPivot returns a new CFrame each call)');
    const hb = c.slice(c.indexOf('RunService.Heartbeat'), c.indexOf('return RarityAuras'));
    assert.ok(!/Instance\.new|\{\s*\}|\.new\(/.test(hb));
    assert.ok(/AncestryChanged[\s\S]*IsDescendantOf\(workspace\)[\s\S]*untrack\(e\)/.test(c), 'a removed creature is forgotten');
    assert.ok(/c:Disconnect\(\)/.test(c), 'its connections are released');
    assert.ok(/#pool < T\.AuraMaxCount/.test(c) && /table\.remove\(pool\)/.test(c), 'auras are pooled up to the cap');
    assert.ok(/GetAttributeChangedSignal\("CreatureId"\)[\s\S]*track\(model\)/.test(c), 'a model that gets its CreatureId after it is parented is picked up');
    assert.ok(/workspace\.DescendantRemoving[\s\S]*pending\[d :: any\] = nil/.test(c), 'the wait is dropped when the model leaves');
    assert.ok(/local function reroot[\s\S]*if root ~= e\.root then\s*e\.root = root\s*detach\(e\)/.test(c), 'a new root takes the old aura off (no weld to a removed part)');
    assert.ok(c.includes('task.defer(reroot, e)'), 'root removal handled after the removal');
    assert.ok(c.includes('SettingsApply.onChange(RarityAuras.refresh)'), 'graphics and reduced motion apply at once');
    assert.ok(c.includes('ClientState.reducedMotion') && c.includes('T.AuraReducedMotionSpeed'));
    const boot = read('src/client/Bootstrap.client.luau');
    assert.ok(boot.includes('local RarityAuras = require(script.Parent:WaitForChild("RarityAuras"))') && boot.includes('task.spawn(RarityAuras.start)'));
    assert.ok(fs.existsSync(path.join(root, 'tests/studio/RarityAuras.spec.luau')));
  });
};
