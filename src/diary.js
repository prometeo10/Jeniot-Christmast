// Il Diario del Viandante: Compagnia, appunti di viaggio, salvataggio.
// Si apre dall'esplorazione (bottone DIARIO, tasti I, Tab o Esc).
import { W, H, txt, title, button, GOLD } from './ui.js';
import { Run } from './state.js';
import { HEROES } from './party.js';
import { sfx } from './audio.js';

const fem = () => Run.s.look === 'f';
export function heroKey(id) { return id === 'tu' ? (fem() ? 'hero_f' : 'hero') : `col_${id}`; }
export function bigKey(id) { return id === 'tu' ? (fem() ? 'heroBig_f' : 'heroBig') : `big_${id}`; }

export class Diary {
  constructor(scene, { onClose, onQuit } = {}) {
    this.scene = scene;
    this.onClose = onClose;
    this.onQuit = onQuit;
    this.open = false;
    this.c = null;
  }

  show() {
    if (this.open) return;
    this.open = true;
    sfx.blip();
    this.build();
  }

  hide() {
    if (!this.open) return;
    this.open = false;
    this.c?.destroy();
    this.c = null;
    this.onClose?.();
  }

  build() {
    const s = this.scene;
    const st = Run.stats();
    const c = s.add.container(0, 0).setDepth(7000).setScrollFactor(0);
    this.c = c;
    const add = o => { c.add(o); o.setScrollFactor?.(0); return o; };
    // fondo: blocca i tocchi sotto
    add(s.add.rectangle(0, 0, W, H, 0x05080f, 0.94).setOrigin(0).setInteractive());
    add(title(s, W / 2, 60, 'Diario', 34, GOLD));
    add(txt(s, W / 2, 98, `Tappa ${Run.s.chapter} · slot ${Run.s.slot + 1}`, 13, '#7d8aa0'));

    // livello ed esperienza della Compagnia
    add(title(s, 40, 146, `Livello ${st.lv}`, 18, '#e8edf4').setOrigin(0, 0.5));
    add(txt(s, W - 40, 146, `Luce ${st.luce}  ·  Forza ×${st.power.toFixed(2).replace('.', ',')}`, 14, '#9aa8b8').setOrigin(1, 0.5));
    const prev = [0, 40, 100, 180, 280, 400, 550][st.lv - 1] ?? 0;
    const frac = st.next ? (Run.s.xp - prev) / (st.next - prev) : 1;
    add(s.add.rectangle(40, 172, W - 80, 4, 0xffffff, 0.12).setOrigin(0, 0.5));
    add(s.add.rectangle(40, 172, (W - 80) * frac, 4, 0xe8c872).setOrigin(0, 0.5));
    add(txt(s, W - 40, 190, st.next ? `${Run.s.xp} / ${st.next} esperienza` : `${Run.s.xp} esperienza`, 11, '#7d8aa0').setOrigin(1, 0.5));

    // la Compagnia
    add(title(s, 40, 232, 'La Compagnia', 15, GOLD).setOrigin(0, 0.5));
    let y = 280;
    for (const id of Run.party) {
      const h = HEROES[id];
      const lead = id === Run.active;
      const row = add(s.add.rectangle(W / 2, y + 26, W - 60, 104, lead ? 0x1d3557 : 0x0b1a2e, lead ? 0.7 : 0.45).setStrokeStyle(1, 0xe8c872, lead ? 0.8 : 0.2));
      add(s.add.image(74, y + 26, heroKey(id)).setScale(1));
      add(txt(s, 118, y - 8, h.name, 16, '#e8edf4').setOrigin(0, 0.5));
      if (lead) add(txt(s, W - 46, y - 8, 'IN USO', 11, GOLD).setOrigin(1, 0.5).setLetterSpacing(2));
      add(txt(s, 118, y + 20, `${h.field.name}: ${h.field.text}`, 12, '#b9c4d4', { align: 'left', wordWrap: { width: W - 170 }, fontStyle: '400' }).setOrigin(0, 0.5));
      add(txt(s, 118, y + 56, `${id === 'tu' ? 'Tecnica' : 'Insegna'} · ${h.duel.name}: ${h.duel.text}`, 12, '#8d9bb0', { align: 'left', wordWrap: { width: W - 170 }, fontStyle: 'italic 400' }).setOrigin(0, 0.5));
      row.setInteractive({ useHandCursor: true }).on('pointerup', () => { Run.setActive(id); sfx.blip(); this.rebuild(); });
      y += 116;
    }

    // appunti di viaggio (gli ultimi)
    y += 10;
    add(title(s, 40, y, 'Appunti', 15, GOLD).setOrigin(0, 0.5));
    y += 30;
    const notes = Run.s.journal.slice(-5).reverse();
    if (!notes.length) add(txt(s, 40, y + 8, 'Ancora niente. Guarda, ascolta, raccogli.', 13, '#7d8aa0', { fontStyle: 'italic 400' }).setOrigin(0, 0.5));
    for (const n of notes) {
      const t = add(txt(s, 40, y, `— ${n.text}`, 13, '#cfd8e3', { align: 'left', fontStyle: '400', wordWrap: { width: W - 80 } }).setOrigin(0, 0));
      y += t.height + 10;
      if (y > 760) break;
    }

    // azioni
    const save = button(s, W / 2 - 128, 840, 'Salva', () => { Run.save(); sfx.pickup(); save.list[1].setText('SALVATO'); }, { w: 220, h: 56, size: 18 });
    const close = button(s, W / 2 + 128, 840, 'Riprendi', () => this.hide(), { w: 220, h: 56, size: 18 });
    [save, close].forEach(b => { add(b); b.list.forEach(o => o.setScrollFactor(0)); });
    const quit = add(txt(s, W / 2, 908, 'Salva ed esci al titolo', 13, '#7d8aa0').setInteractive({ useHandCursor: true }));
    quit.on('pointerup', () => { Run.save(); this.onQuit?.(); });
  }

  rebuild() { this.c?.destroy(); this.build(); }
}
