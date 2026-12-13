// Il telefono del cercatore (modalità TV e telefoni): si entra con il QR code del proprio posto,
// si vede il proprio indizio segreto, si scelgono domande, ricerche e cubi su una piccola mappa
// e si confermano le risposte («può essere qui» / «non può essere qui»).
// La TV (il gioco Godot) tiene la partita: il telefono riceve lo stato pubblico più la parte privata
// (velata con la propria chiave) e manda la mossa scelta.
import { creaRete, RADICE, svela } from './rete.js';
import { suona, sbloccaAudio } from './suoni.js';
import { INDIZI, FAMIGLIE, analisi, candidati, motivo, tabella } from './filtri.js';

const q = new URLSearchParams(location.search);
const app = document.getElementById('app');
const NOMI = ['Rosso', 'Turchese', 'Viola', 'Marrone', 'Rosa'];
const COL = ['#d93b30', '#21b3a0', '#9a32e6', '#8a5a2e', '#f07cc8'];
const TERR = { F: '#3f8f3a', D: '#e9b824', W: '#2f7fd1', S: '#5b3e72', M: '#a9adb2' };
const NOME_T = { F: 'Foresta', D: 'Deserto', W: 'Acqua', S: 'Palude', M: 'Montagna' };
const STR_COL = { W: '#f4f1ea', B: '#2f63e0', G: '#2fbf4a', D: '#1d1d1f' };
const NOME_STR = { O: 'pietra eretta', T: 'capanna abbandonata' };
const NOME_SC = { W: 'bianca', B: 'blu', G: 'verde', D: 'nera' };
const R = 100, S3 = Math.sqrt(3);

let rete = null;
let codice = (q.get('s') || '').toUpperCase().slice(0, 4);
let posto = q.has('p') ? Number(q.get('p')) : -1;
let nome = carica('cryptid_nome');
let errore = '';
let entrato = false;
let dati = null;
let priv = {};
let sala = null;
let sel = -1;
let scelta = null;     // {t:'cubo', c, cols}
let inviato = false;
let scheda = 'mappa';  // mappa | taccuino
let coperto = false;
let stacca = [];
let vista = '';
let pannelloFiltri = false;
let aperto = -1;      // cercatore aperto nel taccuino
// filtri della mappa: modo "auto" (tutti i cercatori, sempre aggiornati) o "richiesta" (solo quelli scelti)
let filtri = (() => {
  try { const f = JSON.parse(localStorage.getItem('cryptid_filtri') || 'null'); if (f && f.famiglie) return f; } catch (e) { /* ok */ }
  return { modo: 'auto', attivi: {}, ipotesi: {}, famiglie: { f0: true, f1: true, f2: true, f3: true, neg: true }, sb: 0.62 };
})();
function salvaFiltri() { try { localStorage.setItem('cryptid_filtri', JSON.stringify(filtri)); } catch (e) { /* ok */ } }

function carica(k) { try { return localStorage.getItem(k) || ''; } catch (e) { return ''; } }
function salva(k, v) { try { localStorage.setItem(k, v); } catch (e) { /* ok */ } }
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const nomeCella = (c) => 'ABCDEFGHIJKL'[Math.floor(c / 9)] + (c % 9 + 1);

// ---------------------------------------------------------------- ingresso
function disegnaIngresso() {
  const posti = sala?.posti || [];
  const scelte = posti.length ? posti.map((p, i) => ({ i, p })).filter((x) => x.p.tipo === 'telefono') : [0, 1, 2, 3, 4].map((i) => ({ i, p: null }));
  app.innerHTML = `
  <div class="ingresso">
    <div class="logo">CRYPTID</div>
    <div class="sotto">il tuo taccuino da campo</div>
    <div class="colori">
      ${scelte.map(({ i, p }) => `<button class="colore ${i === posto ? 'scelto' : ''}" data-g="${i}" ${p?.preso && i !== posto ? 'disabled' : ''}><div class="disco" style="background:${COL[i]}"></div>${NOMI[i]}</button>`).join('')}
    </div>
    <input id="nome" class="campo" maxlength="14" placeholder="Il tuo nome" value="${esc(nome)}" autocomplete="off">
    <input id="codice" class="campo" maxlength="4" placeholder="CODICE" value="${esc(codice)}" autocomplete="off" autocapitalize="characters" style="letter-spacing:8px">
    <button id="entra" class="bottone rosso grande">ENTRA</button>
    <div class="errore">${esc(errore)}</div>
    <div class="piccolo">La mappa grande è sulla TV. Qui vedi il tuo indizio segreto e fai le tue mosse.</div>
  </div>`;
  app.querySelectorAll('.colore').forEach((b) => b.addEventListener('click', () => { posto = Number(b.dataset.g); disegnaIngresso(); }));
  document.getElementById('nome').addEventListener('input', (e) => { nome = e.target.value; });
  document.getElementById('codice').addEventListener('input', (e) => { codice = e.target.value.toUpperCase(); });
  document.getElementById('entra').addEventListener('click', entra);
}

async function entra() {
  sbloccaAudio();
  nome = (nome || '').trim().slice(0, 14);
  codice = (codice || '').trim().toUpperCase();
  if (!nome) { errore = 'Scrivi il tuo nome.'; return disegnaIngresso(); }
  if (codice.length !== 4) { errore = 'Scrivi il codice di 4 lettere che vedi sulla TV.'; return disegnaIngresso(); }
  if (posto < 0) { errore = 'Scegli il tuo colore.'; return disegnaIngresso(); }
  errore = '';
  salva('cryptid_nome', nome);
  try {
    if (!rete) { rete = creaRete(); await rete.init(); }
    const host = await rete.get(`${RADICE}/${codice}/host`);
    if (!host) throw new Error('Stanza non trovata: controlla il codice.');
    const s = await rete.get(`${RADICE}/${codice}/seats/${posto}`);
    if (s && s.uid && s.uid !== rete.uid) throw new Error(`Il posto ${NOMI[posto]} è già preso da ${s.name}: scegline un altro.`);
    await rete.set(`${RADICE}/${codice}/seats/${posto}`, { uid: rete.uid, name: nome });
    rete.set(`${RADICE}/${codice}/members/${rete.uid}`, true).catch(() => {});
    entrato = true;
    for (const f of stacca) f();
    stacca = [rete.on(`${RADICE}/${codice}/game`, (v) => { if (v && v.d) ricevi(v.d); })];
    disegna();
  } catch (e) {
    errore = String(e?.message || e);
    disegnaIngresso();
  }
}

// prima di entrare: legge la sala per mostrare i posti liberi
async function leggiSala() {
  if (!codice || codice.length !== 4) return;
  try {
    if (!rete) { rete = creaRete(); await rete.init(); }
    const g = await rete.get(`${RADICE}/${codice}/game`);
    if (g && g.d) { const d = JSON.parse(g.d); if (d.fase === 'sala') { sala = d; if (!entrato) disegnaIngresso(); } }
  } catch (e) { /* ok */ }
}

function ricevi(testo) {
  let d;
  try { d = typeof testo === 'string' ? JSON.parse(testo) : testo; } catch (e) { return; }
  if (!d) return;
  if (d.fase === 'sala') { sala = d; dati = null; disegna(); return; }
  if (d.fase !== 'gioco') return;
  const chiave = String(d.v);
  if (chiave === vista) return;
  const primaTocca = toccaAMe();
  dati = d;
  vista = chiave;
  priv = {};
  const pv = d.priv?.[String(posto)];
  if (pv) { try { priv = JSON.parse(svela(pv, rete.uid + codice)); } catch (e) { priv = {}; } }
  inviato = false;
  scelta = null;
  if (toccaAMe() && !primaTocca) { suona('turno'); try { navigator.vibrate?.(150); } catch (e) { /* ok */ } }
  disegna();
}

// ---------------------------------------------------------------- stato
function S() { return dati?.S; }
function mioG() { return priv.g ?? -1; }
function attore() {
  const s = S();
  if (!s) return -1;
  if (s.fase === 'risposta') return s.pend.b;
  if (s.fase === 'fine') return -1;
  return s.turno;
}
function toccaAMe() { return !!dati && mioG() >= 0 && attore() === mioG(); }
function nomeG(g) { return S()?.gioc?.[g]?.nome || '?'; }
function coloriDi(g) { const s = S(); const r = []; s.ctrl.forEach((x, k) => { if (x === g) r.push(k); }); return r; }
function cuboIn(c) { return S().pezzi.some((p) => p.c === c && p.cubo); }
function pezzoDi(k, c) { return S().pezzi.find((p) => p.c === c && p.k === k); }
function bersagli(c) {
  const s = S();
  if (cuboIn(c)) return [];
  const r = [];
  for (let b = 0; b < s.n; b++) {
    if (b === mioG()) continue;
    if (coloriDi(b).some((k) => !pezzoDi(k, c))) r.push(b);
  }
  return r;
}
function cella(c) {
  const t = dati.celle.substr(c * 4, 4);
  return { t: t[0], a: t[1], st: t[2], sc: t[3] };
}
function descrivi(c) {
  const x = cella(c);
  let s = NOME_T[x.t];
  if (x.a !== 'N') s += ', territorio ' + (x.a === 'B' ? "dell'orso" : 'del puma');
  if (x.st !== 'N') s += ', ' + NOME_STR[x.st] + ' ' + NOME_SC[x.sc];
  return s;
}

// ---------------------------------------------------------------- filtri
function mieiIndizi() { const r = {}; (priv.k || []).forEach((k, i) => { r[k] = priv.ind[i]; }); return r; }
function attiviOra() {
  const nk = S().ctrl.length;
  const a = {};
  for (let k = 0; k < nk; k++) a[k] = filtri.modo === 'auto' ? true : !!filtri.attivi[k];
  return a;
}
let ultimaAnalisi = null;
function analizza() {
  const ip = {};
  for (const k in filtri.ipotesi) if (filtri.ipotesi[k] !== null && filtri.ipotesi[k] !== undefined) ip[k] = Number(filtri.ipotesi[k]);
  ultimaAnalisi = analisi(S(), dati.celle, attiviOra(), ip, filtri.famiglie, mieiIndizi());
  return ultimaAnalisi;
}
function nomeColore(k) { const s = S(); return nomeG(s.ctrl[k]) + (s.due ? ' (' + NOMI[k] + ')' : ''); }
function perche(c) {
  if (!ultimaAnalisi) return '';
  const m = ultimaAnalisi.da[c] || [];
  if (!m.length) return '<span class="ok">possibile con i filtri attivi</span>';
  const parti = m.map((x) => {
    if (x === 'cubo') return "c'è un cubo";
    const k = Number(x);
    if (mieiIndizi()[k] !== undefined) return 'il tuo indizio dice di no';
    if (filtri.ipotesi[k] !== undefined && filtri.ipotesi[k] !== null) return `per l'ipotesi su ${esc(nomeColore(k))} no`;
    return `nessun indizio possibile di ${esc(nomeColore(k))} lo permette`;
  });
  return '<span class="no">esclusa: ' + parti.join('; ') + '</span>';
}

function barraFiltri(A) {
  const s = S();
  const nk = s.ctrl.length;
  const att = attiviOra();
  const tot = A.possibili.reduce((a, b) => a + b, 0);
  let h = '<div class="filtri">';
  h += `<button class="chip ${filtri.modo === 'auto' ? 'acceso' : ''}" data-f="modo">${filtri.modo === 'auto' ? 'Automatico' : 'A richiesta'}</button>`;
  for (let k = 0; k < nk; k++) {
    const mio = mieiIndizi()[k] !== undefined;
    const n = A.usati[k].length;
    const etichetta = mio ? 'Tu' + (s.due ? ' ' + NOMI[k] : '') : esc(nomeG(s.ctrl[k])) + (s.due ? ' ' + NOMI[k].slice(0, 3) : '');
    const ip = filtri.ipotesi[k] !== undefined && filtri.ipotesi[k] !== null;
    h += `<button class="chip ${att[k] ? 'acceso' : ''}" data-f="g" data-k="${k}"><span class="pallino" style="background:${COL[k]}"></span>${etichetta}${mio ? '' : `<small>${ip ? 'ipotesi' : n}</small>`}</button>`;
  }
  h += `<button class="chip" data-f="pannello">Filtri</button>`;
  h += `<span class="conta">${tot} possibili</span></div>`;
  return h;
}

function htmlPannelloFiltri(A) {
  const s = S();
  const nk = s.ctrl.length;
  const att = attiviOra();
  let h = `<div class="velo"><div class="finestra"><div class="tit">Filtri della mappa</div>`;
  h += `<div class="sezione">Modo</div><div class="riga">
    <button class="chip grande ${filtri.modo === 'auto' ? 'acceso' : ''}" data-f="auto">Automatico</button>
    <button class="chip grande ${filtri.modo === 'richiesta' ? 'acceso' : ''}" data-f="richiesta">A richiesta</button></div>
    <div class="nota">${filtri.modo === 'auto' ? 'Tutti i cercatori filtrano la mappa e i filtri si aggiornano a ogni pezzo messo.' : 'Filtrano solo i cercatori che accendi tu.'}</div>`;
  h += `<div class="sezione">Cercatori e ipotesi</div>`;
  for (let k = 0; k < nk; k++) {
    const mio = mieiIndizi()[k] !== undefined;
    const cand = mio ? [] : candidati(s, dati.celle, k);
    const ip = filtri.ipotesi[k];
    h += `<div class="rigag"><button class="chip ${att[k] ? 'acceso' : ''}" data-f="g" data-k="${k}"><span class="pallino" style="background:${COL[k]}"></span>${mio ? 'Tu' + (s.due ? ' ' + NOMI[k] : '') : esc(nomeColore(k))}</button>`;
    if (mio) h += `<span class="nota">${esc(INDIZI[mieiIndizi()[k]].corto)}</span>`;
    else {
      h += `<select data-f="ip" data-k="${k}"><option value="">Tutti i possibili (${A.usati[k].length}${ip !== undefined && ip !== null ? '' : ''})</option>`;
      for (const id of cand) h += `<option value="${id}" ${String(ip) === String(id) ? 'selected' : ''}>${esc(INDIZI[id].corto)}</option>`;
      h += `</select>`;
    }
    h += `</div>`;
  }
  h += `<div class="sezione">Tipi di indizio degli altri</div><div class="riga">`;
  for (const f of FAMIGLIE) {
    if (f.neg && !s.avanzato) continue;
    h += `<button class="chip ${filtri.famiglie[f.k] ? 'acceso' : ''}" data-f="fam" data-k="${f.k}">${f.nome}</button>`;
  }
  h += `</div><div class="nota">Spegni un tipo se pensi che nessuno lo abbia (per esempio dopo un aiuto).</div>`;
  h += `<div class="sezione">Esagoni esclusi</div><div class="riga">`;
  for (const [v, n] of [[0.35, 'Poco attenuati'], [0.62, 'Attenuati'], [0.85, 'Quasi nascosti']]) h += `<button class="chip ${Math.abs(filtri.sb - v) < 0.01 ? 'acceso' : ''}" data-f="sb" data-v="${v}">${n}</button>`;
  h += `</div><div class="riga fondo"><button class="bottone" data-f="azzera">Azzera</button><button class="bottone verde" data-f="chiudi">Chiudi</button></div></div></div>`;
  return h;
}

function filtro(f, el) {
  const nk = S().ctrl.length;
  if (f === 'modo') filtri.modo = filtri.modo === 'auto' ? 'richiesta' : 'auto';
  if (f === 'auto') filtri.modo = 'auto';
  if (f === 'richiesta') filtri.modo = 'richiesta';
  if (f === 'g') {
    const k = Number(el.dataset.k);
    if (filtri.modo === 'auto') {
      // dal modo automatico si passa a quello a richiesta, con tutti accesi meno questo
      filtri.modo = 'richiesta';
      for (let i = 0; i < nk; i++) filtri.attivi[i] = i !== k;
    } else filtri.attivi[k] = !filtri.attivi[k];
  }
  if (f === 'fam') filtri.famiglie[el.dataset.k] = !filtri.famiglie[el.dataset.k];
  if (f === 'sb') filtri.sb = Number(el.dataset.v);
  if (f === 'pannello') pannelloFiltri = true;
  if (f === 'chiudi') pannelloFiltri = false;
  if (f === 'azzera') filtri = { modo: 'auto', attivi: {}, ipotesi: {}, famiglie: { f0: true, f1: true, f2: true, f3: true, neg: true }, sb: 0.62 };
  if (f === 'ip') {
    const k = Number(el.dataset.k);
    filtri.ipotesi[k] = el.value === '' ? null : Number(el.value);
    if (el.value !== '' && filtri.modo === 'richiesta') filtri.attivi[k] = true;
  }
  salvaFiltri();
  suona('tocca');
  disegna();
}

function manda(m) {
  if (inviato) return;
  inviato = true;
  m.g = mioG();
  rete.push(`${RADICE}/${codice}/acts`, { s: posto, k: 'm', v: JSON.stringify(m) }).catch(() => { inviato = false; });
  suona('tocca');
  sel = -1;
  scelta = null;
  disegna();
}

// ---------------------------------------------------------------- mappa
function centro(c) {
  const x = Math.floor(c / 9), y = c % 9;
  return [R + 1.5 * R * x, S3 * R * (y + 0.5 + 0.5 * (x & 1))];
}
function esagono(cx, cy, r) {
  const p = [];
  for (let i = 0; i < 6; i++) { const a = Math.PI / 3 * i; p.push((cx + r * Math.cos(a)).toFixed(1) + ',' + (cy + r * Math.sin(a)).toFixed(1)); }
  return p.join(' ');
}
function evidenziate() {
  const ev = {};
  if (!toccaAMe() || inviato) return ev;
  const f = S().fase;
  if ((f === 'condivisione' || f === 'cubo') && priv.cubo) for (const [c] of priv.cubo) ev[c] = '#ffcf4a';
  if (f === 'disco' && priv.disco) for (const [c] of priv.disco) ev[c] = '#7fd0ff';
  return ev;
}
function svgMappa() {
  const s = S();
  const ev = evidenziate();
  const A = ultimaAnalisi;
  let h = `<svg viewBox="0 0 ${18.5 * R} ${9.5 * S3 * R}" preserveAspectRatio="xMidYMid meet">`;
  for (let c = 0; c < 108; c++) {
    const [x, y] = centro(c);
    const ce = cella(c);
    h += `<polygon data-c="${c}" points="${esagono(x, y, R * 0.97)}" fill="${TERR[ce.t]}" stroke="#f3eedd" stroke-width="5"/>`;
    if (ce.a === 'C') h += `<polygon points="${esagono(x, y, R * 0.78)}" fill="none" stroke="#e0402f" stroke-width="7" pointer-events="none"/>`;
    if (ce.a === 'B') h += `<polygon points="${esagono(x, y, R * 0.78)}" fill="none" stroke="#111" stroke-width="7" stroke-dasharray="22 14" pointer-events="none"/>`;
    if (A && !A.possibili[c]) h += `<polygon points="${esagono(x, y, R * 0.97)}" fill="#0b0d08" fill-opacity="${filtri.sb}" pointer-events="none"/>`;
    if (ev[c]) h += `<polygon points="${esagono(x, y, R * 0.9)}" fill="${ev[c]}" fill-opacity=".35" stroke="${ev[c]}" stroke-width="10" pointer-events="none"/>`;
    if (ce.st !== 'N') {
      const col = STR_COL[ce.sc], bordo = ce.sc === 'D' ? '#fff' : '#111';
      if (ce.st === 'O') {
        const pts = [];
        for (let i = 0; i < 8; i++) { const a = Math.PI / 8 + Math.PI / 4 * i; pts.push((x + 34 * Math.cos(a)).toFixed(1) + ',' + (y + 34 * Math.sin(a)).toFixed(1)); }
        h += `<polygon points="${pts.join(' ')}" fill="${col}" stroke="${bordo}" stroke-width="6" pointer-events="none"/>`;
      } else {
        h += `<polygon points="${x},${y - 34} ${x + 36},${y + 28} ${x - 36},${y + 28}" fill="${col}" stroke="${bordo}" stroke-width="6" pointer-events="none"/>`;
      }
    }
  }
  const nk = s.ctrl.length;
  for (const p of s.pezzi) {
    const [x, y] = centro(p.c);
    const a = -Math.PI / 2 + 2 * Math.PI * p.k / nk;
    const px = x + Math.cos(a) * R * 0.55, py = y + Math.sin(a) * R * 0.55;
    if (p.cubo) h += `<rect x="${px - 22}" y="${py - 22}" width="44" height="44" fill="${COL[p.k]}" stroke="#111" stroke-width="6" pointer-events="none"/>`;
    else h += `<circle cx="${px}" cy="${py}" r="24" fill="${COL[p.k]}" stroke="#111" stroke-width="6" pointer-events="none"/>`;
  }
  if (s.pend && s.pend.c !== undefined && s.pend.c >= 0) {
    const [x, y] = centro(s.pend.c);
    h += `<circle cx="${x}" cy="${y - 8}" r="22" fill="#f1e7cf" stroke="#111" stroke-width="6" pointer-events="none"/>`;
  }
  if (sel >= 0) {
    const [x, y] = centro(sel);
    h += `<polygon points="${esagono(x, y, R * 0.92)}" fill="none" stroke="#ffdc55" stroke-width="14" pointer-events="none"/>`;
  }
  return h + '</svg>';
}

// ---------------------------------------------------------------- disegno
function disegna() {
  if (!entrato) return disegnaIngresso();
  if (!dati) {
    app.innerHTML = `<div class="attesa"><div class="logo piccolo-logo">CRYPTID</div><div>Sei nella stanza <b>${esc(codice)}</b> come <b style="color:${COL[posto]}">${esc(nome)}</b>.</div><div class="piccolo">Aspetta che la partita cominci sulla TV.</div></div>`;
    return;
  }
  const s = S();
  const io = mioG();
  const miei = priv.k || [];
  const colore = COL[miei[0] ?? posto];
  let stato = '';
  const a = attore();
  if (s.fase === 'fine') stato = s.vinc >= 0 ? `${esc(nomeG(s.vinc))} ha trovato la creatura!` : 'Partita finita';
  else if (a === io) stato = '<b>Tocca a te</b>';
  else stato = 'Turno di ' + esc(nomeG(s.turno));
  const testiIndizi = (priv.testi || []).map((t, i) => (miei.length > 1 ? `<b style="color:${COL[miei[i]]}">${NOMI[miei[i]]}:</b> ` : '') + esc(t)).join('<br>');
  let h = `<header><div class="disco" style="background:${colore}"></div><div class="chi">${esc(nomeG(io))}</div><div class="stato">${stato}</div></header>`;
  h += `<div class="indizio" id="indizio">${coperto ? '<span class="piccolo">Indizio coperto: tocca per vederlo</span>' : '<div class="etichetta">Il tuo indizio segreto</div>' + (testiIndizi || '...')}</div>`;
  h += `<div class="schede"><button class="${scheda === 'mappa' ? 'attiva' : ''}" data-s="mappa">Mappa</button><button class="${scheda === 'taccuino' ? 'attiva' : ''}" data-s="taccuino">Taccuino</button><button class="${scheda === 'diario' ? 'attiva' : ''}" data-s="diario">Diario</button></div>`;
  const A = analizza();
  if (scheda === 'mappa') {
    h += barraFiltri(A);
    h += `<div class="tabellone" id="mappa">${svgMappa()}</div>`;
    h += `<div class="azioni">${pannelloAzioni()}</div>`;
  } else if (scheda === 'diario') {
    h += `<div class="taccuino">${diario()}</div>`;
  } else {
    h += `<div class="taccuino">${taccuino()}</div>`;
  }
  if (pannelloFiltri) h += htmlPannelloFiltri(A);
  app.innerHTML = h;
  app.querySelectorAll('[data-f]').forEach((b) => {
    if (b.tagName === 'SELECT') b.addEventListener('change', () => filtro('ip', b));
    else b.addEventListener('click', () => filtro(b.dataset.f, b));
  });
  app.querySelectorAll('[data-vt]').forEach((b) => b.addEventListener('click', () => { vistaTac = b.dataset.vt; disegna(); }));
  app.querySelectorAll('[data-apri]').forEach((b) => b.addEventListener('click', () => { aperto = Number(b.dataset.apri); disegna(); }));
  app.querySelectorAll('[data-ip]').forEach((b) => b.addEventListener('click', () => {
    const [k, id] = b.dataset.ip.split(',').map(Number);
    filtri.ipotesi[k] = filtri.ipotesi[k] === id ? null : id;
    if (filtri.modo === 'richiesta') filtri.attivi[k] = true;
    salvaFiltri();
    scheda = 'mappa';
    disegna();
  }));
  document.getElementById('indizio').addEventListener('click', () => { coperto = !coperto; disegna(); });
  app.querySelectorAll('.schede button').forEach((b) => b.addEventListener('click', () => { scheda = b.dataset.s; disegna(); }));
  const m = document.getElementById('mappa');
  if (m) m.addEventListener('click', (e) => { const c = e.target?.dataset?.c; if (c !== undefined) tocca(Number(c)); });
  app.querySelectorAll('[data-az]').forEach((b) => b.addEventListener('click', () => azione(b.dataset.az, b.dataset.v)));
}

function pannelloAzioni() {
  const s = S();
  const io = mioG();
  if (s.fase === 'fine') return `<div class="info">Partita finita: gli indizi di tutti sono sulla TV.</div>`;
  if (!toccaAMe()) {
    let t = '';
    if (s.fase === 'risposta') t = `${esc(nomeG(s.pend.b))} risponde a ${esc(nomeG(s.pend.g))} su ${nomeCella(s.pend.c)}...`;
    else t = `Aspetta: è il turno di ${esc(nomeG(s.turno))}.`;
    return `<div class="info">${t}${sel >= 0 ? `<br><b>${nomeCella(sel)}</b>: ${esc(descrivi(sel))}<br>${perche(sel)}` : ''}</div>`;
  }
  if (inviato) return `<div class="info">Mossa inviata...</div>`;
  if (scelta) {
    return `<div class="info">In ${nomeCella(scelta.c)} puoi mettere il cubo di entrambi i colori: quale?</div>
      <div class="riga">${scelta.cols.map((k) => `<button class="bottone" style="background:${COL[k]}" data-az="cubo" data-v="${scelta.c},${k}">Cubo ${NOMI[k]}</button>`).join('')}</div>`;
  }
  if (s.fase === 'risposta' && priv.ris) {
    const ris = priv.ris;
    const domanda = `${esc(nomeG(s.pend.g))} chiede: la creatura può essere in <b>${nomeCella(s.pend.c)}</b> (${esc(descrivi(s.pend.c).toLowerCase())})?`;
    if (!ris.cubo.length) return `<div class="info">${domanda}<br>Secondo il tuo indizio: <b>sì, può essere qui</b>.</div><div class="riga"><button class="bottone verde grande" data-az="ris" data-v="-1">Metti il disco</button></div>`;
    if (ris.cubo.length === 1) return `<div class="info">${domanda}<br>Secondo il tuo indizio: <b>no, non può essere qui</b>.</div><div class="riga"><button class="bottone rosso grande" data-az="ris" data-v="${ris.cubo[0]}">Metti il cubo</button></div>`;
    return `<div class="info">${domanda}<br>Il tuo indizio dice di no per entrambi i colori: scegli il cubo.</div><div class="riga">${ris.cubo.map((k) => `<button class="bottone" style="background:${COL[k]}" data-az="ris" data-v="${k}">Cubo ${NOMI[k]}</button>`).join('')}</div>`;
  }
  if (s.fase === 'condivisione' || s.fase === 'cubo') {
    const t = s.fase === 'condivisione' ? 'Condivisione iniziale' : 'Ti hanno risposto con un cubo';
    return `<div class="info"><b>${t}</b>: tocca una casella gialla per mettere un cubo (lì il tuo indizio dice «no»).</div>`;
  }
  if (s.fase === 'disco') return `<div class="info">Avevi già un disco lì: tocca una casella azzurra per mettere il disco altrove.</div>`;
  if (s.fase === 'turno') {
    if (sel < 0) return `<div class="info"><b>Il tuo turno</b>: tocca una casella per chiedere a un altro cercatore o per cercare la creatura. Le caselle chiare sono quelle ancora possibili.</div>`;
    if (cuboIn(sel)) return `<div class="info"><b>${nomeCella(sel)}</b>: c'è un cubo, la casella è fuori gioco.</div>`;
    const bs = bersagli(sel);
    const puo = (priv.cerca || []).includes(sel);
    return `<div class="info"><b>${nomeCella(sel)}</b>: ${esc(descrivi(sel))}<br>${perche(sel)}</div>
      <div class="riga">${bs.map((b) => `<button class="bottone" style="border-color:${COL[coloriDi(b)[0]]}" data-az="chiedi" data-v="${b}">Chiedi a ${esc(nomeG(b))}</button>`).join('')}</div>
      <div class="riga"><button class="bottone rosso" data-az="cerca" ${puo ? '' : 'disabled'}>${puo ? 'Cerca qui' : 'Cerca: impossibile per te'}</button></div>`;
  }
  return '';
}

let vistaTac = 'perche';   // possibili | perche

// per ogni pezzo del colore k: quali indizi esclude per primo (nell'ordine in cui sono stati messi)
function ragionamento(k) {
  const s = S();
  const tb = tabella(dati.celle);
  const pool = [...Array(s.avanzato ? 48 : 23).keys()];
  const vivi = new Set(pool);
  const righe = [];
  for (const p of s.pezzi) {
    if (p.k !== k) continue;
    const tolti = [];
    for (const id of [...vivi]) {
      if ((tb[id][p.c] === 1) === p.cubo) { tolti.push(id); vivi.delete(id); }
    }
    righe.push({ p, tolti, restano: vivi.size });
  }
  return { righe, vivi: [...vivi], tot: pool.length };
}

function taccuino() {
  const s = S();
  const nk = s.ctrl.length;
  let h = `<div class="riga"><button class="chip grande ${vistaTac === 'perche' ? 'acceso' : ''}" data-vt="perche">Perché</button><button class="chip grande ${vistaTac === 'possibili' ? 'acceso' : ''}" data-vt="possibili">Indizi possibili</button></div>`;
  for (let k = 0; k < nk; k++) {
    if (mieiIndizi()[k] !== undefined) continue;
    if (aperto < 0 || mieiIndizi()[aperto] !== undefined) aperto = k;
    const R = ragionamento(k);
    const cand = R.vivi;
    const ip = filtri.ipotesi[k];
    const ipTesto = ip !== undefined && ip !== null ? ` - ipotesi: ${esc(INDIZI[ip].corto)}` : '';
    h += `<div class="voce"><div class="tit" data-apri="${k}"><span class="disco" style="background:${COL[k]}"></span>${esc(nomeColore(k))}: <b>${cand.length === 1 ? 'indizio certo' : cand.length + ' possibili su ' + R.tot}</b>${ipTesto}</div>`;
    if (aperto !== k) { h += '</div>'; continue; }
    if (vistaTac === 'possibili') {
      h += `<div class="nota">Tocca un indizio per supporlo: la mappa mostrerà solo le caselle dove è vero.</div>`;
      h += `<div class="lista">${cand.map((id) => `<span data-ip="${k},${id}" class="${String(ip) === String(id) ? 'scelto' : ''}">${esc(INDIZI[id].corto)}</span>`).join('')}</div></div>`;
      continue;
    }
    // il ragionamento, pezzo per pezzo
    let r = '';
    if (!R.righe.length) r += `<div class="passo">Non ha ancora messo pezzi: tutti i ${R.tot} indizi sono possibili.</div>`;
    const utili = R.righe.filter((x) => x.tolti.length);
    const inutili = R.righe.length - utili.length;
    for (const x of utili) {
      const cosa = x.p.cubo ? '<b>cubo</b> («non può essere qui»)' : '<b>disco</b> («può essere qui»)';
      const nomi = x.tolti.map((id) => INDIZI[id].corto);
      const elenco = nomi.length ? (nomi.length <= 4 ? nomi.join(', ') : nomi.slice(0, 3).join(', ') + ` e altri ${nomi.length - 3}`) : '';
      r += `<div class="passo"><b>${nomeCella(x.p.c)}</b> (${esc(descrivi(x.p.c).toLowerCase())}): ${cosa}. `;
      r += nomi.length ? `Esclude ${nomi.length === 1 ? "l'indizio" : 'gli indizi'} che ${x.p.cubo ? 'qui direbbero «sì»' : 'qui direbbero «no»'}: <i>${esc(elenco)}</i>. Ne restano <b>${x.restano}</b>.` : `Non esclude niente di nuovo (ne restano ${x.restano}).`;
      r += '</div>';
    }
    if (inutili) r += `<div class="passo">Altri ${inutili} pezzi non hanno escluso niente di nuovo.</div>`;
    if (cand.length === 1) r += `<div class="passo esito">Conclusione: resta un solo indizio compatibile con tutti i suoi pezzi, quindi è per forza <b>${esc(INDIZI[cand[0]].corto)}</b>.</div>`;
    else if (cand.length <= 4) r += `<div class="passo esito">Restano: ${cand.map((id) => esc(INDIZI[id].corto)).join(', ')}. Una domanda dove questi indizi danno risposte diverse li separa.</div>`;
    h += r + '</div>';
  }
  return h;
}

// diario diviso per turni (gli ultimi, dall'alto in basso; l'ultimo evidenziato)
function blocchiDiario() {
  const s = S();
  const bl = [];
  let cur = null, giro = 0;
  const chi = (k) => `<b style="color:${COL[k]}">${esc(nomeColore(k))}</b>`;
  const chiG = (g) => chi(coloriDi(g)[0]);
  for (const e of s.reg) {
    if (e.t === 'inizio') { cur = { tit: 'Condivisione iniziale', g: -1, r: [], esito: '' }; bl.push(cur); }
    else if (e.t === 'domanda' || e.t === 'ricerca') {
      if (e.g === s.primo || giro === 0) giro++;
      cur = { tit: `Giro ${giro} - ${esc(nomeG(e.g))}`, g: e.g, r: [], esito: '', ric: e.t === 'ricerca' };
      bl.push(cur);
      cur.r.push(e.t === 'domanda' ? `Chiede a ${chiG(e.b)} in <b>${nomeCella(e.c)}</b> (${esc(descrivi(e.c).toLowerCase())})` : `<b class="cerca">Cerca la creatura in ${nomeCella(e.c)}</b> (${esc(descrivi(e.c).toLowerCase())})`);
    } else if (e.t === 'pezzo' && cur) {
      const c = nomeCella(e.c);
      if (e.m === 'condivisione') cur.r.push(`${chi(e.k)}: cubo in <b>${c}</b>`);
      else if (e.m === 'risposta') { cur.r.push(`${chi(e.k)}: ${e.cubo ? '<b>cubo</b> - non può essere qui' : 'disco - può essere qui'}`); if (e.cubo) cur.esito = 'no'; else if (!cur.esito) cur.esito = 'si'; }
      else if (e.m === 'ricerca') cur.r.push(`${chi(e.k)} mette il disco sulla casella cercata`);
      else if (e.m === 'disco_altrove') cur.r.push(`${chi(e.k)} aveva già un disco lì: ne mette uno in <b>${c}</b>`);
      else if (e.m === 'obbligo') cur.r.push(`${chi(e.k)} deve mettere un cubo: <b>${c}</b>`);
    } else if (e.t === 'passa' && cur) cur.r.push(`${chiG(e.g)} ha già un disco lì: passa`);
    else if (e.t === 'vittoria' && cur) { cur.r.push(`<b class="cerca">Nessun cubo: ${esc(nomeG(e.g))} trova la creatura!</b>`); cur.esito = 'vinto'; }
  }
  return bl;
}
function diario() {
  const bl = blocchiDiario();
  const ultimi = bl.slice(-5);
  const esiti = { si: ' - risposta: sì', no: ' - risposta: no', vinto: ' - TROVATA!' };
  return ultimi.map((b, i) => {
    const col = b.g >= 0 ? COL[coloriDi(b.g)[0]] : '#c9a24e';
    let tit = b.tit + (b.ric && b.esito === 'no' ? ' - ricerca fallita' : (esiti[b.esito] || ''));
    return `<div class="turno ${i === ultimi.length - 1 ? 'ultimo' : ''}" style="border-left-color:${col}"><div class="tt">${tit}</div>${b.r.map((x) => `<div>${x}</div>`).join('')}</div>`;
  }).join('') + (bl.length > 5 ? `<div class="nota">Gli ultimi 5 turni di ${bl.length}: il diario completo è sulla TV.</div>` : '');
}

function tocca(c) {
  suona('tocca');
  if (!toccaAMe() || inviato) { sel = c; return disegna(); }
  const s = S();
  if (s.fase === 'condivisione' || s.fase === 'cubo') {
    const cols = (priv.cubo || []).filter(([x]) => x === c).map(([, k]) => k);
    if (cols.length === 1) return manda({ t: 'cubo', k: cols[0], c });
    if (cols.length > 1) { scelta = { c, cols }; return disegna(); }
    sel = c;
    return disegna();
  }
  if (s.fase === 'disco') {
    const m = (priv.disco || []).find(([x]) => x === c);
    if (m) return manda({ t: 'disco', k: m[1], c });
  }
  sel = c;
  disegna();
}

function azione(az, v) {
  if (az === 'chiedi') return manda({ t: 'domanda', b: Number(v), c: sel });
  if (az === 'cerca') return manda({ t: 'ricerca', c: sel });
  if (az === 'ris') return manda({ t: 'rispondi', k: Number(v) });
  if (az === 'cubo') { const [c, k] = v.split(',').map(Number); return manda({ t: 'cubo', k, c }); }
}

disegnaIngresso();
leggiSala();
