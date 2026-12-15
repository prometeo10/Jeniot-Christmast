import { W, H, txt, button, snowfall, fadeTo } from '../ui.js';
import { CHAPTERS } from '../story.js';
import { Save } from '../save.js';
import { unlockAudio, toggleMute, isMuted, sfx } from '../audio.js';

export default class TitleScene extends Phaser.Scene {
  constructor() { super('title'); }

  create() {
    this.cameras.main.fadeIn(300, 11, 26, 46);
    const save = Save.get();
    this.add.tileSprite(0, 0, W, H, 'floor0').setOrigin(0).setAlpha(0.35);
    this.add.rectangle(0, 0, W, H, 0x0b1a2e, 0.55).setOrigin(0);
    snowfall(this, 1);

    this.add.image(W / 2, 250, 'tree').setScale(2.2).setDepth(2);
    const title = txt(this, W / 2, 110, 'MISSIONE\nVIGILIA', 64, '#ffd23f', { lineSpacing: -8 }).setDepth(3);
    this.tweens.add({ targets: title, y: 118, duration: 1400, yoyo: true, repeat: -1, ease: 'Sine.inOut' });
    txt(this, W / 2, 390, 'Jeniot Christmas Edition', 24, '#ffffff').setDepth(3);
    txt(this, W / 2, 430, 'La Stella delle Tre Torri si è spenta.\nRiaccendila alla Forgia di Pero prima di mezzanotte.', 18, '#cfd8e3').setDepth(3);

    const start = () => {
      unlockAudio();
      sfx.pickup();
      const first = save.unlocked > 1 ? save.unlocked : 1;
      fadeTo(this, 'story', { chapter: first, part: 'intro', score: 0 });
    };
    const label = save.unlocked > 1 ? `CONTINUA · TAPPA ${save.unlocked}` : 'INIZIA';
    button(this, W / 2, 540, label, start).setDepth(3);

    // Selezione capitoli sbloccati
    if (save.unlocked > 1) {
      txt(this, W / 2, 620, 'Rigioca una tappa', 18, '#cfd8e3').setDepth(3);
      CHAPTERS.forEach((c, i) => {
        const x = W / 2 + (i - 2) * 92;
        const open = c.id <= save.unlocked;
        const b = button(this, x, 676, String(c.id), () => {
          if (!open) return;
          unlockAudio();
          fadeTo(this, 'story', { chapter: c.id, part: 'intro', score: 0 });
        }, { w: 72, h: 56, color: open ? 0x2e8b3e : 0x4c525c, size: 24 }).setDepth(3);
        if (!open) b.setAlpha(0.5);
      });
    }
    if (save.best) txt(this, W / 2, 750, `Record: ${save.best.toLocaleString('it-IT')}`, 22, '#ffd23f').setDepth(3);
    if (save.finished) txt(this, W / 2, 784, '★ Storia completata ★', 18, '#7cd1f9').setDepth(3);

    const mute = txt(this, W - 40, 40, isMuted() ? '🔇' : '🔊', 30).setDepth(4).setInteractive();
    mute.on('pointerup', () => { unlockAudio(); mute.setText(toggleMute() ? '🔇' : '🔊'); });

    txt(this, W / 2, H - 40, 'Touch: trascina il dito · PC e Mac: frecce o WASD, P per pausa', 15, '#9aa8b8').setDepth(3);
    this.input.keyboard?.once('keydown-ENTER', start);
    this.input.keyboard?.once('keydown-SPACE', start);
  }
}
