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
    objective: 'Scendi le Torri fino al portone',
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
      { id: 'grazio', hero: 'grazio', at: [6, 23], joins: true,
        talk: [
          { who: 'narratore', text: 'Nella bottega, un vecchio incisore ripassa una lettera sotto la lampada. Non alza lo sguardo.' },
          { who: 'grazio', text: 'La Stella si è spenta. Hai visto le sue lettere?' },
          { who: 'tu', choices: [
            { text: 'Non ancora.', reply: [{ who: 'grazio', text: 'Allora comincia da lì.' }] },
            { text: 'Sono lettere, no?', reply: [{ who: 'grazio', text: 'No. Non sono "lettere". Siediti.' }] },
          ] },
          { who: 'grazio', text: 'Nessuno guarda più. Vengo con te: qualcuno dovrà pur farlo.' },
        ],
        note: 'Ser Grazio, l\'incisore della Stella, è venuto con noi. «Qualcuno dovrà pur guardare.»',
      },
    ],
    // testi dei nastri rossi di questa tappa
    tape: {
      locked: [{ who: 'narratore', text: 'Un nastro rosso sbarra il passaggio. Timbri, firme, un modulo in triplice copia. Serve qualcuno che non abbia pazienza per queste cose.' }],
      needSwitch: [{ who: 'narratore', text: 'Un nastro rosso sbarra il passaggio. Solo lo guarda e sbuffa: «Te l\'ho insegnato. Taglialo.»' }, { who: 'narratore', text: 'Usa l\'Accordo che ti ha insegnato: tocca il suo ritratto in basso, oppure premi Q.' }],
      cut: 'Tagli il nastro senza leggere il modulo. Solo approva.',
    },
    // SEGNAPOSTO finché il thread della storia non riscrive il Mondo 1:
    // i tre pezzi del dono di Mastro Toppa (scheda approvata: il carrello da meccanico)
    items: [
      { id: 'ruote', at: [11, 9], name: 'Quattro rotelle', text: 'In un cassetto del Dritto, ancora oliate. Qualcuno le teneva da parte.' },
      { id: 'tavola', at: [1, 15], name: 'Una tavola di legno', text: 'Sul davanzale dello Storto. Liscia, consumata da chi ci si è sdraiato sopra.' },
      { id: 'bulino', at: [1, 23], name: 'Un bulino', text: 'Dietro il nastro rosso, nella bottega. Serve per incidere un nome.' },
    ],
    gift: { id: 'carrello', name: 'Un carrello da meccanico', text: 'Con il suo nome inciso sul bordo. Per chi resta lì sotto tutta la notte.' },
    guardian: {
      id: 'toppa', at: [6, 26],
      meet: [
        { who: 'narratore', text: 'Davanti al portone, un congegno alto tre piani. Da sotto spuntano due gambe. Un mazzo di chiavi tintinna.' },
        { who: 'toppa', text: 'Un attimo. Ci sono.' },
        { who: 'tu', choices: [
          { text: 'Ti serve una mano?', reply: [{ who: 'toppa', text: 'Come la vedi?' }, { who: 'narratore', text: 'Non aspetta la risposta. Torna sotto la macchina.' }] },
          { text: 'Basterebbe aprire il portone.', reply: [{ who: 'toppa', text: 'Aprirlo? Me lo costruisco.' }] },
        ] },
      ],
      ready: [
        { who: 'toppa', text: 'La serratura del portone l\'ho fatta io. Vediamo se regge.' },
        { who: 'tu', choices: [
          { text: 'Sono pronto.', action: 'duel', reply: [{ who: 'toppa', text: 'Ci sono.' }] },
          { text: 'Non ancora.', reply: [{ who: 'toppa', text: 'Un attimo, allora.' }] },
        ] },
      ],
      duel: {
        hp: 50, minions: false,
        phases: [
          { pattern: 'spread', title: 'Le Toppe', lines: ['Come la vedi?', 'Me lo costruisco.'] },
          { at: 0.5, pattern: 'mix', title: 'Il Congegno', lines: ['Un attimo.', 'Ci sono.'] },
        ],
      },
    },
  },
};
