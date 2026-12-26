'use strict';
// JS mirror of the lease/commit logic in src/server/DataService.luau (load/save/renew).
// Backend mimics UpdateAsync; `cancelReturns` covers both possible results of a cancelled callback.
const LOCK = 120;
function makeBackend(cancelReturns) {
  const store = {};
  return {
    store,
    update(key, fn) {
      const old = store[key] === undefined ? null : JSON.parse(JSON.stringify(store[key]));
      const next = fn(old);
      if (next === null || next === undefined) return [true, cancelReturns === 'old' ? old : null];
      store[key] = JSON.parse(JSON.stringify(next));
      return [true, store[key]];
    },
  };
}
let counter = 0;
class Server {
  constructor(jobId, backend, clock) { this.jobId = jobId; this.b = backend; this.clock = clock; this.entries = {}; }
  stampOf() { return `${this.jobId}:${++counter}`; }
  load(key) {
    let stamp = null, profile = null;
    const session = this.stampOf();
    const [ok, res] = this.b.update(key, (old) => {
      stamp = profile = null;
      if (old && old.lock && old.lock.jobId !== this.jobId && this.clock.now - old.lock.at < LOCK) return null;
      profile = old ? old.profile : { bestDistance: 0 };
      stamp = this.stampOf();
      return { profile, lock: { jobId: this.jobId, session, at: this.clock.now }, stamp };
    });
    if (ok && res && stamp && res.stamp === stamp) {
      return (this.entries[key] = { profile, session, locked: true, loadFailed: false, dirty: false, lost: false });
    }
    return (this.entries[key] = { profile: { bestDistance: 0 }, locked: false, loadFailed: true, dirty: false, lost: false });
  }
  save(key, release) {
    const e = this.entries[key];
    if (!e || e.loadFailed || !e.locked || e.lost) return false;
    let stamp = null, owned = true;
    const [ok, res] = this.b.update(key, (old) => {
      stamp = null;
      owned = !!(old && old.lock && old.lock.jobId === this.jobId && old.lock.session === e.session);
      if (!owned) return null;
      stamp = this.stampOf();
      return { profile: e.profile, lock: release ? null : { jobId: this.jobId, session: e.session, at: this.clock.now }, stamp };
    });
    if (ok && res && stamp && res.stamp === stamp) { e.dirty = false; if (release) e.locked = false; return true; }
    if (ok && !owned) e.lost = true;
    return false;
  }
  renewAll() { for (const k of Object.keys(this.entries)) { const e = this.entries[k]; if (e.locked && !e.loadFailed && !e.lost) this.save(k); } }
}
// ASK-60: the Studio session store and the backend choice of DataService.realBackend.
const accessDenied = (err) => { const m = String(err).toLowerCase(); return m.includes('publish') || m.includes('api access') || m.includes('access to api'); };
// env: { studio, getStoreError?, updateError? } -> 'datastore' | 'studio_memory' | 'failing'
function pickBackend(env) {
  if (env.getStoreError) return env.studio ? 'studio_memory' : 'failing';
  if (env.updateError && accessDenied(env.updateError)) return env.studio ? 'studio_memory' : 'failing';
  return env.updateError ? 'failing' : 'datastore';
}
function memoryBackend() { return makeBackend('old'); } // same UpdateAsync semantics, nothing outside this server
function modeOf(e) { if (!e) return 'loading'; if (e.loadFailed || e.lost) return 'readonly'; return e.memory ? 'studio_memory' : 'saved'; }
module.exports = { makeBackend, Server, LOCK, accessDenied, pickBackend, memoryBackend, modeOf };
