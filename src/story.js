// Storia, capitoli e colleghi. Tutto il "contenuto" del gioco vive qui:
// per cambiare un collega, un tormentone o un dialogo basta modificare questo file.
//
// I colleghi qui sotto sono SEGNAPOSTO: verranno sostituiti con quelli veri di Jeniot.

export const HERO = { id: 'tu', name: 'Tu', hair: '#3b2414', shirt: '#2f6fd6', look: 'hero' };

// look: 'glasses' | 'headset' | 'mug' | 'phone' | 'bun' | 'cap'
export const COLLEAGUES = {
  cinque: {
    name: 'Il Collega dei 5 Minuti',
    hair: '#1d1d1d', shirt: '#d9822b', look: 'glasses',
    lines: ['Hai 5 minuti?', 'Solo una cosa veloce!', 'Ti rubo un attimo...', 'Già che ci sei...'],
  },
  macchinetta: {
    name: 'La Regina della Macchinetta',
    hair: '#8a3b12', shirt: '#9b3fb5', look: 'mug',
    lines: ['Pausa caffè?', 'Hai sentito l\'ultima?', 'Non ci crederai...', 'Ma lo sai che...'],
  },
  call: {
    name: 'Il Re delle Call',
    hair: '#6b6b6b', shirt: '#2a9d8f', look: 'headset',
    lines: ['Mi senti?', 'Sei in muto!', 'Condividi lo schermo', 'Facciamo un giro di tavolo'],
  },
  sistemista: {
    name: 'Il Sistemista Implacabile',
    hair: '#c9a227', shirt: '#264653', look: 'cap',
    lines: ['Spegni e riaccendi', 'Apri un ticket!', 'Da me funziona', 'È la cache'],
  },
  capo: {
    name: 'Il Capo',
    hair: '#b8b8b8', shirt: '#7a1f2b', look: 'phone',
    lines: ['Un\'ultima modifica', 'È una cosa piccola', 'Per domani mattina?', 'Già che ci sei...'],
  },
};

// Imprevisti disponibili (vedi PlayScene.startMishap):
// replyAll, stampante, call, riunione, macchinetta, blackout
export const CHAPTERS = [
  {
    id: 1, title: 'Capitolo 1', place: 'Open space', clockFrom: '09:00', clockTo: '11:00',
    floor: 0, length: 40, walkerRate: 2.4, hazardRate: 1.1,
    hazards: ['paper', 'chair'], walkers: ['cinque'],
    mishaps: [{ at: 12, type: 'stampante' }, { at: 26, type: 'macchinetta' }],
    boss: { id: 'cinque', hp: 30, pattern: 'aimed' },
    intro: [
      { who: 'narratore', text: '23 dicembre, ore 9:00. Ultimo giorno in ufficio prima delle feste.' },
      { who: 'narratore', text: 'Alle 20:00 c\'è la cena di Natale di Jeniot. Prima però va chiuso l\'ultimo rilascio dell\'anno.' },
      { who: 'tu', text: 'Facile. Testa bassa, cuffie, e alle otto sono al panettone.' },
      { who: 'cinque', text: 'Ehi! Hai 5 minuti?' },
      { who: 'tu', text: '...No.' },
      { who: 'narratore', text: 'Trascina il dito per muoverti. I regali partono da soli: regalane uno a ogni collega e ti lascerà passare!' },
    ],
    outro: [
      { who: 'cinque', text: 'Un regalo? Per me? Ok ok, la mia cosa può aspettare gennaio!' },
      { who: 'tu', text: 'Uno in meno. Avanti verso la macchinetta...' },
    ],
  },
  {
    id: 2, title: 'Capitolo 2', place: 'Area caffè', clockFrom: '11:00', clockTo: '13:30',
    floor: 1, length: 45, walkerRate: 2.0, hazardRate: 1.0,
    hazards: ['paper', 'coffee', 'chair'], walkers: ['cinque', 'macchinetta'],
    mishaps: [{ at: 10, type: 'macchinetta' }, { at: 24, type: 'replyAll' }, { at: 36, type: 'stampante' }],
    boss: { id: 'macchinetta', hp: 40, pattern: 'spread' },
    intro: [
      { who: 'narratore', text: 'Ore 11:00. L\'area caffè: punto di passaggio obbligato. E zona ad altissimo rischio chiacchiere.' },
      { who: 'macchinetta', text: 'Eccoti! Pausa caffè? Devo raccontarti una cosa INCREDIBILE.' },
      { who: 'tu', text: 'Devo davvero rilasciare...' },
      { who: 'macchinetta', text: 'Due minuti! Massimo quaranta.' },
    ],
    outro: [
      { who: 'macchinetta', text: 'Che pensiero carino! Te la racconto stasera a cena, allora.' },
      { who: 'tu', text: 'Non vedo l\'ora. Davvero.' },
    ],
  },
  {
    id: 3, title: 'Capitolo 3', place: 'Sala riunioni', clockFrom: '13:30', clockTo: '16:00',
    floor: 2, length: 50, walkerRate: 1.8, hazardRate: 0.9,
    hazards: ['phone', 'paper', 'chair'], walkers: ['cinque', 'call'],
    mishaps: [{ at: 8, type: 'call' }, { at: 22, type: 'riunione' }, { at: 38, type: 'call' }],
    boss: { id: 'call', hp: 50, pattern: 'walls' },
    intro: [
      { who: 'narratore', text: 'Ore 13:30. Per arrivare al server bisogna attraversare la sala riunioni.' },
      { who: 'narratore', text: 'Dove è in corso una call. Da stamattina. Forse da ieri.' },
      { who: 'call', text: 'Ah, sei arrivato! Mi senti? Ti vediamo a scatti. Condividi lo schermo?' },
      { who: 'tu', text: 'Io stavo solo passando...' },
    ],
    outro: [
      { who: 'call', text: 'Ok, ci aggiorniamo. Facciamo un follow-up a gennaio. Ti mando l\'invito!' },
      { who: 'tu', text: 'Ho appena ricevuto 14 inviti. Corriamo.' },
    ],
  },
  {
    id: 4, title: 'Capitolo 4', place: 'Sala server', clockFrom: '16:00', clockTo: '18:30',
    floor: 3, length: 55, walkerRate: 1.6, hazardRate: 0.8,
    hazards: ['email', 'phone', 'paper'], walkers: ['call', 'sistemista', 'cinque'],
    mishaps: [{ at: 8, type: 'replyAll' }, { at: 20, type: 'blackout' }, { at: 38, type: 'riunione' }],
    boss: { id: 'sistemista', hp: 60, pattern: 'rain' },
    intro: [
      { who: 'narratore', text: 'Ore 16:00. Sala server. Il rilascio è pronto, basta premere il bottone.' },
      { who: 'sistemista', text: 'Fermo lì. Hai aperto un ticket?' },
      { who: 'tu', text: 'È un bottone. Un solo bottone.' },
      { who: 'sistemista', text: 'Hai provato a spegnere e riaccendere il tuo entusiasmo?' },
    ],
    outro: [
      { who: 'sistemista', text: '...Va bene. Rilascio approvato. E grazie del regalo. Era un ticket?' },
      { who: 'narratore', text: 'RILASCIO COMPLETATO. Mancano 90 minuti alla cena.' },
      { who: 'tu', text: 'Ce l\'ho fatta! Esco di qui e...' },
    ],
  },
  {
    id: 5, title: 'Capitolo 5', place: 'Corridoio verso l\'uscita', clockFrom: '18:30', clockTo: '20:00',
    floor: 4, length: 60, walkerRate: 1.3, hazardRate: 0.75,
    hazards: ['email', 'phone', 'paper', 'coffee', 'chair'], walkers: ['cinque', 'macchinetta', 'call', 'sistemista'],
    mishaps: [{ at: 8, type: 'macchinetta' }, { at: 20, type: 'replyAll' }, { at: 32, type: 'blackout' }, { at: 46, type: 'riunione' }],
    boss: { id: 'capo', hp: 80, pattern: 'mix' },
    intro: [
      { who: 'capo', text: 'Ah, sei ancora qui! Perfetto.' },
      { who: 'capo', text: 'Un\'ultima piccola modifica. Cosa da niente. Per domani mattina?' },
      { who: 'tu', text: 'Domani è la vigilia di Natale.' },
      { who: 'capo', text: 'Appunto, così la chiudiamo prima di Natale!' },
      { who: 'narratore', text: 'Lo scontro finale. Tutti i colleghi sono nel corridoio. E l\'uscita è là in fondo.' },
    ],
    outro: [
      { who: 'capo', text: 'Un regalo... per me? Sai cosa? La modifica può aspettare. Andiamo a cena, tutti!' },
      { who: 'narratore', text: 'Ore 20:00. Ristorante. Ci sono tutti.' },
      { who: 'macchinetta', text: 'Allora, ti racconto la cosa INCREDIBILE...' },
      { who: 'tu', text: 'Sai cosa? Adesso ho tutto il tempo del mondo. Buon Natale!' },
    ],
  },
];

export function speaker(who) {
  if (who === 'tu') return HERO;
  if (who === 'narratore') return null;
  return COLLEAGUES[who];
}
