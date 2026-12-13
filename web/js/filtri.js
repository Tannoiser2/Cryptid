// Filtri della mappa del telefono: per ogni cercatore gli indizi ancora possibili (dai suoi dischi e cubi),
// gli esagoni che restano possibili e quelli da attenuare. Tutto calcolato sul telefono con le stesse
// regole del gioco (scripts/dati.gd e scripts/deduzione.gd).

const T = { F: 'foresta', D: 'deserto', W: 'acqua', S: 'palude', M: 'montagna' };
const COPPIE = [['F', 'D'], ['F', 'W'], ['F', 'S'], ['F', 'M'], ['D', 'W'], ['D', 'S'], ['D', 'M'], ['W', 'S'], ['W', 'M'], ['S', 'M']];

// i 48 indizi nello stesso ordine del gioco
export const INDIZI = (() => {
  const base = [];
  for (const c of COPPIE) base.push({ tipo: 'terreno', d: 0, v: c, testo: `su ${T[c[0]]} o ${T[c[1]]}` });
  for (const t of ['F', 'D', 'S', 'M', 'W']) base.push({ tipo: 'terreno', d: 1, v: [t], testo: `entro una casella da ${T[t]}` });
  base.push({ tipo: 'animale', d: 1, v: ['B', 'C'], testo: 'entro una casella da un territorio animale' });
  base.push({ tipo: 'tipo_str', d: 2, v: ['O'], testo: 'entro due caselle da una pietra eretta' });
  base.push({ tipo: 'tipo_str', d: 2, v: ['T'], testo: 'entro due caselle da una capanna abbandonata' });
  base.push({ tipo: 'animale', d: 2, v: ['B'], testo: "entro due caselle dal territorio dell'orso" });
  base.push({ tipo: 'animale', d: 2, v: ['C'], testo: 'entro due caselle dal territorio del puma' });
  for (const [c, n] of [['W', 'bianca'], ['B', 'blu'], ['G', 'verde'], ['D', 'nera']]) base.push({ tipo: 'colore_str', d: 3, v: [c], testo: `entro tre caselle da una struttura ${n}` });
  const r = [];
  for (const inv of [false, true]) for (const b of base) {
    const t = (inv ? 'NON ' : '') + b.testo;
    r.push({ ...b, inv, id: r.length, corto: t.charAt(0).toUpperCase() + t.slice(1) });
  }
  return r;
})();

export const FAMIGLIE = [
  { k: 'f0', nome: 'Su X o Y', d: 0 },
  { k: 'f1', nome: 'Entro 1', d: 1 },
  { k: 'f2', nome: 'Entro 2', d: 2 },
  { k: 'f3', nome: 'Entro 3', d: 3 },
  { k: 'neg', nome: 'Con il NON', neg: true },
];

export function famigliaOk(id, famiglie) {
  const x = INDIZI[id];
  if (!famiglie['f' + x.d]) return false;
  if (x.inv && !famiglie.neg) return false;
  return true;
}

function cubo(c) {
  const x = Math.floor(c / 9), y = c % 9;
  const q = x, r = y - (x - (x & 1)) / 2;
  return [q, r, -q - r];
}
function distanza(a, b) {
  const u = cubo(a), v = cubo(b);
  return (Math.abs(u[0] - v[0]) + Math.abs(u[1] - v[1]) + Math.abs(u[2] - v[2])) / 2;
}

let chiave = '';
let tab = [];
// per ogni indizio: Uint8Array di 108 (1 = vero in quella casella)
export function tabella(celle) {
  if (celle === chiave) return tab;
  chiave = celle;
  const cs = [];
  for (let c = 0; c < 108; c++) { const s = celle.substr(c * 4, 4); cs.push({ t: s[0], a: s[1], st: s[2], sc: s[3] }); }
  const campo = { terreno: 't', animale: 'a', tipo_str: 'st', colore_str: 'sc' };
  tab = [];
  for (let i = 0; i < 24; i++) {
    const x = INDIZI[i];
    const bers = [];
    for (let c = 0; c < 108; c++) if (x.v.includes(cs[c][campo[x.tipo]])) bers.push(c);
    const m = new Uint8Array(108);
    for (let c = 0; c < 108; c++) if (bers.some((b) => distanza(c, b) <= x.d)) m[c] = 1;
    tab[i] = m;
  }
  for (let i = 0; i < 24; i++) tab[i + 24] = tab[i].map((v) => 1 - v);
  return tab;
}

export function pool(avanzato) { return [...Array(avanzato ? 48 : 23).keys()]; }

// indizi compatibili con i pezzi del colore k
export function candidati(S, celle, k) {
  const tb = tabella(celle);
  const miei = S.pezzi.filter((p) => p.k === k);
  return pool(S.avanzato).filter((id) => miei.every((p) => (tb[id][p.c] === 1) !== p.cubo));
}

// perché l'indizio id è escluso per il colore k
export function motivo(S, celle, k, id) {
  const tb = tabella(celle);
  for (const p of S.pezzi) {
    if (p.k !== k) continue;
    const v = tb[id][p.c] === 1;
    if (p.cubo && v) return { c: p.c, cubo: true };
    if (!p.cubo && !v) return { c: p.c, cubo: false };
  }
  return null;
}

// Analisi dei filtri.
//   attivi:   {colore: true} i cercatori di cui si applica il filtro
//   ipotesi:  {colore: id} se si vuole supporre un indizio preciso
//   famiglie: tipi di indizio ammessi per gli altri
//   miei:     {colore: id} i propri indizi
// restituisce: possibili (Uint8Array 108), perColore {k: [id usati]}, esclusa da {c: [colori]}
export function analisi(S, celle, attivi, ipotesi, famiglie, miei) {
  const tb = tabella(celle);
  const nk = S.ctrl.length;
  const usati = {};
  for (let k = 0; k < nk; k++) {
    if (miei[k] !== undefined) { usati[k] = [miei[k]]; continue; }
    if (ipotesi[k] !== undefined && ipotesi[k] !== null) { usati[k] = [ipotesi[k]]; continue; }
    usati[k] = candidati(S, celle, k).filter((id) => famigliaOk(id, famiglie));
  }
  const cubi = new Uint8Array(108);
  for (const p of S.pezzi) if (p.cubo) cubi[p.c] = 1;
  const possibili = new Uint8Array(108);
  const da = {};
  for (let c = 0; c < 108; c++) {
    const motivi = [];
    if (cubi[c]) motivi.push('cubo');
    for (let k = 0; k < nk; k++) {
      if (!attivi[k]) continue;
      if (!usati[k].some((id) => tb[id][c] === 1)) motivi.push(k);
    }
    da[c] = motivi;
    possibili[c] = motivi.length ? 0 : 1;
  }
  return { possibili, usati, da };
}
