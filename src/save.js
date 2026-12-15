// Salvataggi nel browser (localStorage).
// - impostazioni e record globali: KEY
// - tre slot di partita: ognuno contiene lo stato del viaggio (vedi state.js)
const KEY = 'jeniot-missione-vigilia-v1';
const SLOT_KEY = i => `jeniot-missione-vigilia-slot${i}`;
export const SLOTS = 3;

function read(k = KEY) {
  try { return JSON.parse(localStorage.getItem(k)) || {}; } catch { return {}; }
}
function write(data, k = KEY) {
  try { localStorage.setItem(k, JSON.stringify(data)); } catch { /* modalità privata */ }
}

export const Save = {
  get() {
    const d = read();
    return { unlocked: d.unlocked || 1, best: d.best || 0, finished: !!d.finished, muted: !!d.muted, minimo: !!d.minimo, lastSlot: d.lastSlot ?? null };
  },
  unlock(chapter) {
    const d = read();
    d.unlocked = Math.max(d.unlocked || 1, chapter);
    write(d);
  },
  best(score) {
    const d = read();
    const isNew = score > (d.best || 0);
    if (isNew) { d.best = score; write(d); }
    return isNew;
  },
  finish() { const d = read(); d.finished = true; write(d); },
  setMuted(m) { const d = read(); d.muted = m; write(d); },
  reset() { write({}); for (let i = 0; i < SLOTS; i++) localStorage.removeItem(SLOT_KEY(i)); },

  // ---- slot di partita
  slot(i) { const s = read(SLOT_KEY(i)); return s.chapter ? s : null; },
  slots() { return Array.from({ length: SLOTS }, (_, i) => this.slot(i)); },
  store(i, state) {
    write({ ...state, savedAt: Date.now() }, SLOT_KEY(i));
    const d = read(); d.lastSlot = i; write(d);
  },
  clear(i) { try { localStorage.removeItem(SLOT_KEY(i)); } catch { /* */ } },
};
