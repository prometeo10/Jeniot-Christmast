import { W, H, txt, title, vignette, fadeTo, GOLD } from '../ui.js';
import { MAPS, TILE } from '../maps.js';
import { CHAPTERS, speaker } from '../story.js';
import { person } from '../art.js';
import { DialogueBox } from '../dialogue.js';
import { Diary, heroKey } from '../diary.js';
import { Run } from '../state.js';
import { HEROES, XP } from '../party.js';
import { sfx, playMusic, stopMusic, unlockAudio, toggleMute, isMuted } from '../audio.js';

const SPEED = 190;
const REACH = 64;

// Esplorazione di una tappa: cammini, parli, raccogli gli oggetti del dono,
// poi affronti il guardiano.
export default class ExploreScene extends Phaser.Scene {
  constructor() { super('explore'); }

  init(data) {
    this.chapter = data.chapter;
    this.score = data.score || 0;
    this.map = MAPS[data.chapter];
    this.cfg = CHAPTERS[data.chapter - 1];
    Run.s.chapter = data.chapter;
    Run.s.score = this.score;
    // si riprende da dove si era rimasti, se il salvataggio è di questa tappa
    const here = Run.s.here?.chapter === data.chapter ? Run.s.here : null;
    this.resume = here;
    this.inv = new Set(here?.inv || []);
    this.hasGift = !!here?.hasGift;
    this.talked = new Set(here?.talked || []);
    this.cut = new Set(here?.cut || []);
    this.trail = [];
    this.move = { x: 0, y: 0 };
    this.joy = null;
    this.areaIdx = -1;
    this.leaving = false;
  }

  create() {
    const m = this.map;
    this.cameras.main.fadeIn(500, 5, 10, 20);
    this.rows = [...m.layout];
    for (const k of this.cut) { const [c, r] = k.split(',').map(Number); this.setTile(c, r, '.'); }
    this.mapW = this.rows[0].length * TILE;
    this.mapH = this.rows.length * TILE;
    this.drawMap();

    // personaggi secondari: texture generate al volo dalle loro schede
    const names = {};
    this.npcs = m.npcs.filter(n => !(n.hero && Run.party.includes(n.hero))).map(n => {
      let key = `col_${n.hero}`;
      if (!n.hero) {
        key = `npc_${n.id}`;
        person(this, key, n.look, 4);
        person(this, `big_npc_${n.id}`, n.look, 12);
        names[n.id] = { name: n.name, key: `big_npc_${n.id}` };
      }
      const s = this.add.image(...this.px(n.at), key);
      if (!this.talked.has(n.id)) s.setTint(0x8890a8);
      return { ...n, s, kind: 'npc' };
    });
    // nastri rossi
    this.tapes = [];
    this.rows.forEach((row, r) => [...row].forEach((ch, c) => {
      if (ch !== 'N') return;
      const [x, y] = this.px([c, r]);
      const s = this.add.image(x, y, 'nastro').setScale(1.4).setDepth(y);
      this.tapes.push({ id: `${c},${r}`, c, r, s, kind: 'tape' });
    }));
    this.items = m.items.filter(it => !this.inv.has(it.id)).map(it => {
      const [x, y] = this.px(it.at);
      const glow = this.add.image(x, y, 'glow').setScale(0.35).setBlendMode(Phaser.BlendModes.ADD).setAlpha(0.6);
      const s = this.add.image(x, y, it.id);
      this.tweens.add({ targets: s, y: y - 6, duration: 900, yoyo: true, repeat: -1, ease: 'Sine.inOut' });
      return { ...it, s, glow, kind: 'item' };
    });
    // tracce da osservare: un piccolo luccichio le segnala
    this.signs = (m.signs || []).map(sg => {
      const [x, y] = this.px(sg.at);
      const s = this.add.image(x, y - 10, 'spark').setScale(0.6).setAlpha(0.7).setBlendMode(Phaser.BlendModes.ADD);
      this.tweens.add({ targets: s, alpha: 0.15, duration: 1100, yoyo: true, repeat: -1, ease: 'Sine.inOut' });
      if (this.talked.has(sg.id)) s.setVisible(false);
      return { ...sg, s, kind: 'sign' };
    });
    const g = m.guardian;
    const gs = this.add.image(...this.px(g.at), `col_${g.id}`);
    if (!this.talked.has(g.id)) gs.setTint(0x8890a8);
    this.guardian = { ...g, s: gs, kind: 'guardian' };

    this.heroGlow = this.add.image(0, 0, 'glow').setBlendMode(Phaser.BlendModes.ADD).setAlpha(0.5);
    this.tweens.add({ targets: this.heroGlow, scale: 1.1, alpha: 0.4, duration: 900, yoyo: true, repeat: -1, ease: 'Sine.inOut' });
    const start = this.resume?.pos || this.px(m.start);
    this.hero = this.add.image(start[0], start[1], heroKey(Run.active));
    // il resto della Compagnia segue il passo di chi guida
    this.followers = [];
    this.syncFollowers();

    this.cameras.main.setBounds(0, -120, Math.max(W, this.mapW), this.mapH + 240);
    this.cameras.main.startFollow(this.hero, true, 0.12, 0.12);
    if (this.mapW < W) this.cameras.main.setBounds(-(W - this.mapW) / 2, -120, W, this.mapH + 240);

    vignette(this, '5,8,15', 0.85, 5000).setScrollFactor(0);
    this.makeHud();
    this.makeControls();
    this.dialog = new DialogueBox(this, { names });
    this.diary = new Diary(this, { onClose: () => this.refreshParty(), onQuit: () => { this.leaving = true; fadeTo(this, 'title'); } });
    this.snapshot();
    Run.save();
    if (this.resume) this.toast('Partita ripresa');

    playMusic(0.85);
    this.events.once('shutdown', () => stopMusic());
  }

  px([c, r]) { return [c * TILE + TILE / 2, r * TILE + TILE / 2]; }

  tile(c, r) { return this.rows[r]?.[c] ?? '#'; }

  setTile(c, r, ch) { const row = this.rows[r]; this.rows[r] = row.slice(0, c) + ch + row.slice(c + 1); }

  // fotografia della tappa, per il salvataggio
  snapshot() {
    Run.s.here = {
      chapter: this.chapter, pos: [Math.round(this.hero?.x ?? 0), Math.round(this.hero?.y ?? 0)],
      inv: [...this.inv], talked: [...this.talked], cut: [...this.cut], hasGift: this.hasGift,
    };
    if (!this.hero) Run.s.here.pos = null;
    Run.s.score = this.score;
  }

  gainXp(n, why) {
    const before = Run.stats();
    const lv = Run.addXp(n);
    const t = txt(this, this.hero.x, this.hero.y - 60, `+${n}${why ? ' · ' + why : ''}`, 13, GOLD).setDepth(4500);
    this.tweens.add({ targets: t, y: t.y - 40, alpha: 0, duration: 1400, onComplete: () => t.destroy() });
    if (lv) this.time.delayedCall(600, () => { sfx.bossDown(); const now = Run.stats();
      const gains = [`forza ×${now.power.toFixed(2).replace('.', ',')}`];
      if (now.luce > before.luce) gains.unshift(`${now.luce} fiamme di luce`);
      this.toast(`Livello ${lv}`, `La Compagnia cresce: ${gains.join(', ')} nei duelli.`);
    });
  }

  syncFollowers() {
    this.followers.forEach(f => f.destroy());
    this.followers = Run.party.filter(id => id !== Run.active).map(id => this.add.image(this.hero.x, this.hero.y, heroKey(id)));
  }

  // ---------------------------------------------------------------- mappa
  drawMap() {
    const m = this.map;
    this.add.tileSprite(0, 0, this.mapW, this.mapH, `floor${m.floor}`).setOrigin(0).setDepth(-10);
    const gfx = this.add.graphics().setDepth(-5);
    const rng = new Phaser.Math.RandomDataGenerator([String(this.chapter)]);
    const doors = [];
    this.rows.forEach((row, r) => {
      [...row].forEach((ch, c) => {
        const x = c * TILE, y = r * TILE;
        if (ch === '~') {
          gfx.fillStyle(0x05080f, 1).fillRect(x, y, TILE, TILE);
          if (rng.frac() < 0.5) gfx.fillStyle(0xffffff, rng.realInRange(0.2, 0.7)).fillRect(x + rng.between(4, 44), y + rng.between(4, 44), 2, 2);
        } else if (ch === '#' || ch === 'D') {
          gfx.fillStyle(m.wall, 1).fillRect(x, y, TILE, TILE);
          if (this.tile(c, r + 1) !== '#' && this.tile(c, r + 1) !== 'D') {
            gfx.fillStyle(m.wallTop, 1).fillRect(x, y + TILE - 10, TILE, 10); // fronte del muro, dà profondità
          }
        }
        if (ch === 'D') doors.push([x, y]);
        if (ch === 'S') {
          gfx.fillStyle(0x3f5f8f, 1).fillRect(x + 6, y + 14, TILE - 12, TILE - 14);
          this.add.image(x + TILE / 2, y + 4, 'star').setAlpha(0.35).setDepth(y);
        }
        // lanterne accese lungo i muri
        if (ch === '.' && this.tile(c, r - 1) === '#' && rng.frac() < 0.22) {
          this.add.image(x + TILE / 2, y - 2, 'glow').setScale(0.4).setBlendMode(Phaser.BlendModes.ADD).setAlpha(0.45).setDepth(-4);
          this.add.image(x + TILE / 2, y - 6, 'lantern').setDepth(-4);
        }
      });
    });
    // il portone, disegnato sopra i muri
    for (const [x, y] of doors) {
      gfx.fillStyle(0x0b0b10, 1).fillRect(x - TILE, y - 10, TILE * 3, TILE + 10);
      gfx.lineStyle(3, 0xe8c872, 0.9).strokeRect(x - TILE + 6, y - 4, TILE * 3 - 12, TILE + 4);
      gfx.lineStyle(1, 0xe8c872, 0.6).lineBetween(x + TILE / 2, y - 4, x + TILE / 2, y + TILE);
    }
  }

  solidAt(x, y) {
    const c = Math.floor(x / TILE), r = Math.floor(y / TILE);
    const t = this.tile(c, r);
    return t === '#' || t === '~' || t === 'D' || t === 'S' || t === 'N';
  }

  blocked(x, y) {
    // piedi del protagonista: rettangolo 26x16
    const pts = [[x - 13, y + 8], [x + 13, y + 8], [x - 13, y + 24], [x + 13, y + 24]];
    if (pts.some(([px, py]) => this.solidAt(px, py))) return true;
    const people = [...this.npcs, this.guardian];
    return people.some(n => Math.abs(n.s.x - x) < 26 && Math.abs(n.s.y - y) < 22);
  }

  // ---------------------------------------------------------------- HUD
  makeHud() {
    const d = 5050;
    const bar = this.add.graphics().setDepth(d).setScrollFactor(0);
    bar.fillGradientStyle(0x05080f, 0x05080f, 0x05080f, 0x05080f, 0.9, 0.9, 0, 0);
    bar.fillRect(0, 0, W, 130);
    this.areaText = title(this, W / 2, 30, this.map.name, 16, GOLD).setDepth(d + 1).setScrollFactor(0);
    this.clock = txt(this, 20, 30, this.cfg.clockFrom, 14, '#9aa8b8').setOrigin(0, 0.5).setDepth(d + 1).setScrollFactor(0);
    this.objective = txt(this, W / 2, 62, this.map.objective, 14, '#cfd8e3', { fontStyle: 'italic 400' }).setDepth(d + 1).setScrollFactor(0);
    this.slots = this.map.items.map((it, i) => {
      const x = W / 2 - (this.map.items.length - 1) * 22 + i * 44;
      const frame = this.add.rectangle(x, 98, 34, 34, 0x8aa0c0, 0.18).setStrokeStyle(1, 0xe8c872, 0.4).setDepth(d + 1).setScrollFactor(0);
      const icon = this.add.image(x, 98, it.id).setScale(0.7).setAlpha(0.12).setDepth(d + 2).setScrollFactor(0);
      if (this.inv.has(it.id)) { icon.setAlpha(1); frame.setStrokeStyle(1, 0xe8c872, 1); }
      return { id: it.id, frame, icon };
    });
    if (this.hasGift) this.makeGift(true);
    const mute = txt(this, W - 20, 30, isMuted() ? 'AUDIO NO' : 'AUDIO SÌ', 11, '#7d8aa0').setOrigin(1, 0.5).setDepth(d + 1).setScrollFactor(0).setInteractive({ useHandCursor: true });
    mute.on('pointerdown', (p, x, y, e) => { e.stopPropagation(); unlockAudio(); mute.setText(toggleMute() ? 'AUDIO NO' : 'AUDIO SÌ'); });

    const diaryBtn = title(this, W - 20, 62, 'Diario', 12, GOLD).setOrigin(1, 0.5).setDepth(d + 1).setScrollFactor(0).setInteractive({ useHandCursor: true });
    diaryBtn.on('pointerdown', (p, x, y, e) => { e.stopPropagation(); this.openDiary(); });
    this.objective.setX(W / 2 - 10);
    if (this.resume) this.objective.setText(this.hasGift ? `Il dono è pronto. Torna da ${this.guardianName()}` : this.talked.has(this.map.guardian.id) ? `Trova i ${this.map.items.length} oggetti per il dono, poi torna da lui` : this.map.objective);
    this.partyBar = this.add.container(0, 0).setDepth(5500).setScrollFactor(0);
    this.refreshParty();

    this.prompt = txt(this, 0, 0, '', 13, GOLD).setDepth(4000).setVisible(false);
    this.toastC = null;
  }

  guardianName() { return speaker(this.map.guardian.id)?.name || ''; }

  // ritratti della Compagnia in basso a sinistra: tocca per passare la guida
  refreshParty() {
    const bar = this.partyBar;
    bar.removeAll(true);
    if (this.hero && this.hero.texture.key !== heroKey(Run.active)) {
      this.hero.setTexture(heroKey(Run.active));
      this.syncFollowers();
    }
    if (Run.party.length < 2) return;
    Run.party.forEach((id, i) => {
      const x = 52 + i * 74, y = H - 64;
      const lead = id === Run.active;
      const ring = this.add.circle(x, y, 30, 0x05080f, 0.8).setStrokeStyle(lead ? 3 : 1, 0xe8c872, lead ? 1 : 0.35);
      const img = this.add.image(x, y + 2, heroKey(id)).setScale(0.8).setAlpha(lead ? 1 : 0.6);
      bar.add([ring, img]);
      ring.setInteractive({ useHandCursor: true }).on('pointerdown', (p, px, py, e) => { e.stopPropagation(); this.lead(id); });
    });
    const hint = txt(this, 20, H - 112, `GUIDA: ${HEROES[Run.active].short.toUpperCase()} · ${HEROES[Run.active].field.name.toUpperCase()}`, 11, '#9aa8b8').setOrigin(0, 0.5);
    hint.setLetterSpacing(1);
    bar.add(hint);
    bar.list.forEach(o => o.setScrollFactor(0));
  }

  lead(id) {
    if (this.dialog.open || this.diary.open || id === Run.active) return;
    Run.setActive(id);
    sfx.blip();
    this.refreshParty();
    this.tweens.add({ targets: this.hero, scaleY: 0.8, duration: 80, yoyo: true });
  }

  openDiary() {
    if (this.dialog.open || this.leaving) return;
    this.snapshot();
    this.diary.show();
  }

  toast(head, sub) {
    this.toastC?.destroy();
    const c = this.add.container(W / 2, 200).setDepth(5600).setScrollFactor(0).setAlpha(0);
    c.add([
      this.add.rectangle(0, 0, W - 80, sub ? 84 : 56, 0x05080f, 0.85).setStrokeStyle(1, 0xe8c872, 0.6),
      title(this, 0, sub ? -14 : 0, head, 16, GOLD),
    ]);
    if (sub) c.add(txt(this, 0, 16, sub, 13, '#cfd8e3', { fontStyle: 'italic 400', wordWrap: { width: W - 120 } }));
    this.toastC = c;
    this.tweens.chain({ targets: c, tweens: [{ alpha: 1, duration: 250 }, { alpha: 1, duration: 2200 }, { alpha: 0, duration: 400 }], onComplete: () => c.destroy() });
  }

  // ---------------------------------------------------------------- controlli
  makeControls() {
    this.keys = this.input.keyboard?.addKeys('UP,DOWN,LEFT,RIGHT,W,A,S,D');
    this.input.keyboard?.on('keydown-E', () => this.interact());
    this.input.keyboard?.on('keydown-SPACE', () => this.interact());
    this.input.keyboard?.on('keydown-ENTER', () => this.interact());
    this.input.keyboard?.on('keydown-Q', () => { if (!this.diary.open && Run.party.length > 1) { const p = Run.party; this.lead(p[(p.indexOf(Run.active) + 1) % p.length]); } });
    ['I', 'TAB', 'ESC'].forEach(k => this.input.keyboard?.on(`keydown-${k}`, ev => {
      ev.preventDefault?.();
      if (this.diary.open) this.diary.hide(); else this.openDiary();
    }));

    // bottone "azione" per il touch
    this.actBtn = this.add.container(W - 84, H - 150).setDepth(5500).setScrollFactor(0).setVisible(false);
    const ring = this.add.circle(0, 0, 44, 0x05080f, 0.75).setStrokeStyle(2, 0xe8c872);
    this.actLabel = title(this, 0, 0, 'Parla', 14, GOLD);
    this.actBtn.add([ring, this.actLabel]);
    this.actBtn.list.forEach(o => o.setScrollFactor(0));
    ring.setInteractive({ useHandCursor: true });
    ring.on('pointerdown', (p, x, y, e) => { e.stopPropagation(); this.interact(); });

    // joystick virtuale: tieni premuto e trascina in qualunque punto
    this.joyBase = this.add.circle(0, 0, 54, 0xffffff, 0.06).setStrokeStyle(1, 0xffffff, 0.25).setDepth(5500).setScrollFactor(0).setVisible(false);
    this.joyKnob = this.add.circle(0, 0, 22, 0xe8c872, 0.35).setDepth(5501).setScrollFactor(0).setVisible(false);
    this.input.on('pointerdown', p => {
      unlockAudio();
      if (this.dialog.open || this.diary.open) return;
      this.joy = { x: p.x, y: p.y, id: p.id };
      this.joyBase.setPosition(p.x, p.y).setVisible(true);
      this.joyKnob.setPosition(p.x, p.y).setVisible(true);
    });
    this.input.on('pointermove', p => {
      if (!this.joy || p.id !== this.joy.id) return;
      const dx = p.x - this.joy.x, dy = p.y - this.joy.y;
      const len = Math.hypot(dx, dy);
      const k = Math.min(1, len / 54);
      this.move.x = len > 8 ? (dx / len) * k : 0;
      this.move.y = len > 8 ? (dy / len) * k : 0;
      this.joyKnob.setPosition(this.joy.x + this.move.x * 54, this.joy.y + this.move.y * 54);
    });
    const end = p => {
      if (!this.joy || p.id !== this.joy.id) return;
      this.joy = null;
      this.move.x = this.move.y = 0;
      this.joyBase.setVisible(false);
      this.joyKnob.setVisible(false);
    };
    this.input.on('pointerup', end);
    this.input.on('pointerupoutside', end);
  }

  // ---------------------------------------------------------------- loop
  update(time, delta) {
    if (this.leaving) return;
    const dt = Math.min(delta, 50) / 1000;
    let vx = this.move.x, vy = this.move.y;
    const k = this.keys;
    if (k && !this.dialog.open && !this.diary.open) {
      if (k.LEFT.isDown || k.A.isDown) vx = -1;
      if (k.RIGHT.isDown || k.D.isDown) vx = 1;
      if (k.UP.isDown || k.W.isDown) vy = -1;
      if (k.DOWN.isDown || k.S.isDown) vy = 1;
      const l = Math.hypot(vx, vy);
      if (l > 1) { vx /= l; vy /= l; }
    }
    if (this.dialog.open || this.diary.open) vx = vy = 0;
    const h = this.hero;
    const nx = h.x + vx * SPEED * dt;
    const ny = h.y + vy * SPEED * dt;
    if (!this.blocked(nx, h.y)) h.x = nx;
    if (!this.blocked(h.x, ny)) h.y = ny;
    const moving = Math.abs(vx) + Math.abs(vy) > 0.05;
    h.angle = moving ? Math.sin(time / 70) * 5 : 0;
    if (vx) h.setFlipX(vx < 0);
    this.heroGlow.setPosition(h.x, h.y);
    // scia per chi segue: un punto ogni pochi pixel percorsi
    const last = this.trail[0];
    if (!last || Math.hypot(last[0] - h.x, last[1] - h.y) > 4) {
      this.trail.unshift([h.x, h.y, h.flipX]);
      if (this.trail.length > 120) this.trail.pop();
    }
    this.followers.forEach((f, i) => {
      const p = this.trail[Math.min(this.trail.length - 1, (i + 1) * 9)];
      if (!p) return;
      const mv = Math.hypot(f.x - p[0], f.y - p[1]) > 0.5;
      f.setPosition(p[0], p[1]).setFlipX(p[2]).setDepth(p[1] - 0.5);
      f.angle = mv && moving ? Math.sin(time / 70 + i) * 5 : 0;
    });

    // profondità: chi è più in basso sta davanti
    h.setDepth(h.y);
    this.npcs.forEach(n => n.s.setDepth(n.s.y));
    this.items.forEach(i => i.s.active && i.s.setDepth(i.s.y));
    this.guardian.s.setDepth(this.guardian.s.y);
    this.heroGlow.setDepth(h.y - 1);

    this.updateArea();
    this.updatePrompt();
  }

  updateArea() {
    const r = Math.floor(this.hero.y / TILE);
    let idx = 0;
    this.map.areas.forEach((a, i) => { if (r >= a.row) idx = i; });
    if (idx !== this.areaIdx) {
      this.areaIdx = idx;
      this.areaText.setText(this.map.areas[idx].name.toUpperCase());
      this.areaText.setAlpha(0);
      this.tweens.add({ targets: this.areaText, alpha: 1, duration: 600 });
    }
  }

  nearest() {
    const h = this.hero;
    const all = [...this.npcs.filter(n => !n.gone), ...this.signs, ...this.items.filter(i => !i.taken), ...this.tapes.filter(t => !t.gone), this.guardian];
    let best = null, bd = REACH;
    for (const e of all) {
      const d = Phaser.Math.Distance.Between(h.x, h.y, e.s.x, e.s.y);
      if (d < bd) { bd = d; best = e; }
    }
    return best;
  }

  updatePrompt() {
    const t = this.dialog.open || this.diary.open ? null : this.nearest();
    this.target = t;
    if (!t) { this.prompt.setVisible(false); this.actBtn.setVisible(false); return; }
    const label = t.kind === 'tape' ? (Run.active === 'solo' ? 'Taglia' : 'Guarda') : { item: 'Raccogli', sign: 'Guarda' }[t.kind] || 'Parla';
    this.prompt.setVisible(true).setText(label.toUpperCase()).setPosition(t.s.x, t.s.y - 46);
    this.actLabel.setText(label.toUpperCase());
    this.actBtn.setVisible(true);
  }

  // ---------------------------------------------------------------- azioni
  interact() {
    if (this.dialog.open || this.diary.open || this.leaving) return;
    const t = this.nearest();
    if (!t) return;
    unlockAudio();
    if (t.kind === 'npc') {
      const first = !this.talked.has(t.id);
      this.talked.add(t.id);
      if (first) { t.s.clearTint(); sfx.happy(); }
      this.dialog.show(first ? t.talk : t.again, () => {
        if (!first) return;
        this.gainXp(XP.talk, 'ascolto');
        if (t.note) Run.note(t.note);
        if (t.joins) this.recruit(t);
      });
    } else if (t.kind === 'tape') {
      this.tape(t);
    } else if (t.kind === 'item') {
      this.take(t);
    } else if (t.kind === 'sign') {
      const first = !this.talked.has(t.id);
      if (first) { this.talked.add(t.id); t.s.setVisible(false); }
      this.dialog.show(t.talk, () => {
        if (!first) return;
        this.gainXp(XP.sign, 'sguardo');
        Run.note(t.note || t.talk.map(l => l.text).join(' '));
      });
    } else if (t.kind === 'guardian') {
      const first = !this.talked.has(t.id);
      this.talked.add(t.id);
      if (first) { t.s.clearTint(); sfx.happy(); }
      const lines = first ? [...t.meet, ...t.ready] : t.ready;
      this.dialog.show(lines, action => {
        if (first) this.gainXp(XP.talk, 'ascolto');
        if (action === 'duel') this.startDuel();
      });
      if (first) this.objective.setText(`Trova i ${this.map.items.length} oggetti per il dono, poi torna da lui`);
    }
  }

  recruit(n) {
    if (!Run.recruit(n.hero)) return;
    n.gone = true;
    sfx.bossDown();
    this.gainXp(XP.recruit);
    // raggiunge il gruppo e diventa uno di quelli che seguono
    this.tweens.add({ targets: n.s, x: this.hero.x, y: this.hero.y, alpha: 0, duration: 500, onComplete: () => { n.s.destroy(); this.syncFollowers(); } });
    this.toast(`${HEROES[n.hero].short} si unisce`, `Nuovo dono: ${HEROES[n.hero].field.name}. Tocca i ritratti in basso o premi Q per cambiare guida.`);
    this.time.delayedCall(520, () => this.refreshParty());
    this.snapshot();
    Run.save();
  }

  tape(t) {
    const txts = this.map.tape;
    if (Run.active !== 'solo') {
      this.dialog.show(Run.party.includes('solo') ? txts.needSwitch : txts.locked);
      return;
    }
    t.gone = true;
    this.cut.add(t.id);
    this.setTile(t.c, t.r, '.');
    sfx.throw();
    this.tweens.add({ targets: t.s, scaleX: 0, angle: 40, alpha: 0, duration: 350, onComplete: () => t.s.destroy() });
    this.toast('Nastro tagliato', txts.cut);
    this.gainXp(XP.sign);
    this.snapshot();
    Run.save();
  }

  take(it) {
    it.taken = true;
    sfx.pickup();
    this.inv.add(it.id);
    this.tweens.add({ targets: [it.s, it.glow], alpha: 0, y: it.s.y - 30, duration: 400, onComplete: () => { it.s.destroy(); it.glow.destroy(); } });
    const slot = this.slots.find(s => s.id === it.id);
    slot.icon.setAlpha(1);
    slot.frame.setStrokeStyle(1, 0xe8c872, 1);
    this.tweens.add({ targets: slot.icon, scale: 1.1, duration: 150, yoyo: true });
    this.toast(it.name, it.text);
    this.gainXp(XP.item);
    Run.note(`${it.name}. ${it.text}`);
    this.snapshot();
    Run.save();
    if (this.inv.size === this.map.items.length) {
      this.time.delayedCall(2900, () => this.makeGift());
    }
  }

  makeGift(silent = false) {
    const g = this.map.gift;
    this.hasGift = true;
    this.slots.forEach(s => { s.icon.setAlpha(0.25); });
    const last = this.slots[this.slots.length - 1].frame;
    const x = last.x + 64;
    this.add.rectangle(x, 98, 38, 38, 0x000000, 0.35).setStrokeStyle(2, 0xe8c872, 1).setDepth(5052).setScrollFactor(0);
    const icon = this.add.image(x, 98, g.id).setScale(1).setDepth(5053).setScrollFactor(0);
    if (silent) return;
    sfx.bossDown();
    this.tweens.add({ targets: icon, scale: 1.3, duration: 400, yoyo: true });
    this.toast(g.name, g.text);
    this.gainXp(XP.gift);
    Run.note(`${g.name}: ${g.text}`);
    this.objective.setText(`Il dono è pronto. Torna da ${this.guardianName()}`);
    this.snapshot();
    Run.save();
  }

  startDuel() {
    this.leaving = true;
    this.snapshot();
    Run.save();
    fadeTo(this, 'play', { chapter: this.chapter, score: this.score, duel: true, giftComplete: this.hasGift });
  }
}
