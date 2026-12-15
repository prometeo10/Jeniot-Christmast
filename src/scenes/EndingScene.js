import { W, H, txt, title, button, snowfall, vignette, fadeTo, GOLD } from '../ui.js';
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
    vignette(this, '5,8,15', 0.8, 2);
    playMusic(0.9);
    this.events.once('shutdown', () => stopMusic());
    sfx.bossDown();

    const fw = this.add.particles(0, 0, 'px', {
      speed: { min: 100, max: 300 }, lifespan: 1000, scale: { start: 2, end: 0 }, gravityY: 200,
      tint: [0xe8c872, 0xffe9b0, 0xf2a65a, 0xffffff], emitting: false,
    }).setDepth(5);
    this.time.addEvent({ delay: 700, loop: true, callback: () => fw.explode(40, Phaser.Math.Between(60, W - 60), Phaser.Math.Between(120, 420)) });

    const roll = this.add.container(0, H + 40).setDepth(3);
    let y = 0;
    const add = (o, gap) => { o.y = y; roll.add(o); y += gap; };
    add(title(this, W / 2, 0, 'Buon Natale', 48, GOLD), 90);
    add(txt(this, W / 2, 0, 'La Stella brilla di nuovo.\nA Pero si fa festa.', 20, '#e8edf4', { fontStyle: 'italic 400' }), 110);
    add(txt(this, W / 2, 0, `Punteggio finale  ${d.score.toLocaleString('it-IT')}`, 17, '#9aa8b8'), 120);
    add(title(this, W / 2, 0, 'Con la partecipazione di', 14, '#9aa8b8'), 70);
    for (const [id, c] of Object.entries(COLLEAGUES)) {
      add(this.add.image(W / 2, 0, `big_${id}`).setScale(0.6), 140);
      add(title(this, W / 2, 0, c.name, 18, GOLD), 40);
      add(txt(this, W / 2, 0, `«${c.lines[0]}»`, 15, '#9aa8b8', { fontStyle: 'italic 400' }), 90);
    }
    add(txt(this, W / 2, 0, 'Per tutti i colleghi di Jeniot', 17, '#e8edf4'), 120);
    add(this.add.image(W / 2, 0, 'star').setScale(1.5), 200);
    this.tweens.add({
      targets: roll, y: -y + H / 2, duration: y * 14, ease: 'Linear',
      onComplete: () => {
        button(this, W / 2, H - 120, 'Titolo', () => fadeTo(this, 'title')).setDepth(6);
      },
    });
    this.input.once('pointerup', () => { this.tweens.timeScale = 3; });
  }
}
