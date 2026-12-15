import { W, H, txt, title, button, snowfall, vignette, fadeTo, GOLD } from '../ui.js';
import { CHAPTERS } from '../story.js';
import { Save } from '../save.js';
import { Run } from '../state.js';
import { HEROES } from '../party.js';
import { MAPS } from '../maps.js';
import { unlockAudio, toggleMute, isMuted, sfx } from '../audio.js';

export default class TitleScene extends Phaser.Scene {
  constructor() { super('title'); }

  create() {
    this.cameras.main.fadeIn(600, 5, 10, 20);
    const save = Save.get();

    // cielo notturno
    const sky = this.add.graphics();
    sky.fillGradientStyle(0x05080f, 0x05080f, 0x1d3557, 0x1d3557, 1);
    sky.fillRect(0, 0, W, H);
    for (let i = 0; i < 70; i++) {
      const s = this.add.rectangle(Phaser.Math.Between(0, W), Phaser.Math.Between(0, 520), 2, 2, 0xffffff, Phaser.Math.FloatBetween(0.2, 0.8));
      this.tweens.add({ targets: s, alpha: 0.1, duration: Phaser.Math.Between(1200, 3000), yoyo: true, repeat: -1, delay: Phaser.Math.Between(0, 2000) });
    }

    // le Tre Torri in controluce: il Dritto, lo Storto e il Curvo
    const towers = this.add.graphics().setDepth(1);
    towers.fillStyle(0x0b1424, 1);
    towers.fillRect(150, 330, 56, 420);                                   // il Dritto
    towers.fillPoints([{ x: 250, y: 300 }, { x: 302, y: 290 }, { x: 318, y: 750 }, { x: 262, y: 750 }], true); // lo Storto
    towers.beginPath(); towers.moveTo(350, 750); towers.lineTo(350, 420);
    towers.lineTo(372, 380); towers.lineTo(396, 360); towers.lineTo(404, 750); towers.closePath(); towers.fillPath(); // il Curvo
    towers.fillRect(0, 740, W, H - 740);
    // finestre accese
    for (let i = 0; i < 40; i++) {
      const tx = Phaser.Utils.Array.GetRandom([[156, 196], [266, 306], [356, 396]]);
      this.add.rectangle(Phaser.Math.Between(tx[0], tx[1]), Phaser.Math.Between(400, 730), 4, 3, 0xe8c872, Phaser.Math.FloatBetween(0.15, 0.5)).setDepth(2);
    }

    // la Stella spenta che pulsa appena
    const glow = this.add.circle(280, 250, 60, 0xe8c872, 0.12).setDepth(2).setBlendMode(Phaser.BlendModes.ADD);
    const star = this.add.image(280, 250, 'star').setDepth(3).setAlpha(0.55);
    this.tweens.add({ targets: [glow], scale: 1.4, alpha: 0.04, duration: 2400, yoyo: true, repeat: -1, ease: 'Sine.inOut' });
    this.tweens.add({ targets: star, alpha: 0.25, duration: 2400, yoyo: true, repeat: -1, ease: 'Sine.inOut' });

    snowfall(this, 4);
    vignette(this, '5,8,15', 0.7, 5);

    const t1 = title(this, W / 2, 96, 'Missione', 30, '#cfd8e3').setDepth(6).setAlpha(0);
    const t2 = title(this, W / 2, 140, 'Vigilia', 64, GOLD).setDepth(6).setAlpha(0);
    const sub = txt(this, W / 2, 196, 'La Stella si è spenta. Riaccendila a Pero prima di mezzanotte.', 15, '#9aa8b8', { fontStyle: 'italic 400' }).setDepth(6).setAlpha(0);
    this.tweens.add({ targets: [t1, t2, sub], alpha: 1, duration: 1400, delay: this.tweens.stagger(250) });

    // partite salvate: Continua riprende l'ultima, Carica sceglie uno dei tre slot
    const slots = Save.slots();
    const last = save.lastSlot != null && slots[save.lastSlot] ? save.lastSlot : slots.findIndex(Boolean);
    const go = slot => {
      if (this.leaving) return;
      this.leaving = true;
      unlockAudio();
      sfx.pickup();
      const s = Run.s;
      // si riprende dentro la tappa se c'era un punto salvato, altrimenti dal suo inizio
      if (s.chapter === 1) fadeTo(this, 'canto1', { score: s.score });
      else if (s.here && MAPS[s.chapter]) fadeTo(this, 'explore', { chapter: s.chapter, score: s.score });
      else fadeTo(this, 'story', { chapter: s.chapter, part: 'intro', score: s.score });
    };
    const resume = slot => { if (Run.load(slot)) go(slot); };
    const fresh = slot => { if (this.leaving) return; this.leaving = true; unlockAudio(); sfx.pickup(); fadeTo(this, 'choose', { slot }); };

    const buttons = [];
    if (last >= 0) {
      buttons.push(button(this, W / 2, 760, `Continua · Tappa ${slots[last].chapter}`, () => resume(last), { w: 340 }));
      buttons.push(button(this, W / 2 - 88, 840, 'Nuova', () => this.slotPicker('new', fresh), { w: 164, h: 54, size: 18, muted: true }));
      buttons.push(button(this, W / 2 + 88, 840, 'Carica', () => this.slotPicker('load', resume), { w: 164, h: 54, size: 18, muted: true }));
    } else {
      buttons.push(button(this, W / 2, 800, 'Inizia', () => fresh(0), { w: 320 }));
    }
    buttons.forEach(b => { b.setDepth(6).setAlpha(0); this.tweens.add({ targets: b, alpha: 1, duration: 800, delay: 900 }); });
    const quick = () => { if (this.picker) return; last >= 0 ? resume(last) : fresh(0); };

    const info = [];
    if (save.best) info.push(`Record ${save.best.toLocaleString('it-IT')}`);
    if (save.finished) info.push('Stella riaccesa');
    if (info.length) txt(this, W / 2, 912, info.join('   ·   '), 13, '#7d8aa0').setDepth(6);

    const mute = txt(this, W - 44, 34, isMuted() ? 'AUDIO NO' : 'AUDIO SÌ', 12, '#7d8aa0').setDepth(7).setInteractive({ useHandCursor: true });
    mute.on('pointerup', () => { unlockAudio(); mute.setText(toggleMute() ? 'AUDIO NO' : 'AUDIO SÌ'); });
    txt(this, 70, 34, this.sys.game.device.input.touch ? 'TRASCINA PER MUOVERTI' : 'FRECCE O WASD · P PAUSA', 11, '#7d8aa0').setOrigin(0, 0.5).setX(20).setDepth(7);

    this.input.keyboard?.once('keydown-ENTER', quick);
    this.input.keyboard?.once('keydown-SPACE', quick);
  }

  // scelta dello slot: mode 'new' (sovrascrive al secondo tocco) o 'load'
  slotPicker(mode, onPick) {
    if (this.picker) return;
    const c = this.add.container(0, 0).setDepth(50);
    this.picker = c;
    c.add(this.add.rectangle(0, 0, W, H, 0x05080f, 0.94).setOrigin(0).setInteractive());
    c.add(title(this, W / 2, 200, mode === 'new' ? 'Nuova partita' : 'Carica', 30, GOLD));
    c.add(txt(this, W / 2, 244, mode === 'new' ? 'Scegli dove scrivere il viaggio' : 'Da dove riprendi?', 14, '#9aa8b8', { fontStyle: 'italic 400' }));
    Save.slots().forEach((sl, i) => {
      const y = 340 + i * 130;
      const empty = !sl;
      const bg = this.add.rectangle(W / 2, y, W - 80, 108, 0x0b1a2e, 0.8).setStrokeStyle(1, 0xe8c872, empty ? 0.25 : 0.7);
      c.add(bg);
      c.add(title(this, 70, y - 26, `Slot ${i + 1}`, 14, empty ? '#5a6478' : GOLD).setOrigin(0, 0.5));
      if (empty) c.add(txt(this, 70, y + 10, 'Vuoto', 15, '#5a6478', { fontStyle: 'italic 400' }).setOrigin(0, 0.5));
      else {
        const lv = sl.xp != null ? Run.levelFor(sl.xp) : 1;
        c.add(txt(this, 70, y + 4, `Tappa ${sl.chapter} · livello ${lv}`, 16, '#e8edf4').setOrigin(0, 0.5));
        c.add(txt(this, 70, y + 30, sl.party.map(id => HEROES[id]?.short).join(', '), 13, '#9aa8b8').setOrigin(0, 0.5));
        const when = new Date(sl.savedAt).toLocaleString('it-IT', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' });
        c.add(txt(this, W - 70, y - 26, when, 12, '#7d8aa0').setOrigin(1, 0.5));
      }
      let armed = false;
      bg.setInteractive({ useHandCursor: !(mode === 'load' && empty) }).on('pointerup', () => {
        if (mode === 'load' && empty) return;
        if (mode === 'new' && !empty && !armed) {
          armed = true;
          bg.setStrokeStyle(2, 0xd62839, 1);
          c.add(txt(this, W - 70, y + 30, 'Tocca di nuovo per sovrascrivere', 12, '#f2a65a').setOrigin(1, 0.5));
          return;
        }
        onPick(i);
      });
    });
    const back = button(this, W / 2, 780, 'Indietro', () => { c.destroy(); this.picker = null; }, { w: 220, h: 54, size: 18, muted: true });
    c.add(back);
  }
}
