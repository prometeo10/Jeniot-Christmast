// Mappe esplorabili delle tappe. Ogni tappa ha:
// - layout: griglia di caratteri (vedi LEGEND)
// - npcs: personaggi con cui parlare (si "riaccendono" quando ci parli)
// - items: oggetti da raccogliere; insieme compongono il dono del guardiano
// - guardian: il guardiano della tappa, il duello a fasi e la scena del dono
//
// Testi dalla storia approvata (docs/storia.md).

export const TILE = 48;

// '#' muro  '.' pavimento  '~' vuoto/cielo  'S' piedistallo della Stella  'D' portone
// 'N' nastro rosso: sbarra il passaggio finché qualcuno con il dono giusto non lo taglia
export const LEGEND = { wall: '#', floor: '.', void: '~', star: 'S', door: 'D', tape: 'N' };

export const MAPS = {
  1: {
    name: 'La Cittadella delle Tre Torri',
    floor: 0,
    wall: 0x1a2a48, wallTop: 0x3f5f8f,
    layout: [
      '~~~~~~~~~~~~~',
      '~~.........~~',
      '~...........~',
      '~.....S.....~',
      '~...........~',
      '~~.........~~',
      '####.....####',
      '#...........#',
      '#.#########.#',
      '#.#.......#.#',
      '#.#.......#.#',
      '#...........#',
      '#######.#####',
      '#...........#',
      '#.....#######',
      '#.....#.....#',
      '###.....#...#',
      '#.....#.....#',
      '#.#####.....#',
      '#...........#',
      '#####.#######',
      '#...........#',
      '#N##.....##.#',
      '#.##.....##.#',
      '#...........#',
      '##.........##',
      '###.......###',
      '######D######',
    ],
    areas: [
      { row: 0, name: 'La Terrazza della Stella' },
      { row: 7, name: 'Il Dritto' },
      { row: 13, name: 'Lo Storto' },
      { row: 21, name: 'Il Curvo · la bottega' },
    ],
    start: [6, 4],
    objective: 'Scendi le Torri e trova Ser Grazio',
    // tracce da osservare (nessun personaggio: il Viandante è solo)
    signs: [
      { id: 'stella', at: [6, 3], name: 'La Stella', note: 'La Stella è fredda. Ha lettere incise, quasi cancellate.', talk: [
        { who: 'narratore', text: 'La Stella è fredda. Sulla sua superficie ci sono lettere incise, consumate, quasi illeggibili.' },
      ] },
      { id: 'finestre', at: [6, 9], name: 'Le finestre', talk: [
        { who: 'narratore', text: 'Le finestre del Dritto sono buie. La neve sale fino ai primi piani.' },
      ] },
      { id: 'cassetti', at: [3, 22], name: 'I cassetti', talk: [
        { who: 'narratore', text: 'Cassetti di caratteri in piombo, ordinati per corpo. Non c\'è un granello di polvere.' },
      ] },
      { id: 'scarti', at: [9, 22], name: 'Gli scarti', note: 'Su un foglio scartato, a matita: «Nessuno guarda più.»', talk: [
        { who: 'narratore', text: 'Fogli scartati per un difetto invisibile. Su uno, a matita, piccolissimo:' },
        { who: 'narratore', text: '«Nessuno guarda più.»' },
      ] },
    ],
    // hero: un membro della Compagnia incontrato per strada; joins = si unisce dopo il primo dialogo
    npcs: [
      { id: 'solo', hero: 'solo', at: [4, 10], joins: true,
        talk: [
          { who: 'narratore', text: 'Nel Dritto, qualcuno accorda uno strumento al buio. Suona tutte le parti da solo, e le suona bene.' },
          { who: 'solo', text: 'Non serve aiuto, grazie. Faccio prima da solo.' },
          { who: 'tu', choices: [
            { text: 'Si sente che manca una voce.', reply: [{ who: 'solo', text: 'Manca sempre. Non l\'ho mai detto a nessuno.' }] },
            { text: 'Allora suona per strada. Con me.', reply: [{ who: 'solo', text: 'Per strada? Senza un permesso firmato in triplice copia?' }, { who: 'solo', text: '...Ottima idea.' }] },
          ] },
          { who: 'solo', text: 'Giù nella bottega qualcuno ha chiuso un passaggio con un nastro rosso. Timbri, firme, moduli.' },
          { who: 'solo', text: 'Vengo. Ma i nastri li taglio io.' },
        ],
        note: 'Solo, il Bardo Senza Banda, suona tutte le parti da sé. Ha accettato di venire. I nastri rossi li taglia lui.',
      },
    ],
    // testi dei nastri rossi di questa tappa
    tape: {
      locked: [{ who: 'narratore', text: 'Un nastro rosso sbarra il passaggio. Timbri, firme, un modulo in triplice copia. Serve qualcuno che non abbia pazienza per queste cose.' }],
      needSwitch: [{ who: 'narratore', text: 'Un nastro rosso sbarra il passaggio. Solo lo guarda e sbuffa.' }, { who: 'narratore', text: 'Lascia guidare a lui: tocca il suo ritratto in basso, oppure premi Q.' }],
      cut: 'Solo taglia il nastro senza leggere il modulo.',
    },
    items: [
      { id: 'pennino', at: [11, 9], name: 'Il pennino spuntato', text: 'In un cassetto dimenticato del Dritto. La punta è consumata da anni di lettere.' },
      { id: 'china', at: [1, 15], name: 'L\'inchiostro di china', text: 'Congelato sul davanzale dello Storto. Nero come la notte sopra le Torri.' },
      { id: 'cotone', at: [1, 23], name: 'Il foglio di carta di cotone', text: 'Sotto la pila degli scarti, nella bottega. L\'unico foglio senza difetti.' },
    ],
    gift: { id: 'lettera', name: 'Una lettera disegnata a mano', text: 'Non è perfetta. Ma ha una tacca esattamente dove serve.' },
    guardian: {
      id: 'grazio', at: [6, 26], joins: true, // dopo il duello entra nella Compagnia
      meet: [
        { who: 'grazio', text: 'La Stella si è spenta e tu vorresti portarla via così. Hai visto le sue lettere?' },
        { who: 'tu', choices: [
          { text: 'Non ancora.', reply: [{ who: 'grazio', text: 'Allora comincia da lì.' }] },
          { text: 'Sono lettere, no?', reply: [{ who: 'grazio', text: 'No. Non sono "lettere". Siediti.' }] },
        ] },
      ],
      ready: [
        { who: 'grazio', text: 'Vuoi passare? Prima fammi vedere se sai guardare.' },
        { who: 'tu', choices: [
          { text: 'Sono pronto.', action: 'duel', reply: [{ who: 'grazio', text: 'Vedremo.' }] },
          { text: 'Non ancora.', reply: [{ who: 'grazio', text: 'Guarda meglio, allora.' }] },
        ] },
      ],
      duel: {
        hp: 50, minions: false,
        phases: [
          { pattern: 'glyphs', title: 'Il Rigore', lines: ['Un pixel.', 'Allinea.', 'Guarda meglio.', 'Di nuovo.'] },
          { at: 0.5, pattern: 'ink', title: 'L\'Inchiostro', lines: ['L\'inchiostro cola sempre.', 'Per questo esistono le tacche.'] },
        ],
      },
    },
  },
};
