import { W, H, txt, title, button, snowfall, vignette, fadeTo, GOLD } from '../ui.js';
import { CHAPTERS } from '../story.js';
import { Save } from '../save.js';
import { MAPS } from '../maps.js';
import { Run } from '../state.js';
import { HEROES, XP } from '../party.js';

export default class ResultScene extends Phaser.Scene {
  constructor() { super('result'); }

  create(d) {
    this.cameras.main.fadeIn(500, 5, 10, 20);
    const ch = CHAPTERS[d.chapter - 1];
    this.add.tileSprite(0, 0, W, H, `floor${ch.floor}`).setOrigin(0).setAlpha(0.25);
    this.add.rectangle(0, 0, W, H, 0x05080f, 0.7).setOrigin(0);
    snowfall(this, 1);
    vignette(this, '5,8,15', 0.85, 1);
    if (d.win) {
      Save.unlock(Math.min(CHAPTERS.length, d.chapter + 1));
      const record = Save.best(d.score);
      // esperienza, nuovi compagni, salvataggio a fine tappa
      const gain = XP.duel + (d.hits === 0 ? XP.duelPerfect : 0);
      const lv = Run.addXp(gain);
      const g = MAPS[d.chapter]?.guardian;
      const joined = d.duel && g?.joins && HEROES[g.id] && Run.recruit(g.id) ? HEROES[g.id] : null;
      if (joined) Run.note(`${joined.name} si è unito alla Compagnia.`, d.chapter);
      Run.s.chapter = Math.min(CHAPTERS.length, d.chapter + 1);
      Run.s.here = null;
      Run.s.score = d.score;
      Run.save();
      d.gain = gain; d.lv = lv;
      if (joined) {
        title(this, W / 2, 640, `${joined.short} si unisce alla Compagnia`, 15, GOLD).setDepth(2);
        txt(this, W / 2, 668, `Dono: ${joined.field.name} · In duello: ${joined.duel.name}`, 13, '#9aa8b8', { fontStyle: 'italic 400' }).setDepth(2);
      }
      title(this, W / 2, 200, ch.title, 16, '#9aa8b8').setDepth(2);
      title(this, W / 2, 248, d.duel ? 'Duello vinto' : 'Superata', d.duel ? 38 : 46, GOLD).setDepth(2);
      txt(this, W / 2, 300, `${ch.place} · ${ch.clockTo}`, 15, '#9aa8b8', { fontStyle: 'italic 400' }).setDepth(2);
      this.stats(d, record);
      button(this, W / 2, 740, 'Continua', () => fadeTo(this, 'story', { chapter: d.chapter, part: 'outro', score: d.score, giftComplete: d.giftComplete })).setDepth(2);
    } else {
      title(this, W / 2, 230, 'La luce si è spenta', 32, '#cfd8e3').setDepth(2);
      txt(this, W / 2, 284, 'Respira. Si riparte dall\'inizio della tappa.', 15, '#9aa8b8', { fontStyle: 'italic 400' }).setDepth(2);
      this.stats(d, false);
      button(this, W / 2, 720, 'Riprova', () => fadeTo(this, 'play', { chapter: d.chapter, score: d.startScore, duel: d.duel, giftComplete: d.giftComplete })).setDepth(2);
      button(this, W / 2, 800, 'Titolo', () => fadeTo(this, 'title'), { muted: true }).setDepth(2);
    }
  }

  stats(d, record) {
    const rows = [
      ['Punteggio', d.score.toLocaleString('it-IT')],
      ...(d.duel ? [] : [['Guardiani riaccesi', String(d.gifted)]]),
      ['Colpi subiti', String(d.hits)],
      ...(d.gain ? [['Esperienza', `+${d.gain}`], ['Livello', `${Run.stats().lv}${d.lv ? '  ↑' : ''}`]] : []),
    ];
    this.add.rectangle(W / 2, 360, 80, 1, 0xe8c872, 0.6).setDepth(2);
    rows.forEach(([k, v], i) => {
      txt(this, 80, 420 + i * 52, k, 17, '#9aa8b8', { fontStyle: '400' }).setOrigin(0, 0.5).setDepth(2);
      txt(this, W - 80, 420 + i * 52, v, 20, '#e8edf4').setOrigin(1, 0.5).setDepth(2);
    });
    if (record) title(this, W / 2, 390, 'Nuovo record', 13, GOLD).setDepth(2);
  }
}
