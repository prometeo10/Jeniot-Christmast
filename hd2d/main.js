// Prova HD-2D: la Cittadella delle Tre Torri come diorama 3D, con i personaggi in pixel art.
// Riusa i dati della tappa (src/maps.js), la pixel art (src/art.js) e la Compagnia (src/party.js).
import * as THREE from 'three';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { ShaderPass } from 'three/addons/postprocessing/ShaderPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';
import { HorizontalTiltShiftShader } from 'three/addons/shaders/HorizontalTiltShiftShader.js';
import { VerticalTiltShiftShader } from 'three/addons/shaders/VerticalTiltShiftShader.js';
import { MAPS } from '../src/maps.js';
import { HERO, COLLEAGUES, speaker } from '../src/story.js';
import { HEROES } from '../src/party.js';
import { person, paint, ITEMS, BASE } from '../src/art.js';
import { sfx, playMusic, unlockAudio } from '../src/audio.js';

const M = MAPS[1];
const rows = [...M.layout];
const COLS = rows[0].length, ROWS = rows.length;
const WALL_H = 1.35;
const SPEED = 3.9; // tile al secondo
const REACH = 1.35;
const PITCH = THREE.MathUtils.degToRad(54);
const TILT = PITCH * 0.7;

// ------------------------------------------------------------------ pixel art -> canvas
const canv = {};
const fake = {
  textures: {
    exists: k => !!canv[k],
    createCanvas: (k, w, h) => {
      const c = document.createElement('canvas');
      c.width = w; c.height = h; canv[k] = c;
      return { getContext: () => c.getContext('2d'), refresh() {} };
    },
  },
};
const heroLook = id => (id === 'tu' ? HERO : HEROES[id] || COLLEAGUES[id]);
const sprKey = id => `p_${id}`;
function makePerson(id) {
  if (!canv[sprKey(id)]) { person(fake, sprKey(id), heroLook(id), 4); person(fake, `big_${id}`, heroLook(id), 12); }
  return canv[sprKey(id)];
}
function itemCanvas(id) { if (!canv[`i_${id}`]) paint(fake, `i_${id}`, ITEMS[id], BASE, 4); return canv[`i_${id}`]; }
function texOf(canvas) {
  const t = new THREE.CanvasTexture(canvas);
  t.magFilter = THREE.NearestFilter; t.minFilter = THREE.NearestFilter; t.generateMipmaps = false;
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}
function glowTexture(inner = 'rgba(255,214,140,1)', mid = 'rgba(255,180,90,0.35)') {
  const c = document.createElement('canvas'); c.width = c.height = 128;
  const g = c.getContext('2d').createRadialGradient(64, 64, 2, 64, 64, 64);
  g.addColorStop(0, inner); g.addColorStop(0.3, mid); g.addColorStop(1, 'rgba(0,0,0,0)');
  const x = c.getContext('2d'); x.fillStyle = g; x.fillRect(0, 0, 128, 128);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; return t;
}

// ------------------------------------------------------------------ renderer e scena
const view = document.getElementById('view');
const renderer = new THREE.WebGLRenderer({ antialias: false, powerPreference: 'high-performance' });
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 1.75));
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFShadowMap;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.05;
view.appendChild(renderer.domElement);

const scene = new THREE.Scene();
scene.background = new THREE.Color(0x05080f);
scene.fog = new THREE.FogExp2(0x0a1426, 0.03);
const camera = new THREE.PerspectiveCamera(30, 1, 0.5, 200);

scene.add(new THREE.HemisphereLight(0x5b78b0, 0x0b0f1c, 0.55));
const moon = new THREE.DirectionalLight(0x9fb8ff, 1.2);
moon.castShadow = true;
moon.shadow.mapSize.set(2048, 2048);
Object.assign(moon.shadow.camera, { left: -11, right: 11, top: 11, bottom: -11, near: 1, far: 50 });
moon.shadow.bias = -0.0006;
moon.shadow.normalBias = 0.02;
scene.add(moon, moon.target);

// ------------------------------------------------------------------ mappa
const tile = (c, r) => rows[r]?.[c] ?? '#';
const setTile = (c, r, ch) => { rows[r] = rows[r].slice(0, c) + ch + rows[r].slice(c + 1); };
const solid = (c, r) => '#~DSN'.includes(tile(c, r));
const rng = (() => { let s = 7; return () => (s = (s * 16807) % 2147483647) / 2147483647; })();

// pavimento: lastre di vetro scuro, una texture per tutta la mappa
{
  const P = 32;
  const c = document.createElement('canvas'); c.width = COLS * P; c.height = ROWS * P;
  const x = c.getContext('2d');
  for (let r = 0; r < ROWS; r++) for (let cc = 0; cc < COLS; cc++) {
    if (tile(cc, r) === '~') continue;
    x.fillStyle = (cc + r) % 2 ? '#22324f' : '#1f2e4a';
    x.fillRect(cc * P, r * P, P, P);
    x.fillStyle = '#34507c'; x.fillRect(cc * P, r * P, P, 1); x.fillRect(cc * P, r * P, 1, P);
    if (rng() < 0.3) { x.fillStyle = 'rgba(160,190,230,0.18)'; x.fillRect(cc * P + 6, r * P + 6, 2, 12); }
  }
  const t = texOf(c);
  const floor = new THREE.Mesh(new THREE.PlaneGeometry(COLS, ROWS), new THREE.MeshStandardMaterial({ map: t, roughness: 0.42, metalness: 0.25, transparent: true, alphaTest: 0.5 }));
  floor.rotation.x = -Math.PI / 2;
  floor.position.set(COLS / 2, 0, ROWS / 2);
  floor.receiveShadow = true;
  scene.add(floor);
}

// la città sotto la terrazza: luci lontane, nella nebbia
{
  const n = 1400, pos = new Float32Array(n * 3), col = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) {
    pos[i * 3] = COLS / 2 + (rng() - 0.5) * 140; pos[i * 3 + 1] = -26 - rng() * 4; pos[i * 3 + 2] = -10 - rng() * 70;
    const warm = rng() < 0.7; col.set(warm ? [1, 0.78, 0.42] : [0.6, 0.75, 1], i * 3);
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  g.setAttribute('color', new THREE.BufferAttribute(col, 3));
  scene.add(new THREE.Points(g, new THREE.PointsMaterial({ size: 0.35, vertexColors: true, fog: false, transparent: true, opacity: 0.8 })));
}

// muri: pietra-vetro delle Torri con finestre accese che fanno bloom
const wallTex = (() => {
  const c = document.createElement('canvas'); c.width = 32; c.height = 48;
  const x = c.getContext('2d');
  x.fillStyle = '#1a2a48'; x.fillRect(0, 0, 32, 48);
  x.fillStyle = '#243a62'; x.fillRect(0, 0, 32, 2); x.fillRect(0, 0, 1, 48);
  x.fillStyle = '#0d1628'; x.fillRect(5, 10, 9, 14); x.fillRect(18, 10, 9, 14); x.fillRect(5, 30, 9, 12); x.fillRect(18, 30, 9, 12);
  return texOf(c);
})();
const winTex = (() => {
  const c = document.createElement('canvas'); c.width = 32; c.height = 48;
  const x = c.getContext('2d');
  x.fillStyle = '#000'; x.fillRect(0, 0, 32, 48);
  x.fillStyle = '#ffcf7a'; x.fillRect(5, 10, 9, 14);
  x.fillStyle = '#8a6a30'; x.fillRect(18, 30, 9, 12);
  return texOf(c);
})();
const topTex = (() => {
  const c = document.createElement('canvas'); c.width = c.height = 32;
  const x = c.getContext('2d');
  x.fillStyle = '#2c4470'; x.fillRect(0, 0, 32, 32);
  x.fillStyle = '#4a6c9e'; x.fillRect(0, 0, 32, 3); x.fillRect(0, 0, 3, 32);
  x.fillStyle = '#1c2c4a'; x.fillRect(0, 29, 32, 3); x.fillRect(29, 0, 3, 32);
  x.fillStyle = '#365586'; x.fillRect(8, 8, 16, 16);
  x.fillStyle = 'rgba(255,255,255,0.12)'; x.fillRect(10, 10, 3, 10);
  return texOf(c);
})();
const topMat = new THREE.MeshStandardMaterial({ map: topTex, roughness: 0.5, metalness: 0.2 });
const wallGeo = new THREE.BoxGeometry(1, WALL_H, 1);
const walls = [];
const wallMeshes = [];
const ray = new THREE.Raycaster();
for (let r = 0; r < ROWS; r++) for (let c = 0; c < COLS; c++) {
  const ch = tile(c, r);
  if (ch !== '#' && ch !== 'D') continue;
  const lit = rng() < 0.28;
  const side = new THREE.MeshStandardMaterial({ map: wallTex, roughness: 0.55, metalness: 0.2, emissive: lit ? 0xffffff : 0x000000, emissiveMap: lit ? winTex : null, emissiveIntensity: 1.6 });
  const top = topMat;
  const m = new THREE.Mesh(wallGeo, [side, side, top, side, side, side]);
  m.position.set(c + 0.5, WALL_H / 2, r + 0.5);
  m.castShadow = true; m.receiveShadow = true;
  scene.add(m);
  walls.push({ m, c, r, mats: [side, top] });
  wallMeshes.push(m);
}

// il portone in fondo: cornice d'oro
for (let r = 0; r < ROWS; r++) for (let c = 0; c < COLS; c++) {
  if (tile(c, r) !== 'D') continue;
  const g = new THREE.Group();
  const gold = new THREE.MeshStandardMaterial({ color: 0xe8c872, emissive: 0xe8c872, emissiveIntensity: 0.6, metalness: 0.8, roughness: 0.3 });
  const dark = new THREE.MeshStandardMaterial({ color: 0x0b0b10, roughness: 0.9 });
  const door = new THREE.Mesh(new THREE.BoxGeometry(2.6, 1.6, 0.2), dark); door.position.y = 0.8; g.add(door);
  [[-1.3, 0.8, 0.06, 1.6], [1.3, 0.8, 0.06, 1.6], [0, 1.6, 2.66, 0.06], [0, 0.8, 0.04, 1.6]].forEach(([x, y, w, h]) => {
    const b = new THREE.Mesh(new THREE.BoxGeometry(w, h, 0.24), gold); b.position.set(x, y, 0); g.add(b);
  });
  g.position.set(c + 0.5, 0, r + 0.42);
  scene.add(g);
  walls.push({ m: g, c, r, mats: [dark, gold] });
}

// la Stella spenta sul suo piedistallo
let starMesh;
for (let r = 0; r < ROWS; r++) for (let c = 0; c < COLS; c++) {
  if (tile(c, r) !== 'S') continue;
  const ped = new THREE.Mesh(new THREE.CylinderGeometry(0.42, 0.5, 0.7, 8), new THREE.MeshStandardMaterial({ color: 0x3f5f8f, roughness: 0.4, metalness: 0.4 }));
  ped.position.set(c + 0.5, 0.35, r + 0.5); ped.castShadow = true; scene.add(ped);
  starMesh = new THREE.Sprite(new THREE.SpriteMaterial({ map: texOf(itemCanvas('star')), color: 0x9a8a60 }));
  starMesh.scale.set(0.8, 0.8, 1); starMesh.position.set(c + 0.5, 1.25, r + 0.5); scene.add(starMesh);
  const halo = new THREE.Sprite(new THREE.SpriteMaterial({ map: glowTexture('rgba(200,220,255,0.6)', 'rgba(140,170,230,0.15)'), blending: THREE.AdditiveBlending, depthWrite: false }));
  halo.scale.set(3, 3, 1); halo.position.copy(starMesh.position); scene.add(halo);
  const pl = new THREE.PointLight(0x9fb8ff, 3, 6, 1.6); pl.position.set(c + 0.5, 1.6, r + 0.5); scene.add(pl);
}

// lanterne lungo i muri: tante luci finte, sei luci vere che si spostano sulle più vicine
const lanterns = [];
const glowTex = glowTexture();
const lanternTex = texOf((() => { paint(fake, 'lan', ['..K..', '.KKK.', 'KYYYK', 'KYTYK', 'KYYYK', '.KKK.', '..K..'], BASE, 4); return canv.lan; })());
for (let r = 1; r < ROWS; r++) for (let c = 0; c < COLS; c++) {
  if (tile(c, r) !== '.' || tile(c, r - 1) !== '#' || rng() > 0.2) continue;
  const p = new THREE.Vector3(c + 0.5, 1.0, r + 0.08);
  const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: lanternTex, color: 0xffffff }));
  s.scale.set(0.32, 0.45, 1); s.position.copy(p); scene.add(s);
  const h = new THREE.Sprite(new THREE.SpriteMaterial({ map: glowTex, blending: THREE.AdditiveBlending, depthWrite: false, opacity: 0.55 }));
  h.scale.set(1.6, 1.6, 1); h.position.copy(p); scene.add(h);
  lanterns.push({ p, h, ph: rng() * 6 });
}
const lampPool = Array.from({ length: 6 }, () => { const l = new THREE.PointLight(0xffb45a, 0, 4.2, 1.7); scene.add(l); return l; });

// ------------------------------------------------------------------ figure (sprite verticali illuminati)
const blobTex = glowTexture('rgba(0,0,0,0.7)', 'rgba(0,0,0,0.35)');
// sagoma piena dorata di uno sprite (per vederlo dietro i muri)
const silCache = new Map();
function silhouette(canvas) {
  if (silCache.has(canvas)) return silCache.get(canvas);
  const c = document.createElement('canvas'); c.width = canvas.width; c.height = canvas.height;
  const x = c.getContext('2d'); x.drawImage(canvas, 0, 0);
  x.globalCompositeOperation = 'source-in'; x.fillStyle = '#e8c872'; x.fillRect(0, 0, c.width, c.height);
  const t = texOf(c); silCache.set(canvas, t); return t;
}
function figure(canvas, h = 1.3, { lit = true } = {}) {
  const w = h * canvas.width / canvas.height;
  const mat = new THREE.MeshStandardMaterial({ map: texOf(canvas), alphaTest: 0.5, side: THREE.DoubleSide, roughness: 0.9 });
  // un filo di luce propria: i personaggi restano leggibili anche nel buio
  mat.emissive = new THREE.Color(0xffffff); mat.emissiveMap = mat.map; mat.emissiveIntensity = lit ? 0.22 : 0.8;
  const geo = new THREE.PlaneGeometry(w, h); geo.translate(0, h / 2, 0);
  const m = new THREE.Mesh(geo, mat);
  m.rotation.x = -TILT; // inclinati verso la camera, come le figure di un plastico
  m.castShadow = true;
  // sagoma dorata visibile solo dove un muro copre la figura: i muri restano sempre interi
  const ghost = new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ map: silhouette(canvas), alphaTest: 0.5, transparent: true, opacity: 0.55, depthWrite: false, depthFunc: THREE.GreaterDepth }));
  ghost.rotation.x = -TILT; ghost.renderOrder = 10; ghost.visible = false;
  const g = new THREE.Group(); g.add(m, ghost);
  const blob = new THREE.Mesh(new THREE.PlaneGeometry(w * 1.1, w * 0.55), new THREE.MeshBasicMaterial({ map: blobTex, transparent: true, depthWrite: false }));
  blob.rotation.x = -Math.PI / 2; blob.position.y = 0.01; g.add(blob);
  g.userData = { body: m, ghost, w };
  scene.add(g);
  return g;
}
const at = ([c, r]) => new THREE.Vector3(c + 0.5, 0, r + 0.5);
const grey = (g, on) => g.userData.body.material.color.set(on ? 0x8890a8 : 0xffffff);

// ------------------------------------------------------------------ stato
const party = ['tu'];
let active = 'tu';
const inv = new Set(), talked = new Set();
let hasGift = false;

const hero = figure(makePerson('tu'));
hero.position.copy(at(M.start));
const heroLight = new THREE.PointLight(0xffc27a, 3.2, 6, 1.4); heroLight.castShadow = false; scene.add(heroLight);
// alone della lanterna sul pavimento
const heroHalo = new THREE.Mesh(new THREE.PlaneGeometry(3.2, 3.2), new THREE.MeshBasicMaterial({ map: glowTex, blending: THREE.AdditiveBlending, depthWrite: false, transparent: true, opacity: 0.22 }));
heroHalo.rotation.x = -Math.PI / 2; scene.add(heroHalo);
let followers = [];
const trail = [];

const npcs = M.npcs.map(n => { const g = figure(makePerson(n.hero)); g.position.copy(at(n.at)); grey(g, true); return { ...n, g, kind: 'npc' }; });
const guardian = { ...M.guardian, kind: 'guardian' };
guardian.g = figure(makePerson(M.guardian.id)); guardian.g.position.copy(at(M.guardian.at)); grey(guardian.g, true);

const items = M.items.map(it => {
  const g = new THREE.Sprite(new THREE.SpriteMaterial({ map: texOf(itemCanvas(it.id)), color: 0xbfc6d4 }));
  g.scale.set(0.5, 0.5, 1); const p = at(it.at); g.position.set(p.x, 0.65, p.z); scene.add(g);
  const h = new THREE.Sprite(new THREE.SpriteMaterial({ map: glowTex, blending: THREE.AdditiveBlending, depthWrite: false, opacity: 0.7 }));
  h.scale.set(1.3, 1.3, 1); h.position.copy(g.position); scene.add(h);
  return { ...it, g, h, kind: 'item', base: g.position.y };
});
const sparkTex = texOf(itemCanvas('spark'));
const signs = (M.signs || []).map(sg => {
  const g = new THREE.Sprite(new THREE.SpriteMaterial({ map: sparkTex, blending: THREE.AdditiveBlending, depthWrite: false }));
  g.scale.set(0.3, 0.3, 1); const p = at(sg.at); g.position.set(p.x, 0.9, p.z); scene.add(g);
  return { ...sg, g, kind: 'sign' };
});
// nastri rossi: due fasce incrociate tese tra i muri
const tapes = [];
for (let r = 0; r < ROWS; r++) for (let c = 0; c < COLS; c++) {
  if (tile(c, r) !== 'N') continue;
  const g = new THREE.Group();
  const red = new THREE.MeshStandardMaterial({ color: 0xd62839, emissive: 0x5a0a12, roughness: 0.5 });
  [0.5, -0.5].forEach(a => { const b = new THREE.Mesh(new THREE.BoxGeometry(1.25, 0.09, 0.04), red); b.rotation.z = a; b.position.y = 0.6; b.castShadow = true; g.add(b); });
  const seal = new THREE.Mesh(new THREE.CylinderGeometry(0.11, 0.11, 0.05, 12), new THREE.MeshStandardMaterial({ color: 0x9e1a29, roughness: 0.4 }));
  seal.rotation.x = Math.PI / 2; seal.position.set(0, 0.6, 0.04); g.add(seal);
  g.position.copy(at([c, r])); scene.add(g);
  tapes.push({ id: `${c},${r}`, c, r, g, kind: 'tape' });
}

// neve
const snow = (() => {
  const n = 700, pos = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) { pos[i * 3] = rng() * 30 - 15; pos[i * 3 + 1] = rng() * 12; pos[i * 3 + 2] = rng() * 30 - 15; }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  const p = new THREE.Points(g, new THREE.PointsMaterial({ size: 0.07, color: 0xffffff, transparent: true, opacity: 0.8, depthWrite: false }));
  scene.add(p); return p;
})();

// ------------------------------------------------------------------ post-processing: bloom e tilt-shift (effetto diorama)
const composer = new EffectComposer(renderer);
composer.addPass(new RenderPass(scene, camera));
const bloom = new UnrealBloomPass(new THREE.Vector2(256, 256), 0.5, 0.5, 0.8);
composer.addPass(bloom);
const tiltH = new ShaderPass(HorizontalTiltShiftShader);
const tiltV = new ShaderPass(VerticalTiltShiftShader);
composer.addPass(tiltH); composer.addPass(tiltV);
composer.addPass(new OutputPass());

let camDist = 14;
function resize() {
  const w = window.innerWidth, h = window.innerHeight;
  renderer.setSize(w, h); composer.setSize(w, h);
  camera.aspect = w / h;
  // almeno ~8 tile di larghezza visibili, anche in verticale sul telefono
  const half = Math.tan(THREE.MathUtils.degToRad(camera.fov / 2));
  camDist = Math.max(11, (camera.aspect > 1 ? 12 : 5.6) / (2 * half * camera.aspect));
  camera.updateProjectionMatrix();
  scene.fog.density = 0.42 / camDist;
  tiltH.uniforms.h.value = 2.4 / w; tiltV.uniforms.v.value = 2.4 / h;
  tiltH.uniforms.r.value = tiltV.uniforms.r.value = 0.45;
}
addEventListener('resize', resize); resize();

// ------------------------------------------------------------------ interfaccia
const $ = id => document.getElementById(id);
const ui = { area: $('area'), obj: $('objective'), slots: $('slots'), prompt: $('prompt'), act: $('act'), party: $('party'), toast: $('toast') };
ui.obj.textContent = M.objective;
const slotEls = M.items.map(it => {
  const d = document.createElement('div'); d.className = 'slot';
  const im = document.createElement('img'); im.src = itemCanvas(it.id).toDataURL(); d.appendChild(im);
  ui.slots.appendChild(d); return { id: it.id, d };
});
let toastT;
function toast(h, s = '') {
  ui.toast.querySelector('.h').textContent = h; ui.toast.querySelector('.s').textContent = s;
  ui.toast.style.opacity = 1; clearTimeout(toastT); toastT = setTimeout(() => (ui.toast.style.opacity = 0), 2800);
}
const portrait = id => { makePerson(id); return canv[`big_${id}`].toDataURL(); };
function drawParty() {
  ui.party.innerHTML = '';
  if (party.length < 2) return;
  const lab = document.createElement('div'); lab.className = 'lab serif';
  lab.textContent = `Guida: ${HEROES[active].short} · ${HEROES[active].field.name}`; ui.party.appendChild(lab);
  party.forEach(id => {
    const b = document.createElement('div'); b.className = 'pp' + (id === active ? ' lead' : '');
    const im = document.createElement('img'); im.src = portrait(id); b.appendChild(im);
    b.addEventListener('pointerdown', e => { e.stopPropagation(); lead(id); });
    ui.party.appendChild(b);
  });
}
function lead(id) {
  if (dlg.open || id === active) return;
  active = id; sfx.blip();
  const old = hero.userData.body;
  old.material.map = texOf(makePerson(id)); old.material.emissiveMap = old.material.map; old.material.needsUpdate = true;
  hero.userData.ghost.material.map = silhouette(makePerson(id));
  syncFollowers(); drawParty();
}
function syncFollowers() {
  followers.forEach(f => scene.remove(f));
  followers = party.filter(id => id !== active).map(id => { const f = figure(makePerson(id)); f.position.copy(hero.position); return f; });
}

// ------------------------------------------------------------------ dialoghi
const dlg = {
  el: $('dlg'), name: document.querySelector('#dlg .name'), body: document.querySelector('#dlg .body'),
  opts: document.querySelector('#dlg .opts'), por: document.querySelector('#dlg .por'), tri: document.querySelector('#dlg .tri'),
  open: false, lines: [], i: -1, typing: null, full: '', choosing: null, action: null, done: null, at: 0,
  show(lines, done) {
    Object.assign(this, { lines: [...lines], i: -1, action: null, done, open: true, at: performance.now() });
    this.el.style.display = 'block'; this.next(true);
  },
  next(force) {
    if (!this.open || this.choosing) return;
    if (!force && performance.now() - this.at < 160) return;
    if (this.typing) { clearInterval(this.typing); this.typing = null; this.body.textContent = this.full; return; }
    this.i++;
    if (this.i >= this.lines.length) return this.close();
    const l = this.lines[this.i];
    if (l.choices) return this.ask(l.choices);
    const who = l.who === 'narratore' ? null : speaker(l.who);
    this.name.textContent = who ? who.name : '';
    this.body.className = 'body' + (who ? '' : ' nar');
    if (who) { this.por.src = portrait(l.who === 'tu' ? 'tu' : l.who); this.por.className = 'por ' + (l.who === 'tu' ? 'l' : 'r'); this.por.style.display = 'block'; }
    else this.por.style.display = 'none';
    this.full = l.text; let n = 0; this.body.textContent = '';
    this.typing = setInterval(() => {
      n++; this.body.textContent = this.full.slice(0, n); if (n % 3 === 0) sfx.blip();
      if (n >= this.full.length) { clearInterval(this.typing); this.typing = null; }
    }, 20);
  },
  ask(choices) {
    this.choosing = choices; this.name.textContent = 'Tu'; this.body.textContent = ''; this.tri.style.display = 'none'; this.por.style.display = 'none';
    this.opts.innerHTML = '';
    choices.forEach((ch, i) => {
      const b = document.createElement('button'); b.className = 'opt'; b.textContent = `${i + 1}.  ${ch.text}`;
      b.addEventListener('click', e => { e.stopPropagation(); this.choose(i); });
      this.opts.appendChild(b);
    });
  },
  choose(i) {
    const ch = this.choosing?.[i]; if (!ch) return;
    this.choosing = null; this.opts.innerHTML = ''; this.tri.style.display = '';
    if (ch.action) this.action = ch.action;
    this.lines.splice(this.i + 1, 0, { who: 'tu', text: ch.text }, ...(ch.reply || []));
    sfx.blip(); this.next(true);
  },
  close() { this.open = false; this.el.style.display = 'none'; const d = this.done; this.done = null; d?.(this.action); },
};
dlg.el.addEventListener('click', () => dlg.next());

// ------------------------------------------------------------------ input
const keys = {};
let joy = null; const mv = { x: 0, z: 0 };
addEventListener('keydown', e => {
  keys[e.code] = true;
  if (['KeyE', 'Space', 'Enter'].includes(e.code)) { e.preventDefault(); if (dlg.open) dlg.next(); else interact(); }
  if (e.code === 'Digit1' && dlg.choosing) dlg.choose(0);
  if (e.code === 'Digit2' && dlg.choosing) dlg.choose(1);
  if (e.code === 'KeyQ' && party.length > 1) lead(party[(party.indexOf(active) + 1) % party.length]);
});
addEventListener('keyup', e => { keys[e.code] = false; });
const joyEl = $('joy'), knob = $('knob');
view.addEventListener('pointerdown', e => {
  unlockAudio();
  if (dlg.open) return;
  joy = { x: e.clientX, y: e.clientY, id: e.pointerId };
  joyEl.style.left = e.clientX + 'px'; joyEl.style.top = e.clientY + 'px'; joyEl.style.display = 'block';
});
addEventListener('pointermove', e => {
  if (!joy || e.pointerId !== joy.id) return;
  const dx = e.clientX - joy.x, dy = e.clientY - joy.y, len = Math.hypot(dx, dy), k = Math.min(1, len / 54);
  mv.x = len > 8 ? dx / len * k : 0; mv.z = len > 8 ? dy / len * k : 0;
  knob.style.transform = `translate(${mv.x * 54}px, ${mv.z * 54}px)`;
});
const endJoy = e => { if (!joy || e.pointerId !== joy.id) return; joy = null; mv.x = mv.z = 0; joyEl.style.display = 'none'; knob.style.transform = ''; };
addEventListener('pointerup', endJoy); addEventListener('pointercancel', endJoy);
ui.act.addEventListener('pointerdown', e => { e.stopPropagation(); interact(); });

// ------------------------------------------------------------------ collisioni e interazioni
function blocked(x, z) {
  const pts = [[x - 0.27, z - 0.12], [x + 0.27, z - 0.12], [x - 0.27, z + 0.2], [x + 0.27, z + 0.2]];
  if (pts.some(([px, pz]) => solid(Math.floor(px), Math.floor(pz)))) return true;
  return [...npcs.filter(n => !n.gone).map(n => n.g), guardian.g].some(g => Math.abs(g.position.x - x) < 0.55 && Math.abs(g.position.z - z) < 0.42);
}
function nearest() {
  const all = [...npcs.filter(n => !n.gone), ...signs, ...items.filter(i => !i.taken), ...tapes.filter(t => !t.gone), guardian];
  let best = null, bd = REACH;
  for (const e of all) {
    const p = e.g.position; const d = Math.hypot(p.x - hero.position.x, p.z - hero.position.z);
    if (d < bd) { bd = d; best = e; }
  }
  return best;
}
function interact() {
  if (dlg.open) return;
  const t = nearest(); if (!t) return;
  unlockAudio();
  if (t.kind === 'npc') {
    const first = !talked.has(t.id); talked.add(t.id);
    if (first) { grey(t.g, false); sfx.happy(); }
    dlg.show(first ? t.talk : (t.again || t.talk.slice(-1)), () => { if (first && t.joins) recruit(t); });
  } else if (t.kind === 'sign') {
    if (!talked.has(t.id)) { talked.add(t.id); t.g.visible = false; }
    dlg.show(t.talk);
  } else if (t.kind === 'item') take(t);
  else if (t.kind === 'tape') cutTape(t);
  else if (t.kind === 'guardian') {
    const first = !talked.has(t.id); talked.add(t.id);
    if (first) { grey(t.g, false); sfx.happy(); ui.obj.textContent = `Trova i ${M.items.length} oggetti per il dono, poi torna da lui`; }
    dlg.show(first ? [...t.meet, ...t.ready] : t.ready, a => {
      if (a === 'duel') toast('Qui parte il duello', 'In questa prova il duello resta quello della versione 2D.');
    });
  }
}
function recruit(n) {
  party.push(n.hero); n.gone = true; sfx.bossDown();
  const g = n.g; const from = g.position.clone(); const t0 = performance.now();
  const step = () => { const k = Math.min(1, (performance.now() - t0) / 500); g.position.lerpVectors(from, hero.position, k); if (k < 1) requestAnimationFrame(step); else { scene.remove(g); syncFollowers(); } };
  step();
  toast(`${HEROES[n.hero].short} si unisce`, `Nuovo dono: ${HEROES[n.hero].field.name}. Tocca i ritratti in basso o premi Q per cambiare guida.`);
  drawParty();
}
function cutTape(t) {
  if (active !== 'solo') { dlg.show(party.includes('solo') ? M.tape.needSwitch : M.tape.locked); return; }
  t.gone = true; setTile(t.c, t.r, '.'); sfx.throw();
  const t0 = performance.now();
  const step = () => { const k = Math.min(1, (performance.now() - t0) / 400); t.g.scale.set(1 - k, 1, 1); t.g.rotation.z = k * 0.6; if (k < 1) requestAnimationFrame(step); else scene.remove(t.g); };
  step(); toast('Nastro tagliato', M.tape.cut);
}
function take(it) {
  it.taken = true; inv.add(it.id); sfx.pickup();
  const t0 = performance.now();
  const step = () => { const k = Math.min(1, (performance.now() - t0) / 400); it.g.position.y = it.base + k * 0.8; it.g.material.opacity = it.h.material.opacity = 1 - k; it.g.material.transparent = true; if (k < 1) requestAnimationFrame(step); else { scene.remove(it.g, it.h); } };
  step();
  slotEls.find(s => s.id === it.id).d.classList.add('on');
  toast(it.name, it.text);
  if (inv.size === M.items.length) setTimeout(() => {
    hasGift = true; sfx.bossDown();
    const d = document.createElement('div'); d.className = 'slot on gift';
    const im = document.createElement('img'); im.src = itemCanvas(M.gift.id).toDataURL(); d.appendChild(im); ui.slots.appendChild(d);
    toast(M.gift.name, M.gift.text); ui.obj.textContent = `Il dono è pronto. Torna da ${speaker(M.guardian.id).name}`;
  }, 2900);
}

// ------------------------------------------------------------------ loop
const clock = new THREE.Timer();
const camPos = new THREE.Vector3(), camLook = new THREE.Vector3();
let areaIdx = -1;
const v = new THREE.Vector3();
function frame() {
  clock.update();
  const dt = Math.min(clock.getDelta(), 0.05), t = clock.getElapsed();
  // movimento
  let vx = mv.x, vz = mv.z;
  if (keys.ArrowLeft || keys.KeyA) vx = -1; if (keys.ArrowRight || keys.KeyD) vx = 1;
  if (keys.ArrowUp || keys.KeyW) vz = -1; if (keys.ArrowDown || keys.KeyS) vz = 1;
  const l = Math.hypot(vx, vz); if (l > 1) { vx /= l; vz /= l; }
  if (dlg.open) vx = vz = 0;
  const p = hero.position;
  const nx = p.x + vx * SPEED * dt, nz = p.z + vz * SPEED * dt;
  if (!blocked(nx, p.z)) p.x = nx;
  if (!blocked(p.x, nz)) p.z = nz;
  const moving = Math.abs(vx) + Math.abs(vz) > 0.05;
  const body = hero.userData.body;
  body.rotation.z = moving ? Math.sin(t * 14) * 0.07 : 0;
  body.position.y = moving ? Math.abs(Math.sin(t * 14)) * 0.05 : 0;
  if (vx) body.scale.x = vx < 0 ? -1 : 1;
  const gh = hero.userData.ghost; gh.rotation.z = body.rotation.z; gh.position.y = body.position.y; gh.scale.x = body.scale.x;
  const last = trail[0];
  if (!last || Math.hypot(last.x - p.x, last.z - p.z) > 0.08) { trail.unshift({ x: p.x, z: p.z, f: body.scale.x }); if (trail.length > 120) trail.pop(); }
  followers.forEach((f, i) => {
    const q = trail[Math.min(trail.length - 1, (i + 1) * 9)]; if (!q) return;
    f.position.set(q.x, 0, q.z); f.userData.body.scale.x = q.f;
    f.userData.body.rotation.z = moving ? Math.sin(t * 14 + i) * 0.07 : 0;
    f.userData.ghost.scale.x = q.f; f.userData.ghost.rotation.z = f.userData.body.rotation.z;
  });
  heroLight.position.set(p.x + 0.3 * body.scale.x, 1.7, p.z - 0.25);
  heroHalo.position.set(p.x, 0.02, p.z);
  heroLight.intensity = 3.2 + Math.sin(t * 3) * 0.3;

  // camera: segue dall'alto con un po' di ritardo, come guardare un plastico
  camLook.lerp(v.set(p.x, 0.4, p.z - 0.6), 1 - Math.pow(0.002, dt));
  const pitch = PITCH;
  camPos.set(camLook.x, camLook.y + Math.sin(pitch) * camDist, camLook.z + Math.cos(pitch) * camDist);
  camera.position.copy(camPos); camera.lookAt(camLook);
  moon.position.set(p.x - 6, 14, p.z + 4); moon.target.position.set(p.x, 0, p.z);

  // i personaggi guardano sempre la camera (solo rotazione orizzontale)
  const yaw = 0;
  [hero, ...followers, ...npcs.map(n => n.g), guardian.g].forEach(g => (g.rotation.y = yaw));

  // sagoma dorata solo quando un muro copre davvero qualcuno della Compagnia
  for (const f of [hero, ...followers]) {
    let hidden = false;
    for (const hgt of [0.25, 0.7]) {
      v.set(f.position.x, hgt, f.position.z);
      ray.set(camera.position, v.clone().sub(camera.position).normalize());
      ray.far = camera.position.distanceTo(v) - 0.3;
      if (ray.intersectObjects(wallMeshes, false).length) { hidden = true; break; }
    }
    f.userData.ghost.visible = hidden;
  }

  // lanterne: le sei più vicine accendono una luce vera
  lanterns.forEach(L => { L.d = L.p.distanceToSquared(p); L.h.material.opacity = 0.45 + Math.sin(t * 2.3 + L.ph) * 0.08; });
  [...lanterns].sort((a, b) => a.d - b.d).slice(0, lampPool.length).forEach((L, i) => {
    lampPool[i].position.copy(L.p).add(v.set(0, 0, 0.3));
    lampPool[i].intensity = 2.6 + Math.sin(t * 2.3 + L.ph) * 0.4;
  });

  items.forEach(it => { if (!it.taken) { it.g.position.y = it.base + Math.sin(t * 2.2 + it.at[0]) * 0.08; } });
  signs.forEach((s, i) => { s.g.material.opacity = 0.35 + Math.abs(Math.sin(t * 1.5 + i)) * 0.65; });
  if (starMesh) starMesh.material.rotation = Math.sin(t * 0.6) * 0.05;

  // neve attorno alla camera
  const sp = snow.geometry.attributes.position;
  for (let i = 0; i < sp.count; i++) {
    let y = sp.getY(i) - dt * 0.7; if (y < 0) y += 12;
    sp.setY(i, y); sp.setX(i, sp.getX(i) + Math.sin(t + i) * dt * 0.15);
  }
  sp.needsUpdate = true;
  snow.position.set(p.x, 0, p.z);

  // area attuale
  const row = Math.floor(p.z); let idx = 0;
  M.areas.forEach((a, i) => { if (row >= a.row) idx = i; });
  if (idx !== areaIdx) { areaIdx = idx; ui.area.textContent = M.areas[idx].name; }

  // suggerimento sopra il bersaglio
  const tg = dlg.open ? null : nearest();
  if (tg) {
    const label = tg.kind === 'tape' ? (active === 'solo' ? 'Taglia' : 'Guarda') : { item: 'Raccogli', sign: 'Guarda' }[tg.kind] || 'Parla';
    v.copy(tg.g.position); v.y = 1.65; v.project(camera);
    ui.prompt.style.left = (v.x + 1) / 2 * innerWidth + 'px'; ui.prompt.style.top = (1 - v.y) / 2 * innerHeight + 'px';
    ui.prompt.textContent = label; ui.prompt.style.display = 'block';
    ui.act.textContent = label; ui.act.style.display = 'block';
  } else { ui.prompt.style.display = 'none'; ui.act.style.display = 'none'; }

  composer.render(dt);
  requestAnimationFrame(frame);
}

// ------------------------------------------------------------------ avvio
camLook.set(hero.position.x, 0.4, hero.position.z);
drawParty();
if (new URLSearchParams(location.search).has('test')) window.hd = { hero, party, get active() { return active; }, nearest, interact, dlg, lead, rows, renderer };
document.getElementById('go').addEventListener('click', () => {
  unlockAudio(); playMusic(0.85);
  const i = document.getElementById('intro'); i.style.opacity = 0; setTimeout(() => i.remove(), 1200);
});
requestAnimationFrame(frame);
