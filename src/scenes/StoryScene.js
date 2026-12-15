import { W, H, txt, snowfall, fadeTo, FONT } from '../ui.js';
import { CHAPTERS, speaker } from '../story.js';
import { sfx, unlockAudio, stopMusic } from '../audio.js';

// Scenette a fumetti tra un capitolo e l'altro. Tocca per andare avanti.
export default class StoryScene extends Phaser.Scene {
  constructor() { super('story'); }

  init(data) {
    this.data_ = data;
    this.chapter = CHAPTERS[data.chapter - 1];
    this.lines = this.chapter[data.part];
    this.index = -1;
  }

  create() {
    stopMusic();
    const ch = this.chapter;
    this.cameras.main.fadeIn(300, 11, 26, 46);
    this.add.tileSprite(0, 0, W, H, `floor${ch.floor}`).setOrigin(0).setAlpha(0.5);
    this.add.rectangle(0, 0, W, H, 0x0b1a2e, 0.6).setOrigin(0);
    snowfall(this, 1);

    if (this.data_.part === 'intro') {
      txt(this, W / 2, 80, ch.title.toUpperCase(), 22, '#ffd23f').setDepth(2);
      txt(this, W / 2, 120, ch.place, 40, '#ffffff').setDepth(2);
      txt(this, W / 2, 165, `🕘 ${ch.clockFrom}`, 22, '#cfd8e3').setDepth(2);
    }

    this.portraitL = this.add.image(140, 520, 'heroBig').setDepth(2).setAlpha(0);
    this.portraitR = this.add.image(W - 140, 520, 'heroBig').setDepth(2).setAlpha(0).setFlipX(true);

    this.box = this.add.rectangle(W / 2, 800, W - 40, 230, 0xffffff).setStrokeStyle(6, 0x0b1a2e).setDepth(3);
    this.nameTag = this.add.text(40, 672, '', {
      fontFamily: FONT, fontSize: '22px', fontStyle: 'bold', color: '#fff', backgroundColor: '#d62839', padding: { x: 12, y: 6 },
    }).setDepth(4);
    this.body = this.add.text(44, 712, '', {
      fontFamily: FONT, fontSize: '25px', color: '#1b1b24', wordWrap: { width: W - 90 }, lineSpacing: 6,
    }).setDepth(4);
    this.hint = txt(this, W - 60, 890, '▼', 24, '#d62839', { stroke: '#fff' }).setDepth(4);
    this.tweens.add({ targets: this.hint, y: 896, duration: 400, yoyo: true, repeat: -1 });

    const skip = txt(this, W - 70, 40, 'Salta ⏭', 20, '#cfd8e3').setDepth(5).setInteractive();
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
      this.body.setStyle({ fontStyle: 'italic' });
    } else {
      this.nameTag.setVisible(true).setText(who.name);
      this.body.setStyle({ fontStyle: 'normal' });
    }
    // ritratti: il protagonista a sinistra, il collega a destra
    if (line.who === 'tu') this.show(this.portraitL, 'heroBig', this.portraitR);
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
    if (d.part === 'intro') fadeTo(this, 'play', { chapter: d.chapter, score: d.score });
    else if (d.chapter >= CHAPTERS.length) fadeTo(this, 'ending', { score: d.score });
    else fadeTo(this, 'story', { chapter: d.chapter + 1, part: 'intro', score: d.score });
  }
}
