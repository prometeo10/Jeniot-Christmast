// Pixel art disegnata nel codice: ogni sprite è una griglia di caratteri.
// Ogni carattere è un colore della palette (o del personaggio). '.' = trasparente.
import { HERO, COLLEAGUES } from './story.js';
import { HEROES } from './party.js';

const BASE = {
  K: '#1b1b24', W: '#f4f4f4', S: '#f1c7a0', s: '#d9a67c', R: '#d62839', r: '#9e1a29',
  N: '#2b2d42', G: '#2e8b3e', g: '#1f5f2b', Y: '#ffd23f', y: '#c99a12', B: '#4a90e2',
  L: '#cfd8e3', l: '#9aa8b8', O: '#8b5a2b', o: '#5e3a17', P: '#ff7eb6', M: '#6b4a2b',
  m: '#3e2a17', C: '#c43a3a', A: '#777e8a', a: '#4c525c', T: '#ffffff', V: '#7cd1f9',
};

const PERSON = {
  // viandante col cappuccio e una lanterna: porta la luce della Stella
  hero: [
    '....CCCC....',
    '...CCCCCC...',
    '..CCHHHHCC..',
    '..CHSSSSHC..',
    '..CSKSSKSC..',
    '..CSSSSSSC..',
    '..CCSSSSCC..',
    '.CCCCYYCCC..',
    '.CCCCCCCCCK.',
    '.CCcCCCCCKYK',
    '.SCcCCCCCKYK',
    '..CcCCCCC.K.',
    '..CcCCCCC...',
    '..CCCCCCC...',
    '...NN.NN....',
    '...KK.KK....',
  ],
  colleague: [
    '...HHHHHH...',
    '..HHHHHHHH..',
    '..HSSSSSSH..',
    '..SSSSSSSS..',
    '..SKSSSSKS..',
    '..SSSSsSSS..',
    '...SSKKSS...',
    '....SSSS....',
    '..CCCCCCCC..',
    '.CCCCWWCCCC.',
    '.SCCCWWCCCS.',
    '.SCCCCCCCCS.',
    '..CCCCCCCC..',
    '..NNN..NNN..',
    '..NNN..NNN..',
    '..KKK..KKK..',
  ],
};

// Accessori disegnati sopra la base (riga, colonna, pattern).
const LOOKS = {
  glasses: [[4, 2, 'KKKKKKKK'], [4, 3, 'W'], [4, 8, 'W']],
  headset: [[1, 1, 'K'], [1, 10, 'K'], [2, 1, 'K'], [2, 10, 'K'], [3, 1, 'KK'], [3, 9, 'KK'], [4, 1, 'K'], [5, 1, 'K'], [6, 2, 'KK']],
  mug: [[9, 10, 'WW'], [10, 10, 'WRW'], [11, 10, 'WW']],
  phone: [[9, 0, 'K'], [10, 0, 'V'], [11, 0, 'K']],
  cap: [[0, 2, 'BBBBBBBB'], [1, 2, 'BBBBBBBBBB']],
  bun: [[0, 4, 'HHHH']],
  // accessori fantasy
  lens: [[4, 7, 'YYY'], [5, 7, 'Y'], [5, 9, 'Y'], [6, 7, 'YYY'], [5, 8, 'V']],
  feather: [[0, 9, 'T'], [1, 9, 'TP'], [2, 10, 'P'], [3, 10, 'P']],
  lantern: [[8, 0, 'K'], [9, 0, 'Y'], [10, 0, 'Y'], [11, 0, 'K']],
  staff: [[0, 11, 'V'], [1, 11, 'V'], [2, 11, 'O'], [3, 11, 'O'], [4, 11, 'O'], [5, 11, 'O'], [6, 11, 'O'], [7, 11, 'O'], [8, 11, 'O'], [9, 11, 'O'], [10, 11, 'O'], [11, 11, 'O'], [12, 11, 'O'], [13, 11, 'O']],
  crown: [[0, 3, 'Y.YY.Y'], [1, 3, 'YYYYYY']],
  hood: [[0, 2, 'CCCCCCCC'], [1, 1, 'CCCCCCCCCC'], [2, 1, 'C'], [2, 10, 'C'], [3, 1, 'C'], [3, 10, 'C'], [4, 1, 'C'], [4, 10, 'C']],
  earring: [[6, 2, 'Y']],
  heroF: [[3, 2, 'H'], [4, 2, 'H'], [5, 2, 'H'], [6, 2, 'H'], [7, 2, 'H'], [8, 2, 'H'], [3, 9, 'H'], [4, 9, 'H'], [5, 9, 'H'], [6, 9, 'H'], [7, 9, 'H'], [8, 9, 'H']],
  hero: [],
};

function paint(scene, key, rows, palette, scale) {
  const h = rows.length;
  const w = Math.max(...rows.map(r => r.length));
  const tex = scene.textures.createCanvas(key, w * scale, h * scale);
  const c = tex.getContext();
  rows.forEach((row, y) => {
    [...row].forEach((ch, x) => {
      const col = palette[ch];
      if (ch === '.' || !col) return;
      c.fillStyle = col;
      c.fillRect(x * scale, y * scale, scale, scale);
    });
  });
  tex.refresh();
}

function shade(hex, f = 0.7) {
  const n = parseInt(hex.slice(1), 16);
  const r = Math.round((n >> 16) * f), g = Math.round(((n >> 8) & 255) * f), b = Math.round((n & 255) * f);
  return `rgb(${r},${g},${b})`;
}

export function person(scene, key, { hair, shirt, look, detail }, scale) {
  if (scene.textures.exists(key)) return;
  const base = (look === 'hero' || look === 'heroF' ? PERSON.hero : PERSON.colleague).map(r => r.split(''));
  for (const [y, x, pat] of LOOKS[look] || []) {
    [...pat].forEach((ch, i) => { if (base[y] && x + i < 12) base[y][x + i] = ch; });
  }
  const rows = base.map(r => r.join(''));
  paint(scene, key, rows, { ...BASE, H: hair, C: shirt, c: shade(shirt), W: detail || BASE.W }, scale);
}

const ITEMS = {
  spark: ['...Y...', '..YTY..', 'YYTTTYY', '.YTTTY.', '..YTY..', '.Y...Y.'],
  shard: ['...V..', '..VT..', '..VV..', '.VTV..', '.VVVV.', 'VVTVV.', '.VVVVV', '..VVV.'],
  wisp: ['...P...', '..PTP..', '.PPTPP.', '.PTTTP.', 'PPTTTPP', '.PPPPP.', '..PPP..', '...P...'],
  icicle: ['BBBBBB', 'BVTVVB', '.BVVB.', '.BVB..', '..BB..', '..B...', '..B...'],
  ice: ['...VVVVV....', '.VVTVVVVVTV.', 'VVVVVTVVVVVV', '.VTVVVVVTVV.', '...VVVVVV...'],
  crow: ['K.......K', 'KK.....KK', '.KKK.KKK.', '..KKKKK..', '...KYK...', '....K....'],
  ember: ['..Y..', '.YRY.', 'YRRRY', '.RRR.', '..R..'],
  gear: ['...aa...', '.aaAAaa.', '.aAAAAa.', 'aAAKKAAa', 'aAAKKAAa', '.aAAAAa.', '.aaAAaa.', '...aa...'],
  car: ['..aaaaaa..', '.aVVVVVVa.', 'aaaaaaaaaa', 'aYaaaaaaYa', 'aYaaaaaaYa', 'aaaaaaaaaa', 'K.K....K.K'],
  cuffie: ['..KKKKKK..', '.K......K.', 'K........K', 'K........K', 'RR......RR', 'RRR....RRR', 'RRR....RRR', '.R......R.'],
  panettone: ['...yyyy...', '..yYYYYy..', '.yYYYYYYy.', 'OOOOOOOOOO', 'OoOOOoOOoO', 'OOOOOOOOOO', 'OOoOOOOoOO', 'OOOOOOOOOO'],
  tazza: ['.l..l.', 'RRRRRR..', 'RTTTTRRR', 'RRRRRR.R', 'RTTTTRRR', 'RRRRRR..', '.RRRR...'],
  heart: ['.RR.RR.', 'RRRRRRR', 'RRRRRRR', '.RRRRR.', '..RRR..', '...R...'],
  heartEmpty: ['.aa.aa.', 'a..a..a', 'a.....a', '.a...a.', '..a.a..', '...a...'],
  snow: ['.T.', 'TTT', '.T.'],
  pennino: ['......K', '.....Ka', '....Ka.', '...Ka..', '..OO...', '.OOO...', 'OO.....'],
  china: ['..KK..', '..aa..', '.KKKK.', 'KKKKKK', 'KKTKKK', 'KKKKKK', '.KKKK.'],
  cotone: ['WWWWWWW', 'WWWWWWW', 'WLWWWWW', 'WWWWWWW', 'WWWWWLW', 'WWWWWWW'],
  bulino: ['......V', '.....V.', '....a..', '...a...', '..OO...', '.OOO...', 'OO.....'],
  inchiostro: ['..KK..', '..aa..', '.KKKK.', 'KBBBBK', 'KBTBBK', 'KBBBBK', '.KKKK.'],
  foglio: ['VVVVVVV', 'VTTVVVV', 'VVTVVVV', 'VVVVVVV', 'VVVVVTV', 'VVVVVVV'],
  lettera: ['.YYYYY.', 'YY...YY', 'Y......', 'Y..YYYY', 'Y....YY', 'YY...YY', '.YYYYY.'],
  drop: ['..K..', '.KKK.', '.KBK.', 'KKKKK', 'KKBKK', '.KKK.'],
  ink: ['...KKKKK....', '.KKKKKKKKKK.', 'KKKBKKKKKKKK', '.KKKKKKBKKK.', '...KKKKKK...'],
  flame: ['...Y...', '..YY...', '..YTY..', '.YTTY..', '.YTTTY.', 'YYTTTYY', '.YYYYY.'],
  ruote: ['.KK...KK.', 'KaaK.KaaK', 'KaaK.KaaK', '.KK...KK.'],
  tavola: ['OOOOOOOOOO', 'OoOOOOOoOO', 'OOOOOOOOOO', 'oooooooooo'],
  carrello: ['..........', 'OOOOOOOOOO', 'OYYYOOOOoO', 'oooooooooo', '.K......K.', 'KaK....KaK', '.K......K.'],
  freccia: ['..Y..', '.YTY.', '..O..', '..O..', '..O..', '.T.T.'],
  pepita: ['.YY.', 'YTYY', 'YYYy', '.yy.'],
  nota: ['...YY', '...YT', '...Y.', '...Y.', '.YYY.', 'YTYY.', '.YY..'],
  nastro: ['R.....R', 'rR...Rr', '.rR.Rr.', '..rRr..', '.rR.Rr.', 'rR...Rr', 'R.....R'],
  star: ['...Y...', '..YYY..', 'YYYYYYY', '.YYYYY.', '..YYY..', '.YY.YY.', 'Y.....Y'],
};

const DECOR = {
  towerA: ['..VV..', '.VLLV.', '.VLLV.', '.VLLV.', '.VLLV.', '.VLLV.', '.VLLV.', '.VLLV.', 'VVLLVV', 'VVVVVV'],
  towerB: ['....VV', '...VLV', '..VLLV', '..VLV.', '.VLLV.', '.VLV..', 'VLLV..', 'VLLV..', 'VVVV..'],
  crystal: ['..V..', '.VTV.', '.VVV.', 'VVTVV', 'VVVVV', '.VVV.'],
  pillar: ['PPPPPP', '.PPPP.', '.PPPP.', '.PTPP.', '.PPPP.', '.PPPP.', '.PPPP.', 'PPPPPP'],
  lantern: ['..K..', '.KKK.', 'KYYYK', 'KYTYK', 'KYYYK', '.KKK.', '..K..', '..K..', '..K..'],
  iceberg: ['....T....', '...TVT...', '..TVVVT..', '.TVVTVVT.', 'TVVVVVVVT'],
  pine: ['....T....', '...TGT...', '..GTGGT..', '...GGG...', '.GTGGGTG.', 'GGGGTGGGG', '....O....'],
  lamp: ['YYYY.', '.aaK.', '...K.', '...K.', '...K.', '...K.', '...K.', '...K.', '..KKK'],
  field: ['g.g.g.g.', '.g.g.g.g', 'g.g.g.g.', '.g.g.g.g'],
  anvil: ['KKKKKKKK.', '.KKKKKKKK', '...KKK...', '..KKKKK..', '.KKKKKKK.'],
  neon: ['PPPPPPPP', 'P......P', 'P.PPPP.P', 'P......P', 'PPPPPPPP'],
  barrel: ['.OOOO.', 'oOOOOo', 'aaaaaa', 'OOOOOO', 'aaaaaa', 'oOOOOo', '.OOOO.'],
  tree: [
    '.....Y.....', '....GGG....', '...GRGGG...', '..GGGGYGG..', '...GGGGG...', '..GGBGGGG..',
    '.GGGGGGRGG.', '..GGGGGGG..', '.GYGGGGGBG.', 'GGGGGGRGGGG', '....OOO....', '...RRRRR...',
  ],
};

// Decorazioni ai lati per ogni tappa
export const DECOR_POOLS = [
  ['towerA', 'towerB', 'crystal', 'lantern'],
  ['pillar', 'lantern', 'pillar', 'crystal'],
  ['iceberg', 'pine', 'iceberg', 'crystal'],
  ['lamp', 'field', 'lamp', 'pine'],
  ['anvil', 'neon', 'barrel', 'lantern'],
];

// Pavimenti per tappa: [colore base, colore motivo]
export const FLOORS = [
  ['#24365a', '#3f5f8f'], // Cittadella di vetro
  ['#3a2452', '#4f3270'], // Tunnel lilla
  ['#8fc1da', '#a9d4e8'], // Vela di ghiaccio
  ['#5a615c', '#6e7570'], // Piana della nebbia
  ['#3a2418', '#5a3420'], // Forgia di Pero
];

function floorTex(scene, i) {
  const [a, b] = FLOORS[i];
  const tex = scene.textures.createCanvas(`floor${i}`, 64, 64);
  const c = tex.getContext();
  c.fillStyle = a; c.fillRect(0, 0, 64, 64);
  c.fillStyle = b;
  if (i === 0) { // lastre di vetro con riflessi
    c.fillRect(0, 0, 64, 2); c.fillRect(0, 0, 2, 64);
    c.globalAlpha = 0.5; c.fillRect(8, 8, 2, 20); c.fillRect(12, 8, 2, 10); c.globalAlpha = 1;
  } else if (i === 1) { // piastrelle viola del tunnel
    c.fillRect(0, 30, 64, 4); c.fillRect(30, 0, 4, 64);
    c.fillStyle = '#b48cff'; c.fillRect(0, 62, 64, 2);
  } else if (i === 2) { // ghiaccio con crepe
    c.fillRect(10, 10, 20, 2); c.fillRect(28, 12, 2, 14); c.fillRect(40, 40, 16, 2); c.fillRect(20, 50, 2, 10);
  } else if (i === 3) { // asfalto con striscia
    c.fillStyle = '#e8e8d8'; c.fillRect(30, 4, 4, 22);
    c.fillStyle = b; c.fillRect(6, 40, 3, 3); c.fillRect(50, 20, 3, 3); c.fillRect(44, 54, 2, 2);
  } else { // lamiera arrugginita
    c.fillRect(0, 0, 64, 3); c.fillRect(0, 32, 64, 3);
    c.fillStyle = '#c9762b'; c.fillRect(6, 8, 3, 3); c.fillRect(40, 44, 4, 3); c.fillRect(52, 14, 2, 2);
  }
  tex.refresh();
}

export function makeArt(scene) {
  person(scene, 'hero', HERO, 4);
  person(scene, 'heroBig', HERO, 12);
  // l'Apprendista, versione lei: capelli lunghi che escono dal cappuccio
  person(scene, 'hero_f', { ...HERO, hair: '#5a2e1a', look: 'heroF' }, 4);
  person(scene, 'heroBig_f', { ...HERO, hair: '#5a2e1a', look: 'heroF' }, 12);
  // gli eroi della Compagnia (chi non è già tra i guardiani)
  for (const [id, h] of Object.entries(HEROES)) {
    if (id === 'tu' || COLLEAGUES[id]) continue;
    person(scene, `col_${id}`, h, 4);
    person(scene, `big_${id}`, h, 12);
  }
  for (const [id, c] of Object.entries(COLLEAGUES)) {
    person(scene, `col_${id}`, c, 4);
    person(scene, `boss_${id}`, c, 7);
    person(scene, `big_${id}`, c, 12);
  }
  for (const [k, rows] of Object.entries(ITEMS)) paint(scene, k, rows, BASE, 4);
  for (const [k, rows] of Object.entries(DECOR)) paint(scene, k, rows, BASE, 4);
  FLOORS.forEach((_, i) => floorTex(scene, i));
  // alone di luce morbido attorno al protagonista
  const gl = scene.textures.createCanvas('glow', 260, 260);
  const gc = gl.getContext();
  const grad = gc.createRadialGradient(130, 130, 4, 130, 130, 130);
  grad.addColorStop(0, 'rgba(255,214,140,0.55)');
  grad.addColorStop(0.35, 'rgba(255,180,90,0.18)');
  grad.addColorStop(1, 'rgba(255,160,60,0)');
  gc.fillStyle = grad; gc.fillRect(0, 0, 260, 260); gl.refresh();
  // macchia d'inchiostro morbida (duello di Ser Grazio)
  const bl = scene.textures.createCanvas('blot', 200, 200);
  const bc = bl.getContext();
  bc.fillStyle = 'rgba(6,6,12,0.92)';
  bc.shadowColor = 'rgba(6,6,12,0.9)'; bc.shadowBlur = 18;
  [[100, 100, 52], [70, 86, 30], [132, 116, 34], [96, 140, 24], [122, 70, 20], [60, 128, 14], [150, 82, 10]].forEach(([x, y, r]) => {
    bc.beginPath(); bc.arc(x, y, r, 0, Math.PI * 2); bc.fill();
  });
  bl.refresh();
  // il colpo di Ser Grazio: una lettera incisa, in Cinzel dorato
  const gt = scene.textures.createCanvas('glifo', 36, 40);
  const gx = gt.getContext();
  gx.font = '700 32px Cinzel, Georgia, serif';
  gx.textAlign = 'center'; gx.textBaseline = 'middle';
  gx.shadowColor = 'rgba(255,210,63,0.9)'; gx.shadowBlur = 8;
  gx.fillStyle = '#ffe9a8'; gx.fillText('A', 18, 22);
  gt.refresh();
  // pixel bianco per particelle e flash
  const px = scene.textures.createCanvas('px', 4, 4);
  px.getContext().fillStyle = '#fff'; px.getContext().fillRect(0, 0, 4, 4); px.refresh();
}

// personaggi con uno sprite PNG del progetto grafico: id -> file in assets/canto1/sprites
export const PNG_PEOPLE = {
  tu: 'apprendista_lui', tu_f: 'apprendista_lei',
  grazio: 'ser_grazio', solo: 'solo', minimo: 'minimo', toppa: 'mastro_toppa',
  signora: 'signora_dei_prodigi', banditore_magenta: 'banditore_magenta', banditore_rosso: 'banditore_rosso',
  lanternaio: 'lanternaio', sibilla: 'sibilla_voce_della_piazza', quadra: 'quadra_bonus',
};

// copia un'immagine caricata in una texture ingrandita, pixel per pixel
export function fromPng(scene, src, key, scale) {
  if (scene.textures.exists(key)) return;
  const img = scene.textures.get(src).getSourceImage();
  // i personaggi ridisegnati a 24x32 hanno il doppio dei pixel: stessa altezza a schermo
  if (img.height >= 31 && img.height <= 32) scale = Math.max(1, Math.round(scale / 2));
  const tex = scene.textures.createCanvas(key, img.width * scale, img.height * scale);
  const c = tex.getContext();
  c.imageSmoothingEnabled = false;
  c.drawImage(img, 0, 0, img.width * scale, img.height * scale);
  tex.refresh();
}

// usati anche dalla prova HD-2D (hd2d/)
export { ITEMS, BASE, paint };
