// Canto I, il Regno dei Banditori: la Cittadella delle Tre Torri. Versione 2, allineata a meccaniche.md.
// Dati di livello dalla guida visiva (thread "Disegnare la grafica di Missione Vigilia"). Solo nomi d'arte.
// Coordinate [colonna, riga]. Protagonista: l'Apprendista (sprite apprendista_lui / apprendista_lei).
//
// Legenda: '#' muro  '.' pavimento  '~' vuoto  'S' la Stella caduta  'D' portone
//   'K' porta di una torre (aperta)  'G' stendardo-cancello che si srotola (solido quando e' giu')
//   'B' arredo solido  'T' tavolo della Compagnia  'A' Sibilla 3x2  'p' anello della Processione  'C' il Congegno, tre piani

export const CITTADELLA = {
  name: 'Canto I · Il Regno dei Banditori',
  layout: [
    '~~~~~~~~~~~~~~~~#######', //  0
    '~~~~~~.........~#.....#', //  1  Terrazza dei Balconi | Sala della Lanterna
    '~~~~~...........#.B.B.#', //  2  (S = la Stella caduta)
    '~~~~~.....S.....#..T..#', //  3  T tavolo della Compagnia / telescopio alla finestra
    '~~~~~~.........~##...##', //  4
    '#######.....#######.###', //  5  scale del Dritto (inseguimento)   | scala a chiocciola del Curvo
    '#######.#G#.#######.###', //  6  G = stendardo che si srotola
    '#######.#.#.#######.###', //  7
    '#######.#.#.#######.###', //  8
    '#######...G...#####.###', //  9
    '#########.#.#.#####.###', // 10
    '#########.#.#.#####.###', // 11
    '#######...#.G.#####.###', // 12
    '#######.###.#.#####.###', // 13
    '#######.....#.#####.###', // 14
    '#########.....#####.###', // 15
    '######.........####.###', // 16 sbocco sulla piazza
    '#....#.........#....###', // 17 Storto: laboratorio | Curvo: base della torre
    '#.BB.K.........K......#', // 18 K porte delle torri sulla piazza
    '#....#.ppppppp.#......#', // 19
    '#.B..#.p.....p.#####..#', // 20
    '####.#.p.AAA.p.#####..#', // 21 Sibilla
    '#....#.p.AAA.p.#####..#', // 22
    '#.BBB#.p.....p.....#..#', // 23
    '#....K.ppppppp.....K..#', // 24 porta dell'archivio | passaggio est
    '######.........#####..#', // 25
    '#......CCCCCCC.....####', // 26 il Congegno
    '#.B.B..CCCCCCC........#', // 27 archivio delle Processioni (ovest) | corridoio di servizio (est)
    '#######CCCCCCC#########', // 28
    '##########D############', // 29 portone
  ],
  start: [10, 4],          // dopo la sequenza della caduta (scena a parte, motore dei duelli)
  // Grafica del mondo v2 (scala 24x32): pavimento gia' cotto, muri a varianti, sfondo a strati, primo piano.
  art: {
    floorBaked: 'texture/pavimento_cittadella.png',          // 736x960 = 23x30 tile da 32 px, ombre ai piedi dei muri incluse
    wallVariants: { dritto: 3, storto: 3, curvo: 3, sala: 3 }, // texture/muro_<zona>_<1..3>.png, scelta = hash(colonna, riga) % 3
    backdrop: [                                              // parallasse dietro la Terrazza: 0 fermo, 1 lento, 2 medio
      { img: 'texture/strato0_cielo.png', parallax: 0 }, { img: 'texture/strato1_citta.png', parallax: 0.15 }, { img: 'texture/strato2_tre_torri.png', parallax: 0.3 }],
    foreground: [                                            // davanti alla camera, il tilt-shift li sfoca
      { img: 'texture/primo_piano_arco.png', at: [10, 16], y: 1.2 },
      { img: 'texture/primo_piano_festone.png', at: [10, 18], y: 2.4, width: 6 },
      { img: 'texture/primo_piano_festone.png', at: [10, 25], y: 2.4, width: 6 }],
  },
  zones: [
    { id: 'terrazza', rows: [0, 4], cols: [5, 15], name: 'La Terrazza dei Balconi', floor: 'pav_torri', wall: 'muro_dritto', light: 'terrazza' },
    { id: 'sala', rows: [0, 4], cols: [16, 22], name: 'La Sala della Lanterna', floor: 'pav_sala', wall: 'muro_sala', light: 'sala' },
    { id: 'scala', rows: [5, 27], cols: [19, 21], name: 'La scala del Curvo', floor: 'pav_scala_chiocciola', wall: 'muro_curvo', light: 'storto' },
    { id: 'dritto', rows: [5, 16], cols: [6, 14], name: 'Le scale del Dritto', floor: 'pav_torri', wall: 'muro_dritto', light: 'rumore' },
    { id: 'piazza', rows: [16, 29], cols: [6, 18], name: 'La Piazza di Sibilla', floor: 'pav_piazza', ring: 'pav_processione', machine: 'congegno_modulo', wall: 'muro_dritto', light: 'rumore' },
    { id: 'laboratorio', rows: [17, 24], cols: [0, 5], name: 'Lo Storto · il laboratorio', floor: 'pav_laboratorio', wall: 'muro_storto', light: 'sotto' },
    { id: 'archivio', rows: [25, 28], cols: [0, 6], name: "L'archivio delle Processioni", floor: 'pav_torri', wall: 'muro_dritto', light: 'archivi' },
  ],
  lights: {
    terrazza: { fog: 0x0a1426, fogMul: 0.8, hemi: 0.5, moon: 1.4, fireworks: 'lontani', farLight: { sprite: 'luce_lontana', dir: 'sud-ovest', color: 0xffb45a }, bloom: 0.5 },
    sala: { fog: 0x0e1020, fogMul: 0.7, hemi: 0.45, moon: 0.8, key: { color: 0xffd9a0, intensity: 3.5, dist: 6, y: 1.6, at: [19, 2], sprite: 'grande_lanterna' }, windowBacklight: 0x9fb8ff, bannerEmissive: 0.5, fireworks: false, music: 'carillon', bloom: 0.55 },
    rumore: { fog: 0x120e22, fogMul: 1.0, hemi: 0.55, moon: 1.1, fireworks: { every: [0.8, 1.6], colors: [0xff4a5a, 0xffd23f, 0xff5ab4, 0x5ae0ff], peak: 6, fade: 0.6, dist: 9, y: 4, pool: 2 }, bloom: 0.6 },
    archivi: { fog: 0x0a1426, fogMul: 1.3, hemi: 0.35, moon: 0.6, shaft: { color: 0x9fb8ff, intensity: 1.5 }, fireworks: false, dust: true, music: 'ovattata', bloom: 0.4 },
    storto: { fog: 0x0a1426, fogMul: 1.1, hemi: 0.45, moon: 0.9, lanternRate: 0.1, pipesGlow: 0xe8c872, fireworks: false, bloom: 0.5 },
    sotto: { fog: 0x140e0a, fogMul: 1.0, hemi: 0.3, moon: 0.4, key: { color: 0xffb45a, intensity: 4, dist: 5, y: 0.6 }, sparks: [2, 4], fireworks: false, bloom: 0.6 },
    silenzio: { fog: 0x0a1426, fogMul: 0.7, hemi: 0.45, moon: 1.2, key: { color: 0xffcf7a, intensity: 3.5, dist: 4, y: 0.8 }, fireworks: false, music: 'carillon', bloom: 0.5 },
    risolto: { fog: 0x0a1426, fogMul: 0.8, hemi: 0.5, moon: 1.2, fireworks: { every: [2, 3], colors: [0xffd23f], peak: 4, fade: 0.9, dist: 9, y: 4, pool: 1 }, door: { color: 0xe8c872, intensity: 8 }, bloom: 0.6 },
  },

  // Sequenza della caduta (0:00, 20 s, motore dei duelli): l'Apprendista scende la facciata del Curvo.
  fall: { background: 'muro_curvo', scroll: 'verticale', hazards: ['scheggia_di_vetro', 'stendardo_solo_per_stanotte', 'stendardo_edizione_buio'], target: 'stella_caduta', seconds: 20 },

  // Inseguimento (1:30): i Banditori srotolano stendardi-cancello sulle scale del Dritto.
  chase: { gates: [[9, 6], [10, 9], [12, 12]], gateSprite: 'stendardo_cancello', cycle: [2.5, 1.5], // giu' 2,5 s, su 1,5 s
    flying: ['Solo per stanotte!', 'Ultimi posti!', 'Edizione Buio!'], caught: { penalty: 5, text: 'Devi ascoltare un proclama intero.' } },

  walls: [
    { sprite: 'stendardo_edizione_buio', at: [10, 8], note: 'balcone del Dritto: traccia chiave' },
    { sprite: 'stendardo_solo_per_stanotte', at: [8, 5] }, { sprite: 'stendardo_solo_per_stanotte', at: [12, 5] },
    { sprite: 'bottega_stendardo_1', at: [17, 0] }, { sprite: 'bottega_stendardo_2', at: [18, 0] },
    { sprite: 'bottega_stendardo_3_difettoso', at: [19, 0] }, { sprite: 'bottega_stendardo_4', at: [20, 0] },
    { sprite: 'bottega_stendardo_5', at: [21, 0] },
  ],

  keyTraces: [
    { id: 'edizione_buio', at: [9, 9], text: '«Edizione Buio! La Vigilia come non l\'avete mai vista!» Nessuno vuole riaccendere la Stella: spenta funziona meglio.' },
    { id: 'giro_processione', ring: 'p', text: 'Il corteo torna esattamente dove era partito.' },
    { id: 'congegno', at: [10, 25], text: 'Da sotto la macchina: «Sto riaccendendo la Stella. Da qui. Me la costruisco.»' },
  ],
  signs: [
    { id: 'stella', at: [10, 3], talk: ['Il guscio di vetro si è incrinato. Dentro c\'è lo Scrigno, nero e tiepido.'] },
    { id: 'targa', at: [10, 23], talk: ['Sulla targa: «Inaugurata con grande successo.»'] },
    { id: 'centrale', at: [4, 17], talk: ['Il progetto di una centrale. In un angolo, a matita: «per la candela del corridoio».'] },
    { id: 'quasi', at: [1, 22], talk: ['Una dozzina di congegni a metà. Ognuno ha un cartellino scritto a mano: «quasi».'] },
    { id: 'archivio', at: [4, 26], talk: ['Gonfaloni arrotolati, mai usati. Su ogni etichetta: «Processione straordinaria». Qui i fuochi non si sentono.'] },
  ],
  heartProof: { id: 'registro_delle_notti', at: [1, 19], needs: 'Guarda meglio', talk: [
    'Il registro delle notti.', '«Ore 3:12, stendardo del Dritto, aggiustato.»', '«Ore 2:40, fuochi della piazza, aggiustati.»', '«Ore 4:05, quello per lei. Quasi.»',
    'Nessuna firma: solo, in fondo a ogni pagina, il disegno di due gambe che spuntano da sotto una macchina.'] },

  bannerPuzzle: { room: 'sala', at: [[17, 1], [18, 1], [19, 1], [20, 1], [21, 1]], wrong: 2, zoom: 8,
    wrongPick: 'Guarda meglio.', rightPick: 'Hai guardato.' },

  npcs: [
    { id: 'grazio', sprite: 'ser_grazio', at: [19, 2], room: 'sala', joins: 'bannerPuzzle' },
    { id: 'banditore_magenta', sprite: 'banditore_magenta', at: [7, 16], talk: ['Senza di lui gli stendardi non si srotolano. Ma non dirglielo.'] },
    { id: 'banditore_rosso', sprite: 'banditore_rosso', at: [14, 17], talk: ['(sussurra) Ho finito la voce alle cinque. Il proclama delle sei l\'ha fatto il congegno.'] },
    { id: 'toppa_sotto', sprite: 'mastro_toppa_sotto', at: [10, 25], guardian: true },
    // La Signora dei Prodigi, capa di Mastro Toppa: sul balcone piu' alto, sopraelevata (y 3), visibile da tutta la piazza.
    { id: 'signora', sprite: 'signora_dei_prodigi', at: [16, 16], prop: 'balcone_alto', elevation: 3, talkFrom: [14, 16],
      cue: { at: '2:30', sprite: 'signora_mano_alzata', line: 'Riaccendiamola qui, stasera, e più grande di prima.', then: 'applausi, poi un martelletto da sotto il Congegno' },
      receivesGift: true },
    { id: 'lanternaio', sprite: 'lanternaio', at: [12, 2], exitAt: [12, 25], facing: 'di spalle', note: 'la guida del viaggio' },
  ],
  procession: { path: 'p', clockwise: true, lap: 20, bowAt: [10, 24], bowFor: 2, grabWindow: 1.5, beat: 'tamburi',
    members: ['carro_processione', 'portatore_processione', 'portatore_processione', 'portatore_processione', 'portatore_processione'],
    afterWheels: 'carro_senza_rotelle' },
  sibilla: { at: [10, 20], sprite: 'sibilla_voce_della_piazza' },
  items: [
    { id: 'tavola_di_legno', at: [3, 20], needs: 'Guarda meglio', name: 'La tavola di legno' },
    { id: 'rotelle', from: 'procession', name: 'Le rotelle' },
    { id: 'nome_inciso', from: 'grazio', room: 'sala', needs: ['tavola_di_legno'], name: 'Il nome inciso', line: 'La spaziatura, almeno, sarà giusta.' },
  ],
  hiddenGift: { id: 'carillon_finito', at: [1, 23], sprite: 'carillon_sotto_telo', opened: 'carillon_aperto', unlockedBy: 'registro_delle_notti: Ore 4:05',
    deliverTo: 'signora', at_time: '9:45', lines: ['Questo non l\'ho chiesto.', '(da sotto la macchina) Appunto.'], reward: { xp: 20, albo: 'vignetta a colori in più' }, music: 'carillon' },
  gift: { id: 'carrello_con_nome', name: 'Un carrello da meccanico' },
  secrets: { minimo: { at: [2, 26], pose: 'seduto sui gradini dell\'archivio' } },
  ending: { projection: 'vignetta di Mastro Toppa sotto il Congegno', farVoice: 'Riga due.', banner: 'stendardo_viaggio_a_pero' },
};
