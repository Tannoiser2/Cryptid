// Piccoli suoni sintetici (niente file audio): cubi e dischi sul legno, domande, ricerche, deduzioni.
let ctx = null;
export function sbloccaAudio() {
  try {
    if (!ctx) ctx = new (window.AudioContext || window.webkitAudioContext)();
    if (ctx.state === 'suspended') ctx.resume();
  } catch (e) { /* ok */ }
}
function nota(freq, da, durata, tipo = 'sine', vol = 0.12) {
  if (!ctx) return;
  const o = ctx.createOscillator();
  const g = ctx.createGain();
  o.type = tipo;
  o.frequency.value = freq;
  const t = ctx.currentTime + da;
  g.gain.setValueAtTime(0, t);
  g.gain.linearRampToValueAtTime(vol, t + 0.015);
  g.gain.exponentialRampToValueAtTime(0.001, t + durata);
  o.connect(g); g.connect(ctx.destination);
  o.start(t); o.stop(t + durata + 0.05);
}
function legno(da, vol = 0.22, filtro = 1600) {
  if (!ctx) return;
  const n = Math.floor(ctx.sampleRate * 0.08);
  const buf = ctx.createBuffer(1, n, ctx.sampleRate);
  const d = buf.getChannelData(0);
  for (let i = 0; i < n; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / n, 6);
  const src = ctx.createBufferSource();
  src.buffer = buf;
  const f = ctx.createBiquadFilter();
  f.type = 'bandpass';
  f.frequency.value = filtro;
  const g = ctx.createGain();
  g.gain.value = vol;
  src.connect(f); f.connect(g); g.connect(ctx.destination);
  src.start(ctx.currentTime + da);
}
const SUONI = {
  tocca: () => nota(880, 0, 0.05, 'triangle', 0.05),
  cubo: () => { legno(0, 0.35, 900); nota(140, 0, 0.1, 'sine', 0.06); },
  disco: () => { legno(0, 0.25, 2200); nota(520, 0, 0.12, 'sine', 0.05); },
  domanda: () => { nota(440, 0, 0.12, 'triangle', 0.06); nota(587, 0.1, 0.18, 'triangle', 0.06); },
  ricerca: () => { [330, 392, 494].forEach((f, i) => nota(f, i * 0.09, 0.22, 'triangle', 0.07)); },
  dedotto: () => { nota(659, 0, 0.15, 'sine', 0.08); nota(988, 0.12, 0.3, 'sine', 0.08); },
  turno: () => { nota(660, 0, 0.12, 'sine', 0.09); nota(990, 0.12, 0.22, 'sine', 0.09); },
  vittoria: () => { [523, 659, 784, 1046].forEach((f, i) => nota(f, i * 0.14, 0.5, 'triangle', 0.1)); },
};
export function suona(n) { try { sbloccaAudio(); SUONI[n]?.(); } catch (e) { /* ok */ } }
