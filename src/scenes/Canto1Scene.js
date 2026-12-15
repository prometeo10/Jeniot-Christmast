// Canto I, il Regno dei Banditori, in HD-2D.
// Il mondo è un diorama three.js (src/world3d.js) disegnato sotto questa scena Phaser,
// che tiene tutto il resto: movimento, dialoghi, Diario, Compagnia, salvataggi.
// Dati della mappa: src/levels/cittadella.js. Copione: Canto I di meccaniche.md.
import { W, H, txt, title, fadeTo, GOLD } from '../ui.js';
import { CITTADELLA as L } from '../levels/cittadella.js';
import { DialogueBox } from '../dialogue.js';
import { Diary } from '../diary.js';
import { Run } from '../state.js';
import { HEROES, XP } from '../party.js';
import { PNG_PEOPLE } from '../art.js';
import { sfx, playMusic, stopMusic, unlockAudio, toggleMute, isMuted } from '../audio.js';

const SPRITES = 'assets/canto1/sprites';
const TEXTURES = 'assets/canto1/texture';
const SPEED = 3.4;            // tile al secondo
const CHASER_SPEED = 2.7;
const REACH = 1.35;
const MINUTE = 10;            // secondi reali per un minuto della Vigilia: 18:00 → 19:00 in dieci minuti
const TRUTH = 'La Cittadella non è chiusa dai Banditori. È chiusa da qualcuno che sta provando a fare l\'impossibile, da solo, perché lei gliel\'ha chiesto.';
// i personaggi ridisegnati a 24x32 (con il fotogramma di respiro in <nome>_idle.png)
const HI = ['banditore_magenta', 'banditore_rosso', 'lanternaio', 'mastro_toppa_sotto', 'portatore_processione', 'ser_grazio', 'signora_dei_prodigi', 'signora_mano_alzata'];
const HI_PX = 25;
const HI_OBJ = ['scrigno', 'stella_caduta', 'tavola_di_legno', 'rotelle', 'carrello_con_nome', 'bullone', 'carillon_aperto', 'carillon_sotto_telo', 'chiave_inglese'];
const objPx = n => (HI_OBJ.includes(n) ? HI_PX : 12.5);
const at = ([c, r]) => ({ x: c + 0.5, z: r + 0.5 });
const N = (text) => ({ who: null, text });

// il giro della Processione: rettangolo sull'anello 'p', in senso orario visto dall'alto
const RING = [[7.5, 19.5], [13.5, 19.5], [13.5, 24.5], [7.5, 24.5]];
const RING_LEN = 22;
const BOW_DIST = 14;          // [10,24]: davanti a Sibilla
const LAP = L.procession.lap, BOW_AT = 15, BOW = L.procession.bowFor; // inchino al secondo 15 del giro, come la musica
const MOVE_T = LAP - BOW, RING_V = RING_LEN / MOVE_T;
function ringPoint(d) {
  d = ((d % RING_LEN) + RING_LEN) % RING_LEN;
  for (let i = 0; i < 4; i++) {
    const a = RING[i], b = RING[(i + 1) % 4];
    const len = Math.abs(b[0] - a[0]) + Math.abs(b[1] - a[1]);
    if (d <= len) { const k = d / len; return { x: a[0] + (b[0] - a[0]) * k, z: a[1] + (b[1] - a[1]) * k, dir: Math.sign(b[0] - a[0]) }; }
    d -= len;
  }
  return { x: RING[0][0], z: RING[0][1], dir: 1 };
}
function ringDist(t) {
  const p = ((t % LAP) + LAP) % LAP;
  if (p < BOW_AT) return { d: BOW_DIST - (BOW_AT - p) * RING_V, bow: false };
  if (p < BOW_AT + BOW) return { d: BOW_DIST, bow: true, bowT: p - BOW_AT };
  return { d: BOW_DIST + (p - BOW_AT - BOW) * RING_V, bow: false };
}

// l'inseguimento: tutti gli stendardi giù per 2,5 s, su per 1,5 s (ciclo di 4 s, come la musica)
const GATE_DOWN = L.chase.cycle[0], GATE_CYCLE = L.chase.cycle[0] + L.chase.cycle[1];

export default class Canto1Scene extends Phaser.Scene {
  constructor() { super('canto1'); }

  init(data) {
    this.chapter = 1;
    this.score = data.score || 0;
    Run.s.chapter = 1;
    const here = Run.s.here?.chapter === 1 && Run.s.here.canto ? Run.s.here : null;
    this.resume = here;
    this.inv = new Set(here?.inv || []);
    this.talked = new Set(here?.talked || []);
    this.flags = new Set(here?.flags || []);
    this.clockT = here?.clock || 0;
    this.ready = false;
    this.leaving = false;
    this.move = { x: 0, y: 0 };
    this.joy = null;
    this.trail = [];
    this.t = 0;
    this.zoneId = null;
    this.frozen = 0;
    this.ringProgress = 0;
    if (Run.s.minimoAt === undefined) { Run.s.minimoAt = 1 + Math.floor(Math.random() * 4); }
  }

  preload() {
    // icone dell'interfaccia e stendardi dell'enigma, come texture Phaser
    const icons = ['tavola_di_legno', 'rotelle', 'bulino_nome', 'carrello_con_nome', 'carillon_aperto', 'scrigno', 'scrigno_spia1',
      'bottega_stendardo_1', 'bottega_stendardo_2', 'bottega_stendardo_3_difettoso', 'bottega_stendardo_4', 'bottega_stendardo_5'];
    for (const n of icons) if (!this.textures.exists(`c1_${n}`)) this.load.image(`c1_${n}`, `${SPRITES}/${n}.png`);
  }

  create() {
    this.cameras.main.fadeIn(600, 5, 10, 20);
    this.game.canvas.classList.add('see-through');
    this.loading = title(this, W / 2, H / 2, 'La Cittadella', 22, GOLD).setAlpha(0.8);
    this.tweens.add({ targets: this.loading, alpha: 0.3, duration: 700, yoyo: true, repeat: -1 });
    this.events.once('shutdown', () => this.teardown());
    this.boot().catch(err => {
      // niente WebGL o un file mancante: si gioca la versione 2D, senza bloccare nessuno
      console.error(err);
      this.teardown();
      fadeTo(this, 'explore', { chapter: 1, score: this.score });
    });
  }

  async boot() {
    const { World3D } = await import('../world3d.js');
    const world = this.world = new World3D();
    const sprites = ['apprendista_lui', 'apprendista_lei', 'balcone_alto', 'banco_da_lavoro', 'banditore_magenta', 'banditore_rosso',
      'bottega_stendardo_1', 'bottega_stendardo_2', 'bottega_stendardo_3_difettoso', 'bottega_stendardo_4', 'bottega_stendardo_5',
      'carillon_aperto', 'carillon_sotto_telo', 'carro_processione', 'carro_senza_rotelle', 'cassettiera_caratteri', 'congegno_modulo',
      'fuoco_ciano', 'fuoco_magenta', 'fuoco_oro', 'fuoco_rosso', 'gonfaloni_arrotolati', 'grande_lanterna', 'lanternaio', 'luce_lontana',
      'mastro_toppa_sotto', 'minimo', 'portatore_processione', 'progetto_centrale', 'registro_delle_notti', 'ser_grazio', 'solo',
      'sibilla_voce_della_piazza', 'signora_dei_prodigi', 'signora_mano_alzata', 'stella_caduta', 'stendardo_cancello',
      'stendardo_edizione_buio', 'stendardo_solo_per_stanotte', 'tavola_di_legno', 'tavolo_compagnia',
      'apprendista_lui_sheet', 'apprendista_lei_sheet', ...HI.map(n => `${n}_idle`)];
    const textures = ['muro_curvo', 'muro_dritto', 'muro_sala', 'muro_storto', 'pav_laboratorio', 'pav_piazza', 'pav_processione', 'pav_sala', 'pav_scala_chiocciola',
      'pavimento_cittadella', 'strato0_cielo', 'strato1_citta', 'strato2_tre_torri', 'primo_piano_arco', 'primo_piano_festone',
      ...['curvo', 'dritto', 'sala', 'storto'].flatMap(k => [1, 2, 3].map(i => `muro_${k}_${i}`))];
    await world.loadImages(SPRITES, sprites);
    await world.loadImages(TEXTURES, textures);
    if (!this.scene.isActive()) return;
    world.build(L);
    world.show(true);
    this.loading.destroy();
    this.populate();
    this.makeHud();
    this.makeControls();
    this.dialog = new DialogueBox(this);
    this.diary = new Diary(this, { onClose: () => this.refreshParty(), onQuit: () => { this.leaving = true; fadeTo(this, 'title'); } });
    this.ready = true;
    this.snapshot();
    Run.save();
    playMusic(0.85);
    if (this.resume) this.toast('Partita ripresa');
    else this.time.delayedCall(700, () => this.intro());
  }

  teardown() {
    stopMusic();
    this.game.canvas.classList.remove('see-through');
    this.world?.dispose();
    this.world = null;
  }

  // ---------------------------------------------------------------- popolare la Cittadella
  img(name) { return this.world.img(name); }

  // un personaggio: se esiste il foglio di respiro a 24x32 si usa quello, animato a 2 fps
  person(name, x, z, opts = {}) {
    const idle = HI.includes(name) && this.img(`${name}_idle`);
    const g = idle ? this.world.figure(idle, x, z, { px: HI_PX, sheet: [2, 1], ...opts }) : this.world.figure(this.img(name), x, z, { px: HI.includes(name) ? HI_PX : 12.5, ...opts });
    if (idle) { g.userData.idleName = name; this.breathing.push(g); }
    return g;
  }

  swapPerson(g, name) {
    const idle = this.img(`${name}_idle`);
    this.world.setFigureImage(g, idle || this.img(name));
  }

  populate() {
    const w = this.world;
    this.breathing = [];
    const look = Run.s.look === 'f' ? 'apprendista_lei' : 'apprendista_lui';
    const start = this.resume?.pos ? { x: this.resume.pos[0], z: this.resume.pos[1] } : at(L.start);
    const sheet = this.img(`${look}_sheet`);
    this.hero = sheet ? w.figure(sheet, start.x, start.z, { px: HI_PX, sheet: [6, 3] }) : w.figure(this.img(look), start.x, start.z, { px: HI_PX });
    this.heroAnim = { row: 0, flip: 1, walkT: 0 };
    this.hero.userData.halo = w.glowAt(start.x, 0.7, start.z, 2.2, 0.35);
    this.followers = [];
    this.syncFollowers();

    // la Stella caduta, con il guscio incrinato
    const S = at([10, 3]);
    w.prop('stella_caduta', S.x, S.z - 0.1, { px: objPx('stella_caduta') });
    w.glowAt(S.x, 0.5, S.z, 2, 0.4);

    // il Lanternaio, di spalle: prima sulla terrazza, poi alla porta
    const lp = this.flags.has('lanternaio_porta') ? at(L.npcs.find(n => n.id === 'lanternaio').exitAt) : at([12, 2]);
    this.lanternaio = this.person('lanternaio', lp.x, lp.z);

    // Banditori: all'inizio inseguono, poi stanno in piazza
    const bm = L.npcs.find(n => n.id === 'banditore_magenta'), br = L.npcs.find(n => n.id === 'banditore_rosso');
    const chaseOn = !this.flags.has('piazza');
    const p1 = chaseOn ? at([8, 1]) : at(bm.at), p2 = chaseOn ? at([13, 1]) : at(br.at);
    this.banditori = [
      { id: 'banditore_magenta', g: this.person('banditore_magenta', p1.x, p1.z), home: at(bm.at), talk: bm.talk },
      { id: 'banditore_rosso', g: this.person('banditore_rosso', p2.x, p2.z), home: at(br.at), talk: br.talk },
    ];
    this.chasing = false;

    // stendardi-cancello dell'inseguimento
    this.gates = L.chase.gates.map(([c, r]) => {
      const g = w.prop('stendardo_cancello', c + 0.5, r + 0.5, { scale: 1.4 });
      return { c, r, g };
    });

    // Ser Grazio nella Sala della Lanterna
    if (!Run.party.includes('grazio')) { const p = at([19, 2]); this.grazio = this.person('ser_grazio', p.x, p.z); }

    // la Signora dei Prodigi, sul balcone più alto
    const sp = at([16, 16]);
    w.prop('balcone_alto', sp.x, sp.z + 0.1, { y: 2.2, scale: 1.3 });
    this.signora = this.person('signora_dei_prodigi', sp.x, sp.z, { elevation: 2.9, ghost: false });
    w.glowAt(sp.x, 3.6, sp.z, 2.4, 0.35);

    // Mastro Toppa, sotto il Congegno: si vedono solo le gambe
    const tp = at([10, 25]);
    this.toppa = this.person('mastro_toppa_sotto', tp.x, tp.z - 0.15, { ghost: false });

    // la Processione
    this.procession = L.procession.members.map(name => this.person(name, 0, 0, { ghost: false }));
    if (this.inv.has('rotelle')) w.setFigureImage(this.procession[0], this.img('carro_senza_rotelle'));

    // oggetti, prove e segreti
    const reg = at(L.heartProof.at);
    w.prop('registro_delle_notti', reg.x, reg.z - 0.3, { scale: 0.8 });
    if (!this.inv.has('tavola_di_legno')) { const p = at([3, 20]); this.tavola = w.prop('tavola_di_legno', p.x, p.z + 0.2, { px: objPx('tavola_di_legno') }); }
    if (!this.flags.has('carillon')) { const p = at(L.hiddenGift.at); this.carillon = w.prop('carillon_sotto_telo', p.x, p.z, { px: objPx('carillon_sotto_telo') }); }
    const pc = at([4, 17]); w.prop('progetto_centrale', pc.x, pc.z + 0.2, { scale: 0.8 });
    if (Run.s.minimoAt === 1 && !this.flags.has('minimo')) { const p = at(L.secrets.minimo.at); this.minimo = w.figure(this.img('minimo'), p.x, p.z); }

    this.makeTargets();
  }

  syncFollowers() {
    this.followers.forEach(f => this.world.removeFigure(f));
    this.followers = Run.party.filter(id => id !== 'tu').map(id => {
      const name = PNG_PEOPLE[id];
      return this.person(this.img(name) ? name : 'solo', this.hero.position.x, this.hero.position.z);
    });
  }

  // tutto ciò con cui si può interagire: { id, x, z, label(), act(), on() }
  makeTargets() {
    const T = this.targets = [];
    const add = (o) => { T.push({ reach: REACH, on: () => true, ...o }); };
    const pos = (c) => at(c);
    add({ id: 'lanternaio', fig: this.lanternaio, label: () => 'Parla', act: () => this.talkLanternaio() });
    for (const b of this.banditori) add({ id: b.id, fig: b.g, label: () => 'Parla', on: () => this.flags.has('piazza'), act: () => this.talkBanditore(b) });
    for (const s of L.signs) add({ id: s.id, ...pos(s.at), z: at(s.at).z + (s.id === 'stella' ? 0.6 : 0), label: () => 'Guarda', act: () => this.sign(s) });
    const tr = L.keyTraces.find(k => k.id === 'edizione_buio');
    add({ id: 'edizione_buio', ...pos(tr.at), label: () => 'Leggi', on: () => !this.talked.has('edizione_buio'), act: () => this.trace('edizione_buio', [N('Sul balcone del Dritto, lo stendardo nuovo di zecca.'), { who: 'banditore_magenta', text: 'Edizione Buio! La Vigilia come non l\'avete mai vista!' }, N('Nessuno vuole riaccendere la Stella. Spenta funziona meglio.')]) });
    add({ id: 'sibilla', x: 10.5, z: 23.1, reach: 1.2, label: () => 'Ascolta', act: () => this.talkSibilla() });
    add({ id: 'toppa', x: 10.5, z: 25.6, reach: 1.4, priority: true, label: () => 'Parla', act: () => this.talkToppa() });
    add({ id: 'grazio', x: 19.5, z: 2.5, label: () => 'Parla', on: () => !!this.grazio, act: () => this.talkGrazio() });
    add({ id: 'banco', x: 19.5, z: 4.0, label: () => 'Incidi', on: () => Run.party.includes('grazio') && !this.inv.has('nome_inciso'), act: () => this.incidi() });
    add({ id: 'registro', ...pos(L.heartProof.at), label: () => (this.lensOn() ? 'Leggi' : 'Guarda'), act: () => this.registro() });
    add({ id: 'tavola', x: 3.5, z: 20.7, label: () => (this.lensOn() ? 'Raccogli' : 'Guarda'), on: () => !this.inv.has('tavola_di_legno'), act: () => this.takeTavola() });
    add({ id: 'carillon', ...pos(L.hiddenGift.at), label: () => 'Guarda', on: () => !this.flags.has('carillon'), act: () => this.takeCarillon() });
    add({ id: 'signora', x: 14.5, z: 16.5, reach: 1.3, priority: true, label: () => (this.flags.has('carillon') && !this.flags.has('carillon_dato') ? 'Dona' : 'Parla'), on: () => this.flags.has('piazza'), act: () => this.talkSignora() });
    add({ id: 'carro', fig: this.procession[0], reach: 1.8, priority: true, label: () => 'Prendi', on: () => !this.inv.has('rotelle') && this.bowing && this.bowT <= L.procession.grabWindow, act: () => this.takeRotelle() });
    add({ id: 'minimo', fig: this.minimo, label: () => 'Parla', on: () => !!this.minimo, act: () => this.talkMinimo() });
  }

  where(t) { return t.fig ? { x: t.fig.position.x, z: t.fig.position.z } : { x: t.x, z: t.z }; }

  lensOn() { return Run.active === 'grazio'; }

  // ---------------------------------------------------------------- copione
  intro() {
    if (this.talked.has('intro')) return;
    const t0 = this.time.now;
    this.say([
      N('18:00. La Stella cade dalla cima della torre e ti finisce fra le mani.'),
      N('Il vetro si incrina. Dentro c\'è lo Scrigno, nero e tiepido.'),
      N('Lontano, oltre la pianura, si accende una sola luce. Una voce piccolissima:'),
      N('«Riga uno.»'),
      { who: 'lanternaio', text: 'Il primo giorno. Bel tempismo.' },
      { who: 'lanternaio', text: 'Quello è lo Scrigno della Vigilia: ricorda ogni viaggio. Stanotte nessuno gliene ha dato uno da ricordare, e la Stella si è spenta.' },
      { who: 'lanternaio', text: 'Va portato alla Forgia di Pero prima di mezzanotte. Cinque Canti, uno per ora. Io racconto, tu cammini.' },
      { who: 'lanternaio', text: 'I tuoi compagni li ritroverai lungo la strada. Uno per Canto, più o meno.' },
    ], () => {
      this.talked.add('intro');
      Run.note('Come si arriva a Pero: cinque Canti, uno per ora, dalla Cittadella alla Forgia. Prima di mezzanotte.');
      const fast = this.time.now - t0 < 9000;
      const after = [
        { who: 'banditore_magenta', text: 'Eccola! Edizione Buio! La Vigilia come non l\'avete mai vista!' },
        { who: 'banditore_rosso', text: 'Lo Scrigno! Ci serve per la foto ufficiale!' },
        N('Giù per le scale del Dritto. Gli stendardi si srotolano a tempo: passa quando si alzano.'),
      ];
      if (fast) after.unshift({ who: 'lanternaio', text: 'Va bene. Saltate pure. Non è che ci ho messo una vita.' });
      this.say(after, () => { this.chasing = true; this.setObjective('Scendi le scale del Dritto fino alla piazza'); });
    });
  }

  enterPiazza() {
    this.flags.add('piazza');
    this.chasing = false;
    this.banditori.forEach(b => { b.walkHome = true; });
    this.swapPerson(this.signora, 'signora_mano_alzata');
    this.say([
      N('La piazza. Sibilla, enorme e gentile, parla a chi si ferma. Nessuno si ferma.'),
      N('Sul balcone più alto, la Signora dei Prodigi alza la mano. La piazza si zittisce.'),
      { who: 'signora', text: 'Riaccendiamola qui, stasera, e più grande di prima.' },
      N('Applausi. Poi, da sotto il Congegno che sigilla il portone, parte subito un martelletto.'),
      { who: 'toppa', text: 'Un attimo. Ci sono.' },
    ], () => {
      this.swapPerson(this.signora, 'signora_dei_prodigi');
      this.setObjective(this.objectiveText());
      this.save();
    });
  }

  objectiveText() {
    const tr = this.traces();
    if (tr < 3) return `Capisci chi ha chiuso la Cittadella · tracce ${tr}/3`;
    if (!Run.party.includes('grazio')) return 'Sali al Curvo: nella Sala della Lanterna c\'è qualcuno';
    if (this.inv.size < 3 && !this.flags.has('dono')) return `Prepara un dono per Mastro Toppa · ${this.inv.size}/3`;
    return 'Il dono è pronto. Torna da Mastro Toppa';
  }

  traces() { return ['edizione_buio', 'giro_processione', 'congegno'].filter(k => this.talked.has(k)).length; }

  trace(id, lines) {
    if (this.talked.has(id)) return this.say(lines);
    this.talked.add(id);
    this.say(lines, () => {
      this.gainXp(10, 'traccia chiave');
      Run.note(L.keyTraces.find(k => k.id === id)?.text || lines.map(l => l.text).join(' '));
      if (this.traces() === 3) {
        Run.note(TRUTH);
        this.time.delayedCall(500, () => this.toast('La verità del Canto', TRUTH));
      }
      this.setObjective(this.objectiveText());
      this.save();
    });
  }

  talkLanternaio() {
    if (Run.party.includes('grazio')) return this.say([{ who: 'lanternaio', text: 'Il portone lo apre solo chi l\'ha chiuso. E lui non lo sa ancora.' }]);
    if (this.flags.has('piazza')) return this.say([{ who: 'lanternaio', text: 'In cima al Curvo c\'è la Sala della Lanterna. L\'unico posto ordinato della Cittadella. Qualcuno non è sceso.' }]);
    this.say([{ who: 'lanternaio', text: 'Giù. Le scale sono di là. Io vi raggiungo: ho un mantello da proteggere.' }]);
  }

  talkBanditore(b) {
    const first = !this.talked.has(b.id);
    this.talked.add(b.id);
    this.say(b.talk.map(text => ({ who: b.id, text })), () => { if (first) this.gainXp(XP.talk, 'ascolto'); });
  }

  sign(s) {
    const first = !this.talked.has(s.id);
    this.talked.add(s.id);
    this.say(s.talk.map(N), () => { if (first) { this.gainXp(XP.sign, 'sguardo'); Run.note(s.talk.join(' ')); } });
  }

  talkSibilla() {
    const first = !this.talked.has('sibilla');
    this.talked.add('sibilla');
    const line = Run.s.look === 'f' ? 'Chi corre vede le insegne. Chi cammina vede le persone.' : 'Ogni strada ha due direzioni. Quasi nessuno guarda la seconda.';
    const lines = [{ who: 'sibilla', text: line }];
    if (Run.party.includes('grazio')) lines.push({ who: 'grazio', text: 'Kerning discutibile. Ma ha ragione.' });
    else lines.push(N('Le Processioni le passano davanti, si inchinano e tirano dritto.'));
    this.say(lines, () => { if (first) { this.gainXp(5, 'ascolto'); Run.note(`Sibilla: «${line}»`); } });
  }

  talkToppa() {
    const lead = Run.active === 'grazio' ? [{ who: 'grazio', text: 'Tre piani. Per una lanterna.' }] : [];
    if (!this.talked.has('congegno')) {
      return this.trace('congegno', [
        N('Il Congegno è alto tre piani e sigilla il portone. Da sotto spuntano due gambe. Un mazzo di chiavi tintinna.'),
        ...lead,
        { who: 'toppa', text: 'Un attimo. Ci sono.' },
        { who: 'tu', choices: [
          { text: 'Ti serve una mano?', reply: [{ who: 'toppa', text: 'Come la vedi?' }, N('Non aspetta la risposta.')] },
          { text: 'Basterebbe aprire il portone.', reply: [{ who: 'toppa', text: 'Aprirlo? Me lo costruisco.' }] },
        ] },
        { who: 'toppa', text: 'Lei l\'ha chiesta qui. Da qui la riaccendo. Me la costruisco.' },
      ]);
    }
    const gift = this.flags.has('dono');
    this.say([
      ...lead,
      { who: 'toppa', text: gift ? 'Cos\'hai lì? No, aspetta. Prima la serratura. L\'ho fatta io: vediamo se regge.' : 'La serratura del portone l\'ho fatta io. Vediamo se regge.' },
      { who: 'tu', choices: [
        { text: Run.s.look === 'f' ? 'Sono pronta.' : 'Sono pronto.', action: 'duel', reply: [{ who: 'toppa', text: 'Ci sono.' }] },
        { text: 'Non ancora.', reply: [{ who: 'toppa', text: 'Un attimo, allora.' }] },
      ] },
    ], action => { if (action === 'duel') this.startDuel(); });
  }

  talkGrazio() {
    if (this.flags.has('puzzle_seen')) return this.say([{ who: 'grazio', text: 'Il terzo dalla sinistra non è il terzo dalla sinistra. Guarda le lettere, non gli stendardi.' }], () => this.puzzle());
    this.flags.add('puzzle_seen');
    this.say([
      N('La Sala della Lanterna. L\'unico posto ordinato e silenzioso della Cittadella.'),
      { who: 'grazio', text: 'Non scendo per quelle scale. Non con quegli stendardi.' },
      { who: 'grazio', text: 'Da questa finestra se ne vedono cinque. Uno ha una lettera fuori posto. Di un pixel.' },
      { who: 'grazio', text: 'Trovalo, e vengo con te.' },
    ], () => { this.gainXp(XP.talk, 'ascolto'); this.puzzle(); });
  }

  // l'enigma dei cinque stendardi: si guardano da vicino e se ne tocca uno
  puzzle() {
    this.puzzleOpen = true;
    const c = this.add.container(0, 0).setDepth(6500);
    c.add(this.add.rectangle(0, 0, W, H, 0x05080f, 0.92).setOrigin(0).setInteractive());
    c.add(title(this, W / 2, 180, 'Cinque stendardi', 20, GOLD));
    const hint = txt(this, W / 2, 222, 'Uno ha una lettera fuori posto. Toccalo.', 15, '#cfd8e3', { fontStyle: 'italic 400' });
    c.add(hint);
    const names = ['bottega_stendardo_1', 'bottega_stendardo_2', 'bottega_stendardo_3_difettoso', 'bottega_stendardo_4', 'bottega_stendardo_5'];
    // l'ordine sulla parete non è quello dei file: si mescola, così non basta ricordare il numero
    const order = Phaser.Utils.Array.Shuffle([0, 1, 2, 3, 4]);
    order.forEach((idx, i) => {
      const x = W / 2 + (i - 2) * 98, y = 470;
      const frame = this.add.rectangle(x, y, 88, 190, 0xe8c872, 0.06).setStrokeStyle(1, 0xe8c872, 0.35);
      const im = this.add.image(x, y, `c1_${names[idx]}`).setScale(8);
      frame.setInteractive({ useHandCursor: true }).on('pointerup', (p, px, py, e) => {
        e?.stopPropagation?.();
        if (idx === L.bannerPuzzle.wrong) {
          sfx.bossDown();
          this.tweens.add({ targets: im, scale: 9, duration: 160, yoyo: true });
          this.time.delayedCall(500, () => { c.destroy(); this.puzzleOpen = false; this.grazioJoins(); });
        } else {
          sfx.hurt();
          hint.setText(L.bannerPuzzle.wrongPick).setColor(GOLD);
          this.tweens.add({ targets: im, x: x + 6, duration: 50, yoyo: true, repeat: 2 });
        }
      });
      c.add([frame, im]);
    });
    const close = title(this, W / 2, 760, 'Più tardi', 15, '#9aa8b8').setInteractive({ useHandCursor: true });
    close.on('pointerup', (p, x, y, e) => { e?.stopPropagation?.(); c.destroy(); this.puzzleOpen = false; });
    c.add(close);
  }

  grazioJoins() {
    this.say([{ who: 'grazio', text: L.bannerPuzzle.rightPick }, { who: 'grazio', text: 'Andiamo. Ma le scale le scelgo io.' }], () => {
      Run.recruit('grazio');
      this.world.removeFigure(this.grazio);
      this.grazio = null;
      this.syncFollowers();
      this.gainXp(XP.recruit);
      this.flags.add('lanternaio_porta');
      const lp = at(L.npcs.find(n => n.id === 'lanternaio').exitAt);
      this.lanternaio.position.set(lp.x, 0, lp.z);
      this.toast('Ser Grazio si unisce', 'Ti insegna Guarda meglio: tocca il suo ritratto in basso, o premi Q, per vedere quello che gli altri non vedono.');
      this.refreshParty();
      this.setObjective(this.objectiveText());
      this.save();
    });
  }

  registro() {
    if (!this.lensOn()) {
      const hint = Run.party.includes('grazio') ? 'Ser Grazio leggerebbe anche questo. Passagli la guida.' : 'Servirebbe un occhio più allenato del tuo.';
      return this.say([N('Un registro chiuso, la grafia minuscola.'), N(hint)]);
    }
    const first = !this.flags.has('cuore');
    this.flags.add('cuore');
    this.say([...L.heartProof.talk.map(N), { who: 'grazio', text: 'Ogni riga è una notte. Nessuna è firmata.' }], () => {
      if (!first) return;
      this.gainXp(25, 'prova del cuore');
      Run.note('Il registro delle notti: «Ore 3:12, stendardo del Dritto, aggiustato.» «Ore 2:40, fuochi della piazza, aggiustati.» «Ore 4:05, quello per lei. Quasi.»');
      this.toast('La prova del cuore', 'Ogni notte, da solo, aggiusta quello che la Cittadella rompe.');
      this.save();
    });
  }

  takeTavola() {
    if (!this.lensOn()) return this.say([N('Una pila di progetti. Centrali, congegni, una candela con tre motori.')]);
    this.say([N('Sotto la pila di progetti, una tavola di legno: dritta, liscia, senza una sbavatura.'), { who: 'grazio', text: 'Questa è fatta bene. Non è sua.' }], () => {
      this.world.removeFigure(this.tavola); this.take('tavola_di_legno', 'La tavola di legno');
    });
  }

  takeRotelle() {
    this.world.setFigureImage(this.procession[0], this.img('carro_senza_rotelle'));
    sfx.pickup();
    this.take('rotelle', 'Le rotelle');
    this.time.delayedCall(300, () => this.say([N('Il carro riparte con un sobbalzo. Nessuno se ne accorge: il corteo non guarda mai in basso.')]));
  }

  incidi() {
    if (!this.inv.has('tavola_di_legno')) return this.say([{ who: 'grazio', text: 'Per incidere un nome serve una tavola. Nel laboratorio dello Storto ne ho vista una, sotto una pila di progetti.' }]);
    this.say([N('Ser Grazio prende il bulino. Misura due volte, incide una.'), { who: 'grazio', text: 'La spaziatura, almeno, sarà giusta.' }], () => this.take('nome_inciso', 'Il nome inciso'));
  }

  take(id, name) {
    this.inv.add(id);
    sfx.pickup();
    this.gainXp(XP.item);
    Run.note(`${name}.`);
    this.refreshSlots(id);
    if (['tavola_di_legno', 'rotelle', 'nome_inciso'].every(k => this.inv.has(k)) && !this.flags.has('dono')) {
      this.flags.add('dono');
      this.time.delayedCall(900, () => {
        sfx.bossDown();
        this.gainXp(XP.gift);
        this.refreshSlots();
        this.toast(L.gift.name, 'Tavola, rotelle e un nome inciso. Per qualcuno che lavora sempre da sotto.');
        Run.note('Il dono per Mastro Toppa: un carrello da meccanico, con il suo nome.');
        this.setObjective(this.objectiveText());
        this.save();
      });
    } else this.toast(name);
    this.setObjective(this.objectiveText());
    this.save();
  }

  takeCarillon() {
    if (!this.flags.has('cuore')) return this.say([N('Qualcosa sotto un telo. Non è tuo, e non sai ancora di chi sia.')]);
    this.flags.add('carillon');
    this.world.removeFigure(this.carillon);
    sfx.pickup();
    this.say([N('«Ore 4:05, quello per lei. Quasi.» Sotto il telo, un carillon. Finito.')], () => { this.toast('Il carillon', 'Portalo a chi l\'ha ispirato.'); this.save(); });
  }

  talkSignora() {
    if (this.flags.has('carillon') && !this.flags.has('carillon_dato')) {
      this.flags.add('carillon_dato');
      return this.say([
        N('La Signora dei Prodigi apre il carillon. La musica parte, piccola, esatta.'),
        N('Il suo sorriso, per una volta, non è di circostanza.'),
        { who: 'signora', text: 'Questo non l\'ho chiesto.' },
        N('Da sotto la macchina:'),
        { who: 'toppa', text: 'Appunto.' },
      ], () => {
        this.gainXp(L.hiddenGift.reward.xp, 'dono nascosto');
        Run.note('Il carillon finito, dato alla Signora dei Prodigi. «Questo non l\'ho chiesto.» «Appunto.»');
        Run.s.albo = { ...(Run.s.albo || {}), carillon: true };
        this.save();
      });
    }
    this.say([{ who: 'signora', text: this.flags.has('carillon_dato') ? 'Lo tengo io. Non ditelo a nessuno.' : 'Più grande di prima. Si può sempre.' }]);
  }

  talkMinimo() {
    this.flags.add('minimo');
    this.say([
      N('Sui gradini dell\'archivio, l\'unico posto silenzioso della Cittadella, è seduto un uomo anziano con una mezza luna di carta.'),
      { who: 'minimo', text: 'Forse sbaglio, ma... è più semplice di così.' },
      N('Una piccola luce ti si posa sulla lanterna.'),
    ], () => {
      this.gainXp(50, 'un incontro');
      Run.s.minimoLight = 1;
      Run.note('Hai incontrato qualcuno.');
      this.tweens.add({ targets: {}, duration: 1 });
      const g = this.minimo; this.minimo = null;
      this.time.delayedCall(400, () => this.world?.removeFigure(g));
      this.toast('Una luce protettiva', 'Nel duello di questo Canto, il primo colpo non toglie luce.');
      this.save();
    });
  }

  startDuel() {
    if (this.leaving) return;
    this.leaving = true;
    this.save();
    fadeTo(this, 'play', { chapter: 1, score: this.score, duel: true, giftComplete: this.flags.has('dono') });
  }

  timeUp() {
    if (this.flags.has('tempo')) return;
    this.flags.add('tempo');
    this.say([{ who: 'lanternaio', text: 'Va bene. Ci penso io.' }, N('Il Lanternaio ti accompagna davanti al Congegno, con quello che hai.')], () => this.startDuel());
  }

  // ---------------------------------------------------------------- stato
  snapshot() {
    const h = this.hero?.position;
    Run.s.here = {
      chapter: 1, canto: true, pos: h ? [+h.x.toFixed(2), +h.z.toFixed(2)] : null,
      inv: [...this.inv], talked: [...this.talked], flags: [...this.flags], clock: Math.round(this.clockT),
      hasGift: this.flags.has('dono'),
    };
    Run.s.score = this.score;
  }

  save() { this.snapshot(); Run.save(); }

  say(lines, done) { this.dialog.show(lines, done); }

  gainXp(n, why) {
    const before = Run.stats();
    const lv = Run.addXp(n);
    const p = this.screen(this.hero.position.x, 1.9, this.hero.position.z);
    const t = txt(this, p.x, p.y, `+${n}${why ? ' · ' + why : ''}`, 13, GOLD).setDepth(4500);
    this.tweens.add({ targets: t, y: t.y - 40, alpha: 0, duration: 1400, onComplete: () => t.destroy() });
    if (lv) this.time.delayedCall(700, () => {
      sfx.bossDown(); const now = Run.stats();
      const gains = [`forza ×${now.power.toFixed(2).replace('.', ',')}`];
      if (now.luce > before.luce) gains.unshift(`${now.luce} fiamme di luce`);
      this.toast(`Livello ${lv}`, `La Compagnia cresce: ${gains.join(', ')} nei duelli.`);
    });
  }

  // ---------------------------------------------------------------- interfaccia
  makeHud() {
    const d = 5050;
    const bar = this.add.graphics().setDepth(d);
    bar.fillGradientStyle(0x05080f, 0x05080f, 0x05080f, 0x05080f, 0.85, 0.85, 0, 0);
    bar.fillRect(0, 0, W, 140);
    this.areaText = title(this, W / 2, 30, 'Canto I', 16, GOLD).setDepth(d + 1);
    this.clock = txt(this, 20, 30, '18:00', 14, '#9aa8b8').setOrigin(0, 0.5).setDepth(d + 1);
    this.objective = txt(this, W / 2, 62, '', 14, '#cfd8e3', { fontStyle: 'italic 400', wordWrap: { width: W - 150 }, align: 'center' }).setDepth(d + 1);
    this.slots = ['tavola_di_legno', 'rotelle', 'nome_inciso'].map((id, i) => {
      const x = W / 2 - 66 + i * 44;
      const frame = this.add.rectangle(x, 104, 34, 34, 0x8aa0c0, 0.18).setStrokeStyle(1, 0xe8c872, 0.4).setDepth(d + 1);
      const key = id === 'nome_inciso' ? 'c1_bulino_nome' : `c1_${id}`;
      const icon = this.add.image(x, 104, key).setAlpha(0.12).setDepth(d + 2);
      icon.setScale(Math.min(28 / icon.width, 28 / icon.height));
      return { id, frame, icon };
    });
    this.giftFrame = this.add.rectangle(W / 2 + 76, 104, 40, 38, 0x000000, 0.35).setStrokeStyle(1, 0xe8c872, 0.4).setDepth(d + 1);
    this.giftIcon = this.add.image(W / 2 + 76, 104, 'c1_carrello_con_nome').setAlpha(0.12).setDepth(d + 2);
    this.giftIcon.setScale(Math.min(34 / this.giftIcon.width, 32 / this.giftIcon.height));
    this.refreshSlots();
    const mute = txt(this, W - 20, 30, isMuted() ? 'AUDIO NO' : 'AUDIO SÌ', 11, '#7d8aa0').setOrigin(1, 0.5).setDepth(d + 1).setInteractive({ useHandCursor: true });
    mute.on('pointerdown', (p, x, y, e) => { e.stopPropagation(); unlockAudio(); mute.setText(toggleMute() ? 'AUDIO NO' : 'AUDIO SÌ'); });
    const diaryBtn = title(this, W - 20, 62, 'Diario', 12, GOLD).setOrigin(1, 0.5).setDepth(d + 1).setInteractive({ useHandCursor: true });
    diaryBtn.on('pointerdown', (p, x, y, e) => { e.stopPropagation(); this.openDiary(); });
    this.partyBar = this.add.container(0, 0).setDepth(5500);
    this.refreshParty();
    this.prompt = txt(this, 0, 0, '', 13, GOLD).setDepth(4000).setVisible(false);
    this.prompt.setShadow(0, 2, '#000', 4, true, true);
    this.setObjective(this.flags.has('piazza') ? this.objectiveText() : this.talked.has('intro') ? 'Scendi le scale del Dritto fino alla piazza' : '');
  }

  refreshSlots(flash) {
    for (const s of this.slots) {
      const has = this.inv.has(s.id);
      const done = this.flags.has('dono');
      s.icon.setAlpha(done ? 0.25 : has ? 1 : 0.12);
      s.frame.setStrokeStyle(1, 0xe8c872, has ? 1 : 0.4);
      if (flash === s.id) this.tweens.add({ targets: s.icon, scale: s.icon.scale * 1.2, duration: 150, yoyo: true });
    }
    const done = this.flags.has('dono');
    this.giftIcon?.setAlpha(done ? 1 : 0.12);
    this.giftFrame?.setStrokeStyle(done ? 2 : 1, 0xe8c872, done ? 1 : 0.4);
  }

  setObjective(s) {
    this.objective.setText(s);
    if (s) { this.objective.setAlpha(0); this.tweens.add({ targets: this.objective, alpha: 1, duration: 500 }); }
  }

  refreshParty() {
    const bar = this.partyBar;
    if (!bar) return;
    bar.removeAll(true);
    if (Run.party.length < 2) return;
    Run.party.forEach((id, i) => {
      const x = 52 + i * 74, y = H - 64;
      const lead = id === Run.active;
      const ring = this.add.circle(x, y, 30, 0x05080f, 0.8).setStrokeStyle(lead ? 3 : 1, 0xe8c872, lead ? 1 : 0.35);
      const key = id === 'tu' ? (Run.s.look === 'f' ? 'hero_f' : 'hero') : `col_${id}`;
      const img = this.add.image(x, y + 2, key).setScale(0.8).setAlpha(lead ? 1 : 0.6);
      bar.add([ring, img]);
      ring.setInteractive({ useHandCursor: true }).on('pointerdown', (p, px, py, e) => { e.stopPropagation(); this.lead(id); });
    });
    const hint = txt(this, 20, H - 112, Run.active === 'tu' ? `TECNICA: ${HEROES.tu.duel.name.toUpperCase()}` : `TECNICA DI ${HEROES[Run.active].short.toUpperCase()} · ${HEROES[Run.active].field.name.toUpperCase()}`, 11, '#cfd8e3').setOrigin(0, 0.5);
    hint.setLetterSpacing(1).setShadow(0, 1, '#000', 3, true, true);
    bar.add(hint);
  }

  lead(id) {
    if (this.dialog.open || this.diary.open || id === Run.active) return;
    Run.setActive(id);
    sfx.blip();
    this.refreshParty();
    if (id === 'grazio' && !this.flags.has('lens_tip')) { this.flags.add('lens_tip'); this.toast('Guarda meglio', 'Con Ser Grazio alla guida si leggono le scritte minuscole e si trovano le cose nascoste.'); }
  }

  openDiary() {
    if (!this.ready || this.dialog.open || this.leaving || this.puzzleOpen) return;
    this.snapshot();
    this.diary.show();
  }

  toast(head, sub) {
    this.toastC?.destroy();
    const c = this.add.container(W / 2, 210).setDepth(5600).setAlpha(0);
    const t = sub ? txt(this, 0, 16, sub, 13, '#cfd8e3', { fontStyle: 'italic 400', wordWrap: { width: W - 120 }, align: 'center' }).setOrigin(0.5, 0) : null;
    const hgt = sub ? 54 + t.height : 56;
    c.add(this.add.rectangle(0, sub ? hgt / 2 - 28 : 0, W - 80, hgt, 0x05080f, 0.85).setStrokeStyle(1, 0xe8c872, 0.6));
    c.add(title(this, 0, sub ? -8 : 0, head, 16, GOLD));
    if (t) c.add(t);
    this.toastC = c;
    this.tweens.chain({ targets: c, tweens: [{ alpha: 1, duration: 250 }, { alpha: 1, duration: sub ? 3200 : 1800 }, { alpha: 0, duration: 400 }], onComplete: () => c.destroy() });
  }

  makeControls() {
    this.keys = this.input.keyboard?.addKeys('UP,DOWN,LEFT,RIGHT,W,A,S,D');
    ['E', 'SPACE', 'ENTER'].forEach(k => this.input.keyboard?.on(`keydown-${k}`, () => this.time.delayedCall(0, () => this.interact())));
    this.input.keyboard?.on('keydown-Q', () => { if (!this.diary.open && Run.party.length > 1) { const p = Run.party; this.lead(p[(p.indexOf(Run.active) + 1) % p.length]); } });
    ['I', 'TAB', 'ESC'].forEach(k => this.input.keyboard?.on(`keydown-${k}`, ev => {
      ev.preventDefault?.();
      if (this.diary.open) this.diary.hide(); else this.openDiary();
    }));
    this.actBtn = this.add.container(W - 84, H - 150).setDepth(5500).setVisible(false);
    const ring = this.add.circle(0, 0, 44, 0x05080f, 0.75).setStrokeStyle(2, 0xe8c872);
    this.actLabel = title(this, 0, 0, 'Parla', 14, GOLD);
    this.actBtn.add([ring, this.actLabel]);
    ring.setInteractive({ useHandCursor: true });
    ring.on('pointerdown', (p, x, y, e) => { e.stopPropagation(); this.interact(); });
    this.joyBase = this.add.circle(0, 0, 54, 0xffffff, 0.06).setStrokeStyle(1, 0xffffff, 0.25).setDepth(5500).setVisible(false);
    this.joyKnob = this.add.circle(0, 0, 22, 0xe8c872, 0.35).setDepth(5501).setVisible(false);
    this.input.on('pointerdown', p => {
      unlockAudio();
      if (this.dialog.open || this.diary.open || this.puzzleOpen) return;
      this.joy = { x: p.x, y: p.y, id: p.id };
      this.joyBase.setPosition(p.x, p.y).setVisible(true);
      this.joyKnob.setPosition(p.x, p.y).setVisible(true);
    });
    this.input.on('pointermove', p => {
      if (!this.joy || p.id !== this.joy.id) return;
      const dx = p.x - this.joy.x, dy = p.y - this.joy.y;
      const len = Math.hypot(dx, dy);
      const k = Math.min(1, len / 54);
      this.move.x = len > 8 ? (dx / len) * k : 0;
      this.move.y = len > 8 ? (dy / len) * k : 0;
      this.joyKnob.setPosition(this.joy.x + this.move.x * 54, this.joy.y + this.move.y * 54);
    });
    const end = p => {
      if (!this.joy || p.id !== this.joy.id) return;
      this.joy = null;
      this.move.x = this.move.y = 0;
      this.joyBase.setVisible(false);
      this.joyKnob.setVisible(false);
    };
    this.input.on('pointerup', end);
    this.input.on('pointerupoutside', end);
  }

  // da coordinate di mondo a coordinate di gioco (540x960)
  screen(x, y, z) {
    const s = this.world.toScreen(x, y, z);
    const r = this.game.canvas.getBoundingClientRect();
    return { x: (s.x - r.left) * W / r.width, y: (s.y - r.top) * H / r.height };
  }

  // ---------------------------------------------------------------- movimento
  gateDown(g) { return this.chasing && (this.t % GATE_CYCLE) < GATE_DOWN; }

  solid(x, z) {
    const c = Math.floor(x), r = Math.floor(z);
    if (this.world.isSolid(c, r)) return true;
    return this.gates.some(g => g.c === c && g.r === r && this.gateDown(g));
  }

  blocked(x, z) {
    return [[-0.26, -0.12], [0.26, -0.12], [-0.26, 0.22], [0.26, 0.22]].some(([dx, dz]) => this.solid(x + dx, z + dz));
  }

  busy() { return !this.ready || this.leaving || this.dialog.open || this.diary.open || this.puzzleOpen; }

  update(time, delta) {
    if (!this.ready || !this.world) return;
    const dt = Math.min(delta, 50) / 1000;
    this.t += dt;
    const busy = this.busy();
    let vx = this.move.x, vz = this.move.y;
    const k = this.keys;
    if (k && !busy) {
      if (k.LEFT.isDown || k.A.isDown) vx = -1;
      if (k.RIGHT.isDown || k.D.isDown) vx = 1;
      if (k.UP.isDown || k.W.isDown) vz = -1;
      if (k.DOWN.isDown || k.S.isDown) vz = 1;
      const l = Math.hypot(vx, vz);
      if (l > 1) { vx /= l; vz /= l; }
    }
    if (busy || this.frozen > 0) vx = vz = 0;
    if (this.frozen > 0) this.frozen -= dt;
    const h = this.hero.position;
    const nx = h.x + vx * SPEED * dt, nz = h.z + vz * SPEED * dt;
    if (!this.blocked(nx, h.z)) h.x = nx;
    if (!this.blocked(h.x, nz)) h.z = nz;
    const moving = Math.abs(vx) + Math.abs(vz) > 0.05;
    const body = this.hero.userData.body;
    // fogli dell'Apprendista: righe giù, su, lato (a sinistra si specchia); colonne 0-1 respiro, 2-5 passo
    const A = this.heroAnim;
    if (moving) {
      if (Math.abs(vx) > Math.abs(vz)) { A.row = 2; A.flip = vx < 0 ? -1 : 1; } else { A.row = vz > 0 ? 0 : 1; A.flip = 1; }
      A.walkT += dt;
      this.world.setFrame(this.hero, 2 + Math.floor(A.walkT * 8) % 4, A.row);
    } else { A.walkT = 0; this.world.setFrame(this.hero, Math.floor(this.t * 2) % 2, A.row); }
    body.scale.x = A.flip;
    for (const g of this.breathing) if (g.parent) this.world.setFrame(g, Math.floor(this.t * 2 + g.id % 2) % 2, 0);
    this.hero.userData.halo.position.set(h.x, 0.7, h.z);

    // la Compagnia segue sulla scia
    const last = this.trail[0];
    if (!last || Math.hypot(last[0] - h.x, last[1] - h.z) > 0.08) { this.trail.unshift([h.x, h.z, h.x < (last?.[0] ?? h.x) ? -1 : 1]); if (this.trail.length > 400) this.trail.pop(); }
    this.followers.forEach((f, i) => {
      const p = this.trail[Math.min(this.trail.length - 1, (i + 1) * 12)];
      if (!p) return;
      f.position.set(p[0], 0, p[1]); f.userData.body.scale.x = this.trail[Math.max(0, Math.min(this.trail.length - 1, (i + 1) * 12) - 1)]?.[2] ?? 1;
      f.userData.body.position.y = moving ? Math.abs(Math.sin(time / 90 + i + 1)) * 0.05 : 0;
    });

    if (!busy) {
      this.clockT += dt;
      if (this.clockT >= 60 * MINUTE) this.timeUp();
    }
    const mins = Math.min(60, Math.floor(this.clockT / MINUTE));
    this.clock.setText(mins >= 60 ? '19:00' : `18:${String(mins).padStart(2, '0')}`);

    this.updateZone();
    this.updateChase(dt, busy);
    this.updateProcession(dt, busy);

    const figs = [this.hero, ...this.followers, this.lanternaio, ...this.banditori.map(b => b.g)];
    if (this.grazio) figs.push(this.grazio);
    if (this.minimo) figs.push(this.minimo);
    this.world.update(dt, this.t, { x: h.x, z: h.z });
    this.world.occlusion(figs);
    this.world.render();
    this.updatePrompt();
  }

  updateZone() {
    const h = this.hero.position;
    const z = this.world.zoneAt(Math.floor(h.x), Math.floor(h.z));
    if (z && z.id !== this.zoneId) {
      this.zoneId = z.id;
      this.areaText.setText(z.name.toUpperCase()).setAlpha(0);
      this.tweens.add({ targets: this.areaText, alpha: 1, duration: 600 });
    }
    let light = z?.light;
    if (z?.id === 'sala' && Run.party.includes('grazio')) light = 'silenzio';
    if (light) this.world.setLightState(light);
    if (z?.id === 'piazza' && h.z > 16.5 && !this.flags.has('piazza') && this.talked.has('intro') && !this.busy()) this.enterPiazza();
  }

  updateChase(dt, busy) {
    const down = this.chasing && (this.t % GATE_CYCLE) < GATE_DOWN;
    for (const g of this.gates) {
      const f = g.g; if (!f) continue;
      const target = down || !this.chasing ? (this.chasing ? 1 : 0.15) : 0.15;
      f.scale.y += (target - f.scale.y) * Math.min(1, dt * 10);
      f.visible = this.flags.has('piazza') ? false : true;
    }
    const h = this.hero.position;
    // il cancello che scende addosso: preso
    if (this.chasing && down && !busy && this.frozen <= 0) {
      const c = Math.floor(h.x), r = Math.floor(h.z);
      if (this.gates.some(g => g.c === c && g.r === r)) this.caught();
    }
    // i Banditori inseguono sulla scia dell'Apprendista, poi tornano al loro posto in piazza
    this.banditori.forEach((b, i) => {
      const p = b.g.position;
      let tx, tz;
      if (this.chasing && !busy && this.frozen <= 0) {
        const pt = this.trail[Math.min(this.trail.length - 1, 40 + i * 14)];
        if (!pt) return;
        [tx, tz] = pt;
      } else if (b.walkHome) { tx = b.home.x; tz = b.home.z; } else return;
      const dx = tx - p.x, dz = tz - p.z, d = Math.hypot(dx, dz);
      if (d > 0.05) {
        const step = Math.min(d, CHASER_SPEED * dt * (b.walkHome ? 1.4 : 1));
        p.x += dx / d * step; p.z += dz / d * step;
        b.g.userData.body.scale.x = dx < 0 ? -1 : 1;
        b.g.userData.body.position.y = Math.abs(Math.sin(this.t * 11 + i)) * 0.06;
      } else if (b.walkHome) { b.walkHome = false; b.g.userData.body.position.y = 0; }
      if (this.chasing && !busy && this.frozen <= 0 && Math.hypot(h.x - p.x, h.z - p.z) < 0.55) this.caught();
    });
    // proclami che volano
    if (this.chasing && !busy && this.zoneId === 'dritto') {
      this.flyT = (this.flyT || 0) - dt;
      if (this.flyT <= 0) {
        this.flyT = 1.4 + Math.random();
        const s = this.screen(h.x + (Math.random() - 0.5) * 4, 1.5, h.z - 1.5);
        const t = title(this, s.x, s.y, Phaser.Utils.Array.GetRandom(L.chase.flying), 15, '#ff5ab4').setDepth(4200).setAlpha(0);
        t.setShadow(0, 2, '#000', 4, true, true);
        this.tweens.add({ targets: t, alpha: 1, y: s.y - 70, angle: (Math.random() - 0.5) * 16, duration: 1300, yoyo: false, onComplete: () => this.tweens.add({ targets: t, alpha: 0, duration: 300, onComplete: () => t.destroy() }) });
      }
    }
  }

  caught() {
    this.frozen = L.chase.caught.penalty;
    sfx.hurt();
    const line = Phaser.Utils.Array.GetRandom(['Solo per stanotte! E per le prossime tre settimane!', 'Ultimi posti! Ce ne sono ancora quarantadue!', 'Edizione Buio! Ora anche in formato tascabile!']);
    this.toast('Un proclama intero', `${L.chase.caught.text} «${line}»`);
    // i Banditori si rimettono a qualche passo
    this.banditori.forEach((b, i) => { const pt = this.trail[Math.min(this.trail.length - 1, 70 + i * 14)]; if (pt) b.g.position.set(pt[0], 0, pt[1]); });
    // se il cancello è sulla testa, si torna indietro di un passo
    const h = this.hero.position;
    if (this.gates.some(g => g.c === Math.floor(h.x) && g.r === Math.floor(h.z))) {
      const pt = this.trail.find(p => !this.gates.some(g => g.c === Math.floor(p[0]) && g.r === Math.floor(p[1])));
      if (pt) h.set(pt[0], 0, pt[1]);
    }
  }

  updateProcession(dt, busy) {
    const r = ringDist(this.t);
    this.bowing = r.bow; this.bowT = r.bowT ?? 99;
    this.procession.forEach((f, i) => {
      const p = ringPoint(r.d - i * 1.15);
      f.position.set(p.x, 0, p.z);
      if (p.dir) f.userData.body.scale.x = p.dir;
      f.userData.body.position.y = r.bow ? 0 : Math.abs(Math.sin(this.t * 6 + i)) * 0.05;
      f.userData.body.rotation.z = r.bow && i > 0 ? 0.25 : 0;
    });
    // il giro della Processione: seguirla per un giro intero
    if (!this.talked.has('giro_processione') && !busy && this.flags.has('piazza')) {
      const cart = this.procession[0].position, h = this.hero.position;
      const near = Math.hypot(cart.x - h.x, cart.z - h.z) < 2.6;
      const step = r.bow ? 0 : RING_V * dt;
      if (near) {
        this.ringProgress += step;
        if (!this.flags.has('ring_tip')) { this.flags.add('ring_tip'); this.toast('La Processione', 'Seguila per un giro intero. A ogni giro si ferma un attimo davanti a Sibilla.'); }
      }
      if (this.ringProgress >= RING_LEN) {
        this.trace('giro_processione', [N('Un giro intero. Il corteo torna esattamente dove era partito.'), N('(i tamburini, senza smettere) Un altro giro? Sempre.')]);
      }
    }
  }

  nearest() {
    const h = this.hero.position;
    let best = null, bd = Infinity;
    for (const t of this.targets) {
      if (!t.on()) continue;
      if (t.fig === undefined && t.x === undefined) continue;
      if (t.fig === null) continue;
      const p = this.where(t);
      // chi ha la precedenza (il carro durante l'inchino, la Signora, il Congegno) vince sulle tracce vicine
      const d = Math.hypot(p.x - h.x, p.z - h.z);
      const score = d - (t.priority ? 2 : 0);
      if (d < t.reach && score < bd) { bd = score; best = t; }
    }
    return best;
  }

  updatePrompt() {
    const t = this.busy() ? null : this.nearest();
    this.target = t;
    if (!t) {
      this.prompt.setVisible(false); this.actBtn.setVisible(false);
      if (!this.busy() && !this.talked.has('giro_processione') && this.ringProgress > 0.5 && this.zoneId === 'piazza') {
        const c = this.procession[0].position, s = this.screen(c.x, 2.2, c.z);
        this.prompt.setVisible(true).setText(`IL GIRO ${Math.floor(this.ringProgress / RING_LEN * 100)}%`).setPosition(s.x, s.y);
      }
      return;
    }
    const p = this.where(t);
    const s = this.screen(p.x, t.id === 'signora' ? 4.6 : t.id === 'sibilla' ? 0.6 : 1.9, t.id === 'signora' ? 16.5 : p.z);
    const label = t.label();
    this.prompt.setVisible(true).setText(label.toUpperCase()).setPosition(s.x, s.y);
    this.actLabel.setText(label.toUpperCase());
    this.actBtn.setVisible(true);
  }

  interact() {
    if (this.busy() || this.frozen > 0) return;
    const t = this.nearest();
    if (!t) return;
    unlockAudio();
    t.act();
  }
}
