// Lo stato del viaggio in corso: chi è nella Compagnia, esperienza, diario, punto della tappa.
// Vive in memoria mentre giochi e si scrive in uno dei tre slot di salvataggio.
import { Save } from './save.js';
import { HEROES, stats } from './party.js';

const fresh = (slot, look = 'm') => ({
  slot,
  look, // l'Apprendista: 'm' lui, 'f' lei
  chapter: 1,
  score: 0,
  party: ['tu'],
  active: 'tu', // la tecnica in uso: 'tu' o il maestro che l'ha insegnata
  xp: 0,
  journal: [],
  here: null, // stato della tappa in corso: { chapter, pos, talked, inv, cut, hasGift }
});

export const Run = {
  s: fresh(0),

  newGame(slot, look) { this.s = fresh(slot, look); this.save(); },
  load(slot) {
    const d = Save.slot(slot);
    if (!d) return false;
    this.s = { ...fresh(slot), ...d, slot };
    return true;
  },
  save() { Save.store(this.s.slot, this.s); },

  get party() { return this.s.party; },
  get active() { return this.s.active; },
  hero(id = this.s.active) { return HEROES[id]; },
  stats() { return stats(this.s.xp); },
  levelFor(xp) { return stats(xp).lv; },

  setActive(id) { if (this.s.party.includes(id)) this.s.active = id; },
  cycle() {
    const p = this.s.party;
    this.s.active = p[(p.indexOf(this.s.active) + 1) % p.length];
    return this.s.active;
  },
  recruit(id) {
    if (this.s.party.includes(id)) return false;
    this.s.party.push(id);
    return true;
  },

  // ritorna il nuovo livello se è salito, altrimenti 0
  addXp(n) {
    const before = this.stats().lv;
    this.s.xp += n;
    const after = this.stats().lv;
    return after > before ? after : 0;
  },

  note(text, chapter = this.s.chapter) {
    if (this.s.journal.some(j => j.text === text)) return false;
    this.s.journal.push({ chapter, text });
    return true;
  },
};
