'use strict';
// JS mirror of src/shared/UiLayout.luau, TutorialLogic.luau and SettingsLogic.luau.
// Constants are parsed from Config.luau; the Luau modules themselves run in tests/studio/Interface.spec.luau.
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..', '..');
const cfgSrc = fs.readFileSync(path.join(root, 'src/shared/Config.luau'), 'utf8');
const block = (header) => { const i = cfgSrc.indexOf(header); if (i < 0) throw new Error('Config.luau is missing ' + header); return cfgSrc.slice(i, cfgSrc.indexOf('\n}\n', i)); };
const keys = (header) => Object.fromEntries([...block(header).matchAll(/^\t(\w+) = (-?[0-9.]+),/gm)].map((m) => [m[1], Number(m[2])]));
const U = keys('Config.Ui = {');
const T = keys('Config.Tutorial = {');
const S = keys('Config.Settings = {');

// ---- UiLayout ----
const classify = (w, h, touch, consoleMode) => (consoleMode ? 'console' : touch ? (Math.min(w, h) < U.PhoneShortSide ? 'phone' : 'tablet') : 'desktop');
function scaleFor(w, h, cls) {
  let s = Math.min(w / U.DesignWidth, h / U.DesignHeight);
  if (cls === 'phone') s *= U.PhoneBoost;
  return Math.min(U.ScaleMax, Math.max(U.ScaleMin, s));
}
const marginFor = (cls) => (cls === 'console' ? U.MarginConsole : cls === 'phone' || cls === 'tablet' ? U.MarginTouch : U.MarginDesktop);
const buttonFor = (scale) => Math.max(U.RailButton, Math.ceil(U.TouchMinPixels / scale));
function rail(count, avail, size) {
  const gap = U.RailGap;
  const perColumn = Math.max(1, Math.floor((avail + gap) / (size + gap)));
  const columns = count <= 0 ? 0 : Math.ceil(count / perColumn);
  const rows = Math.min(count, perColumn);
  return { size, perColumn, columns, width: columns > 0 ? columns * size + (columns - 1) * gap : 0, height: rows > 0 ? rows * size + (rows - 1) * gap : 0 };
}
const headerHeight = (scale) => Math.max(U.HeaderMinHeight, buttonFor(scale) + 12);
function panel(dw, dh, margin) {
  const w = Math.min(U.PanelMaxWidth, dw - 2 * margin), h = Math.min(U.PanelMaxHeight, dh - 2 * margin);
  return { x: (dw - w) / 2, y: (dh - h) / 2, w, h };
}
const overlaps = (a, b) => a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
const inside = (a, w, h) => a.x >= 0 && a.y >= 0 && a.x + a.w <= w + 1e-6 && a.y + a.h <= h + 1e-6;
function rects(w, h, touch, consoleMode, leftCount, rightCount) {
  const cls = classify(w, h, touch, consoleMode);
  const scale = scaleFor(w, h, cls);
  const dw = w / scale, dh = h / scale, m = marginFor(cls), size = buttonFor(scale);
  const statsTop = cls === 'phone' || cls === 'tablet';
  const stats = statsTop ? { x: m, y: m, w: Math.min(U.StatsWidth * 2, dw - 2 * m), h: U.StatsCompactHeight } : { x: m, y: dh - m - U.StatsHeight, w: U.StatsWidth, h: U.StatsHeight };
  const reserved = { bottom: { x: (dw - U.CenterReserve) / 2, y: dh - U.BottomReserve - m, w: U.CenterReserve, h: U.BottomReserve + m } };
  let leftTop = m, rightTop = m;
  if (statsTop) { leftTop = m + U.StatsCompactHeight + U.RailGap; rightTop = leftTop; }
  if (cls === 'desktop') {
    leftTop = m + U.ChatReserveTop; rightTop = m + U.LeaderboardReserve;
    reserved.chat = { x: 0, y: 0, w: 0.4 * dw, h: leftTop - U.RailGap };
    reserved.players = { x: dw - 0.2 * dw, y: 0, w: 0.2 * dw, h: rightTop - U.RailGap };
  }
  const bottomEdge = dh - m - U.BottomReserve;
  const leftRail = rail(leftCount, bottomEdge - leftTop, size), rightRail = rail(rightCount, bottomEdge - rightTop, size);
  const left = { x: m, y: leftTop, w: leftRail.width, h: leftRail.height };
  const right = { x: dw - m - rightRail.width, y: rightTop, w: rightRail.width, h: rightRail.height };
  const gap = U.RailGap;
  let lo = m + leftRail.width + gap, hi = dw - m - rightRail.width - gap;
  if (cls === 'desktop') { lo = Math.max(lo, reserved.chat.x + reserved.chat.w + gap); hi = Math.min(hi, reserved.players.x - gap); }
  const bw = Math.max(0, Math.min(U.BannerMaxWidth, hi - lo));
  const bx = Math.min(Math.max((dw - bw) / 2, lo), Math.max(lo, hi - bw));
  const banner = { x: bx, y: statsTop ? m + U.StatsCompactHeight + gap : m, w: bw, h: U.BannerHeight };
  return { class: cls, scale, designW: dw, designH: dh, margin: m, button: size, statsTop, stats, banner, left, right, leftRail, rightRail, reserved };
}

// ---- TutorialLogic ----
const STEPS = ['pad', 'charge', 'run', 'place', 'collect', 'treadmill', 'trainer', 'speedshop', 'spitshop'];
const tutorialDefault = () => ({ stage: 1, done: false, skipped: false });
function tutorialClean(raw) {
  const s = tutorialDefault();
  if (raw === null || typeof raw !== 'object') return s;
  if (typeof raw.stage === 'number' && raw.stage === raw.stage && raw.stage >= 1 && raw.stage <= STEPS.length + 1) s.stage = Math.floor(raw.stage);
  s.skipped = raw.skipped === true;
  s.done = raw.done === true || s.stage > STEPS.length;
  return s;
}
function stageFor(f) {
  const met = [f.onPad || f.shot, f.shot, f.won, f.placed, f.collected, f.treadmill, f.trainer, f.speedShop, f.spitShop];
  const i = met.findIndex((ok) => !ok);
  return i < 0 ? STEPS.length + 1 : i + 1;
}
function advance(s, stage) {
  if (s.done) return { ok: false, reason: 'done' };
  if (typeof stage !== 'number' || stage !== Math.floor(stage)) return { ok: false, reason: 'bad_stage' };
  if (stage !== s.stage + 1) return { ok: false, reason: 'out_of_order' };
  s.stage = stage;
  if (stage > STEPS.length) s.done = true;
  return { ok: true };
}
function nextRequest(s, f, pending, sentAt, now, retry) {
  if (s.done || stageFor(f) <= s.stage) return null;
  const nextStage = s.stage + 1;
  if (pending === nextStage && now - sentAt < retry) return null;
  return nextStage;
}
const skip = (s) => { s.done = true; s.skipped = true; };
const restart = (s) => { s.stage = 1; s.done = false; s.skipped = false; };
const veteran = () => ({ stage: STEPS.length + 1, done: true, skipped: false });

// ---- SettingsLogic ----
const KEYS = {
  reducedCameraMotion: { kind: 'bool', default: false }, shake: { kind: 'bool', default: true },
  music: { kind: 'volume', default: S.MusicDefault }, effects: { kind: 'volume', default: S.EffectsDefault }, graphics: { kind: 'level', default: S.GraphicsDefault },
};
function validate(key, value) {
  const spec = typeof key === 'string' && Object.prototype.hasOwnProperty.call(KEYS, key) ? KEYS[key] : null;
  if (!spec) return null;
  if (spec.kind === 'bool') return typeof value === 'boolean' ? value : null;
  if (typeof value !== 'number' || !Number.isFinite(value)) return null;
  if (spec.kind === 'volume') return Math.floor(Math.min(1, Math.max(0, value)) * 100 + 0.5) / 100;
  return Math.min(S.GraphicsMax, Math.max(S.GraphicsMin, Math.floor(value + 0.5)));
}
const settingsDefaults = () => Object.fromEntries(Object.entries(KEYS).map(([k, v]) => [k, v.default]));
function settingsClean(raw) {
  const out = raw !== null && typeof raw === 'object' ? raw : {};
  for (const [k, spec] of Object.entries(KEYS)) { const v = validate(k, out[k]); out[k] = v === null ? spec.default : v; }
  return out;
}
function settingsApply(settings, key, value) { const v = validate(key, value); if (v === null) return false; settings[key] = v; return true; }

module.exports = { headerHeight, U, T, S, classify, scaleFor, marginFor, buttonFor, rail, panel, overlaps, inside, rects, STEPS, tutorialDefault, tutorialClean, stageFor, nextRequest, advance, skip, restart, veteran, KEYS, validate, settingsDefaults, settingsClean, settingsApply };
