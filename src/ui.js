// Helper condivisi tra le scene: tipografia, bottoni, neve, transizioni.
export const W = 540;
export const H = 960;
export const FONT = 'Inter, "Helvetica Neue", Arial, sans-serif';
export const SERIF = 'Cinzel, Georgia, serif';
export const GOLD = '#e8c872';
export const INK = '#0b1a2e';

// Testo di interfaccia (Inter). opts.serif = true per Cinzel.
export function txt(scene, x, y, s, size = 24, color = '#ffffff', opts = {}) {
  const { serif, ...rest } = opts;
  const t = scene.add.text(x, y, s, {
    fontFamily: serif ? SERIF : FONT, fontSize: `${size}px`, color,
    fontStyle: serif ? '700' : '600', align: 'center', ...rest,
  }).setOrigin(0.5);
  t.setShadow(0, 2, 'rgba(0,0,0,0.6)', 6, false, true);
  return t;
}

export function title(scene, x, y, s, size = 40, color = GOLD, opts = {}) {
  const t = txt(scene, x, y, s.toUpperCase(), size, color, { serif: true, ...opts });
  t.setLetterSpacing(Math.round(size * 0.12));
  return t;
}

// Bottone sobrio: fondo scuro, filo dorato, etichetta in Cinzel.
export function button(scene, x, y, label, onClick, { w = 300, h = 62, size = 22, muted = false } = {}) {
  const c = scene.add.container(x, y);
  const bg = scene.add.rectangle(0, 0, w, h, 0x0b1a2e, 0.72).setStrokeStyle(2, muted ? 0x5a6478 : 0xe8c872);
  const t = title(scene, 0, 1, label, size, muted ? '#9aa8b8' : GOLD);
  c.add([bg, t]);
  bg.setInteractive({ useHandCursor: true });
  bg.on('pointerover', () => bg.setFillStyle(0x1d3557, 0.9));
  bg.on('pointerout', () => bg.setFillStyle(0x0b1a2e, 0.72));
  bg.on('pointerdown', () => scene.tweens.add({ targets: c, scale: 0.97, duration: 70, yoyo: true }));
  bg.on('pointerup', () => onClick());
  c.bg = bg;
  return c;
}

export function snowfall(scene, depth = 0) {
  return scene.add.particles(0, 0, 'snow', {
    x: { min: -20, max: W + 20 }, y: -10,
    lifespan: 11000, speedY: { min: 30, max: 80 }, speedX: { min: -18, max: 18 },
    scale: { min: 0.3, max: 0.9 }, alpha: { min: 0.25, max: 0.7 }, frequency: 120,
  }).setDepth(depth);
}

// Vignetta colorata ai bordi: dà profondità e "luce" alla scena.
export function vignette(scene, color = '5,10,20', strength = 0.75, depth = 19) {
  const key = `vig_${color}_${strength}`;
  if (!scene.textures.exists(key)) {
    const tex = scene.textures.createCanvas(key, W, H);
    const c = tex.getContext();
    const g = c.createRadialGradient(W / 2, H * 0.62, H * 0.22, W / 2, H * 0.55, H * 0.75);
    g.addColorStop(0, `rgba(${color},0)`);
    g.addColorStop(1, `rgba(${color},${strength})`);
    c.fillStyle = g;
    c.fillRect(0, 0, W, H);
    tex.refresh();
  }
  return scene.add.image(0, 0, key).setOrigin(0).setDepth(depth);
}

export function fadeTo(scene, key, data) {
  scene.cameras.main.fadeOut(350, 5, 10, 20);
  scene.cameras.main.once('camerafadeoutcomplete', () => scene.scene.start(key, data));
}
