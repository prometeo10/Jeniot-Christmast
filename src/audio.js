// Audio sintetizzato con Web Audio: niente file da scaricare.
// Musica originale in stile carillon.
import { Save } from './save.js';

let ctx = null;
let master = null;
let musicGain = null;
let musicTimer = null;
let muted = Save.get().muted;

export function unlockAudio() {
  if (!ctx) {
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return;
    ctx = new AC();
    master = ctx.createGain();
    master.gain.value = muted ? 0 : 0.5;
    master.connect(ctx.destination);
    musicGain = ctx.createGain();
    musicGain.gain.value = 0.22;
    musicGain.connect(master);
  }
  if (ctx.state === 'suspended') ctx.resume();
}

export function isMuted() { return muted; }
export function toggleMute() {
  muted = !muted;
  Save.setMuted(muted);
  if (master) master.gain.setTargetAtTime(muted ? 0 : 0.5, ctx.currentTime, 0.02);
  return muted;
}

function tone(freq, dur, { type = 'square', vol = 0.3, slide = 0, delay = 0, dest } = {}) {
  if (!ctx) return;
  const t = ctx.currentTime + delay;
  const o = ctx.createOscillator();
  const g = ctx.createGain();
  o.type = type;
  o.frequency.setValueAtTime(freq, t);
  if (slide) o.frequency.exponentialRampToValueAtTime(Math.max(30, freq + slide), t + dur);
  g.gain.setValueAtTime(vol, t);
  g.gain.exponentialRampToValueAtTime(0.001, t + dur);
  o.connect(g).connect(dest || master);
  o.start(t);
  o.stop(t + dur + 0.02);
}

function noise(dur, vol = 0.3, delay = 0) {
  if (!ctx) return;
  const t = ctx.currentTime + delay;
  const buf = ctx.createBuffer(1, Math.floor(ctx.sampleRate * dur), ctx.sampleRate);
  const data = buf.getChannelData(0);
  for (let i = 0; i < data.length; i++) data[i] = (Math.random() * 2 - 1) * (1 - i / data.length);
  const src = ctx.createBufferSource();
  const g = ctx.createGain();
  g.gain.value = vol;
  src.buffer = buf;
  src.connect(g).connect(master);
  src.start(t);
}

export const sfx = {
  throw: () => tone(1760, 0.05, { type: 'sine', vol: 0.05, slide: 600 }),
  hit: () => tone(520, 0.08, { vol: 0.15, slide: -200 }),
  happy: () => { tone(660, 0.08, { vol: 0.2 }); tone(990, 0.12, { vol: 0.2, delay: 0.07 }); },
  hurt: () => { noise(0.25, 0.35); tone(200, 0.3, { type: 'sawtooth', vol: 0.25, slide: -120 }); },
  pickup: () => [523, 659, 784, 1046].forEach((f, i) => tone(f, 0.09, { vol: 0.18, delay: i * 0.05 })),
  alarm: () => [0, 0.18, 0.36].forEach(d => tone(740, 0.12, { vol: 0.2, delay: d })),
  blip: () => tone(1500, 0.02, { type: 'sine', vol: 0.03 }),
  bossDown: () => [392, 523, 659, 784, 1046].forEach((f, i) => tone(f, 0.25, { vol: 0.22, delay: i * 0.11, type: 'triangle' })),
  lose: () => [392, 330, 262, 196].forEach((f, i) => tone(f, 0.3, { vol: 0.22, delay: i * 0.2, type: 'triangle' })),
};

// Musica originale: carillon in arpeggio su un giro malinconico (Lam - Fa - Do - Sol),
// con un tappeto morbido e una campana sui primi tempi. Diventa più calda a Pero.
const PROG = [
  [57, 60, 64, 69], // La minore
  [53, 57, 60, 65], // Fa
  [48, 52, 55, 60], // Do
  [55, 59, 62, 67], // Sol
];
const ARP = [0, 1, 2, 3, 2, 1, 2, 1];
const TOP = [76, 0, 74, 72, 0, 72, 71, 0, 69, 0, 0, 72, 74, 0, 67, 0]; // una nota ogni 4 ottavi, 0 = pausa
const midi = n => 440 * Math.pow(2, (n - 69) / 12);

export function playMusic(tempo = 1) {
  stopMusic();
  if (!ctx) return;
  const eighth = 0.3 / tempo;
  let step = 0;
  let next = ctx.currentTime + 0.08;
  const schedule = () => {
    while (next < ctx.currentTime + 0.4) {
      const delay = next - ctx.currentTime;
      const bar = Math.floor(step / 8) % PROG.length;
      const chord = PROG[bar];
      const inBar = step % 8;
      // carillon
      tone(midi(chord[ARP[inBar]] + 12), eighth * 2.2, { type: 'sine', vol: 0.35, delay, dest: musicGain });
      tone(midi(chord[ARP[inBar]] + 24), eighth * 0.8, { type: 'sine', vol: 0.06, delay, dest: musicGain });
      if (inBar === 0) {
        // tappeto e basso
        chord.slice(0, 3).forEach(n => tone(midi(n), eighth * 8, { type: 'triangle', vol: 0.09, delay, dest: musicGain }));
        tone(midi(chord[0] - 12), eighth * 6, { type: 'triangle', vol: 0.4, delay, dest: musicGain });
      }
      if (inBar % 4 === 0) {
        const top = TOP[Math.floor(step / 4) % TOP.length];
        if (top) tone(midi(top), eighth * 3.5, { type: 'triangle', vol: 0.22, delay, dest: musicGain });
      }
      next += eighth;
      step++;
    }
  };
  schedule();
  musicTimer = setInterval(schedule, 120);
}

export function stopMusic() {
  if (musicTimer) clearInterval(musicTimer);
  musicTimer = null;
}
