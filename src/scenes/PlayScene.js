import { W, H, txt, FONT, fadeTo } from '../ui.js';
import { CHAPTERS, COLLEAGUES } from '../story.js';
import { DECOR_POOLS } from '../art.js';
import { sfx, playMusic, stopMusic, unlockAudio, toggleMute, isMuted } from '../audio.js';

const SCROLL = 170;          // velocità del pavimento (px/s)
const PLAYER_Y = 800;
const MAX_LIVES = 5;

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
    this.startScore = data.score || 0;
    this.score = this.startScore;
    this.lives = 3;
    this.t = 0;
    this.phase = 'run';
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

    this.player = this.add.image(W / 2, PLAYER_Y, 'hero').setDepth(7);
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
    this.banner(`${cfg.place}`, `🕘 ${cfg.clockFrom} · Mezzanotte si avvicina`, '#ffd23f');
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
    }
  }

  togglePause() {
    if (this.ended) return;
    this.paused = !this.paused;
    this.pauseLayer.setVisible(this.paused);
  }

  // ---------------------------------------------------------------- HUD
  makeHud() {
    const d = 30;
    this.add.rectangle(0, 0, W, 92, 0x0b1a2e, 0.75).setOrigin(0).setDepth(d);
    this.heartIcons = [];
    for (let i = 0; i < MAX_LIVES; i++) this.heartIcons.push(this.add.image(26 + i * 32, 28, 'heart').setDepth(d + 1));
    txt(this, 96, 58, 'PAZIENZA', 13, '#cfd8e3').setDepth(d + 1);
    this.clockText = txt(this, W / 2, 30, this.cfg.clockFrom, 30, '#ffd23f').setDepth(d + 1);
    this.scoreText = txt(this, W - 90, 28, '0', 26).setDepth(d + 1);
    this.comboText = txt(this, W - 90, 58, '', 16, '#7cd1f9').setDepth(d + 1);
    this.add.rectangle(W / 2, 74, 220, 10, 0x000000, 0.5).setDepth(d + 1);
    this.progress = this.add.rectangle(W / 2 - 110, 74, 0, 10, 0x2e8b3e).setOrigin(0, 0.5).setDepth(d + 2);
    this.powerText = txt(this, W / 2, 112, '', 18, '#ffffff').setDepth(d + 1);

    const pauseBtn = txt(this, W - 22, 28, 'II', 22, '#ffffff').setDepth(d + 2).setInteractive();
    pauseBtn.on('pointerdown', (p, x, y, e) => { e.stopPropagation(); this.togglePause(); });

    this.pauseLayer = this.add.container(0, 0).setDepth(60).setVisible(false);
    const bg = this.add.rectangle(0, 0, W, H, 0x0b1a2e, 0.85).setOrigin(0);
    const t = txt(this, W / 2, H / 2 - 120, 'PAUSA', 56, '#ffd23f');
    const t2 = txt(this, W / 2, H / 2 - 50, 'Tocca lo schermo per riprendere', 20);
    const mute = txt(this, W / 2, H / 2 + 40, isMuted() ? '🔇 Audio spento' : '🔊 Audio acceso', 24).setInteractive();
    mute.on('pointerdown', (p, x, y, e) => { e.stopPropagation(); mute.setText(toggleMute() ? '🔇 Audio spento' : '🔊 Audio acceso'); });
    const quit = txt(this, W / 2, H / 2 + 110, '⏏ Torna al menu', 24, '#ff7eb6').setInteractive();
    quit.on('pointerdown', (p, x, y, e) => { e.stopPropagation(); this.ended = true; fadeTo(this, 'title'); });
    this.pauseLayer.add([bg, t, t2, mute, quit]);
    this.refreshHud();
  }

  refreshHud() {
    this.heartIcons.forEach((h, i) => {
      h.setTexture(i < this.lives ? 'heart' : 'heartEmpty').setVisible(i < Math.max(3, this.lives));
    });
    this.scoreText.setText(this.score.toLocaleString('it-IT'));
    this.comboText.setText(this.mult() > 1 ? `COMBO x${this.mult()}` : '');
  }

  mult() { return Math.min(5, 1 + Math.floor(this.combo / 3)); }

  addScore(n, x, y) {
    const v = n * this.mult();
    this.score += v;
    if (x !== undefined) this.pop(x, y, `+${v}`, '#ffd23f', 22);
    this.refreshHud();
  }

  pop(x, y, s, color = '#fff', size = 22) {
    const t = txt(this, x, y, s, size, color).setDepth(25);
    this.tweens.add({ targets: t, y: y - 60, alpha: 0, duration: 800, ease: 'Cubic.out', onComplete: () => t.destroy() });
  }

  banner(title, sub, color = '#ff7eb6') {
    const c = this.add.container(W + 300, 330).setDepth(40);
    const bg = this.add.rectangle(0, 0, W + 40, 120, 0x0b1a2e, 0.9).setStrokeStyle(4, 0xffffff);
    c.add([bg, txt(this, 0, -22, title, 34, color), txt(this, 0, 26, sub, 19, '#ffffff')]);
    this.tweens.chain({
      targets: c,
      tweens: [
        { x: W / 2, duration: 280, ease: 'Back.out' },
        { x: W / 2, duration: 1500 },
        { x: -400, duration: 240, ease: 'Cubic.in' },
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
    this.banner('⚠ IMPREVISTO!', m.title);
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
    const b = this.cfg.boss;
    const c = COLLEAGUES[b.id];
    this.boss = {
      ...b, name: c.name, lines: c.lines, maxHp: b.hp, t: 0, cd: 2.2, cd2: 4, step: 0,
      s: this.add.image(W / 2, -120, `boss_${b.id}`).setDepth(6), alive: true, entering: true,
    };
    this.tweens.add({ targets: this.boss.s, y: 210, duration: 1400, ease: 'Back.out', onComplete: () => { this.boss.entering = false; } });
    this.banner(`BOSS: ${c.name}`, `"${c.lines[0]}"`, '#ff5a5a');
    this.bossBar = this.add.container(0, 0).setDepth(31);
    this.bossBar.add([
      this.add.rectangle(W / 2, 142, W - 60, 30, 0x0b1a2e, 0.85).setStrokeStyle(3, 0xffffff),
      this.bossFill = this.add.rectangle(36, 142, W - 72, 20, 0xd62839).setOrigin(0, 0.5),
      txt(this, W / 2, 142, c.name, 16),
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
        const t = this.add.text(x, y + 60, line, {
          fontFamily: FONT, fontSize: '20px', fontStyle: 'bold', color: '#1b1b24',
          backgroundColor: '#ffffff', padding: { x: 10, y: 6 },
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
      case 'rain':
        for (let i = 0; i < 6; i++) this.time.delayedCall(i * 120, () => this.ent(this.cfg.shot, rand(40, W - 40), 100, { kind: 'shot', vy: 330, r: 15, cause: pick(b.lines) }));
        break;
      default: break;
    }
  }

  updateBoss(dt) {
    const b = this.boss;
    if (!b || !b.alive || b.entering) return;
    b.t += dt;
    const rage = 1 + (1 - b.hp / b.maxHp) * 0.6;
    b.s.x = W / 2 + Math.sin(b.t * 0.9 * rage) * 170;
    b.s.y = 210 + Math.sin(b.t * 1.7) * 18;
    b.cd -= dt * rage;
    if (b.cd <= 0) {
      const p = b.pattern === 'mix' ? ['aimed', 'spread', 'walls', 'rain'][b.step++ % 4] : b.pattern;
      this.bossShoot(p);
      if (b.pattern !== 'aimed') this.bossShoot('aimed');
      b.cd = b.pattern === 'mix' ? 1.7 : 2.0;
    }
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
    this.time.delayedCall(700, () => this.pop(b.s.x, b.s.y - 120, 'Riacceso!', '#ffd23f', 34));
    this.clockText.setText(this.cfg.clockTo);
    this.time.delayedCall(2600, () => fadeTo(this, 'result', {
      chapter: this.cfg.id, score: this.score, startScore: this.startScore, win: true, gifted: this.gifted, hits: this.hits,
    }));
  }

  // ---------------------------------------------------------------- danni
  hurt(cause) {
    if (this.invuln > 0 || this.ended) return;
    if (this.shield > 0) {
      this.shield = 0;
      this.invuln = 0.8;
      this.pop(this.player.x, this.player.y - 60, 'Protetto dalla cometa!', '#7cd1f9');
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
    this.pop(this.player.x, this.player.y - 70, cause || 'Ahia!', '#ff7eb6', 24);
    this.refreshHud();
    if (this.lives <= 0) this.lose();
  }

  lose() {
    this.ended = true;
    this.phase = 'lose';
    stopMusic();
    sfx.lose();
    this.tweens.add({ targets: this.player, angle: 90, alpha: 0.4, duration: 600 });
    this.banner('HAI PERSO LA PAZIENZA!', 'Ma la tappa riparte da qui', '#ff5a5a');
    this.time.delayedCall(2200, () => fadeTo(this, 'result', {
      chapter: this.cfg.id, score: this.score, startScore: this.startScore, win: false, gifted: this.gifted, hits: this.hits,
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
      const sp = 480 * dt;
      if (k.LEFT.isDown || k.A.isDown) this.target.x -= sp;
      if (k.RIGHT.isDown || k.D.isDown) this.target.x += sp;
      if (k.UP.isDown || k.W.isDown) this.target.y -= sp;
      if (k.DOWN.isDown || k.S.isDown) this.target.y += sp;
    }
    this.target.x = Phaser.Math.Clamp(this.target.x, 30, W - 30);
    this.target.y = Phaser.Math.Clamp(this.target.y, 420, H - 50);
    const follow = this.slow > 0 ? 6 : 18;
    const p = this.player;
    const dx = this.target.x - p.x;
    p.x += dx * Math.min(1, follow * dt);
    p.y += (this.target.y - p.y) * Math.min(1, follow * dt);
    p.angle = Phaser.Math.Clamp(dx * 0.3, -14, 14);
    p.setAlpha(this.invuln > 0 ? (Math.floor(this.invuln * 12) % 2 ? 0.3 : 1) : 1);
    this.shieldRing.setVisible(this.shield > 0).setPosition(p.x, p.y);
    if (this.blackout > 0 || this.dark.alpha > 0) this.dark.setPosition(p.x, p.y);
  }

  updateTimers(dt) {
    this.invuln = Math.max(0, this.invuln - dt);
    this.slow = Math.max(0, this.slow - dt);
    this.rapid = Math.max(0, this.rapid - dt);
    this.shield = Math.max(0, this.shield - dt);
    if (this.blackout > 0) {
      this.blackout -= dt;
      this.dark.alpha = Math.min(1, this.dark.alpha + dt * 3);
    } else if (this.dark.alpha > 0) this.dark.alpha = Math.max(0, this.dark.alpha - dt * 2);
    const parts = [];
    if (this.rapid > 0) parts.push(`☕ Cioccolata turbo ${Math.ceil(this.rapid)}`);
    if (this.shield > 0) parts.push(`☄ Scudo cometa ${Math.ceil(this.shield)}`);
    if (this.slow > 0) parts.push('Scivoli sul ghiaccio!');
    this.powerText.setText(parts.join('   '));
  }

  fire(dt) {
    this.fireCd -= dt;
    if (this.fireCd > 0) return;
    this.fireCd = this.rapid > 0 ? 0.11 : 0.24;
    const { x, y } = this.player;
    const angles = this.rapid > 0 ? [-0.18, 0, 0.18] : [0];
    for (const a of angles) {
      const g = this.add.image(x, y - 34, 'spark').setDepth(6);
      this.gifts.push({ s: g, vx: Math.sin(a) * 640, vy: -Math.cos(a) * 640 });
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
      e.s.x += e.vx * dt;
      e.s.y += e.vy * dt;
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
      fontFamily: FONT, fontSize: '16px', fontStyle: 'bold', color: '#1b1b24', backgroundColor: '#ffffff', padding: { x: 6, y: 3 },
    }).setOrigin(0.5).setDepth(8);
    e.bubble = t;
    this.time.delayedCall(1600, () => { if (e.bubble === t) { t.destroy(); e.bubble = null; } });
  }

  updateGifts(dt) {
    for (const g of this.gifts) {
      g.s.x += g.vx * dt;
      g.s.y += g.vy * dt;
      g.s.angle += 600 * dt;
      if (g.s.y < 90) g.dead = true;
      if (g.dead) continue;
      for (const e of this.ents) {
        if (e.kind !== 'walker' || e.happy || e.dead) continue;
        if (Math.abs(e.s.x - g.s.x) < 28 && Math.abs(e.s.y - g.s.y) < 36) { g.dead = true; this.giftWalker(e); break; }
      }
      const b = this.boss;
      if (!g.dead && b && b.alive && !b.entering && Math.abs(b.s.x - g.s.x) < 44 && Math.abs(b.s.y - g.s.y) < 58) {
        g.dead = true;
        b.hp--;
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

  giftWalker(e) {
    e.hp--;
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
      if (e.kind === 'puddle') { if (this.slow <= 0) { this.slow = 1.2; this.pop(px, py - 60, 'Sciiivolo!', '#7cd1f9'); } continue; }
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
    if (type === 'tazza') { this.rapid = 7; this.pop(x, y - 60, 'CIOCCOLATA CALDA!', '#ffd23f', 26); }
    if (type === 'star') { this.shield = 8; this.pop(x, y - 60, 'SCUDO COMETA!', '#7cd1f9', 24); }
    if (type === 'panettone') {
      if (this.lives < MAX_LIVES) this.lives++;
      this.pop(x, y - 60, '+1 PAZIENZA', '#ff7eb6', 26);
    }
    this.addScore(50);
  }
}
