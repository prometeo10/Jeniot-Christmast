import { W, H, txt, button, snowfall, fadeTo } from '../ui.js';
import { COLLEAGUES } from '../story.js';
import { Save } from '../save.js';
import { playMusic, stopMusic, sfx } from '../audio.js';

// Titoli di coda con tutti i colleghi.
export default class EndingScene extends Phaser.Scene {
  constructor() { super('ending'); }

  create(d) {
    Save.finish();
    Save.best(d.score);
    this.cameras.main.fadeIn(600, 11, 26, 46);
    this.add.rectangle(0, 0, W, H, 0x0b1a2e).setOrigin(0);
    snowfall(this, 1);
    playMusic(0.9);
    this.events.once('shutdown', () => stopMusic());
    sfx.bossDown();

    const fw = this.add.particles(0, 0, 'px', {
      speed: { min: 100, max: 300 }, lifespan: 1000, scale: { start: 2, end: 0 }, gravityY: 200,
      tint: [0xffd23f, 0xd62839, 0x7cd1f9, 0x2e8b3e, 0xff7eb6], emitting: false,
    }).setDepth(5);
    this.time.addEvent({ delay: 700, loop: true, callback: () => fw.explode(40, Phaser.Math.Between(60, W - 60), Phaser.Math.Between(120, 420)) });

    const roll = this.add.container(0, H + 40).setDepth(3);
    let y = 0;
    const add = (o, gap) => { o.y = y; roll.add(o); y += gap; };
    add(txt(this, W / 2, 0, 'BUON NATALE!', 54, '#ffd23f'), 90);
    add(txt(this, W / 2, 0, 'Sei arrivato alla cena.\nMissione Vigilia completata.', 24), 110);
    add(txt(this, W / 2, 0, `Punteggio finale: ${d.score.toLocaleString('it-IT')}`, 26, '#7cd1f9'), 120);
    add(txt(this, W / 2, 0, '— con la partecipazione di —', 20, '#cfd8e3'), 70);
    for (const [id, c] of Object.entries(COLLEAGUES)) {
      add(this.add.image(W / 2, 0, `big_${id}`).setScale(0.6), 140);
      add(txt(this, W / 2, 0, c.name, 26), 40);
      add(txt(this, W / 2, 0, `"${c.lines[0]}"`, 18, '#cfd8e3'), 90);
    }
    add(txt(this, W / 2, 0, 'Un gioco fatto con affetto\nper tutti i colleghi di Jeniot', 24, '#ffd23f'), 120);
    add(txt(this, W / 2, 0, '🎄  🎁  🎄', 40), 200);
    this.tweens.add({
      targets: roll, y: -y + H / 2, duration: y * 14, ease: 'Linear',
      onComplete: () => {
        button(this, W / 2, H - 120, 'MENU', () => fadeTo(this, 'title')).setDepth(6);
      },
    });
    this.input.once('pointerup', () => { this.tweens.timeScale = 3; });
  }
}
