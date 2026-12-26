'use strict';
// ASK-58 material upgrade: the variant files, the texture budget, the rules that keep the spit alley untouched and the wiring.
// Source checks only; tests/studio/AlleyMaterials.spec.luau proves the same in a live place.
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const root = path.resolve(__dirname, '..', '..');
const read = (p) => fs.readFileSync(path.join(root, p), 'utf8');
const sha = (s) => crypto.createHash('sha256').update(s).digest('hex').slice(0, 12);
const DIR = 'assets/material-variants';

// Roblox enum values (Enum.Material) and the source asset's data (asset 8222649062, read in an isolated Studio).
const EXPECTED = {
  SB_Bricks: { base: 848, name: 'Brick', studs: '10', color: '7464037545', normal: '7464036458', rough: '7464121081' },
  SB_Grass: { base: 1280, name: 'Grass', studs: '15', color: '7464124577', normal: '7464122687', rough: '7464121081' },
};
// Names that would override a built-in material for the whole place (Enum.Material).
const BUILTIN = ['Plastic', 'Wood', 'Slate', 'Concrete', 'CorrodedMetal', 'DiamondPlate', 'Foil', 'Grass', 'Ice', 'Marble', 'Granite', 'Brick', 'Pebble', 'Sand', 'Fabric', 'SmoothPlastic', 'Metal', 'WoodPlanks', 'Cobblestone', 'Air', 'Water', 'Rock', 'Glacier', 'Snow', 'Sandstone', 'Mud', 'Basalt', 'Ground', 'CrackedLava', 'Asphalt', 'LeafyGrass', 'Salt', 'Limestone', 'Pavement', 'ForceField', 'Neon', 'Glass'];

const configBlock = () => {
  const cfg = read('src/shared/Config.luau');
  const start = cfg.indexOf('Config.MaterialUpgrade = {');
  assert.ok(start > 0, 'Config.MaterialUpgrade');
  return cfg.slice(start, cfg.indexOf('\n}\n', start));
};
const functionText = (src, from, to) => src.slice(src.indexOf(from), src.indexOf(to));

module.exports = (test) => {
  console.log('Material upgrade (ASK-58)');

  test('material variants: Studs plus exactly the two SB_ variants, each a single MaterialVariant with no scripts', () => {
    const files = fs.readdirSync(path.join(root, DIR)).sort();
    assert.deepStrictEqual(files, ['SB_Bricks.rbxmx', 'SB_Grass.rbxmx', 'Studs.rbxmx']);
    for (const f of files) {
      const x = read(DIR + '/' + f);
      const classes = [...x.matchAll(/<Item class="([A-Za-z]+)"/g)].map((m) => m[1]);
      assert.deepStrictEqual(classes, ['MaterialVariant'], f + ' holds only the MaterialVariant (no Script, Folder, Model or other instance)');
      assert.ok(!/Script|ProtectedString|<BinaryString|<SharedString/.test(x.replace(/<!--[\s\S]*?-->/, '')), f + ' carries no code or blobs');
    }
  });

  test('material variants: each SB_ file copies the source asset data under an SB_ name for its own base material', () => {
    for (const [name, e] of Object.entries(EXPECTED)) {
      const x = read(`${DIR}/${name}.rbxmx`);
      const note = x.slice(0, x.indexOf('-->'));
      assert.ok(/8222649062/.test(note) && /nootnootMM/.test(note) && /public domain/.test(note) && /SB_ prefix/.test(note), name + ' records source, creator, licence flag and the rename');
      assert.ok(x.includes(`<string name="Name">${name}</string>`), name);
      assert.ok(x.includes(`<token name="BaseMaterial">${e.base}</token>`), name + ' base ' + e.name);
      assert.ok(x.includes(`<float name="StudsPerTile">${e.studs}</float>`), name + ' StudsPerTile');
      assert.ok(x.includes(`<Content name="ColorMap"><url>rbxassetid://${e.color}</url></Content>`), name + ' colour map');
      assert.ok(x.includes(`<Content name="NormalMap"><url>rbxassetid://${e.normal}</url></Content>`), name + ' normal map');
      assert.ok(x.includes(`<Content name="RoughnessMap"><url>rbxassetid://${e.rough}</url></Content>`), name + ' roughness map');
      assert.ok(x.includes('<Content name="MetalnessMap"><null></null></Content>'), name + ' leaves the (non-metal) metalness map out');
      assert.ok(x.includes('<token name="MaterialPattern">0</token>'), name + ' Regular pattern, as in the source');
    }
  });

  test('material variants: no variant is named like a built-in material (that would override it for the alley too)', () => {
    for (const f of fs.readdirSync(path.join(root, DIR))) {
      const name = read(DIR + '/' + f).match(/<string name="Name">([^<]+)<\/string>/)[1];
      assert.ok(!BUILTIN.includes(name), name + ' is a built-in material name');
      assert.ok(name === 'Studs' || name.startsWith('SB_'), name);
    }
    const cfg = configBlock();
    const mapped = [...cfg.matchAll(/\n\t\t(\w+) = "(SB_\w+)",/g)].map((m) => [m[1], m[2]]);
    assert.deepStrictEqual(mapped, [['Grass', 'SB_Grass'], ['Brick', 'SB_Bricks']]);
    for (const [material, variant] of mapped) assert.strictEqual(EXPECTED[variant].name, material, variant + ' is for ' + material);
  });

  test('material variants: texture budget stays small (2 materials, 5 distinct textures, no metalness)', () => {
    const ids = new Set();
    for (const name of Object.keys(EXPECTED)) {
      for (const m of read(`${DIR}/${name}.rbxmx`).matchAll(/<url>rbxassetid:\/\/(\d+)<\/url>/g)) ids.add(m[1]);
    }
    // Brick and Grass share one roughness map: 2 x 3 - 1 distinct textures. The set is requested only by a client on graphics 2+.
    assert.strictEqual(ids.size, 5);
    for (const name of Object.keys(EXPECTED)) {
      const studs = Number(read(`${DIR}/${name}.rbxmx`).match(/<float name="StudsPerTile">([\d.]+)<\/float>/)[1]);
      assert.ok(studs >= 10, name + ' tiles every >= 10 studs, so large surfaces reuse one tile');
    }
  });

  test('material upgrade: the project and the place build carry the variants and the alley spec', () => {
    const project = JSON.parse(read('default.project.json'));
    const ms = project.tree.MaterialService;
    for (const name of Object.keys(EXPECTED)) assert.strictEqual(ms[name].$path, `${DIR}/${name}.rbxmx`);
    assert.strictEqual(ms.Studs.$path, `${DIR}/Studs.rbxmx`);
    assert.strictEqual(Object.keys(ms).filter((k) => !k.startsWith('$')).length, 3);
    const build = read('tools/build_place.py');
    assert.ok(/os\.listdir\(root\+'\/assets\/material-variants'\)/.test(build), 'every variant file goes into MaterialService');
    assert.ok(/script\('AlleyMaterialsSpec','ModuleScript',open\(root\+'\/tests\/studio\/AlleyMaterials\.spec\.luau'\)\.read\(\)\)/.test(build), 'the alley spec is embedded');
  });

  test('material upgrade: Config freezes the alley, keeps variants off every alley root and is switchable', () => {
    const cfg = configBlock();
    assert.ok(/\n\tEnabled = 1,/.test(cfg) && /\n\tMinGraphics = 2,/.test(cfg));
    assert.ok(/Roots = \{ "WorldBoundary", "Bases", "Shops", "Lobby" \},/.test(cfg), 'only these workspace folders are upgraded');
    assert.ok(/Frozen = \{ "Alley", "SafeLine", "Lobby\.LaunchPad" \},/.test(cfg), 'alley, safe line and launch pad are frozen');
    assert.ok(!/Roots = .*(Alley|SafeLine)/.test(cfg), 'no alley root is upgraded');
    assert.ok(/Tag = "SBMaterialVariant",/.test(cfg) && /Attribute = "SBMaterialVariant",/.test(cfg));
    assert.ok(/GraphicsMin = 1,/.test(read('src/shared/Config.luau')), 'graphics 1 exists and is below MinGraphics');
  });

  test('material upgrade: the rules and the server pass write only MaterialVariant, a tag and an attribute', () => {
    const rules = read('src/shared/MaterialUpgrade.luau');
    assert.ok(/function MaterialUpgrade\.isFrozen/.test(rules) && /part:IsDescendantOf\(frozen\)/.test(rules));
    assert.ok(/if part\.MaterialVariant ~= "" or MaterialUpgrade\.isFrozen\(part\) then\n\t\treturn nil/.test(rules), 'a frozen or already-varianted part gets nothing');
    assert.ok(/Config\.MaterialUpgrade\.Variants\[part\.Material\.Name\]/.test(rules), 'chosen by the part\'s own base material');
    const wb = read('src/server/WorldBuilder.luau');
    const fn = functionText(wb, 'function WorldBuilder.applyMaterialUpgrade', '-- ----');
    assert.ok(/MaterialUpgrade\.variantFor\(d\)/.test(fn) && /d\.MaterialVariant = variant/.test(fn) && /SetAttribute\(U\.Attribute, variant\)/.test(fn) && /AddTag\(d, U\.Tag\)/.test(fn));
    assert.ok(!/\.Material\s*=[^=]|\.Size\s*=|CFrame\s*=|\.Position\s*=|CanCollide\s*=|CanQuery\s*=|CanTouch\s*=|Anchored\s*=|Color\s*=/.test(fn), 'nothing but MaterialVariant is written');
    assert.ok(/U\.Enabled ~= 1 then\n\t\treturn 0/.test(fn), 'Enabled = 0 turns it off');
    assert.ok(/WorldBuilder\.buildBoundary\(\)\n\tWorldBuilder\.applyMaterialUpgrade\(\)\nend/.test(wb), 'runs once, after the whole world is built');
  });

  test('material upgrade: a client on graphics 1 clears the names locally and gets them back', () => {
    const q = read('src/client/MaterialQuality.luau');
    assert.ok(/ClientState\.graphics >= U\.MinGraphics and type\(name\) == "string" then name else ""/.test(q));
    assert.ok(/GetInstanceAddedSignal\(U\.Tag\)/.test(q) && /SettingsApply\.onChange\(MaterialQuality\.refresh\)/.test(q));
    assert.ok(!/SetAttribute|AddTag|\.Material\s*=[^=]/.test(q), 'the client never changes the tag, attribute or material');
    const b = read('src/client/Bootstrap.client.luau');
    assert.ok(/local MaterialQuality = require\(script\.Parent:WaitForChild\("MaterialQuality"\)\)/.test(b) && /task\.spawn\(MaterialQuality\.start\)/.test(b));
  });

  test('alley guard: the code that builds the alley is exactly what main had (hashes of main at ASK-58)', () => {
    const wb = read('src/server/WorldBuilder.luau');
    assert.strictEqual(sha(functionText(wb, 'function WorldBuilder.buildZones(', 'function WorldBuilder.buildSky(')), '68ba72411f38', 'WorldBuilder.buildZones');
    assert.strictEqual(sha(functionText(wb, '\t-- Lobby floor: pad sits', '\tWorldBuilder.buildZones(alley)')), '5f050f083b9f', 'lobby, launch pad, safe line, alley floor and markers');
    assert.strictEqual(sha(read('src/server/ZoneAssetParts.luau')), 'ce12dff47342', 'ZoneAssetParts (every alley dressing part)');
  });

  test('alley guard: the Studio spec has recorded baselines and checks digest, variants, leaks, tags and the physical world', () => {
    const s = read('tests/studio/AlleyMaterials.spec.luau');
    assert.ok(/Alley = \{ lines = 6632, h1 = 745529404, h2 = 1842546050 \}/.test(s), 'alley baseline from main');
    assert.ok(/World = \{ lines = 2708, h1 = 585403012, h2 = 1747462248 \}/.test(s), 'physical world baseline from main');
    for (const needle of ['the alley changed', 'uses MaterialVariant', 'is named like a built-in material', 'is not an SB_ variant', 'is in the alley', 'the physical world changed', 'is configured but no part wears it'])
      assert.ok(s.includes(needle), needle);
    for (const field of ['d.MaterialVariant', 'd.Material.Name', 'd.Color:ToHex()', 'd.Size.X', 'd.CFrame:GetComponents()', 'd.CanCollide', 'd.CanQuery', 'd.CanTouch', 'd.Anchored']) assert.ok(s.includes(field), field);
    for (const light of ['"Ambient"', '"Brightness"', '"FogEnd"', '"ClockTime"', '"ExposureCompensation"']) assert.ok(s.includes(light), light);
  });

  test('alley guard: nothing outside WorldBuilder and MaterialQuality writes MaterialVariant, and no source file uses MaterialService itself', () => {
    const offenders = [];
    for (const dir of ['src/server', 'src/client', 'src/shared']) {
      for (const f of fs.readdirSync(path.join(root, dir))) {
        const t = read(dir + '/' + f);
        if (/MaterialVariant\s*=[^=]/.test(t) && !['WorldBuilder.luau', 'MaterialQuality.luau'].includes(f)) offenders.push(f);
        if (/GetService\("MaterialService"\)|MaterialService\.(Use2022Materials|FindFirstChild)/.test(t)) offenders.push(f + ' uses MaterialService (global material settings)');
      }
    }
    assert.deepStrictEqual(offenders, [], 'MaterialVariant or MaterialService written outside the audited places');
  });
};
