class_name Regole
extends RefCounted
## Il motore delle regole di Cryptid.
##
## La mappa ha 12 colonne x 9 righe = 108 caselle (indice = x * 9 + y). Le colonne dispari sono spostate
## in basso di mezza casella. Lo stato della partita è un dizionario semplice (si salva in JSON).
##
## Cercatori e colori: ogni COLORE ha un indizio. Con 3-5 giocatori ogni giocatore ha un colore; nella
## variante a 2 giocatori ognuno ha due colori (e due indizi), come nel regolamento.

const NX := 12
const NY := 9
const NC := 108
const MASCHERA54 := (1 << 54) - 1

# ------------------------------------------------------------------ geometria

static func cella(x: int, y: int) -> int:
	return x * NY + y

static func cx(c: int) -> int:
	return c / NY

static func cy(c: int) -> int:
	return c % NY

## coordinate cubiche (colonne dispari spostate in basso)
static func _cubo(c: int) -> Vector3i:
	var x := cx(c)
	var y := cy(c)
	var q := x
	var r := y - (x - (x & 1)) / 2
	return Vector3i(q, r, -q - r)

static var _DIST: PackedByteArray = PackedByteArray()

static func distanza(a: int, b: int) -> int:
	if _DIST.is_empty():
		_DIST.resize(NC * NC)
		for i in NC:
			var u := _cubo(i)
			for j in NC:
				var v := _cubo(j)
				_DIST[i * NC + j] = (absi(u.x - v.x) + absi(u.y - v.y) + absi(u.z - v.z)) / 2
	return _DIST[a * NC + b]

## nome leggibile di una casella: colonna con lettera (A-L) e riga con numero (1-9)
static func nome_cella(c: int) -> String:
	return "%s%d" % ["ABCDEFGHIJKL"[cx(c)], cy(c) + 1]

# ------------------------------------------------------------------ maschere di bit (108 caselle = 2 interi)

static func m_vuota() -> Array:
	return [0, 0]

static func m_piena() -> Array:
	return [MASCHERA54, MASCHERA54]

static func m_ha(m: Array, c: int) -> bool:
	if c < 54:
		return (m[0] >> c) & 1 == 1
	return (m[1] >> (c - 54)) & 1 == 1

static func m_metti(m: Array, c: int) -> void:
	if c < 54:
		m[0] = m[0] | (1 << c)
	else:
		m[1] = m[1] | (1 << (c - 54))

static func m_e(a: Array, b: Array) -> Array:
	return [a[0] & b[0], a[1] & b[1]]

static func m_non(a: Array) -> Array:
	return [(~a[0]) & MASCHERA54, (~a[1]) & MASCHERA54]

static func _pop(x: int) -> int:
	x = x - ((x >> 1) & 0x5555555555555555)
	x = (x & 0x3333333333333333) + ((x >> 2) & 0x3333333333333333)
	x = (x + (x >> 4)) & 0x0F0F0F0F0F0F0F0F
	return ((x * 0x0101010101010101) >> 56) & 0xFF

static func m_conta(m: Array) -> int:
	return _pop(m[0]) + _pop(m[1])

static func m_celle(m: Array) -> Array:
	var r := []
	for c in NC:
		if m_ha(m, c):
			r.append(c)
	return r

static func m_prima(m: Array) -> int:
	for c in NC:
		if m_ha(m, c):
			return c
	return -1

# ------------------------------------------------------------------ la mappa

## mappa: {"ordine": [6 numeri di tessera 1-6], "giro": [6 bool], "str": {"OW": cella, ...}}
## restituisce le 108 caselle: {"t": terreno, "a": animale B/C/N, "st": O/T/N, "sc": W/B/G/D/N}
static func costruisci_celle(mappa: Dictionary) -> Array:
	var celle := []
	celle.resize(NC)
	for slot in 6:
		var tessera: int = int(mappa["ordine"][slot]) - 1
		var giro: bool = bool(mappa["giro"][slot])
		var x0 := 6 * (slot % 2)
		var y0 := 3 * (slot / 2)
		for passo in 18:
			var i2 := 17 - passo if giro else passo
			var c := cella(x0 + passo / 3, y0 + passo % 3)
			var a := "N"
			if Dati.PUMA[tessera][i2] == 1:
				a = "C"
			elif Dati.ORSO[tessera][i2] == 1:
				a = "B"
			celle[c] = {"t": Dati.MAPPA[tessera][i2], "a": a, "st": "N", "sc": "N"}
	for k in mappa["str"]:
		var c := int(mappa["str"][k])
		celle[c]["st"] = k.substr(0, 1)
		celle[c]["sc"] = k.substr(1, 1)
	return celle

## per ogni indizio (0..47) la maschera delle caselle dove l'indizio è vero
static func tabella_indizi(celle: Array) -> Array:
	var tab := []
	for i in 48:
		tab.append(m_vuota())
	var chiave := {"terreno": "t", "animale": "a", "tipo_str": "st", "colore_str": "sc"}
	for i in 24:
		var x: Dictionary = Dati.INDIZI[i]
		var k: String = chiave[x["tipo"]]
		var bersagli := []
		for c in NC:
			if celle[c][k] in x["v"]:
				bersagli.append(c)
		var m := m_vuota()
		for c in NC:
			for b in bersagli:
				if distanza(c, b) <= int(x["d"]):
					m_metti(m, c)
					break
		tab[i] = m
		tab[i + 24] = m_non(m)
	return tab

# ------------------------------------------------------------------ generatore (come lo script del modulo TTS)

static func mappa_casuale(avanzato: bool, rng: RandomNumberGenerator) -> Dictionary:
	var ordine := [1, 2, 3, 4, 5, 6]
	_mescola(ordine, rng)
	var giro := []
	for i in 6:
		giro.append(rng.randi_range(0, 1) == 1)
	var nomi := ["OW", "TW", "OB", "TB", "OG", "TG"]
	if avanzato:
		nomi += ["OD", "TD"]
	var usate := {}
	var st := {}
	for n in nomi:
		var c := rng.randi_range(0, NC - 1)
		while usate.has(c):
			c = rng.randi_range(0, NC - 1)
		usate[c] = true
		st[n] = c
	return {"ordine": ordine, "giro": giro, "str": st}

static func _mescola(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

## sceglie n indizi diversi la cui intersezione è una sola casella e in cui ogni indizio serve
## (togliendone uno le caselle possibili diventano più di una). Al massimo due indizi "su X o Y".
static func scegli_indizi(tab: Array, n: int, avanzato: bool, rng: RandomNumberGenerator) -> Array:
	var maxi := 48 if avanzato else 23
	for tentativo in 30:
		var scelti := []
		var zeri := 0
		var m := m_piena()
		var ok := true
		# i primi n-2 a caso (purché lascino almeno due caselle)
		for k in n - 2:
			var prova := 0
			while true:
				prova += 1
				if prova > 200:
					ok = false
					break
				var i := rng.randi_range(0, maxi - 1)
				if i in scelti:
					continue
				if zeri >= 2 and int(Dati.INDIZI[i]["d"]) == 0:
					continue
				var nm := m_e(m, tab[i])
				if m_conta(nm) < 2 or m_conta(nm) == m_conta(m):
					continue
				scelti.append(i)
				if int(Dati.INDIZI[i]["d"]) == 0:
					zeri += 1
				m = nm
				break
			if not ok:
				break
		if not ok:
			continue
		# il penultimo: quello che lascia il minor numero di caselle (ma più di una)
		var migliore := -1
		var minimo := 999
		for i in maxi:
			if i in scelti or (zeri >= 2 and int(Dati.INDIZI[i]["d"]) == 0):
				continue
			var k := m_conta(m_e(m, tab[i]))
			if k > 1 and k < minimo and k < m_conta(m):
				minimo = k
				migliore = i
		if migliore < 0:
			continue
		scelti.append(migliore)
		if int(Dati.INDIZI[migliore]["d"]) == 0:
			zeri += 1
		m = m_e(m, tab[migliore])
		# l'ultimo: uno qualsiasi che lasci una sola casella
		var finali := []
		for i in maxi:
			if i in scelti or (zeri >= 2 and int(Dati.INDIZI[i]["d"]) == 0):
				continue
			if m_conta(m_e(m, tab[i])) == 1:
				finali.append(i)
		if finali.is_empty():
			continue
		scelti.append(finali[rng.randi_range(0, finali.size() - 1)])
		if not indizi_validi(tab, scelti):
			continue
		_mescola(scelti, rng)
		return scelti
	return []

## vero se gli indizi sono tutti diversi, indicano una sola casella e ognuno serve
static func indizi_validi(tab: Array, ind: Array) -> bool:
	var m := m_piena()
	for i in ind:
		m = m_e(m, tab[i])
	if m_conta(m) != 1:
		return false
	for k in ind.size():
		if ind.find(ind[k]) != k:
			return false
		var mm := m_piena()
		for j in ind.size():
			if j != k:
				mm = m_e(mm, tab[ind[j]])
		if m_conta(mm) <= 1:
			return false
	return true

# ------------------------------------------------------------------ nuova partita

## giocatori: array di {"nome", "tipo": "umano" | "ia" | "telefono" | "casa", "livello": 0-2, "slot": n}
static func nuova(giocatori: Array, avanzato: bool, seme := -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seme >= 0:
		rng.seed = seme
	else:
		rng.randomize()
	var n := giocatori.size()
	var due := n == 2
	var k := 4 if due else n
	var mappa := {}
	var tab := []
	var ind := []
	while ind.is_empty():
		mappa = mappa_casuale(avanzato, rng)
		tab = tabella_indizi(costruisci_celle(mappa))
		ind = scegli_indizi(tab, k, avanzato, rng)
	var ctrl := []
	if due:
		# giocatore 0: colori 0 e 2, giocatore 1: colori 1 e 3 (si gioca a turno fra i colori);
		# nessuno riceve due indizi "su X o Y"
		ctrl = [0, 1, 0, 1]
		for g in 2:
			if int(Dati.INDIZI[ind[g]]["d"]) == 0 and int(Dati.INDIZI[ind[g + 2]]["d"]) == 0:
				var t = ind[g]
				ind[g] = ind[1 - g]
				ind[1 - g] = t
	else:
		for i in n:
			ctrl.append(i)
	var sol := m_prima(_intersezione(tab, ind))
	var primo := rng.randi_range(0, n - 1)
	var S := {
		"v": 1,
		"avanzato": avanzato,
		"gioc": giocatori.duplicate(true),
		"n": n,
		"due": due,
		"ind": ind,
		"ctrl": ctrl,
		"mappa": mappa,
		"sol": sol,
		"primo": primo,
		"turno": primo,
		"fase": "condivisione",
		"cond": [],           # quanti cubi ha messo ogni giocatore nella condivisione iniziale
		"pezzi": [],          # {"c": cella, "k": colore, "cubo": bool, "n": numero d'ordine}
		"pend": {},           # domanda o ricerca in corso
		"reg": [],            # registro della partita (per il diario e il replay)
		"giro": 1,
		"vinc": -1,
		"aiuti": [],
		"seme": rng.randi(),
	}
	for i in n:
		S["cond"].append(0)
	_registra(S, {"t": "inizio", "g": primo})
	return S

static func _intersezione(tab: Array, ind: Array) -> Array:
	var m := m_piena()
	for i in ind:
		m = m_e(m, tab[i])
	return m

# ------------------------------------------------------------------ cache per stato (celle e tabella)

static var _cache_chiave := ""
static var _cache_celle: Array = []
static var _cache_tab: Array = []

static func _prepara(S: Dictionary) -> void:
	var ch := JSON.stringify(S["mappa"])
	if ch != _cache_chiave:
		_cache_chiave = ch
		_cache_celle = costruisci_celle(S["mappa"])
		_cache_tab = tabella_indizi(_cache_celle)

static func celle(S: Dictionary) -> Array:
	_prepara(S)
	return _cache_celle

static func tabella(S: Dictionary) -> Array:
	_prepara(S)
	return _cache_tab

## l'indizio del colore k è vero nella casella c?
static func vero(S: Dictionary, k: int, c: int) -> bool:
	return m_ha(tabella(S)[int(S["ind"][k])], c)

static func indizio_vero(S: Dictionary, id: int, c: int) -> bool:
	return m_ha(tabella(S)[id], c)

# ------------------------------------------------------------------ pezzi sulla mappa

static func colori_di(S: Dictionary, g: int) -> Array:
	var r := []
	for k in S["ctrl"].size():
		if int(S["ctrl"][k]) == g:
			r.append(k)
	return r

static func ncolori(S: Dictionary) -> int:
	return S["ctrl"].size()

static func cubo_in(S: Dictionary, c: int) -> bool:
	for p in S["pezzi"]:
		if int(p["c"]) == c and p["cubo"]:
			return true
	return false

static func pezzo_di(S: Dictionary, k: int, c: int) -> Dictionary:
	for p in S["pezzi"]:
		if int(p["c"]) == c and int(p["k"]) == k:
			return p
	return {}

static func pezzi_in(S: Dictionary, c: int) -> Array:
	var r := []
	for p in S["pezzi"]:
		if int(p["c"]) == c:
			r.append(p)
	return r

## si può mettere un cubo del colore k nella casella c? (indizio falso, nessun cubo, nessun pezzo di k)
static func cubo_lecito(S: Dictionary, k: int, c: int) -> bool:
	return not cubo_in(S, c) and pezzo_di(S, k, c).is_empty() and not vero(S, k, c)

## si può mettere un disco del colore k nella casella c?
static func disco_lecito(S: Dictionary, k: int, c: int) -> bool:
	return not cubo_in(S, c) and pezzo_di(S, k, c).is_empty() and vero(S, k, c)

## caselle dove il giocatore g può mettere un cubo (di almeno uno dei suoi colori)
static func celle_cubo(S: Dictionary, g: int) -> Array:
	var r := []
	for c in NC:
		for k in colori_di(S, g):
			if cubo_lecito(S, k, c):
				r.append(c)
				break
	return r

## giocatori che si possono interrogare su c: altri giocatori con almeno un colore senza pezzi lì
static func bersagli(S: Dictionary, g: int, c: int) -> Array:
	var r := []
	if cubo_in(S, c):
		return r
	for b in int(S["n"]):
		if b == g:
			continue
		for k in colori_di(S, b):
			if pezzo_di(S, k, c).is_empty():
				r.append(b)
				break
	return r

## il giocatore g può cercare in c? (nessun cubo e la casella è possibile per tutti i suoi indizi)
static func ricerca_lecita(S: Dictionary, g: int, c: int) -> bool:
	if cubo_in(S, c):
		return false
	for k in colori_di(S, g):
		if not vero(S, k, c):
			return false
	return true

## risposta del giocatore b sulla casella c: {"dischi": [colori], "cubo": [colori possibili per il cubo]}
## (se "cubo" ha più di un colore il giocatore sceglie; se è vuoto mette i dischi)
static func risposta(S: Dictionary, b: int, c: int) -> Dictionary:
	var dischi := []
	var falsi := []
	for k in colori_di(S, b):
		if not pezzo_di(S, k, c).is_empty():
			continue
		if vero(S, k, c):
			dischi.append(k)
		else:
			falsi.append(k)
	if falsi.is_empty():
		return {"dischi": dischi, "cubo": []}
	return {"dischi": [], "cubo": falsi}

# ------------------------------------------------------------------ le mosse
## Ogni mossa è un dizionario con "t":
##   cubo     {g, k, c}      cubo nella condivisione iniziale o dopo una risposta negativa
##   domanda  {g, b, c}      chiede al giocatore b se la creatura può essere in c
##   ricerca  {g, c}         cerca nella casella c
##   disco    {g, k, c}      disco da spostare altrove (cercando dove si ha già un disco)
##   rispondi {g, k}         il giocatore che risponde conferma (k = colore del cubo scelto, -1 se dischi)

## chi deve decidere adesso
static func attore(S: Dictionary) -> int:
	match S["fase"]:
		"risposta":
			return int(S["pend"]["b"])
		"fine":
			return -1
	return int(S["turno"])

## elenco delle mosse lecite del giocatore che deve decidere (le domande per tutte le caselle sono tante:
## per le domande e le ricerche si usa domande_lecite / ricerca_lecita)
static func mosse_cubo(S: Dictionary) -> Array:
	var g := attore(S)
	var r := []
	for c in NC:
		for k in colori_di(S, g):
			if cubo_lecito(S, k, c):
				r.append({"t": "cubo", "g": g, "k": k, "c": c})
	return r

static func mosse_disco(S: Dictionary) -> Array:
	var g := attore(S)
	var r := []
	var serve: Array = S["pend"].get("dischi_altrove", [])
	for c in NC:
		for k in serve:
			if disco_lecito(S, int(k), c):
				r.append({"t": "disco", "g": g, "k": int(k), "c": c})
	return r

## vero se la mossa è lecita adesso
static func lecita(S: Dictionary, m: Dictionary) -> bool:
	var g := int(m.get("g", -1))
	if g != attore(S):
		return false
	var c := int(m.get("c", -1))
	match m["t"]:
		"cubo":
			if not (S["fase"] in ["condivisione", "cubo"]):
				return false
			var k := int(m["k"])
			return int(S["ctrl"][k]) == g and cubo_lecito(S, k, c)
		"domanda":
			return S["fase"] == "turno" and c >= 0 and c < NC and int(m["b"]) in bersagli(S, g, c)
		"ricerca":
			return S["fase"] == "turno" and c >= 0 and c < NC and ricerca_lecita(S, g, c)
		"disco":
			if S["fase"] != "disco":
				return false
			var k := int(m["k"])
			return k in S["pend"].get("dischi_altrove", []) and disco_lecito(S, k, c)
		"rispondi":
			if S["fase"] != "risposta":
				return false
			var ris: Dictionary = S["pend"]["ris"]
			if ris["cubo"].is_empty():
				return int(m.get("k", -1)) == -1
			return int(m.get("k", -1)) in ris["cubo"]
	return false

static func _registra(S: Dictionary, e: Dictionary) -> void:
	e["i"] = S["reg"].size()
	S["reg"].append(e)

static func _metti(S: Dictionary, k: int, c: int, cubo: bool, motivo: String) -> void:
	var p := {"c": c, "k": k, "cubo": cubo, "n": S["pezzi"].size()}
	S["pezzi"].append(p)
	_registra(S, {"t": "pezzo", "g": int(S["ctrl"][k]), "k": k, "c": c, "cubo": cubo, "m": motivo})

static func applica(S: Dictionary, m: Dictionary) -> bool:
	if not lecita(S, m):
		return false
	var g := int(m["g"])
	var c := int(m.get("c", -1))
	match m["t"]:
		"cubo":
			_metti(S, int(m["k"]), c, true, "condivisione" if S["fase"] == "condivisione" else "obbligo")
			if S["fase"] == "condivisione":
				S["cond"][g] = int(S["cond"][g]) + 1
				_avanti_condivisione(S)
			else:
				_fine_turno(S)
		"domanda":
			_registra(S, {"t": "domanda", "g": g, "b": int(m["b"]), "c": c})
			S["pend"] = {"tipo": "domanda", "g": g, "b": int(m["b"]), "c": c, "ris": risposta(S, int(m["b"]), c)}
			S["fase"] = "risposta"
		"ricerca":
			_registra(S, {"t": "ricerca", "g": g, "c": c})
			var altrove := []
			for k in colori_di(S, g):
				if pezzo_di(S, k, c).is_empty():
					_metti(S, k, c, false, "ricerca")
				else:
					altrove.append(k)
			S["pend"] = {"tipo": "ricerca", "g": g, "c": c, "prossimo": 1, "dischi_altrove": altrove}
			if not altrove.is_empty():
				S["fase"] = "disco"
			else:
				_prossimo_in_ricerca(S)
		"disco":
			_metti(S, int(m["k"]), c, false, "disco_altrove")
			S["pend"]["dischi_altrove"].erase(int(m["k"]))
			if S["pend"]["dischi_altrove"].is_empty():
				_prossimo_in_ricerca(S)
		"rispondi":
			var p: Dictionary = S["pend"]
			var b := int(p["b"])
			var ris: Dictionary = p["ris"]
			if ris["cubo"].is_empty():
				for k in ris["dischi"]:
					_metti(S, int(k), int(p["c"]), false, "risposta")
				_registra(S, {"t": "si", "g": b, "c": int(p["c"])})
				if p["tipo"] == "domanda":
					_fine_turno(S)
				else:
					_prossimo_in_ricerca(S)
			else:
				_metti(S, int(m["k"]), int(p["c"]), true, "risposta")
				_registra(S, {"t": "no", "g": b, "c": int(p["c"])})
				# chi ha chiesto o cercato deve mettere un cubo
				S["fase"] = "cubo"
				S["turno"] = int(p["g"])
				if celle_cubo(S, int(p["g"])).is_empty():
					_fine_turno(S)
	return true

static func _avanti_condivisione(S: Dictionary) -> void:
	var n := int(S["n"])
	var tot := 0
	for x in S["cond"]:
		tot += int(x)
	if tot >= 2 * n:
		S["fase"] = "turno"
		S["turno"] = int(S["primo"])
		_registra(S, {"t": "via", "g": int(S["primo"])})
		return
	S["turno"] = (int(S["turno"]) + 1) % n

## durante una ricerca chiede ai giocatori successivi in senso orario
static func _prossimo_in_ricerca(S: Dictionary) -> void:
	var p: Dictionary = S["pend"]
	var n := int(S["n"])
	var g := int(p["g"])
	var c := int(p["c"])
	while int(p["prossimo"]) < n:
		var b := (g + int(p["prossimo"])) % n
		p["prossimo"] = int(p["prossimo"]) + 1
		var ris := risposta(S, b, c)
		if ris["dischi"].is_empty() and ris["cubo"].is_empty():
			_registra(S, {"t": "passa", "g": b, "c": c})
			continue
		p["b"] = b
		p["ris"] = ris
		S["fase"] = "risposta"
		return
	# nessun cubo: trovata!
	S["fase"] = "fine"
	S["vinc"] = g
	S["pend"] = {}
	_registra(S, {"t": "vittoria", "g": g, "c": c})

static func _fine_turno(S: Dictionary) -> void:
	S["pend"] = {}
	S["fase"] = "turno"
	var n := int(S["n"])
	S["turno"] = (int(S["turno"]) + 1) % n
	if int(S["turno"]) == int(S["primo"]):
		S["giro"] = int(S["giro"]) + 1

# ------------------------------------------------------------------ descrizioni

static func descrivi_cella(S: Dictionary, c: int) -> String:
	var ce: Dictionary = celle(S)[c]
	var s: String = Dati.TERRENO_MAIUSC[ce["t"]]
	if ce["a"] != "N":
		s += ", territorio " + ("dell'orso" if ce["a"] == "B" else "del puma")
	if ce["st"] != "N":
		s += ", " + Dati.STRUTTURA[ce["st"]] + " " + Dati.COLORE_STR[ce["sc"]]
	return s

static func nome(S: Dictionary, g: int) -> String:
	return str(S["gioc"][g]["nome"])

static func nome_colore(S: Dictionary, k: int) -> String:
	if S["due"]:
		return "%s (%s)" % [nome(S, int(S["ctrl"][k])), Dati.NOMI_COLORI[k]]
	return nome(S, int(S["ctrl"][k]))

## aiuti (come in fondo al regolamento): frasi vere sull'insieme degli indizi, in ordine casuale ma fisso
static func aiuti_possibili(S: Dictionary) -> Array:
	var r := []
	var fam := {}
	var nomina := {}
	var neg := false
	for id in S["ind"]:
		fam[Dati.famiglia(int(id))] = true
		var x: Dictionary = Dati.INDIZI[int(id)]
		if x["inv"]:
			neg = true
		if x["tipo"] == "terreno":
			for t in x["v"]:
				nomina[t] = true
		if x["tipo"] == "animale":
			nomina["animale"] = true
		if x["tipo"] in ["tipo_str", "colore_str"]:
			nomina["struttura"] = true
	var testi := {"terreno": "Non ci sono indizi del tipo «su un terreno o un altro».",
		"entro1": "Non ci sono indizi «entro una casella».",
		"entro2": "Non ci sono indizi «entro due caselle».",
		"entro3": "Non ci sono indizi «entro tre caselle»."}
	for f in testi:
		if not fam.has(f):
			r.append(testi[f])
	for t in ["F", "D", "W", "S", "M"]:
		if not nomina.has(t):
			r.append("Nessun indizio nomina %s." % ("l'" + Dati.TERRENO[t] if t == "W" else "la " + Dati.TERRENO[t] if t in ["F", "S", "M"] else "il " + Dati.TERRENO[t]))
	if not nomina.has("animale"):
		r.append("Nessun indizio parla di territori animali.")
	if not nomina.has("struttura"):
		r.append("Nessun indizio parla di strutture.")
	if S["avanzato"] and not neg:
		r.append("Nessun indizio è negativo (con il NON).")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(S["seme"])
	_mescola(r, rng)
	return r
