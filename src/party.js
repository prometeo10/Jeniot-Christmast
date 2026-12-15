// La Compagnia: gli eroi che viaggiano con il Viandante.
// Ognuno ha un dono da usare in esplorazione (field) e un modo di combattere nei duelli (duel).
// Nel gruppo si cambia eroe in qualunque momento: chi guida decide cosa si può fare.
//
// Solo nomi d'arte: il repository è pubblico.

export const HEROES = {
  tu: {
    name: 'Il Viandante', short: 'Viandante',
    hair: '#3b2414', shirt: '#7a1f2b', look: 'hero',
    field: { id: 'lanterna', name: 'Lanterna', text: 'Porta la luce. Chi la vede si ricorda di essere guardato.' },
    duel: { name: 'Scintilla', text: 'Un colpo dritto e rapido.', shot: 'spark', cd: 0.24, dmg: 1, spread: [0] },
  },
  solo: {
    name: 'Solo, il Bardo Senza Banda', short: 'Solo',
    hair: '#4a403a', shirt: '#e6e8ee', detail: '#c0392b', look: 'glasses',
    field: { id: 'accordo', name: 'Accordo', text: 'Taglia i nastri rossi che sbarrano la strada. Non ha pazienza per i permessi.' },
    duel: { name: 'Tre note', text: 'Un ventaglio di note: meno forza, più spazio coperto.', shot: 'nota', cd: 0.3, dmg: 0.55, spread: [-0.22, 0, 0.22] },
  },
  grazio: {
    name: 'Ser Grazio', short: 'Ser Grazio',
    hair: '#f0f0f0', shirt: '#16161d', detail: '#c0392b', look: 'lens',
    field: { id: 'sguardo', name: 'Guarda meglio', text: 'Vede i dettagli che gli altri non notano: tracce nascoste, scritte minuscole.' },
    duel: { name: 'Grazia', text: 'Una lettera incisa, lenta e precisa. Trapassa e colpisce forte.', shot: 'glifo', cd: 0.5, dmg: 2.4, spread: [0] },
  },
};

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
