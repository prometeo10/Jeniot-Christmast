// Il mondo HD-2D: diorama three.js disegnato dietro l'interfaccia Phaser.
// Costruisce una tappa dai dati di livello (src/levels/*.js), con texture e sprite del progetto grafico,
// stati di luce per zona, fuochi d'artificio, figure in pixel art inclinate verso la camera.
// La logica di gioco (dialoghi, Diario, salvataggi) resta nelle scene Phaser.
import * as THREE from 'three';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { ShaderPass } from 'three/addons/postprocessing/ShaderPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';
import { HorizontalTiltShiftShader } from 'three/addons/shaders/HorizontalTiltShiftShader.js';
import { VerticalTiltShiftShader } from 'three/addons/shaders/VerticalTiltShiftShader.js';

export const PITCH = THREE.MathUtils.degToRad(54);
const TILT = PITCH * 0.7;
export const WALL_H = 1.6;
const PX = 12.5; // pixel di sprite per unità di mondo (un personaggio 12x16 è alto 1,3 tile)

function pixelTex(img, repeat) {
  const t = img instanceof THREE.Texture ? img : new THREE.Texture(img);
  t.magFilter = THREE.NearestFilter; t.minFilter = THREE.NearestFilter; t.generateMipmaps = false;
  t.colorSpace = THREE.SRGBColorSpace;
  if (repeat) { t.wrapS = t.wrapT = THREE.RepeatWrapping; }
  t.needsUpdate = true;
  return t;
}
function glowTexture(inner = 'rgba(255,214,140,1)', mid = 'rgba(255,180,90,0.35)') {
  const c = document.createElement('canvas'); c.width = c.height = 128;
  const x = c.getContext('2d'); const g = x.createRadialGradient(64, 64, 2, 64, 64, 64);
  g.addColorStop(0, inner); g.addColorStop(0.3, mid); g.addColorStop(1, 'rgba(0,0,0,0)');
  x.fillStyle = g; x.fillRect(0, 0, 128, 128);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; return t;
}
function loadImage(src) {
  return new Promise(res => { const i = new Image(); i.onload = () => res(i); i.onerror = () => res(null); i.src = src; });
}
// vetro scuro della Cittadella, se una zona non ha la sua texture di pavimento
function fallbackFloor() {
  const c = document.createElement('canvas'); c.width = c.height = 32;
  const x = c.getContext('2d');
  x.fillStyle = '#1f2e4a'; x.fillRect(0, 0, 32, 32);
  x.fillStyle = '#34507c'; x.fillRect(0, 0, 32, 1); x.fillRect(0, 0, 1, 32);
  x.fillStyle = 'rgba(160,190,230,0.18)'; x.fillRect(6, 6, 2, 12);
  return c;
}
function capTexture(side) {
  // la cima dei muri: il colore medio della texture laterale, con un bordo chiaro
  const c = document.createElement('canvas'); c.width = c.height = 32;
  const x = c.getContext('2d');
  x.drawImage(side, 0, 0, 1, 1, 0, 0, 32, 32);
  x.fillStyle = 'rgba(0,0,0,0.35)'; x.fillRect(0, 0, 32, 32);
  x.fillStyle = 'rgba(255,255,255,0.14)'; x.fillRect(0, 0, 32, 2); x.fillRect(0, 0, 2, 32);
  x.fillStyle = 'rgba(0,0,0,0.3)'; x.fillRect(0, 30, 32, 2); x.fillRect(30, 0, 2, 32);
  return c;
}

export class World3D {
  constructor() {
    const canvas = document.getElementById('world');
    this.canvas = canvas;
    const r = this.renderer = new THREE.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance' });
    r.setPixelRatio(Math.min(window.devicePixelRatio, 1.6));
    r.shadowMap.enabled = true; r.shadowMap.type = THREE.PCFShadowMap;
    r.toneMapping = THREE.ACESFilmicToneMapping; r.toneMappingExposure = 1.05;
    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color(0x05080f);
    this.scene.fog = new THREE.FogExp2(0x0a1426, 0.03);
    this.camera = new THREE.PerspectiveCamera(30, 1, 0.5, 220);
    this.hemi = new THREE.HemisphereLight(0x5b78b0, 0x0b0f1c, 0.5);
    this.moon = new THREE.DirectionalLight(0x9fb8ff, 1.2);
    this.moon.castShadow = true; this.moon.shadow.mapSize.set(2048, 2048);
    Object.assign(this.moon.shadow.camera, { left: -12, right: 12, top: 12, bottom: -12, near: 1, far: 60 });
    this.moon.shadow.bias = -0.0006; this.moon.shadow.normalBias = 0.02;
    this.key = new THREE.PointLight(0xffd9a0, 0, 6, 1.5);
    this.scene.add(this.hemi, this.moon, this.moon.target, this.key);
    this.glowTex = glowTexture();
    this.blobTex = glowTexture('rgba(0,0,0,0.7)', 'rgba(0,0,0,0.35)');
    this.imgs = {};
    this.solid = new Set();
    this.occluders = [];
    this.figures = [];
    this.lanterns = [];
    this.fw = []; this.fwT = 1;
    this.camLook = new THREE.Vector3();
    this.v = new THREE.Vector3();
    this.ray = new THREE.Raycaster();
    this.light = null; // stato di luce corrente (interpolato)
    this.target = null;
    this.running = false;

    const composer = this.composer = new EffectComposer(r);
    composer.addPass(new RenderPass(this.scene, this.camera));
    this.bloom = new UnrealBloomPass(new THREE.Vector2(256, 256), 0.5, 0.5, 0.8);
    composer.addPass(this.bloom);
    this.tiltH = new ShaderPass(HorizontalTiltShiftShader); this.tiltV = new ShaderPass(VerticalTiltShiftShader);
    composer.addPass(this.tiltH); composer.addPass(this.tiltV);
    composer.addPass(new OutputPass());
    this.onResize = () => this.resize();
    addEventListener('resize', this.onResize);
    this.resize();
  }

  resize() {
    const w = innerWidth, h = innerHeight;
    this.renderer.setSize(w, h, false); this.composer.setSize(w, h);
    this.canvas.style.width = w + 'px'; this.canvas.style.height = h + 'px';
    const cam = this.camera; cam.aspect = w / h; cam.updateProjectionMatrix();
    const half = Math.tan(THREE.MathUtils.degToRad(cam.fov / 2));
    this.camDist = Math.max(11, (cam.aspect > 1 ? 15 : 5.8) / (2 * half * cam.aspect));
    this.tiltH.uniforms.h.value = 2.4 / w; this.tiltV.uniforms.v.value = 2.4 / h;
    this.tiltH.uniforms.r.value = this.tiltV.uniforms.r.value = 0.46;
  }

  async loadImages(base, names) {
    await Promise.all(names.map(async n => { if (!this.imgs[n]) this.imgs[n] = await loadImage(`${base}/${n}.png`); }));
  }

  img(name) { return this.imgs[name]; }

  // ------------------------------------------------------------------ costruzione della mappa
  build(level, base) {
    this.level = level;
    const rows = this.rows = [...level.layout];
    const COLS = this.cols = rows[0].length, ROWS = rows.length;
    const S = this.scene;
    const zoneAt = (c, r) => level.zones.find(z => r >= z.rows[0] && r <= z.rows[1] && c >= z.cols[0] && c <= z.cols[1]);
    this.zoneAt = zoneAt;
    const texCache = {};
    const tex = (name, fb) => {
      const key = name || '__fb';
      if (!texCache[key]) texCache[key] = pixelTex((name && this.img(name)) || fb || fallbackFloor());
      return texCache[key];
    };

    // pavimenti: un InstancedMesh per texture
    const floors = {};
    for (let r = 0; r < ROWS; r++) for (let c = 0; c < COLS; c++) {
      const ch = rows[r][c];
      if (ch === '~' || ch === '#') continue;
      const z = zoneAt(c, r) || {};
      const name = ch === 'p' ? (z.ring || z.floor) : z.floor;
      (floors[name] ||= []).push([c, r]);
    }
    const plane = new THREE.PlaneGeometry(1, 1); plane.rotateX(-Math.PI / 2);
    const m4 = new THREE.Matrix4();
    const baked = level.art?.floorBaked && this.img(level.art.floorBaked.replace(/^.*\/|\.png$/g, ''));
    if (baked) {
      // un solo piano dipinto per tutta la mappa, ombre ai piedi dei muri già dentro
      const geo = new THREE.PlaneGeometry(COLS, ROWS); geo.rotateX(-Math.PI / 2); geo.translate(COLS / 2, 0, ROWS / 2);
      const m = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ map: pixelTex(baked), alphaTest: 0.5, roughness: 0.45, metalness: 0.2 }));
      m.receiveShadow = true; S.add(m);
    }
    for (const [name, list] of Object.entries(baked ? {} : floors)) {
      const mat = new THREE.MeshStandardMaterial({ map: tex(name === 'undefined' ? null : name), roughness: 0.45, metalness: 0.2 });
      const im = new THREE.InstancedMesh(plane, mat, list.length);
      list.forEach(([c, r], i) => im.setMatrixAt(i, m4.makeTranslation(c + 0.5, 0, r + 0.5)));
      im.receiveShadow = true; S.add(im);
    }

    // muri: un InstancedMesh per texture di zona; le cime più scure
    const walls = {};
    for (let r = 0; r < ROWS; r++) for (let c = 0; c < COLS; c++) {
      const ch = rows[r][c];
      if ('#'.includes(ch)) {
        // i muri interni, circondati da muri, non si vedono: si salta la geometria
        const open = [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, 1], [1, -1], [-1, -1]].some(([dc, dr]) => { const t = rows[r + dr]?.[c + dc]; return t !== undefined && t !== '#'; });
        this.solid.add(`${c},${r}`);
        if (!open) continue;
        const z = zoneAt(c, r) || this.nearZone(c, r) || {};
        let name = z.wall;
        const kind = name?.replace('muro_', '');
        const nv = level.art?.wallVariants?.[kind];
        if (nv) { const v = `${name}_${1 + ((c * 73856093) ^ (r * 19349663)) % nv}`; if (this.img(v)) name = v; }
        (walls[name] ||= []).push([c, r]);
      }
    }
    const box = new THREE.BoxGeometry(1, WALL_H, 1); box.translate(0, WALL_H / 2, 0);
    for (const [name, list] of Object.entries(walls)) {
      const img = this.img(name);
      const side = new THREE.MeshStandardMaterial({ map: tex(name), roughness: 0.6, metalness: 0.15 });
      const top = new THREE.MeshStandardMaterial({ map: pixelTex(capTexture(img || fallbackFloor())), roughness: 0.7 });
      const im = new THREE.InstancedMesh(box, [side, side, top, side, side, side], list.length);
      list.forEach(([c, r], i) => im.setMatrixAt(i, m4.makeTranslation(c + 0.5, 0, r + 0.5)));
      im.castShadow = true; im.receiveShadow = true; S.add(im);
      this.occluders.push(im);
      // finestre accese qua e là: piccoli punti caldi sulle facce esposte, per il bloom
      list.forEach(([c, r]) => {
        if (rows[r + 1]?.[c] && rows[r + 1][c] !== '#' && rows[r + 1][c] !== '~' && Math.random() < 0.18) {
          const w = new THREE.Mesh(new THREE.PlaneGeometry(0.18, 0.26), new THREE.MeshBasicMaterial({ color: 0xffcf7a }));
          w.position.set(c + 0.3 + Math.random() * 0.4, 1.0 + Math.random() * 0.4, r + 1.005); S.add(w);
        }
      });
    }

    // celle speciali
    for (let r = 0; r < ROWS; r++) for (let c = 0; c < COLS; c++) {
      const ch = rows[r][c];
      const z = zoneAt(c, r) || {};
      if (ch === 'D') this.portone(c, r);
      if (ch === 'K') this.doorFrame(c, r);
      if (ch === 'B') {
        this.solid.add(`${c},${r}`);
        const prop = { laboratorio: 'banco_da_lavoro', archivio: 'gonfaloni_arrotolati', sala: 'cassettiera_caratteri' }[z.id] || 'banco_da_lavoro';
        this.prop(prop, c + 0.5, r + 0.5, { solidBox: true });
      }
      if (ch === 'T') { this.solid.add(`${c},${r}`); this.prop('tavolo_compagnia', c + 0.5, r + 0.5, { solidBox: true }); }
      if (ch === 'A') this.solid.add(`${c},${r}`);
      if (ch === 'C') this.solid.add(`${c},${r}`);
      if (ch === 'S') this.solid.add(`${c},${r}`);
    }
    this.congegno();
    this.sibilla();
    // decorazioni sui muri (stendardi)
    for (const d of level.walls || []) this.wallDecor(d.sprite, d.at[0], d.at[1]);
    this.lanternsAlongWalls();
    this.cityBelow();
    this.backdrop(level.art?.backdrop || []);
    this.foreground(level.art?.foreground || []);
    this.snowfall();
    this.light = { ...level.lights[level.zones[0].light] };
    this.applyLight(this.light, 1);
  }

  nearZone(c, r) {
    for (let d = 1; d < 3; d++) for (const [dc, dr] of [[d, 0], [-d, 0], [0, d], [0, -d]]) { const z = this.zoneAt(c + dc, r + dr); if (z) return z; }
    return null;
  }

  isSolid(c, r) {
    const t = this.rows[r]?.[c];
    if (t === undefined || t === '~') return true;
    return this.solid.has(`${c},${r}`);
  }

  // una figura in pixel art: piano verticale inclinato verso la camera, con ombra e sagoma dietro i muri.
  // px: pixel di sprite per unità (12,5 per gli sprite 12x16, 25 per i personaggi 24x32).
  // sheet: [colonne, righe] se l'immagine è un foglio di fotogrammi; si sceglie il fotogramma con setFrame().
  figure(img, x, z, { h, px = PX, sheet = [1, 1], elevation = 0, lit = true, ghost = true } = {}) {
    const [cols, rows] = sheet;
    const fw = img.width / cols, fh = img.height / rows;
    const H = h || fh / px;
    const W = H * fw / fh;
    const map = this.sheetTex(img, cols, rows);
    const mat = new THREE.MeshStandardMaterial({ map, alphaTest: 0.5, side: THREE.DoubleSide, roughness: 0.9, emissive: 0xffffff, emissiveMap: map, emissiveIntensity: lit ? 0.22 : 0.8 });
    const geo = new THREE.PlaneGeometry(W, H); geo.translate(0, H / 2, 0);
    const body = new THREE.Mesh(geo, mat); body.rotation.x = -TILT; body.castShadow = true;
    const g = new THREE.Group(); g.add(body);
    let gh = null;
    if (ghost) {
      gh = new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ map: this.sheetTex(this.silhouette(img), cols, rows), alphaTest: 0.5, transparent: true, opacity: 0.55, depthWrite: false, depthFunc: THREE.GreaterDepth }));
      gh.rotation.x = -TILT; gh.renderOrder = 10; gh.visible = false; g.add(gh);
    }
    const blob = new THREE.Mesh(new THREE.PlaneGeometry(W * 1.1, W * 0.55), new THREE.MeshBasicMaterial({ map: this.blobTex, transparent: true, depthWrite: false }));
    blob.rotation.x = -Math.PI / 2; blob.position.y = 0.01 - elevation; g.add(blob);
    g.position.set(x, elevation, z);
    g.userData = { body, ghost: gh, blob, img, cols, rows, frame: [0, 0] };
    this.scene.add(g);
    this.figures.push(g);
    return g;
  }

  sheetTex(img, cols, rows) {
    const t = pixelTex(img);
    if (cols > 1 || rows > 1) { t.repeat.set(1 / cols, 1 / rows); t.offset.set(0, 1 - 1 / rows); }
    return t;
  }

  // fotogramma (colonna, riga) di un foglio; la riga 0 è quella in alto
  setFrame(g, c, r) {
    const u = g.userData;
    if (u.frame[0] === c && u.frame[1] === r) return;
    u.frame = [c, r];
    for (const m of [u.body.material.map, u.ghost?.material.map]) if (m) m.offset.set(c / u.cols, 1 - (r + 1) / u.rows);
  }

  setFigureImage(g, img) {
    const u = g.userData;
    const m = u.body.material; m.map = m.emissiveMap = this.sheetTex(img, u.cols, u.rows); m.needsUpdate = true;
    if (u.ghost) u.ghost.material.map = this.sheetTex(this.silhouette(img), u.cols, u.rows);
    u.img = img; const [c, r] = u.frame; u.frame = [-1, -1]; this.setFrame(g, c, r);
  }

  removeFigure(g) { this.scene.remove(g); this.figures = this.figures.filter(f => f !== g); }

  silhouette(img) {
    const c = document.createElement('canvas'); c.width = img.width; c.height = img.height;
    const x = c.getContext('2d'); x.drawImage(img, 0, 0);
    x.globalCompositeOperation = 'source-in'; x.fillStyle = '#e8c872'; x.fillRect(0, 0, c.width, c.height);
    return c;
  }

  // oggetto da appoggiare: sprite sul pavimento (o su un piano), opzionale blocco solido sotto
  prop(name, x, z, { solidBox = false, y = 0, scale = 1, glow = false, px = PX, sheet = [1, 1] } = {}) {
    const img = this.img(name); if (!img) return null;
    const g = this.figure(img, x, z, { h: img.height / sheet[1] / px * scale, ghost: false, sheet });
    g.position.y = y;
    if (glow) this.glowAt(x, y + 0.4, z, 1.2, 0.6);
    return g;
  }

  glowAt(x, y, z, size = 1.4, opacity = 0.55, color) {
    const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: this.glowTex, blending: THREE.AdditiveBlending, depthWrite: false, opacity, color }));
    s.scale.set(size, size, 1); s.position.set(x, y, z); this.scene.add(s); return s;
  }

  wallDecor(name, c, r) {
    const img = this.img(name); if (!img) return;
    const H = img.height / PX, W = img.width / PX;
    const m = new THREE.Mesh(new THREE.PlaneGeometry(W, H), new THREE.MeshStandardMaterial({ map: pixelTex(img), alphaTest: 0.5, emissive: 0xffffff, emissiveMap: pixelTex(img), emissiveIntensity: 0.35 }));
    m.position.set(c + 0.5, WALL_H * 0.55 + 0.1, r + 1.02);
    this.scene.add(m);
  }

  portone(c, r) {
    const g = new THREE.Group();
    const gold = this.goldMat = new THREE.MeshStandardMaterial({ color: 0xe8c872, emissive: 0xe8c872, emissiveIntensity: 0.4, metalness: 0.8, roughness: 0.3 });
    const dark = new THREE.MeshStandardMaterial({ color: 0x0b0b10, roughness: 0.9 });
    const door = new THREE.Mesh(new THREE.BoxGeometry(1.6, 1.5, 0.2), dark); door.position.y = 0.75; g.add(door);
    [[-0.8, 0.75, 0.06, 1.5], [0.8, 0.75, 0.06, 1.5], [0, 1.5, 1.66, 0.06], [0, 0.75, 0.04, 1.5]].forEach(([x, y, w, h]) => {
      const b = new THREE.Mesh(new THREE.BoxGeometry(w, h, 0.24), gold); b.position.set(x, y, 0); g.add(b);
    });
    g.position.set(c + 0.5, 0, r + 0.1);
    this.scene.add(g);
    this.doorGroup = g;
    this.solid.add(`${c},${r}`);
  }

  doorFrame(c, r) {
    const gold = new THREE.MeshStandardMaterial({ color: 0xc99a12, emissive: 0x6b4a10, metalness: 0.6, roughness: 0.4 });
    const vertical = this.rows[r][c - 1] === '#' || this.rows[r][c + 1] === '#' ? false : true;
    const g = new THREE.Group();
    const top = new THREE.Mesh(new THREE.BoxGeometry(vertical ? 0.12 : 1, 0.12, vertical ? 1 : 0.12), gold); top.position.y = WALL_H - 0.06; g.add(top);
    g.position.set(c + 0.5, 0, r + 0.5); this.scene.add(g);
  }

  congegno() {
    const cells = [];
    this.rows.forEach((row, r) => [...row].forEach((ch, c) => { if (ch === 'C') cells.push([c, r]); }));
    if (!cells.length) return;
    const minC = Math.min(...cells.map(a => a[0])), maxC = Math.max(...cells.map(a => a[0]));
    const minR = Math.min(...cells.map(a => a[1])), maxR = Math.max(...cells.map(a => a[1]));
    const w = maxC - minC + 1, d = maxR - minR + 1, h = 3.6;
    const img = this.img('congegno_modulo');
    const t = pixelTex(img || fallbackFloor(), true);
    const front = t.clone(); front.repeat.set(w / 2, h / 2); front.needsUpdate = true;
    const side = t.clone(); side.repeat.set(d / 2, h / 2); side.needsUpdate = true;
    const topT = t.clone(); topT.repeat.set(w / 2, d / 2); topT.needsUpdate = true;
    const mk = m => new THREE.MeshStandardMaterial({ map: m, roughness: 0.5, metalness: 0.5, emissive: 0x3a2a08, emissiveIntensity: 0.5 });
    const geo = new THREE.BoxGeometry(w, h, d); geo.translate(0, h / 2, 0);
    const mesh = new THREE.Mesh(geo, [mk(side), mk(side), mk(topT), mk(topT), mk(front), mk(front)]);
    mesh.position.set(minC + w / 2, 0, minR + d / 2);
    mesh.castShadow = mesh.receiveShadow = true;
    this.scene.add(mesh);
    this.occluders.push(mesh);
    this.machine = mesh;
    // spie che lampeggiano sulla facciata
    this.machineLights = [];
    for (let i = 0; i < 9; i++) {
      const s = this.glowAt(minC + 0.5 + Math.random() * (w - 1), 0.5 + Math.random() * (h - 0.8), maxR + 1.02, 0.5, 0.7, new THREE.Color([0xff4a5a, 0xffd23f, 0x5ae0ff][i % 3]));
      this.machineLights.push({ s, ph: Math.random() * 6 });
    }
  }

  sibilla() {
    const cells = [];
    this.rows.forEach((row, r) => [...row].forEach((ch, c) => { if (ch === 'A') cells.push([c, r]); }));
    if (!cells.length || !this.img('sibilla_voce_della_piazza')) return;
    const cx = (Math.min(...cells.map(a => a[0])) + Math.max(...cells.map(a => a[0])) + 1) / 2;
    const cz = Math.max(...cells.map(a => a[1])) + 0.6;
    this.sibillaFig = this.figure(this.img('sibilla_voce_della_piazza'), cx, cz, { h: 3.8, ghost: false });
    this.glowAt(cx, 2.4, cz - 0.3, 3.2, 0.25);
  }

  lanternsAlongWalls() {
    const lanternImg = (() => {
      const c = document.createElement('canvas'); c.width = 5; c.height = 7; const x = c.getContext('2d');
      const rows = ['..K..', '.KKK.', 'KYYYK', 'KYTYK', 'KYYYK', '.KKK.', '..K..'];
      const col = { K: '#1b1b24', Y: '#ffd23f', T: '#ffffff' };
      rows.forEach((row, y) => [...row].forEach((ch, xx) => { if (col[ch]) { x.fillStyle = col[ch]; x.fillRect(xx, y, 1, 1); } }));
      return c;
    })();
    const mat = new THREE.SpriteMaterial({ map: pixelTex(lanternImg) });
    for (let r = 1; r < this.rows.length; r++) for (let c = 0; c < this.cols; c++) {
      const z = this.zoneAt(c, r);
      const rate = z ? (this.level.lights[z.light]?.lanternRate ?? 0.2) : 0.2;
      if (this.rows[r][c] === '#' || this.rows[r][c] === '~' || this.rows[r - 1][c] !== '#' || Math.random() > rate) continue;
      const p = new THREE.Vector3(c + 0.5, 1.1, r + 0.08);
      const s = new THREE.Sprite(mat); s.scale.set(0.32, 0.45, 1); s.position.copy(p); this.scene.add(s);
      const h = this.glowAt(p.x, p.y, p.z, 1.5, 0.5);
      this.lanterns.push({ p, h, ph: Math.random() * 6 });
    }
    this.lampPool = Array.from({ length: 5 }, () => { const l = new THREE.PointLight(0xffb45a, 0, 4.2, 1.7); this.scene.add(l); return l; });
    this.fwPool = Array.from({ length: 2 }, () => { const l = new THREE.PointLight(0xffffff, 0, 14, 1.2); this.scene.add(l); return l; });
  }

  cityBelow() {
    const n = 1400, pos = new Float32Array(n * 3), col = new Float32Array(n * 3);
    for (let i = 0; i < n; i++) {
      pos[i * 3] = this.cols / 2 + (Math.random() - 0.5) * 160; pos[i * 3 + 1] = -26 - Math.random() * 4; pos[i * 3 + 2] = -10 - Math.random() * 70;
      col.set(Math.random() < 0.7 ? [1, 0.78, 0.42] : [0.6, 0.75, 1], i * 3);
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(pos, 3)); g.setAttribute('color', new THREE.BufferAttribute(col, 3));
    this.scene.add(new THREE.Points(g, new THREE.PointsMaterial({ size: 0.35, vertexColors: true, fog: false, transparent: true, opacity: 0.8 })));
    // la luce lontana a sud-ovest: Pero, la meta
    const far = this.img('luce_lontana');
    if (far) {
      const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: pixelTex(far), fog: false, color: 0xffb45a }));
      s.scale.set(1.4, 1, 1); s.position.set(-30, 2, 60); this.scene.add(s);
      this.farGlow = this.glowAt(-30, 2, 60, 10, 0.5); this.farGlow.material.fog = false;
    }
  }

  // strati dipinti dietro la Terrazza (cielo, città, Tre Torri), con parallasse orizzontale
  backdrop(layers) {
    this.layers = [];
    layers.forEach((L, i) => {
      const img = this.img(L.img.replace(/^.*\/|\.png$/g, '')); if (!img) return;
      const w = 96, h = w * img.height / img.width;
      const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ map: pixelTex(img), transparent: i > 0, fog: false, depthWrite: false }));
      m.position.set(this.cols / 2, -h / 2 + 3 + i * 0.5, -14 + i * 2);
      m.renderOrder = -10 + i;
      this.scene.add(m);
      this.layers.push({ m, p: L.parallax });
    });
  }

  // elementi in primo piano (archi, festoni): piani rivolti alla camera, sfocati dal tilt-shift
  foreground(list) {
    for (const f of list) {
      const img = this.img(f.img.replace(/^.*\/|\.png$/g, '')); if (!img) continue;
      const w = f.width || img.width / 25, h = w * img.height / img.width;
      const map = pixelTex(img);
      const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshStandardMaterial({ map, alphaTest: 0.5, side: THREE.DoubleSide, emissive: 0xffffff, emissiveMap: map, emissiveIntensity: 0.3 }));
      m.rotation.x = -TILT;
      m.position.set(f.at[0] + 0.5, f.y + h / 2, f.at[1] + 0.5);
      this.scene.add(m);
    }
  }

  snowfall() {
    const n = 600, pos = new Float32Array(n * 3);
    for (let i = 0; i < n; i++) { pos[i * 3] = Math.random() * 30 - 15; pos[i * 3 + 1] = Math.random() * 12; pos[i * 3 + 2] = Math.random() * 30 - 15; }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    this.snow = new THREE.Points(g, new THREE.PointsMaterial({ size: 0.07, color: 0xffffff, transparent: true, opacity: 0.8, depthWrite: false }));
    this.scene.add(this.snow);
  }

  // ------------------------------------------------------------------ luci
  setLightState(name) {
    const st = this.level.lights[name];
    if (!st || this.lightName === name) return;
    this.lightName = name;
    this.target = st;
    if (st.key?.at) this.key.position.set(st.key.at[0] + 0.5, st.key.y ?? 1.6, st.key.at[1] + 0.5);
  }

  applyLight(st, k) {
    const L = this.light;
    const lerp = (a, b) => a + (b - a) * k;
    L.fogMul = lerp(L.fogMul ?? 1, st.fogMul ?? 1);
    L.hemi = lerp(L.hemi ?? 0.5, st.hemi ?? 0.5);
    L.moon = lerp(L.moon ?? 1, st.moon ?? 1);
    L.bloom = lerp(L.bloom ?? 0.5, st.bloom ?? 0.5);
    L.keyI = lerp(L.keyI ?? 0, st.key?.intensity ?? 0);
    const fc = this.scene.fog.color; fc.lerp(new THREE.Color(st.fog ?? 0x0a1426), k);
    this.scene.background.copy(fc).multiplyScalar(0.5);
    this.scene.fog.density = 0.42 / this.camDist * L.fogMul;
    this.hemi.intensity = L.hemi; this.moon.intensity = L.moon; this.bloom.strength = L.bloom;
    if (st.key) { this.key.color.lerp(new THREE.Color(st.key.color), k); this.key.distance = st.key.dist || 6; }
    this.key.intensity = L.keyI;
  }

  firework(st) {
    const f = st.fireworks;
    if (!f || f === 'lontani') return;
    const colors = f.colors;
    const color = colors[Math.floor(Math.random() * colors.length)];
    const a = Math.random() * Math.PI * 2;
    const p = new THREE.Vector3(this.hero.x + Math.cos(a) * (f.dist || 9) * 0.6, f.y || 4, this.hero.z - 4 - Math.random() * 6);
    const name = { 0xff4a5a: 'fuoco_rosso', 0xffd23f: 'fuoco_oro', 0xff5ab4: 'fuoco_magenta', 0x5ae0ff: 'fuoco_ciano' }[color] || 'fuoco_oro';
    const img = this.img(name);
    const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: img ? pixelTex(img) : this.glowTex, color: 0xffffff, transparent: true, depthWrite: false, fog: false }));
    s.position.copy(p); s.scale.set(0.2, 0.2, 1); this.scene.add(s);
    const halo = this.glowAt(p.x, p.y, p.z, 4, 0.6, new THREE.Color(color)); halo.material.fog = false;
    const L = this.fwPool[this.fw.length % this.fwPool.length];
    L.position.copy(p); L.color.set(color);
    this.fw.push({ s, halo, L, t: 0, peak: f.peak || 5, fade: f.fade || 0.7 });
  }

  // ------------------------------------------------------------------ ciclo
  // hero: { x, z }; ritorna nulla. Chiamato dalla scena Phaser a ogni frame.
  update(dt, t, hero, { zoneLight } = {}) {
    this.hero = hero;
    if (zoneLight) this.setLightState(zoneLight);
    if (this.target) this.applyLight(this.target, Math.min(1, dt * 1.8));
    const st = this.target || {};
    // fuochi d'artificio
    if (st.fireworks && st.fireworks !== 'lontani') {
      this.fwT -= dt;
      if (this.fwT <= 0) { const [a, b] = st.fireworks.every; this.fwT = a + Math.random() * (b - a); this.firework(st); }
    }
    this.fw = this.fw.filter(f => {
      f.t += dt;
      const k = f.t / f.fade;
      f.s.scale.setScalar(0.2 + Math.min(1, k * 3) * 2.2);
      f.s.material.opacity = f.halo.material.opacity = Math.max(0, 1 - k);
      f.L.intensity = Math.max(0, f.peak * (1 - k));
      if (k >= 1) { this.scene.remove(f.s, f.halo); return false; }
      return true;
    });
    // camera dall'alto, come su un plastico
    this.camLook.lerp(this.v.set(hero.x, 0.4, hero.z - 0.6), 1 - Math.pow(0.002, dt));
    const cam = this.camera;
    cam.position.set(this.camLook.x, this.camLook.y + Math.sin(PITCH) * this.camDist, this.camLook.z + Math.cos(PITCH) * this.camDist);
    cam.lookAt(this.camLook);
    for (const L of this.layers || []) L.m.position.x = this.cols / 2 + (this.camLook.x - this.cols / 2) * (1 - L.p);
    this.moon.position.set(hero.x - 6, 14, hero.z + 4); this.moon.target.position.set(hero.x, 0, hero.z);
    if (st.key && !st.key.at) this.key.position.set(hero.x + 0.3, st.key.y ?? 0.8, hero.z + 0.2);
    // lanterne: le più vicine accendono una luce vera
    for (const L of this.lanterns) { L.d = L.p.distanceToSquared(this.v.set(hero.x, 1, hero.z)); L.h.material.opacity = 0.45 + Math.sin(t * 2.3 + L.ph) * 0.08; }
    [...this.lanterns].sort((a, b) => a.d - b.d).slice(0, this.lampPool.length).forEach((L, i) => {
      this.lampPool[i].position.set(L.p.x, L.p.y, L.p.z + 0.3); this.lampPool[i].intensity = 2.4 + Math.sin(t * 2.3 + L.ph) * 0.4;
    });
    this.machineLights?.forEach(m => { m.s.material.opacity = 0.35 + Math.max(0, Math.sin(t * 3 + m.ph)) * 0.6; });
    // neve
    const sp = this.snow.geometry.attributes.position;
    for (let i = 0; i < sp.count; i++) { let y = sp.getY(i) - dt * 0.7; if (y < 0) y += 12; sp.setY(i, y); }
    sp.needsUpdate = true; this.snow.position.set(hero.x, 0, hero.z);
  }

  // sagome dorate per chi è coperto da un muro
  occlusion(figs) {
    for (const f of figs) {
      if (!f.userData.ghost) continue;
      let hidden = false;
      for (const hgt of [0.25, 0.7]) {
        this.v.set(f.position.x, hgt, f.position.z);
        this.ray.set(this.camera.position, this.v.clone().sub(this.camera.position).normalize());
        this.ray.far = this.camera.position.distanceTo(this.v) - 0.3;
        if (this.ray.intersectObjects(this.occluders, false).length) { hidden = true; break; }
      }
      f.userData.ghost.visible = hidden;
    }
  }

  render() { this.composer.render(); }

  // posizione sullo schermo (pixel della finestra) di un punto del mondo
  toScreen(x, y, z) {
    this.v.set(x, y, z).project(this.camera);
    return { x: (this.v.x + 1) / 2 * innerWidth, y: (1 - this.v.y) / 2 * innerHeight };
  }

  show(on) { this.canvas.style.display = on ? 'block' : 'none'; }

  dispose() {
    removeEventListener('resize', this.onResize);
    this.scene.traverse(o => {
      o.geometry?.dispose?.();
      [].concat(o.material || []).forEach(m => { m.map?.dispose?.(); m.dispose?.(); });
    });
    this.composer.dispose?.();
    this.renderer.dispose();
    this.renderer.forceContextLoss();
    // un canvas nuovo: il contesto WebGL perso non si riusa, e il prossimo Canto ne crea uno suo
    const fresh = this.canvas.cloneNode(false);
    fresh.style.display = 'none';
    this.canvas.replaceWith(fresh);
  }
}
