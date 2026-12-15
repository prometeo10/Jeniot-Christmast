// Progresso salvato nel browser (localStorage): capitolo sbloccato e record.
const KEY = 'jeniot-missione-vigilia-v1';

function read() {
  try { return JSON.parse(localStorage.getItem(KEY)) || {}; } catch { return {}; }
}
function write(data) {
  try { localStorage.setItem(KEY, JSON.stringify(data)); } catch { /* modalità privata */ }
}

export const Save = {
  get() {
    const d = read();
    return { unlocked: d.unlocked || 1, best: d.best || 0, finished: !!d.finished, muted: !!d.muted };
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
  reset() { write({}); },
};
