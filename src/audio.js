// Audio sintetizzato con Web Audio: niente file da scaricare.
// La musica è "Jingle Bells" (pubblico dominio) in stile chiptune.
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
    musicGain.gain.value = 0.16;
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
  throw: () => tone(880, 0.06, { type: 'triangle', vol: 0.12, slide: 400 }),
  hit: () => tone(520, 0.08, { vol: 0.15, slide: -200 }),
  happy: () => { tone(660, 0.08, { vol: 0.2 }); tone(990, 0.12, { vol: 0.2, delay: 0.07 }); },
  hurt: () => { noise(0.25, 0.35); tone(200, 0.3, { type: 'sawtooth', vol: 0.25, slide: -120 }); },
  pickup: () => [523, 659, 784, 1046].forEach((f, i) => tone(f, 0.09, { vol: 0.18, delay: i * 0.05 })),
  alarm: () => [0, 0.18, 0.36].forEach(d => tone(740, 0.12, { vol: 0.2, delay: d })),
  blip: () => tone(1200, 0.03, { type: 'square', vol: 0.05 }),
  bossDown: () => [392, 523, 659, 784, 1046].forEach((f, i) => tone(f, 0.25, { vol: 0.22, delay: i * 0.11, type: 'triangle' })),
  lose: () => [392, 330, 262, 196].forEach((f, i) => tone(f, 0.3, { vol: 0.22, delay: i * 0.2, type: 'triangle' })),
};

// Jingle Bells (ritornello). [nota MIDI, durata in ottavi]
const E = 64, G = 67, C = 60, D = 62, F = 65;
const MELODY = [
  [E,1],[E,1],[E,2],[E,1],[E,1],[E,2],[E,1],[G,1],[C,1.5],[D,0.5],[E,4],
  [F,1],[F,1],[F,1.5],[F,0.5],[F,1],[E,1],[E,1],[E,0.5],[E,0.5],[E,1],[D,1],[D,1],[E,1],[D,2],[G,2],
  [E,1],[E,1],[E,2],[E,1],[E,1],[E,2],[E,1],[G,1],[C,1.5],[D,0.5],[E,4],
  [F,1],[F,1],[F,1.5],[F,0.5],[F,1],[E,1],[E,1],[E,0.5],[E,0.5],[G,1],[G,1],[F,1],[D,1],[C,4],
];
const BASS = [C, G, C, G, F, C, D, G, C, G, C, G, F, C, G, C];
const midi = n => 440 * Math.pow(2, (n - 69) / 12);

export function playMusic(tempo = 1) {
  stopMusic();
  if (!ctx) return;
  const eighth = 0.19 / tempo;
  let i = 0;
  let next = ctx.currentTime + 0.05;
  let bar = 0;
  let barTime = next;
  const schedule = () => {
    while (next < ctx.currentTime + 0.3) {
      const [n, len] = MELODY[i];
      const delay = next - ctx.currentTime;
      tone(midi(n + 12), eighth * len * 0.9, { vol: 0.5, delay, dest: musicGain });
      next += eighth * len;
      i = (i + 1) % MELODY.length;
    }
    while (barTime < ctx.currentTime + 0.3) {
      const delay = barTime - ctx.currentTime;
      const b = BASS[bar % BASS.length];
      tone(midi(b - 12), eighth * 1.6, { type: 'triangle', vol: 0.9, delay, dest: musicGain });
      tone(midi(b - 12), eighth * 1.6, { type: 'triangle', vol: 0.7, delay: delay + eighth * 2, dest: musicGain });
      // campanellini
      tone(2093, 0.05, { type: 'sine', vol: 0.25, delay: delay + eighth, dest: musicGain });
      tone(2093, 0.05, { type: 'sine', vol: 0.25, delay: delay + eighth * 3, dest: musicGain });
      barTime += eighth * 4;
      bar++;
    }
  };
  schedule();
  musicTimer = setInterval(schedule, 100);
}

export function stopMusic() {
  if (musicTimer) clearInterval(musicTimer);
  musicTimer = null;
}
