// La Compagnia della Lanterna: gli eroi giocabili.
// Ognuno ha un dono da usare in esplorazione (field) e un modo di combattere nei duelli (duel).
// Nel gruppo si cambia eroe in qualunque momento: chi guida decide cosa si può fare.
//
// Solo nomi d'arte: il repository è pubblico.

// Line-up approvata (docs/personaggi.md): all'inizio si sceglie un eroe (Ser Grazio o Solo),
// gli altri entrano nella Compagnia lungo il viaggio. Minimo è segreto: si sblocca trovandolo.
// duel: shot = texture del colpo, cd = cadenza, dmg = danno, spread = angoli,
//   move = velocità di movimento (1 = normale), luce = fiamme in più o in meno,
//   homing / crit / aura / pierce / noShield / regen = tratti del personaggio.
export const HEROES = {
  grazio: {
    name: 'Ser Grazio', short: 'Ser Grazio', role: 'Precisione',
    hair: '#f0f0f0', shirt: '#16161d', detail: '#c0392b', look: 'lens',
    field: { id: 'sguardo', name: 'Guarda meglio', text: 'Vede i dettagli nascosti: tracce, passaggi, scritte minuscole.' },
    duel: { name: 'Glifi', text: 'Lettere incise, lente e potentissime. Trapassano.', shot: 'glifo', cd: 0.5, dmg: 2.4, spread: [0], pierce: true, move: 0.6 },
    special: { id: 'allinea', name: 'Allinea', text: 'Per qualche secondo i colpi nemici scattano su una griglia e rallentano: i varchi si vedono.' },
    limit: 'Si muove piano, una lettera alla volta.',
  },
  solo: {
    name: 'Solo, il Bardo Senza Banda', short: 'Solo', role: 'Supporto',
    hair: '#4a403a', shirt: '#e6e8ee', detail: '#c0392b', look: 'glasses',
    field: { id: 'accordo', name: 'Accordo', text: 'Taglia i nastri rossi che sbarrano la strada. Non ha pazienza per i permessi.' },
    duel: { name: 'Note', text: 'Note che curvano da sole verso il bersaglio. Dove voleva lui.', shot: 'nota', cd: 0.28, dmg: 0.75, spread: [-0.12, 0.12], homing: true },
    special: { id: 'assolo', name: 'Assolo', text: 'Un\'ondata che pulisce lo schermo. Poi, per un po\', gli altri non possono usare il loro speciale.' },
    limit: 'Suona da solo: il suo assolo blocca i talenti degli altri.',
  },
  sigma: {
    name: 'Sigma, il Ragazzo d\'Oro', short: 'Sigma', role: 'Rischio',
    hair: '#1e1a18', shirt: '#7d848c', detail: '#ffd23f', look: 'earring',
    field: { id: 'calcolo', name: 'Calcolo', text: 'Legge le probabilità: sa sempre quale strada è più libera.' },
    duel: { name: 'Raffica', text: 'Colpi sparsi, ognuno con una probabilità di critico.', shot: 'pepita', cd: 0.2, dmg: 0.5, spread: 'random', crit: 0.2, noShield: true },
    special: { id: 'campione', name: 'Fidati del campione', text: 'Mostra in anticipo dove andranno i colpi nemici.' },
    limit: 'Niente scudo: dorme sotto le stelle.',
  },
  maris: {
    name: 'Maris, la Quieta', short: 'Maris', role: 'Difesa',
    hair: '#2a2220', shirt: '#2c4a7a', look: 'hood',
    field: { id: 'quiete', name: 'Quiete', text: 'La sua lanterna non trema mai.' },
    duel: { name: 'Luce quieta', text: 'Colpi lenti e deboli, ma un\'aura che rallenta i proiettili vicini.', shot: 'spark', cd: 0.32, dmg: 0.8, spread: [0], aura: 120, luce: 1 },
    special: { id: 'respira', name: 'Respira', text: 'Una bolla di quiete: il tempo si ferma per un respiro.' },
    limit: 'La più resistente della Compagnia.',
  },
  minimo: {
    name: 'Minimo, l\'Eremita della Mezza Luna', short: 'Minimo', role: 'Eremita', secret: true,
    hair: '#d8d8d8', shirt: '#6b5a44', look: 'lantern',
    field: { id: 'luce', name: 'Forse sbaglio, ma...', text: 'Una piccola luce che protegge.' },
    duel: { name: 'Mezza luna', text: 'Debole in tutto. Ma lo scudo si rigenera sempre.', shot: 'spark', cd: 0.36, dmg: 0.6, spread: [0], regen: 12 },
    special: { id: 'acqua', name: 'È solo acqua calda', text: 'Calma tutto: cancella ogni proiettile.' },
    limit: 'Si sblocca solo trovandolo durante il viaggio.',
  },
  // il vecchio protagonista anonimo: resta solo per i salvataggi di prima della line-up
  tu: {
    name: 'Il Viandante', short: 'Viandante', role: 'Viandante', hidden: true,
    hair: '#3b2414', shirt: '#7a1f2b', look: 'hero',
    field: { id: 'lanterna', name: 'Lanterna', text: 'Porta la luce.' },
    duel: { name: 'Scintilla', text: 'Un colpo dritto e rapido.', shot: 'spark', cd: 0.24, dmg: 1, spread: [0] },
    special: { id: 'acqua', name: 'Lanterna', text: 'Cancella i proiettili vicini.' },
    limit: '',
  },
};

// selezionabili all'inizio (Sigma e Maris si incontrano sulla Vela di Ghiaccio)
export const PLAYABLE = ['grazio', 'solo', 'minimo'];

// Livelli della Compagnia (condivisi): soglie di esperienza
export const LEVELS = [0, 40, 100, 180, 280, 400, 550];

export function levelOf(xp) {
  let l = 1;
  LEVELS.forEach((t, i) => { if (xp >= t) l = i + 1; });
  return l;
}

// Ogni livello: più luce massima e colpi più forti
export function stats(xp) {
  const lv = levelOf(xp);
  return { lv, luce: 3 + Math.floor((lv - 1) / 2), power: 1 + (lv - 1) * 0.12, next: LEVELS[lv] ?? null };
}

// Esperienza assegnata per ogni gesto: guardare, ascoltare, prendersi cura
export const XP = { sign: 4, talk: 10, item: 12, gift: 25, recruit: 20, duel: 60, duelPerfect: 30 };
