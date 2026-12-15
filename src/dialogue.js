// Riquadro di dialogo riutilizzabile, fisso sullo schermo.
// show(lines, onDone): ogni riga è { who, text }; tocca o premi Spazio per andare avanti.
import { W, H, FONT, SERIF, GOLD } from './ui.js';
import { speaker } from './story.js';
import { sfx } from './audio.js';
import { Run } from './state.js';

export class DialogueBox {
  constructor(scene, { names = {} } = {}) {
    this.scene = scene;
    this.names = names; // nomi e ritratti dei personaggi secondari: { id: { name, key } }
    const c = scene.add.container(0, 0).setDepth(6000).setScrollFactor(0).setVisible(false);
    this.portrait = scene.add.image(W / 2, 560, 'heroBig').setAlpha(0);
    this.box = scene.add.rectangle(W / 2, 800, W - 40, 230, 0x05080f, 0.88).setStrokeStyle(1, 0xe8c872, 0.7);
    this.nameTag = scene.add.text(44, 700, '', { fontFamily: SERIF, fontSize: '17px', fontStyle: '700', color: GOLD });
    this.nameTag.setLetterSpacing(2);
    this.body = scene.add.text(44, 734, '', {
      fontFamily: FONT, fontSize: '21px', color: '#e8edf4', wordWrap: { width: W - 90 }, lineSpacing: 8,
    });
    this.hint = scene.add.triangle(W - 52, 890, 0, 0, 12, 0, 6, 8, 0xe8c872);
    scene.tweens.add({ targets: this.hint, alpha: 0.2, duration: 600, yoyo: true, repeat: -1 });
    // area cliccabile a tutto schermo: blocca il gioco sotto finché il dialogo è aperto
    this.catcher = scene.add.rectangle(0, 0, W, H, 0x000000, 0.35).setOrigin(0).setInteractive();
    this.catcher.on('pointerup', () => this.advance());
    // scelte del giocatore: due righe cliccabili nel riquadro
    this.opts = [0, 1].map(i => {
      const t = scene.add.text(60, 744 + i * 56, '', {
        fontFamily: FONT, fontSize: '20px', color: '#e8edf4', backgroundColor: 'rgba(232,200,114,0.08)',
        padding: { x: 14, y: 10 }, fixedWidth: W - 120,
      }).setInteractive({ useHandCursor: true }).setVisible(false);
      t.on('pointerover', () => t.setColor(GOLD));
      t.on('pointerout', () => t.setColor('#e8edf4'));
      t.on('pointerup', (p, x, y, e) => { e?.stopPropagation?.(); this.choose(i); });
      return t;
    });
    c.add([this.catcher, this.portrait, this.box, this.nameTag, this.body, this.hint, ...this.opts]);
    // i figli di un container fisso devono essere fissi anche loro, o il tocco li manca quando la camera scorre
    c.list.forEach(o => o.setScrollFactor(0));
    this.c = c;
    this.open = false;
    scene.input.keyboard?.on('keydown-SPACE', () => this.open && this.advance());
    scene.input.keyboard?.on('keydown-ENTER', () => this.open && this.advance());
    scene.input.keyboard?.on('keydown-E', () => this.open && this.advance());
    scene.input.keyboard?.on('keydown-ONE', () => this.choosing && this.choose(0));
    scene.input.keyboard?.on('keydown-TWO', () => this.choosing && this.choose(1));
  }

  show(lines, onDone) {
    this.lines = [...lines];
    this.action = null;
    this.onDone = onDone;
    this.i = -1;
    this.open = true;
    this.openedAt = this.scene.time.now;
    this.c.setVisible(true);
    this.portrait.setAlpha(0);
    this.advance(true);
  }

  who(id) {
    if (this.names[id]) return this.names[id];
    const s = speaker(id);
    if (!s) return null;
    if (id === 'tu') { const a = Run.active; return { name: a === 'tu' ? 'Tu' : speaker(a).short || speaker(a).name, key: a === 'tu' ? 'heroBig' : `big_${a}` }; }
    return { name: s.name, key: `big_${id}` };
  }

  advance(first = false) {
    if (!this.open || this.choosing) return;
    if (!first && this.scene.time.now - this.openedAt < 150) return; // evita doppio tocco
    if (this.typing) {
      this.typing.remove();
      this.typing = null;
      this.body.setText(this.full);
      return;
    }
    this.i++;
    if (this.i >= this.lines.length) return this.close();
    const line = this.lines[this.i];
    if (line.choices) return this.ask(line.choices);
    const who = this.who(line.who);
    this.full = line.text;
    this.body.setText('');
    if (!who) {
      this.nameTag.setVisible(false);
      this.body.setFontStyle('italic 400').setColor('#b9c4d4');
      this.portrait.setAlpha(0);
    } else {
      this.nameTag.setVisible(true).setText(who.name.toUpperCase());
      this.body.setFontStyle('400').setColor('#e8edf4');
      if (this.scene.textures.exists(who.key)) {
        this.portrait.setTexture(who.key).setFlipX(line.who !== 'tu');
        this.portrait.x = line.who === 'tu' ? 140 : W - 140;
        if (this.portrait.alpha < 1) this.scene.tweens.add({ targets: this.portrait, alpha: 1, duration: 200 });
      }
    }
    let n = 0;
    this.typing = this.scene.time.addEvent({
      delay: 20, repeat: this.full.length - 1,
      callback: () => {
        n++;
        this.body.setText(this.full.slice(0, n));
        if (n % 3 === 0) sfx.blip();
        if (n >= this.full.length) this.typing = null;
      },
    });
  }

  ask(choices) {
    this.choosing = choices;
    this.nameTag.setVisible(true).setText('TU');
    this.body.setText('');
    this.hint.setVisible(false);
    this.portrait.setAlpha(0);
    choices.forEach((ch, i) => this.opts[i].setText(`${i + 1}.  ${ch.text}`).setVisible(true).setColor('#e8edf4'));
  }

  choose(i) {
    const ch = this.choosing?.[i];
    if (!ch) return;
    this.choosing = null;
    this.opts.forEach(o => o.setVisible(false));
    this.hint.setVisible(true);
    if (ch.action) this.action = ch.action;
    this.lines.splice(this.i + 1, 0, { who: 'tu', text: ch.text }, ...(ch.reply || []));
    sfx.blip();
    this.advance(true);
  }

  close() {
    this.open = false;
    this.c.setVisible(false);
    const cb = this.onDone;
    this.onDone = null;
    cb?.(this.action);
  }
}
