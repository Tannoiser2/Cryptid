// Il telefono del cercatore (modalità TV e telefoni): si entra con il QR code del proprio posto,
// si vede il proprio indizio segreto, si scelgono domande, ricerche e cubi su una piccola mappa
// e si confermano le risposte («può essere qui» / «non può essere qui»).
// La TV (il gioco Godot) tiene la partita: il telefono riceve lo stato pubblico più la parte privata
// (velata con la propria chiave) e manda la mossa scelta.
import { creaRete, RADICE, svela } from './rete.js';
import { suona, sbloccaAudio } from './suoni.js';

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
  let h = `<svg viewBox="0 0 ${18.5 * R} ${9.5 * S3 * R}" preserveAspectRatio="xMidYMid meet">`;
  for (let c = 0; c < 108; c++) {
    const [x, y] = centro(c);
    const ce = cella(c);
    h += `<polygon data-c="${c}" points="${esagono(x, y, R * 0.97)}" fill="${TERR[ce.t]}" stroke="#f3eedd" stroke-width="5"/>`;
    if (ce.a === 'C') h += `<polygon points="${esagono(x, y, R * 0.78)}" fill="none" stroke="#e0402f" stroke-width="7" pointer-events="none"/>`;
    if (ce.a === 'B') h += `<polygon points="${esagono(x, y, R * 0.78)}" fill="none" stroke="#111" stroke-width="7" stroke-dasharray="22 14" pointer-events="none"/>`;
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
  h += `<div class="schede"><button class="${scheda === 'mappa' ? 'attiva' : ''}" data-s="mappa">Mappa</button><button class="${scheda === 'taccuino' ? 'attiva' : ''}" data-s="taccuino">Taccuino</button></div>`;
  if (scheda === 'mappa') {
    h += `<div class="tabellone" id="mappa">${svgMappa()}</div>`;
    h += `<div class="azioni">${pannelloAzioni()}</div>`;
  } else {
    h += `<div class="taccuino">${taccuino()}</div>`;
  }
  app.innerHTML = h;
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
    return `<div class="info">${t}${sel >= 0 ? `<br><b>${nomeCella(sel)}</b>: ${esc(descrivi(sel))}` : ''}</div>`;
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
    if (sel < 0) return `<div class="info"><b>Il tuo turno</b>: tocca una casella per chiedere a un altro cercatore o per cercare la creatura.</div>`;
    if (cuboIn(sel)) return `<div class="info"><b>${nomeCella(sel)}</b>: c'è un cubo, la casella è fuori gioco.</div>`;
    const bs = bersagli(sel);
    const puo = (priv.cerca || []).includes(sel);
    return `<div class="info"><b>${nomeCella(sel)}</b>: ${esc(descrivi(sel))}</div>
      <div class="riga">${bs.map((b) => `<button class="bottone" style="border-color:${COL[coloriDi(b)[0]]}" data-az="chiedi" data-v="${b}">Chiedi a ${esc(nomeG(b))}</button>`).join('')}</div>
      <div class="riga"><button class="bottone rosso" data-az="cerca" ${puo ? '' : 'disabled'}>${puo ? 'Cerca qui' : 'Cerca: impossibile per te'}</button></div>`;
  }
  return '';
}

function taccuino() {
  const l = priv.tac || [];
  if (!l.length) return '<div class="info">Nessuna informazione.</div>';
  return l.map((t) => `<div class="voce"><div class="tit"><span class="disco" style="background:${COL[t.k]}"></span>${esc(nomeG(S().ctrl[t.k]))}${S().due ? ' (' + NOMI[t.k] + ')' : ''}: <b>${t.n === 1 ? 'indizio certo' : t.n + ' indizi possibili'}</b></div>
    <div class="lista">${t.l.map((x) => `<span>${esc(x)}</span>`).join('')}</div></div>`).join('');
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
