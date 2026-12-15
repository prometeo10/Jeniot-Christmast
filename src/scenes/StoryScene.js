import { Run } from '../state.js';
import { W, H, txt, title, snowfall, vignette, fadeTo, FONT, SERIF, GOLD } from '../ui.js';
import { CHAPTERS, speaker } from '../story.js';
import { MAPS } from '../maps.js';
import { sfx, unlockAudio, stopMusic } from '../audio.js';

// Scenette a fumetti tra un capitolo e l'altro. Tocca per andare avanti.
export default class StoryScene extends Phaser.Scene {
  constructor() { super('story'); }

  init(data) {
    this.data_ = data;
    this.chapter = CHAPTERS[data.chapter - 1];
    const short = data.part === 'outro' && data.giftComplete === false && this.chapter.outroShort;
    this.lines = short ? this.chapter.outroShort : this.chapter[data.part];
    this.index = -1;
  }

  create() {
    stopMusic();
    const ch = this.chapter;
    this.cameras.main.fadeIn(500, 5, 10, 20);
    this.add.tileSprite(0, 0, W, H, `floor${ch.floor}`).setOrigin(0).setAlpha(0.35);
    this.add.rectangle(0, 0, W, H, 0x05080f, 0.55).setOrigin(0);
    snowfall(this, 1);
    vignette(this, '5,8,15', 0.85, 1);

    if (this.data_.part === 'intro') {
      const a = title(this, W / 2, 96, ch.title, 16, '#9aa8b8').setDepth(2).setAlpha(0);
      const b = title(this, W / 2, 140, ch.place, ch.place.length > 22 ? 26 : 32, GOLD, { wordWrap: { width: W - 60 } }).setDepth(2).setAlpha(0);
      const c = txt(this, W / 2, 190, ch.clockFrom, 16, '#9aa8b8').setDepth(2).setAlpha(0);
      this.add.rectangle(W / 2, 214, 60, 1, 0xe8c872, 0.6).setDepth(2);
      this.tweens.add({ targets: [a, b, c], alpha: 1, duration: 900, delay: this.tweens.stagger(200) });
    }

    this.portraitL = this.add.image(140, 520, 'heroBig').setDepth(2).setAlpha(0);
    this.portraitR = this.add.image(W - 140, 520, 'heroBig').setDepth(2).setAlpha(0).setFlipX(true);

    this.box = this.add.rectangle(W / 2, 800, W - 40, 230, 0x05080f, 0.82).setStrokeStyle(1, 0xe8c872, 0.7).setDepth(3);
    this.nameTag = this.add.text(44, 700, '', {
      fontFamily: SERIF, fontSize: '17px', fontStyle: '700', color: GOLD,
    }).setDepth(4);
    this.nameTag.setLetterSpacing(2);
    this.body = this.add.text(44, 734, '', {
      fontFamily: FONT, fontSize: '22px', color: '#e8edf4', wordWrap: { width: W - 90 }, lineSpacing: 8,
    }).setDepth(4);
    this.hint = this.add.triangle(W - 52, 890, 0, 0, 12, 0, 6, 8, 0xe8c872).setDepth(4);
    this.tweens.add({ targets: this.hint, alpha: 0.2, duration: 600, yoyo: true, repeat: -1 });

    const skip = txt(this, W - 50, 36, 'SALTA', 12, '#7d8aa0').setDepth(5).setInteractive({ useHandCursor: true });
    skip.on('pointerup', (p, x, y, e) => { e?.stopPropagation?.(); this.finish(); });

    this.input.on('pointerup', () => { unlockAudio(); this.advance(); });
    this.input.keyboard?.on('keydown-SPACE', () => this.advance());
    this.input.keyboard?.on('keydown-ENTER', () => this.advance());
    this.advance();
  }

  advance() {
    if (this.typing) { // completa subito la riga
      this.typing.remove();
      this.typing = null;
      this.body.setText(this.full);
      return;
    }
    this.index++;
    if (this.index >= this.lines.length) return this.finish();
    const line = this.lines[this.index];
    const who = speaker(line.who);
    this.full = line.text;
    this.body.setText('');
    if (!who) {
      this.nameTag.setVisible(false);
      this.body.setFontStyle('italic 400').setColor('#b9c4d4');
    } else {
      this.nameTag.setVisible(true).setText(who.name.toUpperCase());
      this.body.setFontStyle('400').setColor('#e8edf4');
    }
    // ritratti: il protagonista a sinistra, il collega a destra
    if (line.who === 'tu') this.show(this.portraitL, Run.s.look === 'f' ? 'heroBig_f' : 'heroBig', this.portraitR);
    else if (who) this.show(this.portraitR, `big_${line.who}`, this.portraitL);
    let i = 0;
    this.typing = this.time.addEvent({
      delay: 22, repeat: this.full.length - 1,
      callback: () => {
        i++;
        this.body.setText(this.full.slice(0, i));
        if (i % 3 === 0) sfx.blip();
        if (i >= this.full.length) this.typing = null;
      },
    });
  }

  show(img, key, other) {
    img.setTexture(key);
    if (img.alpha < 1) { img.y = 540; this.tweens.add({ targets: img, alpha: 1, y: 520, duration: 200 }); }
    this.tweens.add({ targets: img, scale: 1.06, duration: 90, yoyo: true });
    other.setAlpha(other.alpha > 0 ? 0.35 : 0);
  }

  finish() {
    if (this.done) return;
    this.done = true;
    const d = this.data_;
    if (d.part === 'intro' && d.chapter === 1) fadeTo(this, 'canto1', { score: d.score });
    else if (d.part === 'intro') fadeTo(this, MAPS[d.chapter] ? 'explore' : 'play', { chapter: d.chapter, score: d.score });
    else if (d.chapter >= CHAPTERS.length) fadeTo(this, 'ending', { score: d.score });
    else fadeTo(this, 'story', { chapter: d.chapter + 1, part: 'intro', score: d.score });
  }
}
