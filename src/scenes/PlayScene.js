import { W, H, txt, title, vignette, FONT, SERIF, GOLD, fadeTo } from '../ui.js';
import { CHAPTERS, COLLEAGUES } from '../story.js';
import { DECOR_POOLS } from '../art.js';
import { MAPS } from '../maps.js';
import { Run } from '../state.js';
import { HEROES } from '../party.js';
import { heroKey } from '../diary.js';
import { sfx, playMusic, stopMusic, unlockAudio, toggleMute, isMuted } from '../audio.js';

const SCROLL = 170;          // velocità del pavimento (px/s)
const PLAYER_Y = 800;
const MAX_LIVES = 6;
// colore dei bordi (vignetta) per ogni tappa
const STAGE_VIG = ['8,16,40', '30,10,50', '10,40,70', '40,44,48', '40,14,4'];

// Ostacoli: movimento, velocità extra, raggio di collisione, scritta quando ti colpiscono
const HAZARDS = {
  shard: { move: 'sway', vy: 70, r: 15, cause: 'Scheggia di vetro!' },
  gear: { move: 'bounce', vy: 30, r: 17, cause: 'Ingranaggio!' },
  icicle: { move: 'straight', vy: 250, r: 13, cause: 'Ghiacciolo!' },
  wisp: { move: 'zig', vy: 60, r: 15, cause: 'Fuoco fatuo!' },
  crow: { move: 'zig', vy: 90, r: 16, cause: 'Cra cra!' },
  ember: { move: 'straight', vy: 230, r: 11, cause: 'Scotta!' },
  car: { move: 'straight', vy: 40, r: 20, cause: 'Fari abbaglianti!' },
  ice: { move: 'slip', vy: 0, r: 26, cause: 'Ghiaccio!' },
};

const rand = Phaser.Math.FloatBetween;
const pick = arr => arr[Math.floor(Math.random() * arr.length)];
const toMin = s => { const [h, m] = s.split(':').map(Number); return h * 60 + m; };
const fmtClock = m => `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(Math.floor(m % 60)).padStart(2, '0')}`;

export default class PlayScene extends Phaser.Scene {
  constructor() { super('play'); }

  init(data) {
    this.cfg = CHAPTERS[data.chapter - 1];
    this.duel = data.duel ? MAPS[data.chapter].guardian.duel : null;
    this.giftComplete = data.giftComplete !== false;
    this.startScore = data.score || 0;
    this.score = this.startScore;
    this.st = Run.stats();
    this.lives = this.st.luce;
    this.heroId = Run.party.includes(Run.active) ? Run.active : Run.party[0];
    this.lives += HEROES[this.heroId].duel.luce || 0;
    this.baseLives = this.lives;
    // la luce di Minimo, se l'hai incontrato in questo Canto: il primo colpo non toglie luce
    this.minimoGuard = Run.s.minimoLight === data.chapter;
    this.switchCd = 0;
    // speciali: si caricano colpendo, si usano con il bottone o con E/Spazio
    this.sp = 0;
    this.lockOthers = 0; // dopo l'Assolo di Solo, gli altri non possono usare lo speciale
    this.align = 0; this.freeze = 0; this.foresee = 0; this.regenT = 0;
    this.t = 0;
    this.phase = this.duel ? 'intro' : 'run';
    this.combo = 0;
    this.gifted = 0;
    this.hits = 0;
    this.fireCd = 0;
    this.invuln = 0;
    this.hitstop = 0;
    this.slow = 0;
    this.rapid = 0;
    this.shield = 0;
    this.paused = false;
    this.ended = false;
    this.walkerAcc = 0;
    this.hazardAcc = 0;
    this.pickupAcc = 4;
    this.mishapIdx = 0;
    this.blackout = 0;
    this.ents = [];        // nemici, ostacoli, bonus, proiettili del boss
    this.gifts = [];
    this.boss = null;
    this.keys = null;
  }

  create() {
    const cfg = this.cfg;
    this.cameras.main.fadeIn(300, 11, 26, 46);
    this.floor = this.add.tileSprite(0, 0, W, H, `floor${cfg.floor}`).setOrigin(0).setDepth(0);
    this.decor = [];
    for (let y = -100; y < H + 100; y += 170) this.spawnDecor(y);

    // la luce della Stella che il protagonista porta con sé
    this.glow = this.add.image(W / 2, PLAYER_Y, 'glow').setDepth(4).setBlendMode(Phaser.BlendModes.ADD).setAlpha(0.55);
    this.tweens.add({ targets: this.glow, scale: 1.12, alpha: 0.42, duration: 900, yoyo: true, repeat: -1, ease: 'Sine.inOut' });
    vignette(this, STAGE_VIG[cfg.floor], 0.8, 19);
    this.player = this.add.image(W / 2, PLAYER_Y, heroKey('tu')).setDepth(7);
    this.target = { x: W / 2, y: PLAYER_Y };
    this.shieldRing = this.add.circle(0, 0, 44).setStrokeStyle(4, 0x7cd1f9).setDepth(8).setVisible(false);

    // buio (imprevisto "blackout"): un'immagine nera con un buco attorno al giocatore
    if (!this.textures.exists('dark')) {
      const tex = this.textures.createCanvas('dark', 1300, 2100);
      const c = tex.getContext();
      c.fillStyle = 'rgba(5,8,15,0.94)';
      c.fillRect(0, 0, 1300, 2100);
      c.globalCompositeOperation = 'destination-out';
      const g = c.createRadialGradient(650, 1050, 60, 650, 1050, 190);
      g.addColorStop(0, 'rgba(0,0,0,1)');
      g.addColorStop(1, 'rgba(0,0,0,0)');
      c.fillStyle = g;
      c.fillRect(0, 0, 1300, 2100);
      tex.refresh();
    }
    if (!this.textures.exists('fog')) {
      const tex = this.textures.createCanvas('fog', 1300, 2100);
      const c = tex.getContext();
      c.fillStyle = 'rgba(200,205,210,0.93)';
      c.fillRect(0, 0, 1300, 2100);
      c.globalCompositeOperation = 'destination-out';
      const g = c.createRadialGradient(650, 1050, 50, 650, 1050, 230);
      g.addColorStop(0, 'rgba(0,0,0,1)');
      g.addColorStop(1, 'rgba(0,0,0,0)');
      c.fillStyle = g;
      c.fillRect(0, 0, 1300, 2100);
      tex.refresh();
    }
    this.dark = this.add.image(0, 0, 'dark').setDepth(20).setAlpha(0);

    this.makeHud();
    this.setupInput();

    this.sparks = this.add.particles(0, 0, 'px', {
      speed: { min: 80, max: 260 }, lifespan: 500, scale: { start: 1.6, end: 0 },
      tint: [0xffd23f, 0xffe58a, 0xffffff, 0xff9f1c], emitting: false,
    }).setDepth(9);
    this.hearts = this.add.particles(0, 0, 'heart', {
      speedY: { min: -160, max: -80 }, speedX: { min: -60, max: 60 }, lifespan: 800,
      scale: { start: 0.7, end: 0.2 }, alpha: { start: 1, end: 0 }, emitting: false,
    }).setDepth(9);

    playMusic(1 + (cfg.id - 1) * 0.04);
    if (this.duel) {
      this.progress.width = 160;
      this.time.delayedCall(500, () => this.startBoss());
    } else {
      this.banner(cfg.place, `${cfg.clockFrom} · mezzanotte si avvicina`);
    }
    this.events.once('shutdown', () => stopMusic());
  }

  // ---------------------------------------------------------------- input
  setupInput() {
    this.input.on('pointerdown', p => {
      unlockAudio();
      if (this.paused) return this.togglePause();
      this.drag = { px: p.x, py: p.y, x: this.target.x, y: this.target.y };
    });
    this.input.on('pointermove', p => {
      if (!this.drag || !p.isDown) return;
      this.target.x = this.drag.x + (p.x - this.drag.px) * 1.25;
      this.target.y = this.drag.y + (p.y - this.drag.py) * 1.25;
    });
    this.input.on('pointerup', () => { this.drag = null; });
    if (this.input.keyboard) {
      this.keys = this.input.keyboard.addKeys('UP,DOWN,LEFT,RIGHT,W,A,S,D,P,ESC');
      this.input.keyboard.on('keydown-P', () => this.togglePause());
      this.input.keyboard.on('keydown-ESC', () => this.togglePause());
      this.input.keyboard.on('keydown-Q', () => this.switchHero());
      this.input.keyboard.on('keydown-E', () => this.useSpecial());
      this.input.keyboard.on('keydown-SPACE', () => this.useSpecial());
    }
  }

  // cambio di guida durante il duello: ogni eroe combatte a modo suo
  switchHero() {
    if (this.paused || this.ended || Run.party.length < 2 || this.switchCd > 0) return;
    const p = Run.party;
    this.heroId = p[(p.indexOf(this.heroId) + 1) % p.length];
    Run.setActive(this.heroId);
    this.switchCd = 1;
    this.sparks.explode(14, this.player.x, this.player.y);
    sfx.blip();
    this.pop(this.player.x, this.player.y - 70, HEROES[this.heroId].duel.name, '#e8c872', 16);
    this.refreshSwitch();
  }

  // ---------------------------------------------------------------- speciali
  chargeSpecial(n) { if (!this.ended) this.sp = Math.min(1, this.sp + n); }

  specialBlocked() { return this.lockOthers > 0 && this.heroId !== 'solo'; }

  useSpecial() {
    if (this.paused || this.ended || this.sp < 1 || this.specialBlocked()) return;
    this.sp = 0;
    const h = HEROES[this.heroId];
    const { x, y } = this.player;
    this.banner(h.special.name, h.short);
    this.cameras.main.flash(200, 232, 200, 114);
    sfx.bossDown();
    const shots = this.ents.filter(e => e.kind === 'shot' || e.kind === 'puddle');
    const clear = () => shots.forEach(e => { this.sparks.explode(4, e.s.x, e.s.y); e.dead = true; });
    switch (h.special.id) {
      case 'allinea': // i colpi scattano sulla griglia: i varchi si vedono
        this.align = 5;
        shots.forEach(e => { e.s.x = Math.round((e.s.x - 45) / 90) * 90 + 45; e.vx = 0; });
        this.tweens.add({ targets: this.gridGfx, alpha: 1, duration: 200, yoyo: true, hold: 4600 });
        break;
      case 'assolo':
        clear();
        if (this.boss?.alive && !this.boss.entering) { this.boss.hp -= 5 * this.st.power; this.bossFill.width = (W - 72) * Math.max(0, this.boss.hp / this.boss.maxHp); if (this.boss.hp <= 0) this.defeatBoss(); }
        this.lockOthers = 8;
        this.pop(x, y - 90, 'Gli altri aspettano', '#9aa8b8', 14);
        break;
      case 'campione': this.foresee = 6; break;
      case 'topo': this.marked = 8; this.pop(x, y - 90, 'Punto debole', '#ffd23f', 14); break;
      case 'respira': this.freeze = 3.5; this.bubble.setPosition(x, y).setVisible(true).setScale(0.2); this.tweens.add({ targets: this.bubble, scale: 4, duration: 500 }); break;
      default: clear();
    }
  }

  updateSpecial(dt) {
    this.lockOthers = Math.max(0, this.lockOthers - dt);
    this.align = Math.max(0, this.align - dt);
    this.foresee = Math.max(0, this.foresee - dt);
    this.freeze = Math.max(0, this.freeze - dt);
    this.marked = Math.max(0, (this.marked || 0) - dt);
    if (this.boss?.s) this.boss.s.setTint(this.marked > 0 && !this.ended ? 0xffe9a8 : 0xffffff);
    if (this.freeze <= 0) this.bubble.setVisible(false);
    const hd = HEROES[this.heroId].duel;
    if (hd.regen) { this.regenT += dt; if (this.regenT >= hd.regen && this.shield <= 0) { this.regenT = 0; this.shield = 4; } }
    this.aura.setVisible(!!hd.aura && !this.ended).setPosition(this.player.x, this.player.y).setRadius(this.auraR());
    // traiettorie mostrate in anticipo
    const g = this.foreGfx.clear();
    if (this.foresee > 0) {
      g.lineStyle(2, 0xffd23f, 0.35);
      for (const e of this.ents) if (e.kind === 'shot' && (e.vx || e.vy)) g.lineBetween(e.s.x, e.s.y, e.s.x + e.vx * 1.6, e.s.y + e.vy * 1.6);
    }
    // bottone: arco che si riempie
    const a = this.spArc.clear();
    const blocked = this.specialBlocked();
    a.lineStyle(4, blocked ? 0x5a6478 : 0xe8c872, this.sp >= 1 && !blocked ? 1 : 0.6);
    a.beginPath(); a.arc(W - 60, H - 64, 36, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * this.sp); a.strokePath();
    this.spLabel.setText(blocked ? 'ASPETTA' : HEROES[this.heroId].special.name.toUpperCase()).setColor(this.sp >= 1 && !blocked ? '#e8c872' : '#7d8aa0');
  }

  auraR() {
    const hd = HEROES[this.heroId].duel;
    return (hd.aura || 0) * (Run.party.includes('sigma') && this.heroId === 'maris' ? 1.3 : 1);
  }

  // rallentamenti dei colpi nemici: Respira li ferma, Allinea li frena, l'aura di Maris li calma
  timeFactor(e) {
    if (e.kind !== 'shot' && e.kind !== 'hazard' && e.kind !== 'puddle') return 1;
    if (this.freeze > 0) return 0;
    let f = this.align > 0 ? 0.35 : 1;
    const R = this.auraR();
    if (R && Phaser.Math.Distance.Between(e.s.x, e.s.y, this.player.x, this.player.y) < R) f *= 0.45;
    return f;
  }

  refreshSwitch() {
    if (!this.switchBtn) return;
    const p = Run.party;
    const next = p[(p.indexOf(this.heroId) + 1) % p.length];
    this.switchImg.setTexture(heroKey(next));
    this.switchLabel.setText(HEROES[this.heroId].duel.name.toUpperCase());
  }

  togglePause() {
    if (this.ended) return;
    this.paused = !this.paused;
    this.pauseLayer.setVisible(this.paused);
  }

  // ---------------------------------------------------------------- HUD
  makeHud() {
    const d = 30;
    const bar = this.add.graphics().setDepth(d);
    bar.fillGradientStyle(0x05080f, 0x05080f, 0x05080f, 0x05080f, 0.85, 0.85, 0, 0);
    bar.fillRect(0, 0, W, 120);
    this.heartIcons = [];
    for (let i = 0; i < MAX_LIVES; i++) this.heartIcons.push(this.add.image(28 + i * 26, 30, 'flame').setDepth(d + 1));
    txt(this, 20, 56, 'LUCE', 11, '#7d8aa0').setOrigin(0, 0.5).setDepth(d + 1).setLetterSpacing(2);
    this.clockText = title(this, W / 2, 30, this.cfg.clockFrom, 26, GOLD).setDepth(d + 1);
    this.scoreText = txt(this, W - 56, 30, '0', 20, '#e8edf4').setOrigin(1, 0.5).setDepth(d + 1);
    this.comboText = txt(this, W - 56, 56, '', 13, GOLD).setOrigin(1, 0.5).setDepth(d + 1);
    this.add.rectangle(W / 2, 60, 160, 2, 0xffffff, 0.15).setDepth(d + 1);
    this.progress = this.add.rectangle(W / 2 - 80, 60, 0, 2, 0xe8c872).setOrigin(0, 0.5).setDepth(d + 2);
    this.powerText = txt(this, W / 2, 96, '', 13, '#e8edf4').setDepth(d + 1).setLetterSpacing(1);

    const pauseBtn = this.add.container(W - 24, 30).setDepth(d + 2);
    pauseBtn.add([this.add.rectangle(-4, 0, 3, 14, 0xcfd8e3), this.add.rectangle(4, 0, 3, 14, 0xcfd8e3)]);
    const hit = this.add.rectangle(W - 24, 30, 44, 44, 0x000000, 0.001).setDepth(d + 3).setInteractive({ useHandCursor: true });
    hit.on('pointerdown', (p, x, y, e) => { e.stopPropagation(); this.togglePause(); });

    if (Run.party.length > 1) {
      this.switchBtn = this.add.circle(56, H - 64, 34, 0x05080f, 0.75).setStrokeStyle(2, 0xe8c872, 0.8).setDepth(d + 2).setInteractive({ useHandCursor: true });
      this.switchImg = this.add.image(56, H - 62, 'hero').setScale(0.8).setDepth(d + 3);
      this.switchLabel = txt(this, 100, H - 64, '', 11, '#9aa8b8').setOrigin(0, 0.5).setDepth(d + 3).setLetterSpacing(1);
      txt(this, 56, H - 112, 'CAMBIA · Q', 10, '#7d8aa0').setDepth(d + 3).setLetterSpacing(1);
      this.switchBtn.on('pointerdown', (p, x, y, e) => { e.stopPropagation(); this.switchHero(); });
      this.refreshSwitch();
    }

    this.spBtn = this.add.circle(W - 60, H - 64, 36, 0x05080f, 0.75).setStrokeStyle(1, 0xe8c872, 0.4).setDepth(d + 2).setInteractive({ useHandCursor: true });
    this.spArc = this.add.graphics().setDepth(d + 3);
    this.spLabel = txt(this, W - 60, H - 64, '', 9, '#9aa8b8', { wordWrap: { width: 64 } }).setDepth(d + 3).setLetterSpacing(1);
    txt(this, W - 60, H - 114, 'SPECIALE · E', 10, '#7d8aa0').setDepth(d + 3).setLetterSpacing(1);
    this.spBtn.on('pointerdown', (p, x, y, e) => { e.stopPropagation(); this.useSpecial(); });
    this.foreGfx = this.add.graphics().setDepth(5);
    this.gridGfx = this.add.graphics().setDepth(5).setAlpha(0);
    for (let x = 45; x < W; x += 90) this.gridGfx.lineStyle(1, 0xe8c872, 0.35).lineBetween(x, 120, x, H);
    this.bubble = this.add.circle(0, 0, 140, 0x7cd1f9, 0.08).setStrokeStyle(2, 0x7cd1f9, 0.5).setDepth(6).setVisible(false);
    this.aura = this.add.circle(0, 0, 120, 0x7cd1f9, 0.04).setStrokeStyle(1, 0x7cd1f9, 0.25).setDepth(5).setVisible(false);

    this.pauseLayer = this.add.container(0, 0).setDepth(60).setVisible(false);
    const bg = this.add.rectangle(0, 0, W, H, 0x05080f, 0.88).setOrigin(0);
    const t = title(this, W / 2, H / 2 - 120, 'Pausa', 44, GOLD);
    const t2 = txt(this, W / 2, H / 2 - 62, 'Tocca lo schermo per riprendere', 15, '#9aa8b8', { fontStyle: 'italic 400' });
    const mute = title(this, W / 2, H / 2 + 30, isMuted() ? 'Audio: no' : 'Audio: sì', 18, '#e8edf4').setInteractive({ useHandCursor: true });
    mute.on('pointerdown', (p, x, y, e) => { e.stopPropagation(); mute.setText(toggleMute() ? 'AUDIO: NO' : 'AUDIO: SÌ'); });
    const quit = title(this, W / 2, H / 2 + 90, 'Torna al titolo', 18, '#9aa8b8').setInteractive({ useHandCursor: true });
    quit.on('pointerdown', (p, x, y, e) => { e.stopPropagation(); this.ended = true; fadeTo(this, 'title'); });
    this.pauseLayer.add([bg, t, t2, mute, quit]);
    this.refreshHud();
  }

  refreshHud() {
    this.heartIcons.forEach((h, i) => {
      h.setAlpha(i < this.lives ? 1 : 0.18).setVisible(i < Math.max(this.baseLives, this.lives));
    });
    this.scoreText.setText(this.score.toLocaleString('it-IT'));
    this.comboText.setText(this.mult() > 1 ? `×${this.mult()}` : '');
  }

  mult() { return Math.min(5, 1 + Math.floor(this.combo / 3)); }

  addScore(n, x, y) {
    const v = n * this.mult();
    this.score += v;
    if (x !== undefined) this.pop(x, y, `${v}`, GOLD, 15);
    this.refreshHud();
  }

  pop(x, y, s, color = '#fff', size = 16) {
    const t = txt(this, x, y, s, size, color).setDepth(25);
    this.tweens.add({ targets: t, y: y - 44, alpha: 0, duration: 900, ease: 'Cubic.out', onComplete: () => t.destroy() });
  }

  // Cartiglio elegante al centro: titolo in Cinzel tra due fili dorati.
  banner(head, sub = '', color = GOLD) {
    const c = this.add.container(W / 2, 360).setDepth(40).setAlpha(0);
    const t = title(this, 0, -8, head, 24, color, { wordWrap: { width: W - 80 } });
    const parts = [this.add.rectangle(0, -44, 0, 1, 0xe8c872, 0.8), t, this.add.rectangle(0, 44, 0, 1, 0xe8c872, 0.8)];
    if (sub) parts.push(txt(this, 0, 26, sub, 15, '#cfd8e3', { fontStyle: 'italic 400' }));
    c.add(parts);
    this.tweens.add({ targets: [parts[0], parts[2]], width: 220, duration: 500, ease: 'Cubic.out' });
    this.tweens.chain({
      targets: c,
      tweens: [
        { alpha: 1, y: 350, duration: 350, ease: 'Cubic.out' },
        { alpha: 1, duration: 1500 },
        { alpha: 0, y: 340, duration: 500 },
      ],
      onComplete: () => c.destroy(),
    });
  }

  // ---------------------------------------------------------------- spawn
  spawnDecor(y) {
    const pool = DECOR_POOLS[this.cfg.floor];
    for (const side of [0, 1]) {
      if (Math.random() < 0.25) continue;
      const key = pick(pool);
      const img = this.add.image(side ? W - 34 : 34, y + rand(-30, 30), key).setDepth(1).setAlpha(0.9);
      if (side) img.setFlipX(true);
      this.decor.push(img);
    }
  }

  ent(key, x, y, props) {
    const s = this.add.image(x, y, key).setDepth(5);
    const e = Object.assign({ s, vx: 0, vy: SCROLL, r: 18, kind: 'hazard', t: 0 }, props);
    this.ents.push(e);
    return e;
  }

  spawnWalker(id, x = rand(70, W - 70), y = -40) {
    const c = COLLEAGUES[id];
    const e = this.ent(`col_${id}`, x, y, {
      kind: 'walker', id, hp: 2 + Math.floor(this.cfg.id / 2), vy: SCROLL * 0.55 + this.cfg.id * 6, r: 22,
      home: 35 + this.cfg.id * 5, talkIn: rand(0.3, 1.5), line: pick(c.lines),
    });
    e.s.setTint(0x8890a8); // "spento": la scintilla lo riaccende
    return e;
  }

  spawnHazard(type, x, y = -30) {
    x = x ?? rand(50, W - 50);
    const H_ = HAZARDS[type];
    if (!H_) return null;
    const e = this.ent(type, x, y, { vy: SCROLL + H_.vy, r: H_.r, cause: H_.cause });
    if (H_.move === 'sway') e.sway = rand(1.5, 3);
    if (H_.move === 'bounce') { e.vx = pick([-1, 1]) * rand(90, 150); e.spin = rand(2, 5); }
    if (H_.move === 'zig') { e.vx = pick([-1, 1]) * 170; e.zig = 0.6; }
    if (H_.move === 'slip') { e.kind = 'puddle'; e.vy = SCROLL; }
    return e;
  }

  spawnPickup() {
    const type = pick(this.lives < 3 ? ['panettone', 'panettone', 'tazza', 'star'] : ['tazza', 'star', 'panettone', 'tazza', 'star']);
    const e = this.ent(type, rand(80, W - 80), -30, { kind: 'pickup', type, vy: SCROLL + 20, r: 24 });
    this.tweens.add({ targets: e.s, scale: 1.2, duration: 300, yoyo: true, repeat: -1 });
  }

  // ---------------------------------------------------------------- imprevisti
  startMishap(m) {
    sfx.alarm();
    this.cameras.main.flash(150, 255, 210, 63);
    this.banner(m.title, '', '#f2a65a');
    const go = (n, every, fn) => this.time.addEvent({ delay: every, repeat: n - 1, callback: fn });
    switch (m.type) {
      case 'burst': { // getto laterale
        const side = pick([0, 1]);
        go(16, 180, () => {
          const p = this.spawnHazard(m.key, side ? W - 20 : 20, rand(-30, 60));
          if (p) { p.vx = (side ? -1 : 1) * rand(120, 300); p.sway = 0; }
        });
        break;
      }
      case 'storm':
        go(22, 170, () => this.spawnHazard(m.key === 'crow' ? 'crow' : m.key, rand(40, W - 40)));
        break;
      case 'swarm':
        go(7, 380, () => { const e = this.spawnHazard(m.key); if (e) { e.vx = pick([-1, 1]) * 170; e.zig = 0.6; } });
        break;
      case 'wall': {
        let gap = Phaser.Math.Between(1, 4);
        go(3, 1500, () => {
          for (let i = 0; i < 6; i++) {
            if (i === gap || i === gap + 1) continue;
            const e = this.spawnHazard(m.key, 45 + i * 90, -30);
            if (e) { e.vx = 0; e.spin = 0; e.zig = 0; e.sway = 0; e.vy = SCROLL + 20; }
          }
          gap = Phaser.Math.Clamp(gap + pick([-2, -1, 1, 2]), 0, 4);
        });
        break;
      }
      case 'queue': {
        const ids = this.cfg.walkers;
        go(2, 1700, () => {
          const gap = Phaser.Math.Between(0, 4);
          for (let i = 0; i < 5; i++) {
            if (i === gap) continue;
            const w = this.spawnWalker(pick(ids), 60 + i * 105, -40);
            w.home = 0; w.hp = 1; w.vy = SCROLL * 0.7;
          }
        });
        break;
      }
      case 'dark':
        this.dark.setTexture(m.color === 'fog' ? 'fog' : 'dark');
        this.blackout = 7;
        break;
      default: break;
    }
  }

  // ---------------------------------------------------------------- boss
  startBoss() {
    this.phase = 'boss';
    const b = this.duel
      ? { id: this.cfg.boss.id, hp: this.duel.hp, pattern: this.duel.phases[0].pattern, minions: this.duel.minions, phases: this.duel.phases }
      : this.cfg.boss;
    const c = COLLEAGUES[b.id];
    this.boss = {
      ...b, name: c.name, lines: b.phases ? b.phases[0].lines : c.lines, phaseIdx: 0, maxHp: b.hp, t: 0, cd: 2.2, cd2: 4, step: 0,
      s: this.add.image(W / 2, -120, `boss_${b.id}`).setDepth(6), alive: true, entering: true,
    };
    this.tweens.add({ targets: this.boss.s, y: 210, duration: 1400, ease: 'Back.out', onComplete: () => { this.boss.entering = false; } });
    this.banner(c.name, `«${c.lines[0]}»`);
    this.bossBar = this.add.container(0, 0).setDepth(31);
    this.bossBar.add([
      title(this, W / 2, 118, c.name, 13, '#cfd8e3'),
      this.add.rectangle(W / 2, 136, W - 72, 3, 0xffffff, 0.12),
      this.bossFill = this.add.rectangle(36, 136, W - 72, 3, 0xe8c872).setOrigin(0, 0.5),
    ]);
  }

  bossShoot(kind) {
    const b = this.boss;
    const { x, y } = b.s;
    const aim = Phaser.Math.Angle.Between(x, y, this.player.x, this.player.y);
    const shot = (key, ang, speed, props = {}) => this.ent(key, x, y + 40, {
      kind: 'shot', vx: Math.cos(ang) * speed, vy: Math.sin(ang) * speed, r: 15, cause: pick(b.lines), ...props,
    });
    switch (kind) {
      case 'aimed': { // il tormentone come proiettile
        const line = pick(b.lines);
        const t = this.add.text(x, y + 60, `«${line}»`, {
          fontFamily: FONT, fontSize: '18px', fontStyle: 'italic 600', color: '#f2d38a',
          backgroundColor: 'rgba(5,8,15,0.85)', padding: { x: 12, y: 7 },
        }).setOrigin(0.5).setDepth(8);
        const sp = 190 + this.cfg.id * 12;
        this.ents.push({ s: t, kind: 'shot', vx: Math.cos(aim) * sp, vy: Math.sin(aim) * sp, r: 0, box: true, cause: line, t: 0 });
        if (b.hp < b.maxHp / 2) [-0.35, 0.35].forEach(o => shot(this.cfg.shot, aim + o, 220));
        break;
      }
      case 'spread':
        for (let i = -2; i <= 2; i++) shot(this.cfg.shot, Math.PI / 2 + i * 0.28, 210);
        break;
      case 'walls': {
        const gap = Phaser.Math.Between(0, 4);
        for (let i = 0; i < 6; i++) if (i !== gap && i !== gap + 1) this.ent(this.cfg.shot, 45 + i * 90, 160, { kind: 'shot', vy: 200, r: 16, cause: pick(b.lines) });
        break;
      }
      case 'glyphs': { // lettere che ruotano, a ventaglio verso di te
        b.step++;
        if (b.step % 3 === 0) { this.bossShoot('aimed'); break; }
        for (const o of [-0.28, 0, 0.28]) this.glyph(x, y + 40, aim + o, 210 + this.cfg.id * 10);
        break;
      }
      case 'grid': { // la griglia: righe di lettere con un varco, e trappole d'inchiostro
        b.step++;
        const g = this.add.graphics().setDepth(3);
        g.lineStyle(1, 0xe8c872, 0.35);
        for (let gx = 45; gx < W; gx += 90) g.lineBetween(gx, 150, gx, H);
        for (let gy = 150; gy < H; gy += 90) g.lineBetween(0, gy, W, gy);
        this.tweens.add({ targets: g, alpha: 0, duration: 700, onComplete: () => g.destroy() });
        const gap = Phaser.Math.Between(0, 4);
        this.time.delayedCall(350, () => {
          for (let i = 0; i < 6; i++) if (i !== gap && i !== gap + 1) this.glyph(45 + i * 90, 170, Math.PI / 2, 230, true);
        });
        if (b.step % 2 === 0) this.ent('ink', rand(80, W - 80), 200, { kind: 'puddle', vy: SCROLL * 0.9, r: 30 });
        if (b.step % 3 === 0) this.bossShoot('aimed');
        break;
      }
      case 'ink': { // l'inchiostro cola e macchia lo schermo; le tacche lo raccolgono
        b.step++;
        for (let i = 0; i < 3; i++) {
          const dx = rand(40, W - 40);
          this.ent('drop', dx, 150, { kind: 'shot', vy: 260 + rand(0, 80), r: 12, cause: pick(b.lines) });
        }
        if (b.step % 2 === 0) this.blot();
        if (b.step % 4 === 0) this.cleanBlots();
        if (b.step % 3 === 0) this.glyph(x, y + 40, aim, 240);
        break;
      }
      case 'rain':
        for (let i = 0; i < 6; i++) this.time.delayedCall(i * 120, () => this.ent(this.cfg.shot, rand(40, W - 40), 100, { kind: 'shot', vy: 330, r: 15, cause: pick(b.lines) }));
        break;
      default: break;
    }
  }

  // macchia d'inchiostro sullo schermo (oscura una zona)
  blot() {
    this.blots = this.blots || [];
    const b = this.add.image(rand(60, W - 60), rand(300, H - 140), 'blot').setScale(rand(0.9, 1.5)).setAlpha(0).setDepth(18).setAngle(rand(0, 360));
    this.tweens.add({ targets: b, alpha: 0.82, duration: 300 });
    this.blots.push(b);
  }

  // le tacche raccolgono l'inchiostro: lo schermo torna nitido
  cleanBlots() {
    if (!this.blots?.length) return;
    this.pop(W / 2, 220, '«Per questo esistono le tacche.»', '#cfd8e3', 15);
    this.tweens.add({ targets: this.blots, alpha: 0, scale: 0.5, duration: 700, onComplete: (t, targets) => targets.forEach(o => o.destroy()) });
    this.blots = [];
  }

  glyph(x, y, ang, speed, still = false) {
    const ch = pick(['g', '&', 'Q', 'R', 'a', 'ß', 'G', 'ﬁ']);
    const t = this.add.text(x, y, ch, { fontFamily: SERIF, fontSize: '34px', fontStyle: '700', color: '#e8c872' })
      .setOrigin(0.5).setDepth(8);
    t.setShadow(0, 0, 'rgba(232,200,114,0.8)', 10, false, true);
    this.ents.push({
      s: t, kind: 'shot', vx: Math.cos(ang) * speed, vy: Math.sin(ang) * speed, r: 14, t: 0,
      spin: still ? 0 : rand(3, 6), cause: pick(this.boss.lines),
    });
  }

  updateBoss(dt) {
    const b = this.boss;
    if (!b || !b.alive || b.entering) return;
    b.t += dt;
    const rage = 1 + (1 - b.hp / b.maxHp) * 0.6;
    b.s.x = W / 2 + Math.sin(b.t * 0.9 * rage) * 170;
    b.s.y = 210 + Math.sin(b.t * 1.7) * 18;
    // cambio di fase (duelli)
    const nextPhase = b.phases?.[b.phaseIdx + 1];
    if (nextPhase && b.hp / b.maxHp <= nextPhase.at) {
      b.phaseIdx++;
      b.pattern = nextPhase.pattern;
      b.lines = nextPhase.lines;
      b.cd = 1.6;
      this.cameras.main.flash(300, 232, 200, 114);
      this.cameras.main.shake(300, 0.008);
      this.ents.forEach(e => { if (e.kind === 'shot') { this.sparks.explode(3, e.s.x, e.s.y); e.dead = true; } });
      this.invuln = Math.max(this.invuln, 1);
      if (nextPhase.title) this.banner(nextPhase.title, `«${pick(b.lines)}»`);
      sfx.alarm();
    }
    b.cd -= dt * rage;
    if (b.cd <= 0) {
      let p = b.pattern === 'mix' ? ['aimed', 'spread', 'walls', 'rain'][b.step++ % 4] : b.pattern;
      if (p === 'glyphs' && b.step % 4 === 3) p = 'grid'; // il Rigore: ogni tanto l'arena scatta sulla griglia
      this.bossShoot(p);
      const own = p === 'glyphs' || p === 'grid' || p === 'ink';
      if (!own && b.pattern !== 'aimed') this.bossShoot('aimed');
      b.cd = { mix: 1.7, glyphs: 1.25, grid: 1.9, ink: 1.15 }[b.pattern] ?? 2.0;
    }
    if (b.minions === false) return;
    b.cd2 -= dt;
    if (b.cd2 <= 0) { // chiama rinforzi
      b.cd2 = 5;
      this.spawnWalker(pick(this.cfg.walkers), b.s.x, b.s.y + 40);
    }
  }

  defeatBoss() {
    const b = this.boss;
    b.alive = false;
    this.phase = 'win';
    this.ended = true;
    sfx.bossDown();
    this.hitstop = 0.25;
    this.cameras.main.shake(400, 0.015);
    this.cameras.main.flash(300, 255, 255, 255);
    for (let i = 0; i < 6; i++) this.time.delayedCall(i * 120, () => this.sparks.explode(30, b.s.x + rand(-50, 50), b.s.y + rand(-50, 50)));
    this.hearts.explode(16, b.s.x, b.s.y);
    this.addScore(2000, b.s.x, b.s.y - 80);
    this.bossBar.destroy();
    // tutto il resto sparisce in festa
    this.ents.forEach(e => { if (e.kind !== 'decor') { this.sparks.explode(4, e.s.x, e.s.y); e.dead = true; } });
    this.tweens.add({ targets: b.s, angle: 360, scale: 1.2, duration: 900 });
    this.time.delayedCall(700, () => this.banner('Riacceso', `${b.name} ti lascia passare`));
    this.clockText.setText(this.cfg.clockTo);
    this.time.delayedCall(2600, () => fadeTo(this, 'result', {
      chapter: this.cfg.id, score: this.score, startScore: this.startScore, win: true, gifted: this.gifted, hits: this.hits, duel: !!this.duel, giftComplete: this.giftComplete,
    }));
  }

  // ---------------------------------------------------------------- danni
  hurt(cause) {
    if (this.invuln > 0 || this.ended) return;
    if (this.shield > 0) {
      this.shield = 0;
      this.invuln = 0.8;
      this.pop(this.player.x, this.player.y - 60, 'Lo scudo regge', '#7cd1f9');
      sfx.hit();
      return;
    }
    if (this.minimoGuard) {
      this.minimoGuard = false;
      this.invuln = 1.2;
      this.pop(this.player.x, this.player.y - 60, 'Una piccola luce', '#e8c872');
      sfx.hit();
      return;
    }
    this.lives--;
    this.hits++;
    this.combo = 0;
    this.invuln = 1.6;
    this.hitstop = 0.09;
    sfx.hurt();
    this.cameras.main.shake(220, 0.012);
    this.cameras.main.flash(120, 214, 40, 57);
    this.pop(this.player.x, this.player.y - 70, cause || '', '#f2a65a', 17);
    this.refreshHud();
    if (this.lives <= 0) this.lose();
  }

  lose() {
    this.ended = true;
    this.phase = 'lose';
    stopMusic();
    sfx.lose();
    this.tweens.add({ targets: this.player, angle: 90, alpha: 0.4, duration: 600 });
    this.banner('La luce si spegne', 'La tappa ricomincia', '#cfd8e3');
    this.time.delayedCall(2200, () => fadeTo(this, 'result', {
      chapter: this.cfg.id, score: this.score, startScore: this.startScore, win: false, gifted: this.gifted, hits: this.hits, duel: !!this.duel, giftComplete: this.giftComplete,
    }));
  }

  // ---------------------------------------------------------------- loop
  update(time, delta) {
    if (this.paused) return;
    let dt = Math.min(delta, 50) / 1000;
    if (this.hitstop > 0) { this.hitstop -= dt; return; }
    if (this.phase === 'win' || this.phase === 'lose') dt *= 0.35;

    this.movePlayer(dt);
    this.floor.tilePositionY -= SCROLL * dt;
    this.updateDecor(dt);

    if (!this.ended) {
      this.updateTimers(dt);
      this.updateSpecial(dt);
      this.fire(dt);
    }
    if (this.phase === 'run') this.runDirector(dt);
    if (this.phase === 'boss') this.updateBoss(dt);
    this.updateEnts(dt);
    this.updateGifts(dt);
    if (!this.ended) this.collide();
    this.updateClock();
  }

  movePlayer(dt) {
    if (this.ended) return;
    const k = this.keys;
    if (k) {
      const sp = 480 * dt * (HEROES[this.heroId].duel.move || 1);
      if (k.LEFT.isDown || k.A.isDown) this.target.x -= sp;
      if (k.RIGHT.isDown || k.D.isDown) this.target.x += sp;
      if (k.UP.isDown || k.W.isDown) this.target.y -= sp;
      if (k.DOWN.isDown || k.S.isDown) this.target.y += sp;
    }
    this.target.x = Phaser.Math.Clamp(this.target.x, 30, W - 30);
    this.target.y = Phaser.Math.Clamp(this.target.y, 420, H - 50);
    const follow = (this.slow > 0 ? 6 : 18) * (HEROES[this.heroId].duel.move || 1);
    const p = this.player;
    const dx = this.target.x - p.x;
    p.x += dx * Math.min(1, follow * dt);
    p.y += (this.target.y - p.y) * Math.min(1, follow * dt);
    p.angle = Phaser.Math.Clamp(dx * 0.3, -14, 14);
    p.setAlpha(this.invuln > 0 ? (Math.floor(this.invuln * 12) % 2 ? 0.3 : 1) : 1);
    this.shieldRing.setVisible(this.shield > 0).setPosition(p.x, p.y);
    this.glow.setPosition(p.x, p.y);
    if (this.blackout > 0 || this.dark.alpha > 0) this.dark.setPosition(p.x, p.y);
  }

  updateTimers(dt) {
    this.invuln = Math.max(0, this.invuln - dt);
    this.slow = Math.max(0, this.slow - dt);
    this.rapid = Math.max(0, this.rapid - dt);
    this.switchCd = Math.max(0, this.switchCd - dt);
    this.shield = Math.max(0, this.shield - dt);
    if (this.blackout > 0) {
      this.blackout -= dt;
      this.dark.alpha = Math.min(1, this.dark.alpha + dt * 3);
    } else if (this.dark.alpha > 0) this.dark.alpha = Math.max(0, this.dark.alpha - dt * 2);
    const parts = [];
    if (this.rapid > 0) parts.push(`CIOCCOLATA CALDA ${Math.ceil(this.rapid)}`);
    if (this.shield > 0) parts.push(`SCUDO DI COMETA ${Math.ceil(this.shield)}`);
    if (this.slow > 0) parts.push('GHIACCIO');
    this.powerText.setText(parts.join('   '));
  }

  fire(dt) {
    this.fireCd -= dt;
    if (this.fireCd > 0) return;
    const hd = HEROES[this.heroId].duel;
    this.fireCd = this.rapid > 0 ? hd.cd * 0.45 : hd.cd;
    const { x, y } = this.player;
    let angles = hd.spread === 'random' ? [rand(-0.32, 0.32), rand(-0.32, 0.32), rand(-0.1, 0.1)] : hd.spread;
    if (this.rapid > 0 && angles.length === 1) angles = [-0.18, 0, 0.18];
    const speed = hd.shot === 'glifo' ? 520 : 640;
    const critP = (hd.crit || 0) + (hd.crit && Run.party.includes('maris') ? 0.1 : 0);
    for (const a of angles) {
      const g = this.add.image(x, y - 34, hd.shot).setDepth(6);
      const crit = Math.random() < critP;
      if (crit) g.setScale(1.6);
      this.gifts.push({ s: g, vx: Math.sin(a) * speed, vy: -Math.cos(a) * speed, dmg: hd.dmg * this.st.power * (crit ? 3 : 1), crit, pierce: !!hd.pierce, homing: !!hd.homing, mark: !!hd.mark, spin: hd.shot === 'spark' });
    }
    sfx.throw();
  }

  runDirector(dt) {
    const cfg = this.cfg;
    this.t += dt;
    const ramp = 1 + this.t / cfg.length * 0.6;
    this.walkerAcc += dt * ramp;
    this.hazardAcc += dt * ramp;
    this.pickupAcc -= dt;
    if (this.walkerAcc >= cfg.walkerRate) { this.walkerAcc = rand(-0.4, 0.3); this.spawnWalker(pick(cfg.walkers)); }
    if (this.hazardAcc >= cfg.hazardRate) { this.hazardAcc = rand(-0.3, 0.2); this.spawnHazard(pick(cfg.hazards)); }
    if (this.pickupAcc <= 0) { this.pickupAcc = rand(8, 12); this.spawnPickup(); }
    const m = cfg.mishaps[this.mishapIdx];
    if (m && this.t >= m.at) { this.mishapIdx++; this.startMishap(m); }
    this.progress.width = 220 * Math.min(1, this.t / cfg.length);
    if (this.t >= cfg.length) this.startBoss();
  }

  updateClock() {
    const a = toMin(this.cfg.clockFrom);
    const b = toMin(this.cfg.clockTo);
    let f = Math.min(1, this.t / this.cfg.length) * 0.85;
    if (this.boss) f = 0.85 + 0.15 * (1 - this.boss.hp / this.boss.maxHp);
    if (this.phase !== 'win') this.clockText.setText(fmtClock(a + (b - a) * f));
  }

  updateDecor(dt) {
    let minY = Infinity;
    for (const d of this.decor) { d.y += SCROLL * dt; minY = Math.min(minY, d.y); }
    this.decor = this.decor.filter(d => { if (d.y > H + 120) { d.destroy(); return false; } return true; });
    if (minY > -60) this.spawnDecor(minY - 170);
  }

  updateEnts(dt) {
    const p = this.player;
    for (const e of this.ents) {
      e.t += dt;
      if (e.kind === 'walker' && !e.happy) {
        const dir = Math.sign(p.x - e.s.x);
        e.vx = dir * e.home;
        e.talkIn -= dt;
        if (e.talkIn <= 0 && e.s.y > 60 && e.s.y < 600) { e.talkIn = 99; this.say(e); }
        e.s.setFlipX(dir < 0);
        e.s.y += Math.sin(e.t * 14) * 0.6; // camminata
      }
      if (e.sway) e.vx = Math.sin(e.t * e.sway) * 120;
      if (e.zig) { e.zig -= dt; if (e.zig <= 0) { e.zig = 0.6; e.vx *= -1; } e.s.angle = Math.sin(e.t * 40) * 12; }
      if (e.spin) e.s.angle += e.spin * 60 * dt;
      if (e.kind === 'hazard' && e.vx && (e.s.x < 30 || e.s.x > W - 30)) { e.vx = -e.vx; e.s.x = Phaser.Math.Clamp(e.s.x, 30, W - 30); }
      if (e.sway && e.kind === 'hazard') e.s.angle = Math.sin(e.t * 3) * 25;
      const tf = this.timeFactor(e);
      e.s.x += e.vx * dt * tf;
      e.s.y += e.vy * dt * tf;
      if (e.bubble) e.bubble.setPosition(e.s.x, e.s.y - 50);
      if (e.s.y > H + 80 || e.s.y < -200 || e.s.x < -150 || e.s.x > W + 150) e.dead = true;
    }
    this.ents = this.ents.filter(e => {
      if (!e.dead) return true;
      e.bubble?.destroy();
      e.s.destroy();
      return false;
    });
  }

  say(e) {
    const t = this.add.text(e.s.x, e.s.y - 50, e.line, {
      fontFamily: FONT, fontSize: '14px', fontStyle: 'italic 400', color: '#e8edf4', backgroundColor: 'rgba(5,8,15,0.75)', padding: { x: 8, y: 4 },
    }).setOrigin(0.5).setDepth(8);
    e.bubble = t;
    this.time.delayedCall(1600, () => { if (e.bubble === t) { t.destroy(); e.bubble = null; } });
  }

  updateGifts(dt) {
    for (const g of this.gifts) {
      if (g.homing) {
        // le note di Solo curvano da sole verso il bersaglio
        const b = this.boss?.alive ? this.boss.s : this.ents.find(e => e.kind === 'walker' && !e.happy && e.s.y < g.s.y)?.s;
        if (b) {
          const want = Math.atan2(b.y - g.s.y, b.x - g.s.x), cur = Math.atan2(g.vy, g.vx);
          const na = cur + Phaser.Math.Clamp(Phaser.Math.Angle.Wrap(want - cur), -4 * dt, 4 * dt);
          const sp = Math.hypot(g.vx, g.vy);
          g.vx = Math.cos(na) * sp; g.vy = Math.sin(na) * sp;
          g.s.rotation = na + Math.PI / 2;
        }
      }
      g.s.x += g.vx * dt;
      g.s.y += g.vy * dt;
      if (g.spin) g.s.angle += 600 * dt;
      if (g.s.y < 90) g.dead = true;
      if (g.dead) continue;
      for (const e of this.ents) {
        if (e.kind !== 'walker' || e.happy || e.dead) continue;
        if (g.hitList?.has(e)) continue;
        if (Math.abs(e.s.x - g.s.x) < 28 && Math.abs(e.s.y - g.s.y) < 36) {
          if (g.pierce) (g.hitList ||= new Set()).add(e); else g.dead = true;
          this.giftWalker(e, g.dmg);
          if (!g.pierce) break;
        }
      }
      const b = this.boss;
      if (!g.dead && b && b.alive && !b.entering && Math.abs(b.s.x - g.s.x) < 44 && Math.abs(b.s.y - g.s.y) < 58) {
        g.dead = true;
        if (g.mark) this.marked = Math.max(this.marked || 0, 1.5);
        b.hp -= (g.dmg || 1) * (this.marked > 0 ? (this.heroId === 'felis' ? 2 : 1.5) : 1);
        this.chargeSpecial(0.03);
        if (g.crit) this.pop(g.s.x, g.s.y - 20, 'Critico', '#ffd23f', 14);
        this.addScore(10);
        sfx.hit();
        this.sparks.explode(5, g.s.x, g.s.y);
        b.s.setTint(0xffffff).setTintMode(Phaser.TintModes.FILL);
        this.time.delayedCall(50, () => b.s.clearTint());
        this.bossFill.width = (W - 72) * Math.max(0, b.hp / b.maxHp);
        if (b.hp <= 0) this.defeatBoss();
      }
    }
    this.gifts = this.gifts.filter(g => { if (g.dead) { g.s.destroy(); return false; } return true; });
  }

  giftWalker(e, dmg = 1) {
    e.hp -= dmg;
    this.chargeSpecial(0.02);
    sfx.hit();
    this.sparks.explode(5, e.s.x, e.s.y);
    e.s.setTint(0xffffff).setTintMode(Phaser.TintModes.FILL);
    this.time.delayedCall(50, () => e.s.active && !e.happy && e.s.setTint(0x8890a8).setTintMode(Phaser.TintModes.MULTIPLY));
    if (e.hp > 0) return;
    e.s.clearTint();
    e.happy = true;
    e.kind = 'happy';
    this.combo++;
    this.gifted++;
    sfx.happy();
    this.hearts.explode(5, e.s.x, e.s.y - 20);
    this.addScore(150, e.s.x, e.s.y - 30);
    e.bubble?.destroy();
    e.bubble = null;
    e.line = pick(['Che luce!', 'Grazie!', 'Buon Natale!', 'Passa pure!', 'Che calore!']);
    this.say(e);
    e.vx = (e.s.x < W / 2 ? -1 : 1) * 260;
    e.vy = SCROLL * 0.6;
    e.s.setFlipX(e.vx < 0);
  }

  collide() {
    const p = this.player;
    const px = p.x, py = p.y + 4;
    for (const e of this.ents) {
      if (e.dead || e.kind === 'happy' || e.kind === 'decor') continue;
      let hit;
      if (e.box) {
        const bnd = e.s.getBounds();
        hit = px > bnd.left - 12 && px < bnd.right + 12 && py > bnd.top - 26 && py < bnd.bottom + 26;
      } else {
        hit = Math.abs(e.s.x - px) < e.r + 8 && Math.abs(e.s.y - py) < e.r + 16;
      }
      if (!hit) continue;
      if (e.kind === 'pickup') { e.dead = true; this.collect(e.type); continue; }
      if (e.kind === 'puddle') { if (this.slow <= 0) { this.slow = 1.2; this.pop(px, py - 60, 'Ghiaccio', '#7cd1f9'); } continue; }
      if (this.invuln > 0) continue;
      if (e.kind === 'walker') {
        e.dead = true;
        this.sparks.explode(6, e.s.x, e.s.y);
        this.hurt(`"${e.line}"`);
      } else {
        e.dead = true;
        this.hurt(e.cause);
      }
    }
  }

  collect(type) {
    sfx.pickup();
    const { x, y } = this.player;
    if (type === 'tazza') { this.rapid = 7; this.pop(x, y - 60, 'Cioccolata calda', GOLD); }
    if (type === 'star') {
      if (HEROES[this.heroId].duel.noShield) { this.addScore(200); this.pop(x, y - 60, 'Sotto le stelle', GOLD); }
      else { this.shield = 8; this.pop(x, y - 60, 'Scudo di cometa', '#7cd1f9'); }
    }
    if (type === 'panettone') {
      if (this.lives < Math.max(this.baseLives, MAX_LIVES)) this.lives++;
      this.pop(x, y - 60, 'Luce +1', GOLD);
    }
    this.addScore(50);
  }
}
