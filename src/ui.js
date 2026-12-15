// Piccoli helper condivisi tra le scene.
export const W = 540;
export const H = 960;
export const FONT = '"Trebuchet MS", Verdana, Helvetica, sans-serif';

export function txt(scene, x, y, s, size = 24, color = '#ffffff', opts = {}) {
  return scene.add.text(x, y, s, {
    fontFamily: FONT, fontSize: `${size}px`, color, fontStyle: 'bold',
    stroke: '#0b1a2e', strokeThickness: Math.max(3, size / 6), align: 'center',
    ...opts,
  }).setOrigin(0.5);
}

export function button(scene, x, y, label, onClick, { w = 300, h = 64, color = 0xd62839, size = 26 } = {}) {
  const c = scene.add.container(x, y);
  const shadow = scene.add.rectangle(4, 6, w, h, 0x000000, 0.35);
  const bg = scene.add.rectangle(0, 0, w, h, color).setStrokeStyle(4, 0xffffff);
  const t = txt(scene, 0, 0, label, size);
  c.add([shadow, bg, t]);
  bg.setInteractive({ useHandCursor: true });
  bg.on('pointerdown', () => scene.tweens.add({ targets: c, scale: 0.94, duration: 60, yoyo: true }));
  bg.on('pointerup', () => onClick());
  c.bg = bg;
  return c;
}

export function snowfall(scene, depth = 0) {
  return scene.add.particles(0, 0, 'snow', {
    x: { min: -20, max: W + 20 }, y: -10,
    lifespan: 9000, speedY: { min: 40, max: 110 }, speedX: { min: -25, max: 25 },
    scale: { min: 0.4, max: 1.2 }, alpha: { min: 0.4, max: 0.9 }, frequency: 90,
  }).setDepth(depth);
}

export function fadeTo(scene, key, data) {
  scene.cameras.main.fadeOut(250, 11, 26, 46);
  scene.cameras.main.once('camerafadeoutcomplete', () => scene.scene.start(key, data));
}
