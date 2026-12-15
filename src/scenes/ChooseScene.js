import { W, H, txt, title, button, snowfall, vignette, fadeTo, GOLD } from '../ui.js';
import { Run } from '../state.js';
import { sfx, unlockAudio } from '../audio.js';

// L'unica scelta iniziale: chi è l'Apprendista. Gli eroi del team li incontrerai lungo il viaggio.
export default class ChooseScene extends Phaser.Scene {
  constructor() { super('choose'); }

  init(data) { this.slot = data.slot ?? 0; this.leaving = false; }

  create() {
    this.cameras.main.fadeIn(500, 5, 10, 20);
    this.add.rectangle(0, 0, W, H, 0x05080f).setOrigin(0);
    snowfall(this, 1);
    vignette(this, '5,8,15', 0.8, 2);
    title(this, W / 2, 120, 'L\'Apprendista', 32, GOLD).setDepth(3);
    txt(this, W / 2, 172, 'Primo giorno. Nessuno ti conosce ancora.', 15, '#9aa8b8', { fontStyle: 'italic 400' }).setDepth(3);
    txt(this, W / 2, 198, 'Chi sei?', 15, '#cfd8e3', { fontStyle: 'italic 400' }).setDepth(3);

    [['m', 'Lui', 'heroBig', W / 2 - 120], ['f', 'Lei', 'heroBig_f', W / 2 + 120]].forEach(([look, label, key, x]) => {
      const card = this.add.rectangle(x, 470, 210, 330, 0x0b1a2e, 0.6).setStrokeStyle(1, 0xe8c872, 0.5).setDepth(3).setInteractive({ useHandCursor: true });
      this.add.image(x, 445, 'glow').setScale(0.9).setBlendMode(Phaser.BlendModes.ADD).setAlpha(0.35).setDepth(3);
      const img = this.add.image(x, 445, key).setDepth(4);
      title(this, x, 595, label, 20, GOLD).setDepth(4);
      card.on('pointerover', () => { card.setStrokeStyle(2, 0xe8c872, 1); img.setScale(1.04); });
      card.on('pointerout', () => { card.setStrokeStyle(1, 0xe8c872, 0.5); img.setScale(1); });
      card.on('pointerup', () => this.pick(look));
    });
    txt(this, W / 2, 700, 'Gli eroi della Compagnia li incontrerai lungo il viaggio.\nOgnuno ti insegnerà qualcosa.', 14, '#9aa8b8', { fontStyle: 'italic 400', lineSpacing: 6 }).setDepth(3);
    button(this, W / 2, 880, 'Indietro', () => fadeTo(this, 'title'), { w: 180, h: 44, size: 14, muted: true }).setDepth(5);
    this.input.keyboard?.on('keydown-LEFT', () => this.pick('m'));
    this.input.keyboard?.on('keydown-RIGHT', () => this.pick('f'));
  }

  pick(look) {
    if (this.leaving) return;
    this.leaving = true;
    unlockAudio();
    sfx.pickup();
    Run.newGame(this.slot, look);
    fadeTo(this, 'canto1', { score: 0 }); // apertura a freddo: si gioca subito, la leggenda la racconta il Lanternaio
  }
}
