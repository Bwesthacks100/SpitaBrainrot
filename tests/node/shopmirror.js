'use strict';
// JS mirror of src/shared/ShopIdleMath.luau. Not the Luau code running: the constants are parsed from
// Config.ShopWorker so they cannot drift, and tests/studio/ShopModels.spec.luau runs the real module.
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..', '..');
const cfg = fs.readFileSync(path.join(root, 'src/shared/Config.luau'), 'utf8');
const block = cfg.match(/Config\.ShopWorker = \{([\s\S]*?)\n\}/);
if (!block) throw new Error('Config.luau is missing Config.ShopWorker');
const W = Object.fromEntries([...block[1].matchAll(/^\s*(\w+) = (-?[0-9.]+),/gm)].map((m) => [m[1], Number(m[2])]));
for (const k of ['BoxHalfWidth', 'BoxHalfDepth', 'PaceSeconds', 'SwayDegrees', 'AnimateDistance']) if (!(k in W)) throw new Error('Config.ShopWorker.' + k);

const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));
function pose(t, phase, reduced) {
  if (reduced) return { x: 0, z: 0, yaw: 0 };
  const a = (t * 2 * Math.PI) / W.PaceSeconds + phase;
  return {
    x: clamp(W.BoxHalfWidth * Math.sin(a), -W.BoxHalfWidth, W.BoxHalfWidth),
    z: clamp(W.BoxHalfDepth * Math.sin(2 * a), -W.BoxHalfDepth, W.BoxHalfDepth),
    yaw: clamp(-Math.cos(a) * W.SwayDegrees, -W.SwayDegrees, W.SwayDegrees),
  };
}
const inBox = (p) => Math.abs(p.x) <= W.BoxHalfWidth + 1e-6 && Math.abs(p.z) <= W.BoxHalfDepth + 1e-6;

module.exports = { W, pose, inBox };
