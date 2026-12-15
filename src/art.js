// Pixel art disegnata nel codice: ogni sprite è una griglia di caratteri.
// Ogni carattere è un colore della palette (o del personaggio). '.' = trasparente.
import { HERO, COLLEAGUES } from './story.js';

const BASE = {
  K: '#1b1b24', W: '#f4f4f4', S: '#f1c7a0', s: '#d9a67c', R: '#d62839', r: '#9e1a29',
  N: '#2b2d42', G: '#2e8b3e', g: '#1f5f2b', Y: '#ffd23f', y: '#c99a12', B: '#4a90e2',
  L: '#cfd8e3', l: '#9aa8b8', O: '#8b5a2b', o: '#5e3a17', P: '#ff7eb6', M: '#6b4a2b',
  m: '#3e2a17', C: '#c43a3a', A: '#777e8a', a: '#4c525c', T: '#ffffff', V: '#7cd1f9',
};

const PERSON = {
  hero: [
    '....RRRRR...',
    '...RRRRRRT..',
    '..RRRRRRRRT.',
    '..TTTTTTTT..',
    '..HSSSSSSH..',
    '..SKSSSSKS..',
    '..SSSSsSSS..',
    '...SSRRSS...',
    '..CCCCCCCC..',
    '.CCCCRRCCCC.',
    '.SCCCRRCCCS.',
    '.SCCCRRCCCS.',
    '..CCCCCCCC..',
    '..NNN..NNN..',
    '..NNN..NNN..',
    '..KKK..KKK..',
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

function person(scene, key, { hair, shirt, look }, scale) {
  const base = (look === 'hero' ? PERSON.hero : PERSON.colleague).map(r => r.split(''));
  for (const [y, x, pat] of LOOKS[look] || []) {
    [...pat].forEach((ch, i) => { if (base[y] && x + i < 12) base[y][x + i] = ch; });
  }
  const rows = base.map(r => r.join(''));
  paint(scene, key, rows, { ...BASE, H: hair, C: shirt }, scale);
}

const ITEMS = {
  gift: ['..Y..Y..', '...YY...', 'RRRYYRRR', 'RRRYYRRR', 'YYYYYYYY', 'RRRYYRRR', 'RRRYYRRR', 'RRRYYRRR'],
  paper: ['WWWWWW.', 'WLLLLWW', 'WWWWWWW', 'WLLLLLW', 'WWWWWWW', 'WLLLLLW', 'WWWWWWW', 'WLLLWWW', 'WWWWWWW'],
  email: ['WWWWWWWWWW', 'WlWWWWWWlW', 'WWlWWWWlWW', 'WWWlWWlWWW', 'WWWWllWWWW', 'WWWWWWWWWW', 'WWWWWWWWWW'],
  phone: ['.KKKKKK.', 'KaaaaaaK', 'KVVVVVVK', 'KVVVVVVK', 'KVVVVVVK', 'KVVVVVVK', 'KaaaaaaK', 'KaaKKaaK', '.KKKKKK.'],
  coffee: ['.l..l...', '..l..l..', 'WWWWWW..', 'WMMMMWWW', 'WMMMMW.W', 'WMMMMWWW', 'WWWWWW..', '.WWWW...'],
  chair: ['..KKKKKK..', '.KCCCCCCK.', '.KCCCCCCK.', '.KCCCCCCK.', '..KKKKKK..', '....KK....', 'KKKKKKKKKK', 'K...KK...K', 'K...KK...K'],
  puddle: ['...MMMMM....', '.MMMMMMMMMM.', 'MMMmMMMMMMMM', '.MMMMMMmMMM.', '...MMMMMM...'],
  cuffie: ['..KKKKKK..', '.K......K.', 'K........K', 'K........K', 'RR......RR', 'RRR....RRR', 'RRR....RRR', '.R......R.'],
  panettone: ['...yyyy...', '..yYYYYy..', '.yYYYYYYy.', 'OOOOOOOOOO', 'OoOOOoOOoO', 'OOOOOOOOOO', 'OOoOOOOoOO', 'OOOOOOOOOO'],
  tazza: ['.l..l.', 'RRRRRR..', 'RTTTTRRR', 'RRRRRR.R', 'RTTTTRRR', 'RRRRRR..', '.RRRR...'],
  heart: ['.RR.RR.', 'RRRRRRR', 'RRRRRRR', '.RRRRR.', '..RRR..', '...R...'],
  heartEmpty: ['.aa.aa.', 'a..a..a', 'a.....a', '.a...a.', '..a.a..', '...a...'],
  snow: ['.T.', 'TTT', '.T.'],
  star: ['...Y...', '..YYY..', 'YYYYYYY', '.YYYYY.', '..YYY..', '.YY.YY.', 'Y.....Y'],
};

const DECOR = {
  desk: [
    '..KKKKKKKKKK..',
    '..KVVVVVVVVK..',
    '..KVVVVVVVVK..',
    '..KVVVVVVVVK..',
    '..KKKKKKKKKK..',
    '......KK......',
    'OOOOOOOOOOOOOO',
    'OooooooooooooO',
    'OOOOOOOOOOOOOO',
    'O............O',
    'O............O',
  ],
  plant: ['..g.G.g.', '.GgGGgG.', 'GgGGgGgG', '.gGgGGg.', '..GgGG..', '..OOOO..', '..OooO..', '...OO...'],
  tree: [
    '.....Y.....', '....GGG....', '...GRGGG...', '..GGGGYGG..', '...GGGGG...', '..GGBGGGG..',
    '.GGGGGGRGG.', '..GGGGGGG..', '.GYGGGGGBG.', 'GGGGGGRGGGG', '....OOO....', '...RRRRR...',
  ],
  printer: ['.WWWWWWWW.', 'LLLLLLLLLL', 'LaaaaaaaaL', 'LLLLLLLLLL', 'LLLLLLGLLL', 'LLLLLLLLLL', 'llllllllll'],
  server: ['aaaaaaaa', 'aKKKKKKa', 'aKGKKKBa', 'aKKKKKKa', 'aKGKKGKa', 'aKKKKKKa', 'aKBKKKGa', 'aKKKKKKa', 'aaaaaaaa'],
  table: ['OOOOOOOOOOOOOOOO', 'OWWOOOOOOOOOWWOO', 'OOOOOOOOOOOOOOOO', 'o..............o', 'o..............o'],
};

// Pavimenti per capitolo: [colore base, colore motivo]
export const FLOORS = [
  ['#3a4a63', '#34435a'], // open space: moquette blu
  ['#6b5a4a', '#5f4f41'], // area caffè: parquet
  ['#4a3a52', '#42334a'], // sala riunioni: moquette viola
  ['#2b3440', '#4a5a6a'], // sala server: griglia tecnica
  ['#5a2a2f', '#4d2429'], // corridoio: tappeto rosso
];

function floorTex(scene, i) {
  const [a, b] = FLOORS[i];
  const tex = scene.textures.createCanvas(`floor${i}`, 64, 64);
  const c = tex.getContext();
  c.fillStyle = a; c.fillRect(0, 0, 64, 64);
  c.fillStyle = b;
  if (i === 1) { for (let y = 0; y < 64; y += 16) c.fillRect(0, y, 64, 2); c.fillRect(31, 0, 2, 16); c.fillRect(8, 16, 2, 16); c.fillRect(48, 32, 2, 16); c.fillRect(20, 48, 2, 16); }
  else if (i === 3) { c.fillRect(0, 0, 64, 2); c.fillRect(0, 0, 2, 64); c.fillRect(32, 0, 1, 64); c.fillRect(0, 32, 64, 1); }
  else if (i === 4) { c.fillStyle = '#c9a227'; c.fillRect(4, 0, 3, 64); c.fillRect(57, 0, 3, 64); c.fillStyle = b; c.fillRect(20, 20, 24, 24); }
  else { for (let y = 0; y < 64; y += 8) for (let x = (y / 8) % 2 * 8; x < 64; x += 16) c.fillRect(x, y, 8, 8); }
  tex.refresh();
}

export function makeArt(scene) {
  person(scene, 'hero', HERO, 4);
  person(scene, 'heroBig', HERO, 12);
  for (const [id, c] of Object.entries(COLLEAGUES)) {
    person(scene, `col_${id}`, c, 4);
    person(scene, `boss_${id}`, c, 7);
    person(scene, `big_${id}`, c, 12);
  }
  for (const [k, rows] of Object.entries(ITEMS)) paint(scene, k, rows, BASE, 4);
  for (const [k, rows] of Object.entries(DECOR)) paint(scene, k, rows, BASE, 4);
  FLOORS.forEach((_, i) => floorTex(scene, i));
  // pixel bianco per particelle e flash
  const px = scene.textures.createCanvas('px', 4, 4);
  px.getContext().fillStyle = '#fff'; px.getContext().fillRect(0, 0, 4, 4); px.refresh();
}
