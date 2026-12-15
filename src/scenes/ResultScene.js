import { W, H, txt, button, snowfall, fadeTo } from '../ui.js';
import { CHAPTERS } from '../story.js';
import { Save } from '../save.js';

export default class ResultScene extends Phaser.Scene {
  constructor() { super('result'); }

  create(d) {
    this.cameras.main.fadeIn(300, 11, 26, 46);
    const ch = CHAPTERS[d.chapter - 1];
    this.add.rectangle(0, 0, W, H, 0x0b1a2e).setOrigin(0);
    snowfall(this, 1);
    if (d.win) {
      Save.unlock(Math.min(CHAPTERS.length, d.chapter + 1));
      const record = Save.best(d.score);
      txt(this, W / 2, 170, 'CAPITOLO\nSUPERATO!', 52, '#ffd23f').setDepth(2);
      txt(this, W / 2, 290, `${ch.place} · ore ${ch.clockTo}`, 22, '#cfd8e3').setDepth(2);
      this.stats(d, record);
      button(this, W / 2, 720, 'CONTINUA', () => fadeTo(this, 'story', { chapter: d.chapter, part: 'outro', score: d.score })).setDepth(2);
    } else {
      txt(this, W / 2, 170, 'PAZIENZA\nESAURITA', 52, '#ff5a5a').setDepth(2);
      txt(this, W / 2, 290, 'Respira. Il capitolo riparte dall\'inizio.', 22, '#cfd8e3').setDepth(2);
      this.stats(d, false);
      button(this, W / 2, 700, 'RIPROVA', () => fadeTo(this, 'play', { chapter: d.chapter, score: d.startScore })).setDepth(2);
      button(this, W / 2, 790, 'MENU', () => fadeTo(this, 'title'), { color: 0x4c525c }).setDepth(2);
    }
  }

  stats(d, record) {
    const rows = [
      ['Punteggio', d.score.toLocaleString('it-IT')],
      ['Colleghi accontentati', String(d.gifted)],
      ['Pazienza persa', String(d.hits)],
    ];
    rows.forEach(([k, v], i) => {
      txt(this, 60, 400 + i * 56, k, 24, '#ffffff').setOrigin(0, 0.5).setDepth(2);
      txt(this, W - 60, 400 + i * 56, v, 28, '#ffd23f').setOrigin(1, 0.5).setDepth(2);
    });
    if (record) txt(this, W / 2, 590, '★ NUOVO RECORD! ★', 28, '#7cd1f9').setDepth(2);
  }
}
