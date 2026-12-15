// Storia, tappe e personaggi. Tutto il "contenuto" del gioco vive qui:
// per cambiare un personaggio, una battuta o un dialogo basta modificare questo file.
//
// Universo: la Vigilia. Nella Cittadella di Vetro (le Tre Torri) si spegne la Stella.
// Si può riaccendere solo alla Forgia di Pero, prima di mezzanotte.
//
// I GUARDIANI qui sotto sono SEGNAPOSTO: arriveranno i personaggi veri ispirati ai colleghi.

export const HERO = { id: 'tu', name: 'Tu', hair: '#3b2414', shirt: '#2f6fd6', look: 'hero' };

// look: 'hood' | 'lens' | 'feather' | 'lantern' | 'staff' | 'crown' | 'glasses' | 'headset' | 'mug' | 'cap'
export const COLLEAGUES = {
  vetro: {
    name: 'Il Guardiano del Vetro',
    hair: '#cfe8ff', shirt: '#4a90e2', look: 'staff',
    lines: ['Nessuno scende!', 'Il vetro ricorda', 'Torna su!', 'Chi ti manda?'],
  },
  lilla: {
    name: 'Lo Spirito Lilla',
    hair: '#b48cff', shirt: '#6a3fb5', look: 'lantern',
    lines: ['Prossima fermata...', 'Ti sei perso?', 'Tutto è lilla', 'Cambio a Lotto!'],
  },
  ghiaccio: {
    name: 'La Custode della Vela',
    hair: '#ffffff', shirt: '#2a9db5', look: 'crown',
    lines: ['Qui tutto gela', 'Silenzio!', 'Il mare dorme', 'Non sciogliere nulla'],
  },
  nebbia: {
    name: 'Il Viandante della Nebbia',
    hair: '#8a8a8a', shirt: '#5c6b5a', look: 'hood',
    lines: ['Non si vede niente', 'Di qua... o di là?', 'Uscita sbagliata', 'Coda in tangenziale'],
  },
  fabbro: {
    name: 'Il Fabbro di Pero',
    hair: '#d9822b', shirt: '#7a3b1f', look: 'lens',
    lines: ['La Forgia è chiusa', 'Chi osa bussare?', 'Qui non viene nessuno', 'Mezzanotte è vicina'],
  },
};

// Ostacoli disponibili: shard, wisp, icicle, ice, crow, ember, gear, car
// Imprevisti (mishaps): { at, type, key?, title }
//   storm  = pioggia veloce di <key>        burst = getto laterale di <key>
//   swarm  = sciame a zig-zag di <key>      wall  = file di <key> con un varco
//   queue  = fila di guardiani con un varco dark  = buio/nebbia (color)
export const CHAPTERS = [
  {
    id: 1, title: 'Tappa 1', place: 'La Cittadella delle Tre Torri', clockFrom: '18:00', clockTo: '19:15',
    floor: 0, length: 40, walkerRate: 2.4, hazardRate: 1.1,
    hazards: ['shard', 'gear'], walkers: ['vetro'], shot: 'shard',
    mishaps: [
      { at: 12, type: 'burst', key: 'shard', title: 'Il Curvo si incrina!' },
      { at: 26, type: 'queue', title: 'Le guardie del Dritto!' },
    ],
    boss: { id: 'vetro', hp: 30, pattern: 'aimed' },
    intro: [
      { who: 'narratore', text: 'È la Vigilia. Sopra Milano brillano le Tre Torri: il Dritto, lo Storto e il Curvo.' },
      { who: 'narratore', text: 'Poi, all\'improvviso, la Stella in cima alla Cittadella di Vetro si spegne.' },
      { who: 'tu', text: 'Si è spenta? Proprio stasera?' },
      { who: 'narratore', text: 'Si può riaccendere in un solo luogo: la Forgia di Pero. Il posto più temuto di tutti. E va fatto prima di mezzanotte.' },
      { who: 'vetro', text: 'Nessuno scende dalle Torri durante la Vigilia!' },
      { who: 'narratore', text: 'Trascina il dito per muoverti. Le scintille della Stella partono da sole: riaccendono chiunque toccano.' },
    ],
    outro: [
      { who: 'vetro', text: 'Questa luce... me l\'ero dimenticata. Vai. Scendi pure.' },
      { who: 'tu', text: 'Uno è fatto. Ora giù, sotto la città.' },
    ],
  },
  {
    id: 2, title: 'Tappa 2', place: 'I Tunnel Lilla', clockFrom: '19:15', clockTo: '20:30',
    floor: 1, length: 45, walkerRate: 2.0, hazardRate: 1.0,
    hazards: ['wisp', 'shard', 'gear'], walkers: ['vetro', 'lilla'], shot: 'wisp',
    mishaps: [
      { at: 10, type: 'swarm', key: 'wisp', title: 'Fuochi fatui nel tunnel!' },
      { at: 24, type: 'wall', key: 'car', title: 'Arriva il convoglio!' },
      { at: 36, type: 'queue', title: 'Il Crocevia di Lotto!' },
    ],
    boss: { id: 'lilla', hp: 40, pattern: 'spread' },
    intro: [
      { who: 'narratore', text: 'Sotto la città corre un regno sotterraneo. Tutto è viola, tutto vibra.' },
      { who: 'lilla', text: 'Prossima fermata... da nessuna parte. Ti sei perso, viaggiatore?' },
      { who: 'tu', text: 'Devo arrivare a Pero.' },
      { who: 'lilla', text: 'Pero? Nessuno chiede mai di Pero.' },
    ],
    outro: [
      { who: 'lilla', text: 'Che luce calda. Prendi il cambio verso ovest: oltre c\'è il ghiaccio.' },
      { who: 'tu', text: 'Il ghiaccio. Benissimo.' },
    ],
  },
  {
    id: 3, title: 'Tappa 3', place: 'La Vela di Ghiaccio', clockFrom: '20:30', clockTo: '21:45',
    floor: 2, length: 50, walkerRate: 1.8, hazardRate: 0.9,
    hazards: ['icicle', 'ice', 'shard'], walkers: ['lilla', 'ghiaccio'], shot: 'icicle',
    mishaps: [
      { at: 8, type: 'storm', key: 'icicle', title: 'Bufera sulla Vela!' },
      { at: 22, type: 'wall', key: 'gear', title: 'Il mare si richiude!' },
      { at: 38, type: 'swarm', key: 'wisp', title: 'Luci del nord!' },
    ],
    boss: { id: 'ghiaccio', hp: 50, pattern: 'walls' },
    intro: [
      { who: 'narratore', text: 'Il tetto della Fiera si è trasformato in un mare congelato. Onde di vetro, ferme a metà.' },
      { who: 'ghiaccio', text: 'Silenzio. Il mare dorme, e nessuno lo sveglia.' },
      { who: 'tu', text: 'Devo solo passare. Faccio pianissimo.' },
    ],
    outro: [
      { who: 'ghiaccio', text: 'Il mare si scioglie un po\'. Forse non era fatto per dormire per sempre.' },
      { who: 'tu', text: 'Oltre la Vela c\'è solo nebbia...' },
    ],
  },
  {
    id: 4, title: 'Tappa 4', place: 'La Piana della Nebbia', clockFrom: '21:45', clockTo: '23:00',
    floor: 3, length: 55, walkerRate: 1.6, hazardRate: 0.8,
    hazards: ['crow', 'car', 'ice'], walkers: ['ghiaccio', 'nebbia', 'lilla'], shot: 'crow',
    mishaps: [
      { at: 8, type: 'storm', key: 'crow', title: 'Stormo di corvi!' },
      { at: 20, type: 'dark', color: 'fog', title: 'Nebbia fitta!' },
      { at: 38, type: 'wall', key: 'car', title: 'Fari in tangenziale!' },
    ],
    boss: { id: 'nebbia', hp: 60, pattern: 'rain' },
    intro: [
      { who: 'narratore', text: 'Campi, tangenziale, lampioni. E nebbia, così densa che si potrebbe tagliare.' },
      { who: 'nebbia', text: 'Non si vede niente. Di qua... o di là? Tutti si perdono, nella Piana.' },
      { who: 'tu', text: 'Io no. Seguo la luce.' },
    ],
    outro: [
      { who: 'nebbia', text: 'Laggiù. Quel bagliore arancione. È Pero.' },
      { who: 'narratore', text: 'Manca un\'ora a mezzanotte.' },
    ],
  },
  {
    id: 5, title: 'Tappa 5', place: 'La Forgia di Pero', clockFrom: '23:00', clockTo: '24:00',
    floor: 4, length: 60, walkerRate: 1.3, hazardRate: 0.75,
    hazards: ['ember', 'gear', 'shard', 'crow', 'icicle'], walkers: ['vetro', 'lilla', 'ghiaccio', 'nebbia'], shot: 'ember',
    mishaps: [
      { at: 8, type: 'burst', key: 'ember', title: 'La Forgia sputa scintille!' },
      { at: 20, type: 'queue', title: 'Tutti i guardiani!' },
      { at: 32, type: 'dark', color: 'dark', title: 'Si spengono i neon!' },
      { at: 46, type: 'wall', key: 'gear', title: 'Ingranaggi del portone!' },
    ],
    boss: { id: 'fabbro', hp: 80, pattern: 'mix' },
    intro: [
      { who: 'narratore', text: 'Ruggine, neon, e un portone enorme. Pero. Il posto più temuto.' },
      { who: 'fabbro', text: 'La Forgia è chiusa. Qui non viene mai nessuno. Perché dovrei aprire proprio stanotte?' },
      { who: 'tu', text: 'Perché la Stella si è spenta. E si riaccende solo qui.' },
      { who: 'fabbro', text: 'Allora dimostrami che sai portare la luce.' },
    ],
    outro: [
      { who: 'fabbro', text: '...Non sentivo questo calore da anni. Entra. Entrate tutti!' },
      { who: 'narratore', text: 'Mezzanotte. La Stella si riaccende nella Forgia, e la sua luce corre fino alle Tre Torri.' },
      { who: 'narratore', text: 'Il posto più temuto era il più caldo di tutti. A Pero si fa festa.' },
      { who: 'tu', text: 'Buon Natale!' },
    ],
  },
];

export function speaker(who) {
  if (who === 'tu') return HERO;
  if (who === 'narratore') return null;
  return COLLEAGUES[who];
}
