extends Control
## Cryptid: menu, partita (mappa 2D/3D), avversari del computer, taccuino con deduzione automatica,
## partita online, TV e telefoni, tutorial, consigli, regolamento, replay finale.

const NOTTE := Color("10130d")
const PANNELLO := Color("1b1f16")
const PANNELLO2 := Color("262b1f")
const CARTA := Color("e9dfc4")
const INCHIOSTRO := Color("2a2418")
const ORO := Color("c9a24e")
const ORO2 := Color("f0d38a")
const AVORIO := Color("f1ead8")
const GRIGIO := Color("9c9a8c")
const ROSSO := Color("a8402f")
const VERDE := Color("4f7f3c")
const C_CUBO := Color("ffcf4a")
const C_SI := Color("6be08a")
const C_DISCO := Color("7fd0ff")

var font_t: Font      # Old Standard (titoli)
var font_s: Font      # Special Elite (taccuino da campo)
var font_b: Font      # Barlow Semi Condensed
var font_m: Font
var radice: Control
var strato_mappa: Control
var mappa2d: Mappa2D
var mappa3d: Mappa3D
var vista3d := false
var rete: Rete
var schermo := "menu"
var sporco := true
var par := {}

# impostazioni della nuova partita
var modo := "locale"          # locale, online, tv
var avanzato := false
var posti_cfg: Array = []     # {"nome", "tipo": umano/ia/casa/telefono, "livello"}
var aiuto_ded := 1            # 0 spento, 1 dai pezzi, 2 completo
var sbiadisci := 0.55
var avvisi_dedotti := true

# partita
var S: Dictionary = {}
var A: Dictionary = {}        # analisi della deduzione dal punto di vista di "vista"
var vista := -1
var dedotti_visti := {}       # colore -> true (avviso già mostrato)
var sel := -1
var attesa := 0.0
var overlay := ""
var overlay_dati := {}
var banner := ""
var banner_t := 0.0
var consiglio := ""
var consiglio_m := {}
var taccuino_k := 0
var pagina_regole := 0
var salvato := ""
var versione := 0
var replay := {}
var tutorial := -1
var tut_taccuino := false
var passa_a := -1             # dispositivo da passare (più umani sullo stesso schermo)
var visto_da := -1            # giocatore che ha già visto lo schermo dopo il passaggio
var indizio_aperto := false
var ultimo_registro := 0

# online / TV
var stanza_posti := {}        # slot -> {uid, nome}
var ospite := false
var ospite_codice := ""
var ospite_nome := ""
var ospite_stato := ""
var ospite_slot := -1
var ospite_v := -1
var inviato := false

func _ready() -> void:
	font_t = load("res://assets/font/OldStandard-Bold.ttf")
	font_s = load("res://assets/font/SpecialElite-Regular.ttf")
	font_b = load("res://assets/font/BarlowSemiCondensed-Medium.ttf")
	font_m = load("res://assets/font/BarlowSemiCondensed-SemiBold.ttf")
	var th := Theme.new()
	th.default_font = font_b
	th.default_font_size = 20
	theme = th
	strato_mappa = Control.new()
	strato_mappa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strato_mappa)
	mappa2d = Mappa2D.new()
	mappa2d.font = font_m
	strato_mappa.add_child(mappa2d)
	mappa2d.cella_toccata.connect(_casella)
	mappa3d = Mappa3D.new()
	strato_mappa.add_child(mappa3d)
	mappa3d.cella_toccata.connect(_casella)
	radice = Control.new()
	radice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(radice)
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento)
	par = rete.parametri()
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			par[a.get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			par[a] = "1"
	salvato = rete.carica("cryptid_salvato") if rete.web else _leggi_file("user://salvato.json")
	var imp := rete.carica("cryptid_impostazioni") if rete.web else _leggi_file("user://impostazioni.json")
	var ji = JSON.parse_string(imp) if imp != "" else null
	if ji is Dictionary:
		vista3d = bool(ji.get("3d", false))
		aiuto_ded = int(ji.get("ded", 1))
		sbiadisci = float(ji.get("sb", 0.55))
		avvisi_dedotti = bool(ji.get("avvisi", true))
		mappa3d.rilievi = bool(ji.get("rilievi", true))
		mappa3d.trasparenza = sbiadisci
		pausa_turni = bool(ji.get("pausa", true))
	posti_cfg = [
		{"nome": "Stefano", "tipo": "umano", "livello": 1},
		{"nome": "Ada", "tipo": "ia", "livello": 1},
		{"nome": "Bruno", "tipo": "ia", "livello": 1},
		{"nome": "Carla", "tipo": "ia", "livello": 1},
	]
	var nome_salvato := rete.carica("cryptid_nome") if rete.web else ""
	if nome_salvato != "":
		posti_cfg[0]["nome"] = nome_salvato
	if par.has("s"):
		ospite_codice = str(par["s"]).to_upper().left(4)
		ospite_nome = rete.carica("cryptid_nome")
		schermo = "entra"
	if rete.web:
		rete.inizia()
	get_viewport().size_changed.connect(_cambio_dimensioni)
	_cambio_dimensioni()
	if par.has("prova"):
		_prova.call_deferred(str(par["prova"]))
	if par.has("s") and par.has("nome"):
		_entra_subito.call_deferred()

## entra direttamente nella stanza del link (?s=CODICE&nome=...)
func _entra_subito() -> void:
	ospite_nome = str(par["nome"]).left(14)
	while rete.web and not rete.pronto_rete():
		await get_tree().create_timer(0.3).timeout
	ospite = true
	ospite_stato = "Mi collego..."
	rete.entra(ospite_codice, ospite_nome, -1)
	sporco = true

## in verticale (tablet o telefono girato) la base diventa 1000 x 1440, così i testi restano leggibili
func _cambio_dimensioni() -> void:
	var fin := get_window()
	var dim := fin.size
	var voluta := Vector2i(1000, 1440) if dim.y > dim.x * 1.05 else Vector2i(1440, 1000)
	if fin.content_scale_size != voluta:
		fin.content_scale_size = voluta
	sporco = true

var _lab_trasp: Label
var pausa_turni := true       # riquadro con domanda e risposta di ogni turno, con il pulsante Continua
var blocchi_mostrati := 0
var evento_t := 0.0

## a fine turno (o a fine condivisione iniziale) mostra il riassunto in un riquadro sopra la mappa
func _controlla_evento() -> void:
	if not pausa_turni or S.is_empty() or not replay.is_empty() or tutorial >= 0 and tutorial < 9:
		return
	if not (S["fase"] in ["turno", "fine"]):
		return
	var bl := _blocchi_diario()
	if bl.size() <= blocchi_mostrati:
		return
	blocchi_mostrati = bl.size()
	if overlay != "" and overlay != "evento":
		return
	overlay = "evento"
	overlay_dati = {"b": bl[-1]}
	evento_t = 9.0

## trasparenza delle caselle escluse dalla deduzione (0-1), sia in 2D sia in 3D, senza ridisegnare il pannello
func _imposta_trasparenza(v: float) -> void:
	sbiadisci = clampf(v, 0.0, 1.0)
	mappa2d.sbiadisci = sbiadisci * 0.92
	mappa2d.queue_redraw()
	mappa3d.imposta_trasparenza(sbiadisci)
	if is_instance_valid(_lab_trasp):
		_lab_trasp.text = "Esclusi: %d%%" % int(round(sbiadisci * 100))
	_salva_impostazioni()

func _salva_impostazioni() -> void:
	var j := JSON.stringify({"3d": vista3d, "ded": aiuto_ded, "sb": sbiadisci, "avvisi": avvisi_dedotti, "rilievi": mappa3d.rilievi, "pausa": pausa_turni})
	if rete.web:
		rete.salva("cryptid_impostazioni", j)
	else:
		_scrivi_file("user://impostazioni.json", j)

func _leggi_file(p: String) -> String:
	if not FileAccess.file_exists(p):
		return ""
	return FileAccess.get_file_as_string(p)

func _scrivi_file(p: String, t: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f:
		f.store_string(t)

# ============================================================================ ciclo

func _process(d: float) -> void:
	if banner_t > 0.0:
		banner_t -= d
		if banner_t <= 0.0:
			banner = ""
			sporco = true
	if overlay == "evento" and (vista < 0 or _umani_locali() == 0) and not ospite:
		var prima := int(ceil(evento_t))
		evento_t -= d
		if evento_t <= 0.0:
			overlay = ""
			sporco = true
		elif int(ceil(evento_t)) != prima:
			sporco = true
	if not replay.is_empty():
		_passo_replay(d)
	elif schermo == "partita" and not ospite and not S.is_empty() and overlay == "" and passa_a < 0:
		_controllo(d)
	elif ospite and par.has("autogioca") and schermo == "partita" and _io_decido():
		attesa += d
		if attesa > 1.0:
			attesa = 0.0
			overlay = ""
			var m := IA.scegli(S, 1)
			if not m.is_empty():
				_manda(m)
	if sporco:
		sporco = false
		_ridisegna()

## chi deve decidere: computer, risposte automatiche, attese della rete
func _controllo(d: float) -> void:
	if S["fase"] == "fine":
		return
	var a := Regole.attore(S)
	var tipo: String = S["gioc"][a]["tipo"]
	var automatica := tipo == "ia"
	# le risposte senza scelta di un umano sullo stesso schermo sono automatiche
	if S["fase"] == "risposta" and tipo == "umano" and S["pend"]["ris"]["cubo"].size() <= 1:
		automatica = true
	if not automatica:
		return
	attesa += d
	var pausa := 0.9 if S["fase"] == "risposta" else 1.1
	if tutorial >= 0:
		pausa += 0.4
	if attesa < pausa:
		return
	attesa = 0.0
	var m := {}
	if tipo == "ia":
		m = IA.scegli(S, int(S["gioc"][a].get("livello", 1)))
	else:
		var ris: Dictionary = S["pend"]["ris"]
		m = {"t": "rispondi", "g": a, "k": (int(ris["cubo"][0]) if not ris["cubo"].is_empty() else -1)}
	if m.is_empty():
		push_warning("nessuna mossa per " + str(a))
		return
	_esegui(m)

## esegue una mossa sullo stato vero (solo chi tiene la partita)
func _esegui(m: Dictionary) -> bool:
	var n0: int = S["pezzi"].size()
	if not Regole.applica(S, m):
		return false
	var t := Time.get_ticks_msec() / 1000.0
	for i in range(n0, S["pezzi"].size()):
		mappa2d.lampeggio[i] = t
	_suono_mossa(m)
	_dopo_mossa()
	return true

func _suono_mossa(m: Dictionary) -> void:
	match m["t"]:
		"cubo":
			rete.suono("cubo")
		"disco":
			rete.suono("disco")
		"domanda":
			rete.suono("domanda")
		"ricerca":
			rete.suono("ricerca")
		"rispondi":
			rete.suono("cubo" if int(m.get("k", -1)) >= 0 else "disco")

func _dopo_mossa() -> void:
	versione += 1
	attesa = 0.0
	consiglio = ""
	consiglio_m = {}
	_aggiorna_vista()
	_deduci()
	_salva()
	_pubblica()
	_tutorial_mossa()
	if S["fase"] == "fine":
		rete.suono("vittoria")
		overlay = "fine"
	else:
		_controlla_evento()
	sporco = true

## il punto di vista: il giocatore umano che deve decidere (o l'unico umano), -1 per la TV
func _aggiorna_vista() -> void:
	if S.is_empty():
		return
	if ospite:
		vista = ospite_slot_g()
		return
	var umani := []
	for g in int(S["n"]):
		if S["gioc"][g]["tipo"] == "umano":
			umani.append(g)
	if umani.is_empty():
		vista = -1
		return
	if umani.size() == 1:
		vista = umani[0]
		return
	var a := Regole.attore(S)
	if a in umani and S["fase"] != "risposta" and S["fase"] != "fine":
		if a != vista:
			if visto_da != a:
				passa_a = a
				indizio_aperto = false
			vista = a
	if S["fase"] == "fine":
		vista = -1

func ospite_slot_g() -> int:
	if S.is_empty():
		return -1
	for g in int(S["n"]):
		if S["gioc"][g]["tipo"] == "casa" and int(S["gioc"][g].get("slot", -1)) == ospite_slot:
			return g
	return -1

# ============================================================================ deduzione

func _deduci() -> void:
	if S.is_empty():
		return
	var meta := 0 if aiuto_ded <= 1 else 2
	A = Deduzione.analisi(S, vista, 60000, 200, meta)
	var esc: Array = A["escluse"] if aiuto_ded > 0 else [0, 0]
	if aiuto_ded > 0 and vista >= 0:
		# anche le caselle impossibili per il proprio indizio
		for k in Regole.colori_di(S, vista):
			esc = [esc[0] | Regole.m_non(Regole.tabella(S)[int(S["ind"][k])])[0], esc[1] | Regole.m_non(Regole.tabella(S)[int(S["ind"][k])])[1]]
	mappa2d.escluse = esc
	mappa3d.escluse = esc
	if aiuto_ded == 0 or not avvisi_dedotti or overlay != "" or S["fase"] == "fine":
		return
	for k in Regole.ncolori(S):
		if A["noto"][k] or dedotti_visti.has(k):
			continue
		if A["poss"][k].size() == 1:
			dedotti_visti[k] = true
			if vista < 0 or _umani_locali() == 0:
				# sulla TV nessuno chiude le finestre: basta un avviso
				_banner("Indizio dedotto: %s - %s" % [Regole.nome_colore(S, k), Dati.INDIZI[A["poss"][k][0]]["testo"]], 7.0)
				continue
			overlay = "dedotto"
			overlay_dati = {"k": k, "testo": Deduzione.spiega_certo(S, A, k)}
			rete.suono("dedotto")
			return

# ============================================================================ salvataggi

func _salva() -> void:
	if ospite or S.is_empty() or tutorial >= 0:
		return
	var j := ""
	if S["fase"] != "fine":
		j = JSON.stringify({"S": S, "modo": modo, "codice": rete.codice})
	salvato = j
	if rete.web:
		rete.salva("cryptid_salvato", j)
		rete.salva_remoto(j)
	else:
		_scrivi_file("user://salvato.json", j)

func _riprendi() -> void:
	var d = JSON.parse_string(salvato)
	if not d is Dictionary:
		return
	S = _ripara(d["S"])
	modo = str(d.get("modo", "locale"))
	_inizia_schermo_partita()
	if modo != "locale" and rete.web:
		rete.avvia(str(d.get("codice", "")))

## JSON trasforma gli interi in decimali: riporta i numeri a interi dove servono
func _ripara(x):
	if x is Dictionary:
		var r := {}
		for k in x:
			r[k] = _ripara(x[k])
		return r
	if x is Array:
		var r := []
		for v in x:
			r.append(_ripara(v))
		return r
	if x is float and x == floor(x) and absf(x) < 1e15:
		return int(x)
	return x

# ============================================================================ nuova partita

func _nuova_partita() -> void:
	var gioc := []
	for p in posti_cfg:
		gioc.append(p.duplicate())
	for i in gioc.size():
		gioc[i]["slot"] = i
	S = Regole.nuova(gioc, avanzato)
	tutorial = -1
	_inizia_schermo_partita()

func _inizia_schermo_partita() -> void:
	schermo = "partita"
	overlay = ""
	sel = -1
	dedotti_visti = {}
	replay = {}
	blocchi_mostrati = 0
	passa_a = -1
	visto_da = -1
	mappa2d.lampeggio = {}
	mappa2d.imposta(S)
	mappa2d.adatta()
	mappa3d.imposta(S)
	mappa3d.adatta()
	_aggiorna_vista()
	_deduci()
	_salva()
	_pubblica()
	sporco = true

func _avvia_tutorial() -> void:
	var gioc := [
		{"nome": str(posti_cfg[0]["nome"]) if posti_cfg[0]["tipo"] == "umano" else "Stefano", "tipo": "umano", "livello": 1, "slot": 0},
		{"nome": "Ada", "tipo": "ia", "livello": 0, "slot": 1},
		{"nome": "Bruno", "tipo": "ia", "livello": 0, "slot": 2},
	]
	S = Regole.nuova(gioc, false, 2718)
	S["primo"] = 0
	S["turno"] = 0
	S["reg"][0]["g"] = 0
	modo = "locale"
	aiuto_ded = maxi(aiuto_ded, 1)
	tut_taccuino = false
	_inizia_schermo_partita()
	tutorial = 0

func _tutorial_mossa() -> void:
	if tutorial < 0:
		return
	var L: Array = Guida.lezioni()
	if tutorial >= L.size():
		return
	var att: String = L[tutorial]["attende"]
	var ult: Dictionary = S["reg"][-1] if not S["reg"].is_empty() else {}
	var mio := false
	for e in S["reg"].slice(ultimo_registro):
		if int(e.get("g", -1)) == 0:
			if att == "cubo" and e["t"] == "pezzo" and e["cubo"]:
				mio = true
			if att == "domanda" and e["t"] == "domanda":
				mio = true
			if att == "ricerca" and e["t"] == "ricerca":
				mio = true
	ultimo_registro = S["reg"].size()
	if mio:
		tutorial += 1

# ============================================================================ online

func _pubblica() -> void:
	if ospite or not rete.web or rete.codice == "" or S.is_empty():
		return
	rete.stato(_pacchetto())

func _pacchetto() -> Dictionary:
	var pub := S.duplicate(true)
	var nk := Regole.ncolori(S)
	if S["fase"] != "fine":
		pub["ind"] = []
		for k in nk:
			pub["ind"].append(-1)
		pub["sol"] = -1
	pub.erase("seme")
	var priv := {}
	for g in int(S["n"]):
		var gi: Dictionary = S["gioc"][g]
		if not (gi["tipo"] in ["casa", "telefono"]):
			continue
		var slot := int(gi.get("slot", g))
		var uid: String = stanza_posti.get(slot, {}).get("uid", "")
		if uid == "":
			continue
		priv[str(slot)] = vela(JSON.stringify(_privato(g)), uid + rete.codice)
	var celle := ""
	for ce in Regole.celle(S):
		celle += ce["t"] + ce["a"] + ce["st"] + ce["sc"]
	return {"fase": "gioco", "v": versione, "S": pub, "priv": priv, "celle": celle}

## quello che solo il giocatore g può vedere (il suo indizio e le mosse lecite per lui)
func _privato(g: int) -> Dictionary:
	var r := {"g": g, "ind": [], "k": [], "testi": []}
	for k in Regole.colori_di(S, g):
		r["k"].append(k)
		r["ind"].append(int(S["ind"][k]))
		r["testi"].append(Dati.INDIZI[int(S["ind"][k])]["testo"])
	if Regole.attore(S) == g:
		match S["fase"]:
			"condivisione", "cubo":
				var l := []
				for m in Regole.mosse_cubo(S):
					l.append([int(m["c"]), int(m["k"])])
				r["cubo"] = l
			"disco":
				var l := []
				for m in Regole.mosse_disco(S):
					l.append([int(m["c"]), int(m["k"])])
				r["disco"] = l
			"turno":
				var l := []
				for c in Regole.NC:
					if Regole.ricerca_lecita(S, g, c):
						l.append(c)
				r["cerca"] = l
			"risposta":
				r["ris"] = S["pend"]["ris"]
	# taccuino del telefono: indizi possibili per ogni altro colore
	var An := Deduzione.analisi(S, g, 1, 0, 0)
	var tac := []
	for k in Regole.ncolori(S):
		if int(S["ctrl"][k]) == g:
			continue
		var l := []
		for id in An["cand"][k]:
			l.append(Dati.INDIZI[id]["corto"])
		tac.append({"k": k, "n": l.size(), "l": l})
	r["tac"] = tac
	return r

static func vela(testo: String, chiave: String) -> String:
	var b := testo.to_utf8_buffer()
	var k := (chiave if chiave != "" else "x").to_utf8_buffer()
	var o := PackedByteArray()
	o.resize(b.size())
	for i in b.size():
		o[i] = b[i] ^ k[i % k.size()] ^ ((i * 7 + 13) & 255)
	return Marshalls.raw_to_base64(o)

static func svela(velato: String, chiave: String) -> String:
	var b := Marshalls.base64_to_raw(velato)
	var k := (chiave if chiave != "" else "x").to_utf8_buffer()
	for i in b.size():
		b[i] = b[i] ^ k[i % k.size()] ^ ((i * 7 + 13) & 255)
	return b.get_string_from_utf8()

func _evento(e: Dictionary) -> void:
	match e.get("e"):
		"pronto":
			if salvato == "" and str(e.get("salvato", "")) != "":
				salvato = str(e["salvato"])
			sporco = true
		"stanza":
			sporco = true
			if not S.is_empty():
				_pubblica()
			else:
				rete.stato({"fase": "sala", "posti": _posti_sala()})
		"posto":
			stanza_posti[int(e["s"])] = {"uid": str(e["uid"]), "nome": str(e["nome"])}
			if not S.is_empty():
				var s := int(e["s"])
				for g in int(S["n"]):
					if int(S["gioc"][g].get("slot", -1)) == s and S["gioc"][g]["tipo"] in ["casa", "telefono"]:
						S["gioc"][g]["nome"] = str(e["nome"]).left(14)
				_pubblica()
			else:
				for i in posti_cfg.size():
					if i == int(e["s"]) and posti_cfg[i]["tipo"] in ["casa", "telefono"]:
						posti_cfg[i]["nome"] = str(e["nome"]).left(14)
				rete.stato({"fase": "sala", "posti": _posti_sala()})
				var servono := 0
				for q in posti_cfg:
					if q["tipo"] in ["casa", "telefono"]:
						servono += 1
				if prova_tv and stanza_posti.size() >= servono:
					_nuova_partita()
			rete.suono("disco")
			sporco = true
		"via":
			stanza_posti.erase(int(e["s"]))
			sporco = true
		"atto":
			_atto_rete(int(e["s"]), str(e["k"]), str(e["v"]))
		"seduto":
			ospite_slot = int(e["slot"])
			ospite_stato = "seduto"
			sporco = true
		"gioco":
			_ricevi_gioco(str(e["d"]))
		"cacciato":
			ospite_stato = "La partita è stata chiusa da chi l'ha creata."
			sporco = true
		"errore_stanza", "errore":
			ospite_stato = str(e.get("msg", "errore"))
			sporco = true

func _posti_sala() -> Array:
	var l := []
	for i in posti_cfg.size():
		var p: Dictionary = posti_cfg[i]
		l.append({"nome": p["nome"], "tipo": p["tipo"], "preso": stanza_posti.has(i)})
	return l

func _atto_rete(slot: int, k: String, v: String) -> void:
	if ospite or S.is_empty():
		return
	if k != "m":
		return
	var m = JSON.parse_string(v)
	if not m is Dictionary:
		return
	m = _ripara(m)
	# il giocatore che manda deve essere quello del posto
	var g := -1
	for i in int(S["n"]):
		if int(S["gioc"][i].get("slot", -1)) == slot and S["gioc"][i]["tipo"] in ["casa", "telefono"]:
			g = i
	if g < 0:
		return
	m["g"] = g
	if not _esegui(m):
		_pubblica()

func _ricevi_gioco(d: String) -> void:
	var j = JSON.parse_string(d)
	if not j is Dictionary or j.get("fase") != "gioco":
		return
	var nuovo: Dictionary = _ripara(j["S"])
	var priv := {}
	var pv: String = j.get("priv", {}).get(str(ospite_slot), "")
	if pv != "":
		var p = JSON.parse_string(svela(pv, rete.uid + rete.codice))
		if p is Dictionary:
			priv = _ripara(p)
	# ricostruisce gli indizi propri (gli altri restano nascosti)
	if priv.has("k"):
		for i in priv["k"].size():
			nuovo["ind"][int(priv["k"][i])] = int(priv["ind"][i])
	var n0: int = S["pezzi"].size() if not S.is_empty() else 0
	var prima := S.is_empty()
	S = nuovo
	inviato = false
	var t := Time.get_ticks_msec() / 1000.0
	for i in range(n0, S["pezzi"].size()):
		mappa2d.lampeggio[i] = t
	if prima or schermo != "partita":
		_inizia_schermo_partita()
	else:
		mappa2d.imposta(S)
		mappa3d.imposta(S)
		_aggiorna_vista()
		_deduci()
	if S["fase"] == "fine" and overlay == "":
		overlay = "fine"
	else:
		_controlla_evento()
	if Regole.attore(S) == vista and vista >= 0:
		rete.suono("turno")
	sporco = true

## manda la mossa: la esegue chi tiene la partita, oppure la spedisce alla stanza
func _manda(m: Dictionary) -> void:
	if ospite:
		if inviato:
			return
		inviato = true
		rete.atto(ospite_slot, "m", JSON.stringify(m))
		rete.suono("tocca")
		sel = -1
		sporco = true
		return
	if not _esegui(m):
		_banner("Mossa non permessa.")

func _crea_stanza() -> void:
	stanza_posti = {}
	if rete.web:
		rete.avvia("")
	schermo = "sala"
	sporco = true

# ============================================================================ clic sulla mappa

func _io_decido() -> bool:
	if S.is_empty() or S["fase"] == "fine" or not replay.is_empty():
		return false
	var a := Regole.attore(S)
	if ospite:
		return a == vista and not inviato
	return S["gioc"][a]["tipo"] == "umano" and a == vista

func _casella(c: int) -> void:
	if schermo != "partita" or overlay != "" or passa_a >= 0:
		return
	sel = c
	if tutorial >= 0 and tutorial < 5:
		rete.suono("tocca")
		sporco = true
		return
	rete.suono("tocca")
	if _io_decido():
		var g := Regole.attore(S)
		match S["fase"]:
			"condivisione", "cubo":
				var cols := []
				for k in Regole.colori_di(S, g):
					if Regole.cubo_lecito(S, k, c):
						cols.append(k)
				if cols.size() == 1:
					_manda({"t": "cubo", "g": g, "k": cols[0], "c": c})
					sel = -1
				elif cols.size() > 1:
					overlay = "colore"
					overlay_dati = {"t": "cubo", "c": c, "cols": cols}
				else:
					_banner(_perche_no_cubo(g, c))
			"disco":
				for k in S["pend"].get("dischi_altrove", []):
					if Regole.disco_lecito(S, int(k), c):
						_manda({"t": "disco", "g": g, "k": int(k), "c": c})
						sel = -1
						break
				if sel >= 0:
					_banner("Qui non puoi mettere il disco: serve una casella possibile per il tuo indizio, senza cubi e senza tuoi pezzi.")
	sporco = true

func _perche_no_cubo(g: int, c: int) -> String:
	if Regole.cubo_in(S, c):
		return "C'è già un cubo in %s: le caselle con un cubo sono fuori gioco." % Regole.nome_cella(c)
	for k in Regole.colori_di(S, g):
		if not Regole.pezzo_di(S, k, c).is_empty():
			return "Hai già un tuo pezzo in %s." % Regole.nome_cella(c)
	return "Secondo il tuo indizio la creatura PUÒ vivere in %s: un cubo sarebbe una bugia. Scegli una casella dove il tuo indizio dice «no» (evidenziate in giallo)." % Regole.nome_cella(c)

func _banner(t: String, durata := 4.0) -> void:
	banner = t
	banner_t = durata
	sporco = true

# ============================================================================ consiglio (partita guidata)

func _consiglio() -> void:
	if not _io_decido():
		return
	var g := Regole.attore(S)
	var m := IA.scegli(S, 2)
	consiglio_m = m
	match m.get("t", ""):
		"cubo":
			consiglio = "Metti il cubo in [b]%s[/b] (%s): lì molti indizi diversi direbbero «no», così gli altri capiscono poco del tuo." % [Regole.nome_cella(int(m["c"])), Regole.descrivi_cella(S, int(m["c"])).to_lower()]
		"disco":
			consiglio = "Metti il disco in [b]%s[/b]: è compatibile con molti indizi, rivela poco." % Regole.nome_cella(int(m["c"]))
		"domanda":
			consiglio = "Chiedi a [b]%s[/b] in [b]%s[/b] (%s): qualunque cosa risponda, elimina molte delle possibilità rimaste." % [Regole.nome(S, int(m["b"])), Regole.nome_cella(int(m["c"])), Regole.descrivi_cella(S, int(m["c"])).to_lower()]
		"ricerca":
			consiglio = "Cerca in [b]%s[/b]: secondo i pezzi sulla mappa e il tuo indizio è la casella più probabile." % Regole.nome_cella(int(m["c"]))
		"rispondi":
			consiglio = "Scegli il colore del cubo che rivela meno."
		_:
			consiglio = "Nessun consiglio disponibile."
	if m.has("c"):
		sel = int(m["c"])
	_banner(consiglio, 9.0)
	sporco = true

# ============================================================================ replay continuo

func _avvia_replay() -> void:
	var D := S.duplicate(true)
	D["pezzi"] = []
	replay = {"D": D, "i": 0, "t": 0.0, "eventi": S["reg"].duplicate(true), "testo": "Inizio della partita"}
	overlay = ""
	mappa2d.lampeggio = {}
	mappa2d.segnaposto = -1
	mappa3d.segnaposto = -1
	_mostra_stato(D)
	sporco = true

func _mostra_stato(D: Dictionary) -> void:
	mappa2d.imposta(D)
	mappa3d.imposta(D)

func _passo_replay(d: float) -> void:
	replay["t"] = float(replay["t"]) - d
	if float(replay["t"]) > 0.0:
		return
	var ev: Array = replay["eventi"]
	var D: Dictionary = replay["D"]
	while int(replay["i"]) < ev.size():
		var e: Dictionary = ev[int(replay["i"])]
		replay["i"] = int(replay["i"]) + 1
		match e["t"]:
			"pezzo":
				var p := {"c": int(e["c"]), "k": int(e["k"]), "cubo": bool(e["cubo"]), "n": D["pezzi"].size()}
				D["pezzi"].append(p)
				mappa2d.lampeggio[p["n"]] = Time.get_ticks_msec() / 1000.0
				replay["testo"] = "%s: %s in %s" % [Regole.nome_colore(S, int(e["k"])), "cubo" if e["cubo"] else "disco", Regole.nome_cella(int(e["c"]))]
				replay["t"] = 0.32
				_mostra_stato(D)
				sporco = true
				return
			"domanda":
				mappa2d.segnaposto = int(e["c"])
				mappa3d.segnaposto = int(e["c"])
				replay["testo"] = "%s chiede a %s in %s" % [Regole.nome(S, int(e["g"])), Regole.nome(S, int(e["b"])), Regole.nome_cella(int(e["c"]))]
				replay["t"] = 0.25
				_mostra_stato(D)
				sporco = true
				return
			"ricerca":
				mappa2d.segnaposto = int(e["c"])
				mappa3d.segnaposto = int(e["c"])
				replay["testo"] = "%s cerca in %s" % [Regole.nome(S, int(e["g"])), Regole.nome_cella(int(e["c"]))]
				replay["t"] = 0.25
				_mostra_stato(D)
				sporco = true
				return
			"vittoria":
				replay["testo"] = "%s trova la creatura in %s!" % [Regole.nome(S, int(e["g"])), Regole.nome_cella(int(e["c"]))]
				mappa2d.evidenzia = {int(e["c"]): ORO2}
				mappa3d.evidenzia = {int(e["c"]): ORO2}
	# fine del replay
	replay["t"] = 999.0
	sporco = true

func _chiudi_replay() -> void:
	replay = {}
	mappa2d.segnaposto = -1
	mappa3d.segnaposto = -1
	mappa2d.imposta(S)
	mappa3d.imposta(S)
	overlay = "fine"
	sporco = true

# ============================================================================ disegno dell'interfaccia

func _ridisegna() -> void:
	for n in radice.get_children():
		n.queue_free()
	var w := size.x
	var h := size.y
	var in_partita := schermo == "partita"
	mappa2d.visible = in_partita and not vista3d
	mappa3d.visible = in_partita and vista3d
	match schermo:
		"menu":
			_menu(w, h)
		"nuova":
			_schermo_nuova(w, h)
		"sala":
			_sala(w, h)
		"entra":
			_entra(w, h)
		"partita":
			_partita(w, h)
	if overlay != "":
		_overlay(w, h)
	if banner != "":
		var bw := minf(w - 40, 900.0)
		var p := _pan(radice, (w - bw) / 2, h - 120, bw, 84, Color(0.08, 0.09, 0.06, 0.96), ORO, 2, 10)
		var l := _rtl(p, 16, 8, bw - 32, 70, banner, 19)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE

# ---------------------------------------------------------------- elementi

func _stile(sf: Color, bordo: Color, spess: int, rag: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = sf
	s.border_color = bordo
	s.set_border_width_all(spess)
	s.set_corner_radius_all(rag)
	return s

func _pan(padre: Control, x: float, y: float, w: float, h: float, sf: Color, bordo: Color, spess := 2, rag := 8) -> Panel:
	var p := Panel.new()
	p.position = Vector2(x, y)
	p.size = Vector2(w, h)
	p.add_theme_stylebox_override("panel", _stile(sf, bordo, spess, rag))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	padre.add_child(p)
	return p

func _lab(padre: Control, x: float, y: float, w: float, testo: String, dim := 20, col := AVORIO, f: Font = null, allinea := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = testo
	l.position = Vector2(x, y)
	l.size = Vector2(w, dim * 1.4)
	l.custom_minimum_size = Vector2(w, 0)
	l.add_theme_font_size_override("font_size", dim)
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_override("font", f if f else font_b)
	l.horizontal_alignment = allinea
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(l)
	return l

func _rtl(padre: Control, x: float, y: float, w: float, h: float, testo: String, dim := 19, col := AVORIO) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.position = Vector2(x, y)
	r.size = Vector2(w, h)
	r.custom_minimum_size = Vector2(w, 10)
	r.scroll_active = false
	r.fit_content = false
	r.add_theme_font_size_override("normal_font_size", dim)
	r.add_theme_font_size_override("bold_font_size", dim)
	r.add_theme_font_size_override("italics_font_size", dim)
	r.add_theme_font_override("normal_font", font_b)
	r.add_theme_font_override("bold_font", font_m)
	r.add_theme_color_override("default_color", col)
	r.text = testo
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	padre.add_child(r)
	return r

func _btn(padre: Control, x: float, y: float, w: float, h: float, testo: String, cb: Callable, sf := PANNELLO2, dim := 20, attivo := true, bordo := ORO) -> Button:
	var b := Button.new()
	b.text = testo
	b.position = Vector2(x, y)
	b.size = Vector2(w, h)
	b.custom_minimum_size = Vector2(w, h)
	b.clip_text = true
	b.add_theme_font_override("font", font_m)
	b.add_theme_font_size_override("font_size", dim)
	b.add_theme_color_override("font_color", AVORIO)
	b.add_theme_color_override("font_hover_color", ORO2)
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.5, 0.45))
	b.add_theme_stylebox_override("normal", _stile(sf, bordo, 2, 8))
	b.add_theme_stylebox_override("hover", _stile(sf.lightened(0.12), ORO2, 2, 8))
	b.add_theme_stylebox_override("pressed", _stile(sf.darkened(0.2), ORO2, 2, 8))
	b.add_theme_stylebox_override("disabled", _stile(sf.darkened(0.35), Color(0.35, 0.33, 0.28), 2, 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.disabled = not attivo
	b.pressed.connect(func():
		rete.suono("tocca")
		cb.call())
	padre.add_child(b)
	return b

func _quadratino(padre: Control, x: float, y: float, lato: float, col: Color, cubo: bool) -> void:
	var c := _Pezzo.new()
	c.position = Vector2(x, y)
	c.size = Vector2(lato, lato)
	c.colore = col
	c.cubo = cubo
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(c)

class _Pezzo extends Control:
	var colore := Color.WHITE
	var cubo := true
	func _draw() -> void:
		var s := size.x
		if cubo:
			draw_rect(Rect2(Vector2(2, 2), Vector2(s - 4, s - 4)), colore)
			draw_rect(Rect2(Vector2(2, 2), Vector2(s - 4, s - 4)), Color(0.05, 0.05, 0.05), false, 2.0)
		else:
			draw_circle(Vector2(s / 2, s / 2), s / 2 - 2, colore)
			draw_arc(Vector2(s / 2, s / 2), s / 2 - 2, 0, TAU, 24, Color(0.05, 0.05, 0.05), 2.0, true)

# ---------------------------------------------------------------- menu

func _sfondo(w: float, h: float) -> void:
	var tr := TextureRect.new()
	tr.texture = load("res://assets/img/copertina.webp")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.position = Vector2.ZERO
	tr.size = Vector2(w, h)
	tr.modulate = Color(0.45, 0.45, 0.42)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radice.add_child(tr)

func _menu(w: float, h: float) -> void:
	_sfondo(w, h)
	var pw := minf(560.0, w - 40)
	var x := (w - pw) / 2
	var y := maxf(30.0, h * 0.08)
	_lab(radice, 0, y, w, "CRYPTID", int(minf(110, w / 7)), ORO2, font_t, HORIZONTAL_ALIGNMENT_CENTER)
	y += minf(110, w / 7) * 1.35
	_lab(radice, 0, y, w, "deduzione e onesto depistaggio", 26, AVORIO, font_s, HORIZONTAL_ALIGNMENT_CENTER)
	y += 64
	var bh := 62.0
	if salvato != "":
		_btn(radice, x, y, pw, bh, "Riprendi la partita", _riprendi, VERDE, 24)
		y += bh + 14
	_btn(radice, x, y, pw, bh, "Nuova partita", func():
		schermo = "nuova"
		sporco = true, ROSSO, 24)
	y += bh + 14
	_btn(radice, x, y, pw, bh, "Tutorial passo passo", _avvia_tutorial, PANNELLO2, 22)
	y += bh + 14
	_btn(radice, x, y, pw, bh, "Regolamento", func():
		overlay = "regole"
		sporco = true, PANNELLO2, 22)
	y += bh + 14
	_btn(radice, x, y, pw, bh, "Entra in una partita online (codice)", func():
		schermo = "entra"
		sporco = true, PANNELLO2, 22)
	_lab(radice, 0, h - 40, w, "Gioco di Ruth Veevers e Hal Duncan, illustrazioni di Kwanchai Moriya (Osprey Games). Versione digitale per la ludoteca.", 16, GRIGIO, font_b, HORIZONTAL_ALIGNMENT_CENTER)

const TIPI_LOCALE := ["umano", "ia0", "ia1", "ia2"]
const TIPI_ONLINE := ["casa", "ia0", "ia1", "ia2"]
const TIPI_TV := ["telefono", "ia0", "ia1", "ia2"]

func _nome_tipo(p: Dictionary) -> String:
	match p["tipo"]:
		"umano":
			return "Umano"
		"casa":
			return "Online (da casa)"
		"telefono":
			return "Telefono"
	return "Computer " + ["facile", "normale", "esperto"][int(p.get("livello", 1))]

func _cod_tipo(p: Dictionary) -> String:
	return "ia%d" % int(p.get("livello", 1)) if p["tipo"] == "ia" else p["tipo"]

func _cicla_tipo(i: int) -> void:
	var l: Array = TIPI_LOCALE if modo == "locale" else TIPI_ONLINE if modo == "online" else TIPI_TV
	var p: Dictionary = posti_cfg[i]
	var j := l.find(_cod_tipo(p))
	var nuovo: String = l[(j + 1) % l.size()]
	if i == 0 and modo != "locale":
		nuovo = "umano"
	if nuovo.begins_with("ia"):
		p["tipo"] = "ia"
		p["livello"] = int(nuovo.substr(2))
	else:
		p["tipo"] = nuovo
	sporco = true

func _nomi_ia() -> Array:
	return ["Ada", "Bruno", "Carla", "Dario", "Elsa"]

func _schermo_nuova(w: float, h: float) -> void:
	_sfondo(w, h)
	var pw := minf(980.0, w - 30)
	var ph := minf(860.0, h - 30)
	var x0 := (w - pw) / 2
	var y0 := (h - ph) / 2
	var p := _pan(radice, x0, y0, pw, ph, Color(0.07, 0.08, 0.06, 0.97), ORO, 2, 12)
	_lab(p, 0, 14, pw, "Nuova partita", 40, ORO2, font_t, HORIZONTAL_ALIGNMENT_CENTER)
	var y := 82.0
	var x := 30.0
	var cw := pw - 60
	# modo
	_lab(p, x, y, 300, "Dove si gioca", 22, ORO2, font_s)
	y += 34
	var modi := [["locale", "Su questo dispositivo"], ["online", "Online con un link"], ["tv", "TV e telefoni"]]
	var mw := (cw - 20) / 3
	for i in 3:
		var m: String = modi[i][0]
		_btn(p, x + i * (mw + 10), y, mw, 50, modi[i][1], func():
			modo = m
			_adatta_posti()
			sporco = true, VERDE if modo == m else PANNELLO2, 20)
	y += 64
	var spieg := {"locale": "Tutti davanti allo stesso schermo, con avversari del computer. Se ci sono più umani, il dispositivo si passa di mano e l'indizio resta coperto.",
		"online": "Crei una stanza e mandi il link agli amici: ognuno gioca dal suo computer, tablet o telefono, con il suo indizio segreto.",
		"tv": "La mappa sulla TV (o su un monitor); ogni giocatore inquadra il QR code e sul telefono vede il suo indizio, sceglie le mosse e conferma le risposte."}
	_rtl(p, x, y, cw, 54, spieg[modo], 18, GRIGIO)
	y += 62
	# posti
	_lab(p, x, y, 400, "Cercatori (da 2 a 5)", 22, ORO2, font_s)
	_btn(p, x + cw - 250, y - 4, 120, 40, "- Togli", func():
		if posti_cfg.size() > 2:
			posti_cfg.pop_back()
		sporco = true, PANNELLO2, 18, posti_cfg.size() > 2)
	_btn(p, x + cw - 120, y - 4, 120, 40, "+ Aggiungi", func():
		if posti_cfg.size() < 5:
			var nomi := _nomi_ia()
			posti_cfg.append({"nome": nomi[posti_cfg.size() % nomi.size()], "tipo": "ia", "livello": 1})
		sporco = true, PANNELLO2, 18, posti_cfg.size() < 5)
	y += 46
	for i in posti_cfg.size():
		var pc: Dictionary = posti_cfg[i]
		var riga := _pan(p, x, y, cw, 52, PANNELLO, Color(0.3, 0.32, 0.24), 1, 8)
		_quadratino(riga, 12, 12, 28, Dati.COLORI[i], false)
		var le := LineEdit.new()
		le.text = pc["nome"]
		le.max_length = 14
		le.position = Vector2(54, 6)
		le.size = Vector2(minf(300, cw * 0.38), 40)
		le.add_theme_font_size_override("font_size", 20)
		var ii := i
		le.text_changed.connect(func(t): posti_cfg[ii]["nome"] = t)
		riga.add_child(le)
		var bw := minf(300, cw * 0.4)
		_btn(riga, cw - bw - 10, 6, bw, 40, _nome_tipo(pc), func(): _cicla_tipo(ii), PANNELLO2, 19)
		y += 58
	if posti_cfg.size() == 2:
		_rtl(p, x, y, cw, 30, "In due si usa la variante ufficiale: ognuno ha due indizi e due colori.", 17, GRIGIO)
	y += 36
	# tipo di gioco
	_lab(p, x, y, 300, "Gioco", 22, ORO2, font_s)
	_btn(p, x + 120, y - 6, 220, 44, "Normale", func():
		avanzato = false
		sporco = true, VERDE if not avanzato else PANNELLO2, 19)
	_btn(p, x + 350, y - 6, 340, 44, "Avanzato (indizi con il NON)", func():
		avanzato = true
		sporco = true, VERDE if avanzato else PANNELLO2, 19)
	y += 52
	_lab(p, x, y, 300, "Deduzione", 22, ORO2, font_s)
	var ded := ["Spenta", "Dai pezzi", "Completa"]
	for i in 3:
		var ii := i
		_btn(p, x + 120 + i * 190, y - 6, 180, 44, ded[i], func():
			aiuto_ded = ii
			_salva_impostazioni()
			sporco = true, VERDE if aiuto_ded == i else PANNELLO2, 19)
	y += 50
	_rtl(p, x, y, cw, 52, "«Dai pezzi»: il Taccuino esclude gli indizi contraddetti da dischi e cubi e sbiadisce le caselle impossibili. «Completa»: usa anche le garanzie del gioco (indizi diversi, una sola casella, ogni indizio serve) e trova molto di più.", 16, GRIGIO)
	_btn(p, x, ph - 74, 220, 56, "Indietro", func():
		schermo = "menu"
		sporco = true, PANNELLO2, 22)
	var etichetta := "Inizia" if modo == "locale" else "Crea la stanza"
	_btn(p, pw - 30 - 300, ph - 74, 300, 56, etichetta, func():
		for q in posti_cfg:
			if str(q["nome"]).strip_edges() == "":
				q["nome"] = "Cercatore"
		rete.salva("cryptid_nome", str(posti_cfg[0]["nome"]))
		if modo == "locale":
			_nuova_partita()
		else:
			_crea_stanza(), ROSSO, 24)

func _adatta_posti() -> void:
	for i in posti_cfg.size():
		var p: Dictionary = posti_cfg[i]
		if i == 0:
			p["tipo"] = "umano" if modo != "tv" else "telefono"
			if modo == "tv":
				p["nome"] = "Cercatore 1"
			elif p["nome"].begins_with("Cercatore"):
				p["nome"] = "Stefano"
			continue
		if p["tipo"] in ["umano", "casa", "telefono"]:
			p["tipo"] = "umano" if modo == "locale" else "casa" if modo == "online" else "telefono"

# ---------------------------------------------------------------- sala d'attesa online / TV

func _sala(w: float, h: float) -> void:
	_sfondo(w, h)
	var pw := minf(1200.0, w - 30)
	var ph := minf(880.0, h - 30)
	var x0 := (w - pw) / 2
	var y0 := (h - ph) / 2
	var p := _pan(radice, x0, y0, pw, ph, Color(0.07, 0.08, 0.06, 0.97), ORO, 2, 12)
	_lab(p, 0, 14, pw, "Stanza " + (rete.codice if rete.codice != "" else "..."), 40, ORO2, font_t, HORIZONTAL_ALIGNMENT_CENTER)
	var y := 80.0
	if not rete.web:
		_rtl(p, 30, y, pw - 60, 60, "Il gioco online funziona nella versione web (nel browser).", 20)
	elif modo == "online":
		_rtl(p, 30, y, pw - 60, 60, "Manda questo link agli altri cercatori: [b]%s[/b]" % rete.url_casa, 20)
		_btn(p, pw - 250, y + 54, 220, 44, "Copia il link", func():
			rete.copia(rete.url_casa)
			_banner("Link copiato."), PANNELLO2, 19)
		y += 110
	else:
		_rtl(p, 30, y, pw - 60, 60, "Ogni cercatore inquadra il QR code del suo posto con il telefono (oppure apre [b]%s[/b] e scrive il codice %s)." % [rete.url_tel.get_slice("?", 0), rete.codice], 19)
		y += 70
	var telefoni := []
	for i in posti_cfg.size():
		if posti_cfg[i]["tipo"] in ["telefono", "casa"]:
			telefoni.append(i)
	var qs := minf(200.0, (pw - 60) / maxf(telefoni.size(), 1) - 30)
	var xx := 30.0
	for i in posti_cfg.size():
		var pc: Dictionary = posti_cfg[i]
		var preso := stanza_posti.has(i)
		var col: Color = Dati.COLORI[i]
		if pc["tipo"] in ["telefono", "casa"]:
			var bw := qs + 20
			var b := _pan(p, xx, y, bw, qs + 110, PANNELLO, col, 3, 10)
			_lab(b, 0, 6, bw, pc["nome"] if preso else "Posto " + Dati.NOMI_COLORI[i], 20, AVORIO, font_m, HORIZONTAL_ALIGNMENT_CENTER)
			if modo == "tv" and rete.url_tel != "":
				_qr(b, rete.url_tel + "&p=%d" % i, 10, 40, qs)
			elif modo == "online":
				_lab(b, 0, 60, bw, "in attesa..." if not preso else "collegato", 18, GRIGIO, font_b, HORIZONTAL_ALIGNMENT_CENTER)
			_lab(b, 0, qs + 70, bw, "pronto" if preso else "libero", 18, C_SI if preso else GRIGIO, font_m, HORIZONTAL_ALIGNMENT_CENTER)
			xx += bw + 14
	y += qs + 130
	var nomi := []
	for i in posti_cfg.size():
		if posti_cfg[i]["tipo"] == "ia" or posti_cfg[i]["tipo"] == "umano":
			nomi.append("%s (%s)" % [posti_cfg[i]["nome"], _nome_tipo(posti_cfg[i]).to_lower()])
	if not nomi.is_empty():
		_rtl(p, 30, y, pw - 60, 40, "Al tavolo anche: " + ", ".join(nomi), 18, GRIGIO)
	var pronti := true
	for i in telefoni:
		if not stanza_posti.has(i):
			pronti = false
	_btn(p, 30, ph - 74, 220, 56, "Annulla", func():
		schermo = "nuova"
		sporco = true, PANNELLO2, 22)
	_btn(p, pw - 330, ph - 74, 300, 56, "Inizia la partita" if pronti else "Inizia (posti liberi al computer)", func():
		for i in posti_cfg.size():
			if posti_cfg[i]["tipo"] in ["telefono", "casa"] and not stanza_posti.has(i):
				posti_cfg[i]["tipo"] = "ia"
				posti_cfg[i]["livello"] = 1
		_nuova_partita(), ROSSO, 20)

func _qr(padre: Control, testo: String, x: float, y: float, lato: float) -> void:
	var bits := rete.qr(testo)
	_pan(padre, x - 6, y - 6, lato + 12, lato + 12, Color.WHITE, Color(0, 0, 0, 0), 0, 4)
	if bits == "":
		return
	var n := int(round(sqrt(bits.length())))
	var img := Image.create(n, n, false, Image.FORMAT_L8)
	for yy in n:
		for xx in n:
			img.set_pixel(xx, yy, Color.BLACK if bits[yy * n + xx] == "1" else Color.WHITE)
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.position = Vector2(x, y)
	tr.size = Vector2(lato, lato)
	padre.add_child(tr)

# ---------------------------------------------------------------- entrare in una stanza (da casa)

func _entra(w: float, h: float) -> void:
	_sfondo(w, h)
	var pw := minf(620.0, w - 30)
	var ph := 470.0
	var p := _pan(radice, (w - pw) / 2, (h - ph) / 2, pw, ph, Color(0.07, 0.08, 0.06, 0.97), ORO, 2, 12)
	_lab(p, 0, 16, pw, "Partita online", 36, ORO2, font_t, HORIZONTAL_ALIGNMENT_CENTER)
	var nome := LineEdit.new()
	nome.placeholder_text = "Il tuo nome"
	nome.text = ospite_nome
	nome.max_length = 14
	nome.position = Vector2(40, 100)
	nome.size = Vector2(pw - 80, 52)
	nome.add_theme_font_size_override("font_size", 24)
	nome.text_changed.connect(func(t): ospite_nome = t)
	p.add_child(nome)
	var cod := LineEdit.new()
	cod.placeholder_text = "CODICE"
	cod.text = ospite_codice
	cod.max_length = 4
	cod.position = Vector2(40, 170)
	cod.size = Vector2(pw - 80, 52)
	cod.add_theme_font_size_override("font_size", 28)
	cod.alignment = HORIZONTAL_ALIGNMENT_CENTER
	cod.text_changed.connect(func(t): ospite_codice = t.to_upper())
	p.add_child(cod)
	_rtl(p, 40, 240, pw - 80, 60, ("[color=#ff9a8a]%s[/color]" % ospite_stato) if ospite_stato != "" and ospite_stato != "seduto" else "Scrivi il tuo nome e il codice di 4 lettere della stanza.", 18, GRIGIO)
	_btn(p, 40, ph - 90, 200, 56, "Indietro", func():
		schermo = "menu"
		sporco = true, PANNELLO2, 22)
	_btn(p, pw - 280, ph - 90, 240, 56, "Entra", func():
		if ospite_nome.strip_edges() == "" or ospite_codice.length() != 4:
			ospite_stato = "Servono il nome e il codice di 4 lettere."
			sporco = true
			return
		rete.salva("cryptid_nome", ospite_nome)
		ospite = true
		ospite_stato = "Mi collego..."
		rete.entra(ospite_codice, ospite_nome.strip_edges(), -1)
		sporco = true, ROSSO, 24)
	if ospite and ospite_stato == "seduto" and S.is_empty():
		_rtl(p, 40, 300, pw - 80, 60, "Sei nella stanza: aspetta che chi l'ha creata cominci la partita.", 19, C_SI)

# ---------------------------------------------------------------- il tavolo

const DESTRA := 410.0
const ALTO := 64.0

func _partita(w: float, h: float) -> void:
	if S.is_empty():
		schermo = "menu"
		sporco = true
		return
	var stretta := w < 1000.0 and h <= w * 1.05
	var verticale := h > w * 1.05
	var dw := DESTRA if not stretta else minf(360.0, w * 0.42)
	var mw := w - dw
	var mh := h - ALTO
	var mapw := mw
	var maph := mh
	if verticale:
		maph = (h - ALTO) * 0.56
		mapw = w
	for m in [mappa2d, mappa3d]:
		m.position = Vector2(0, ALTO)
		m.size = Vector2(mapw, maph)
		m.sbiadisci = sbiadisci * 0.92
	_evidenzia()
	mappa2d.selezionata = sel
	mappa3d.selezionata = sel
	if replay.is_empty():
		var seg := -1
		if not S["pend"].is_empty():
			seg = int(S["pend"].get("c", -1))
		mappa2d.segnaposto = seg
		mappa3d.segnaposto = seg
		mappa2d.imposta(S)
		mappa3d.imposta(S)
	mappa2d.queue_redraw()
	mappa3d.aggiorna()
	# cursore della trasparenza delle caselle escluse, sopra la mappa
	if aiuto_ded > 0 and replay.is_empty():
		var cp := _pan(radice, 10, ALTO + 10, 360, 50, Color(0.07, 0.08, 0.06, 0.88), ORO, 1, 8)
		_lab_trasp = _lab(cp, 12, 12, 140, "Esclusi: %d%%" % int(round(sbiadisci * 100)), 18, AVORIO, font_m)
		var sl := HSlider.new()
		sl.min_value = 0
		sl.max_value = 100
		sl.step = 1
		sl.value = round(sbiadisci * 100)
		sl.position = Vector2(140, 14)
		sl.size = Vector2(205, 24)
		sl.custom_minimum_size = Vector2(205, 24)
		sl.tooltip_text = "0 = le caselle escluse restano come le altre, 100 = diventano trasparenti del tutto"
		sl.value_changed.connect(func(v): _imposta_trasparenza(v / 100.0))
		cp.add_child(sl)
	# barra in alto
	var top := _pan(radice, 0, 0, w, ALTO, PANNELLO, Color(0, 0, 0, 0), 0, 0)
	top.add_theme_stylebox_override("panel", _stile(PANNELLO, ORO, 0, 0))
	_lab(top, 16, 8, 200, "CRYPTID", 34, ORO2, font_t)
	var bx := w - 10.0
	var bottoni := [["Menu", func():
		overlay = "menu_partita"
		sporco = true], ["Regole", func():
		overlay = "regole"
		sporco = true], ["3D" if not vista3d else "2D", func():
		vista3d = not vista3d
		_salva_impostazioni()
		sporco = true], ["Centra", func():
		mappa2d.adatta()
		mappa3d.adatta()]]
	if not stretta:
		bottoni.append(["Aiuto", func():
			overlay = "aiuto"
			sporco = true])
	for b in bottoni:
		var bw := 96.0 if not stretta else 74.0
		bx -= bw + 8
		_btn(top, bx, 10, bw, 44, b[0], b[1], PANNELLO2, 19)
	_lab(top, 200, 18, bx - 210, _testo_stato(), 22, AVORIO, font_m)
	# pannello a destra
	var p: Panel
	if verticale:
		p = _pan(radice, 0, ALTO + maph, w, h - ALTO - maph, Color(0.075, 0.085, 0.065), Color(0.28, 0.3, 0.22), 0, 0)
		_pannello_destro(p, w, h - ALTO - maph)
		mw = w
	else:
		p = _pan(radice, mw, ALTO, dw, mh, Color(0.075, 0.085, 0.065), Color(0.28, 0.3, 0.22), 0, 0)
		_pannello_destro(p, dw, mh)
	# tutorial
	if tutorial >= 0:
		_riquadro_tutorial(mw, h)
	if not replay.is_empty():
		var rp := _pan(radice, 20, h - 100, mw - 40, 80, Color(0.07, 0.08, 0.06, 0.95), ORO, 2, 10)
		_lab(rp, 20, 22, mw - 330, str(replay["testo"]), 24, AVORIO, font_m)
		_btn(rp, mw - 300, 16, 120, 48, "Da capo", _avvia_replay, PANNELLO2, 20)
		_btn(rp, mw - 170, 16, 120, 48, "Chiudi", _chiudi_replay, ROSSO, 20)
	if passa_a >= 0:
		_passa(w, h)

func _testo_stato() -> String:
	if not replay.is_empty():
		return "Replay della partita"
	var f: String = S["fase"]
	var a := Regole.attore(S)
	var chi := Regole.nome(S, a) if a >= 0 else ""
	var io := _io_decido()
	match f:
		"condivisione":
			return ("Condivisione iniziale: metti un cubo dove il tuo indizio dice «no»" if io else "Condivisione iniziale: %s mette un cubo" % chi)
		"turno":
			return ("Il tuo turno: tocca una casella per chiedere o cercare" if io else "Turno di %s" % chi)
		"cubo":
			return ("Ti hanno risposto con un cubo: metti anche tu un cubo" if io else "%s deve mettere un cubo" % chi)
		"disco":
			return ("Avevi già un disco lì: mettine uno in un'altra casella possibile" if io else "%s sposta un disco" % chi)
		"risposta":
			var p: Dictionary = S["pend"]
			return "%s risponde a %s su %s..." % [chi, Regole.nome(S, int(p["g"])), Regole.nome_cella(int(p["c"]))]
		"fine":
			return "%s ha trovato la creatura!" % Regole.nome(S, int(S["vinc"]))
	return ""

func _evidenzia() -> void:
	var ev := {}
	if tutorial >= 0 and tutorial < Guida.lezioni().size():
		ev = _evid_tutorial(str(Guida.lezioni()[tutorial].get("evid", "")))
	if ev.is_empty() and _io_decido() and not (tutorial >= 0 and tutorial < 5):
		var g := Regole.attore(S)
		match S["fase"]:
			"condivisione", "cubo":
				for c in Regole.celle_cubo(S, g):
					ev[c] = C_CUBO
			"disco":
				for m in Regole.mosse_disco(S):
					ev[int(m["c"])] = C_DISCO
	if not replay.is_empty():
		return
	mappa2d.evidenzia = ev
	mappa3d.evidenzia = ev

func _evid_tutorial(tipo: String) -> Dictionary:
	var ev := {}
	var celle := Regole.celle(S)
	match tipo:
		"terreni":
			var visti := {}
			for c in Regole.NC:
				var t: String = celle[c]["t"]
				if not visti.has(t) and c % 7 == 3:
					visti[t] = true
					ev[c] = ORO2
		"animali":
			for c in Regole.NC:
				if celle[c]["a"] != "N" or celle[c]["st"] != "N":
					ev[c] = ORO2
		"distanza":
			var c0 := Regole.cella(5, 4)
			for c in Regole.NC:
				if Regole.distanza(c, c0) <= 1:
					ev[c] = ORO2
		"indizio":
			if vista >= 0:
				for c in Regole.NC:
					if Regole.vero(S, Regole.colori_di(S, vista)[0], c):
						ev[c] = C_SI
		"cubo":
			if _io_decido() and S["fase"] in ["condivisione", "cubo"]:
				for c in Regole.celle_cubo(S, Regole.attore(S)):
					ev[c] = C_CUBO
	return ev

func _riquadro_tutorial(mw: float, h: float) -> void:
	var L: Array = Guida.lezioni()
	if tutorial >= L.size():
		return
	var l: Dictionary = L[tutorial]
	var tw := minf(640.0, mw - 30)
	var th := 210.0
	var p := _pan(radice, 14, h - th - 14, tw, th, Color(0.9, 0.86, 0.75, 0.97), INCHIOSTRO, 3, 10)
	_lab(p, 18, 10, tw - 140, "Lezione %d di %d - %s" % [tutorial + 1, L.size(), l["titolo"]], 21, INCHIOSTRO, font_s)
	_rtl(p, 18, 44, tw - 36, th - 100, str(l["testo"]), 18, INCHIOSTRO)
	var att: String = l["attende"]
	if att == "avanti" or (att == "taccuino" and tut_taccuino):
		_btn(p, tw - 170, th - 54, 150, 44, "Avanti" if tutorial < L.size() - 1 else "Fine", func():
			tutorial += 1
			sporco = true, VERDE, 20)
	else:
		var cosa := {"cubo": "Metti il cubo sulla mappa", "domanda": "Fai una domanda", "ricerca": "Cerca quando sei pronto", "taccuino": "Apri il Taccuino"}
		_lab(p, 18, th - 46, tw - 200, cosa.get(att, ""), 18, ROSSO, font_m)
	_btn(p, tw - 130, 8, 112, 34, "Esci", func():
		tutorial = -1
		sporco = true, PANNELLO2, 16)

func _pannello_destro(p: Control, dw: float, mh: float) -> void:
	var due_col := dw > 900.0
	var x := 12.0
	var cw := dw - 24 if not due_col else (dw - 36) / 2
	var y := 10.0
	# --- il tuo indizio
	var ih := 116.0 if vista >= 0 and S["due"] else 92.0
	var carta := _pan(p, x, y, cw, ih, CARTA, INCHIOSTRO, 2, 6)
	if vista >= 0:
		var ks := Regole.colori_di(S, vista)
		_lab(carta, 12, 6, cw - 24, "Il tuo indizio" + (" (" + Regole.nome(S, vista) + ")" if _umani_locali() > 1 else ""), 18, INCHIOSTRO, font_s)
		if _umani_locali() > 1 and not indizio_aperto:
			_btn(carta, 12, 36, cw - 24, 46, "Tocca per vedere (tienilo segreto)", func():
				indizio_aperto = true
				sporco = true, Color("6d5b3a"), 18)
		else:
			var testi := []
			for k in ks:
				testi.append(("[color=#%s][b]%s:[/b][/color] " % [Dati.COLORI[k].darkened(0.25).to_html(false), Dati.NOMI_COLORI[k]] if S["due"] else "") + str(Dati.INDIZI[int(S["ind"][k])]["testo"]))
			_rtl(carta, 12, 34, cw - 24, ih - 38, "\n".join(testi), 18 if not S["due"] else 16, INCHIOSTRO)
	else:
		_lab(carta, 12, 6, cw - 24, "Indizi segreti", 18, INCHIOSTRO, font_s)
		_rtl(carta, 12, 34, cw - 24, ih - 38, "Ogni cercatore vede il suo indizio sul proprio telefono." if modo == "tv" else "Gli indizi saranno svelati a fine partita.", 17, INCHIOSTRO)
	y += ih + 10
	# --- la casella scelta e le azioni
	var ah := 222.0
	var az := _pan(p, x, y, cw, ah, PANNELLO, Color(0.32, 0.34, 0.25), 1, 8)
	_azioni(az, cw, ah)
	y += ah + 10
	if due_col:
		x = 24 + cw
		y = 10.0
	# --- i cercatori
	_lab(p, x, y, cw, "Cercatori", 20, ORO2, font_s)
	_btn(p, x + cw - 120, y - 4, 120, 34, "Taccuino", func():
		overlay = "taccuino"
		tut_taccuino = true
		sporco = true, PANNELLO2, 17)
	y += 34
	var rh := 50.0
	var a := Regole.attore(S)
	for g in int(S["n"]):
		var riga := _pan(p, x, y, cw, rh - 6, PANNELLO2 if g != a else Color("3b3a22"), ORO2 if g == a else Color(0.25, 0.27, 0.2), 2 if g == a else 1, 6)
		var ks := Regole.colori_di(S, g)
		var xx := 8.0
		for k in ks:
			_quadratino(riga, xx, 9, 24, Dati.COLORI[k], false)
			xx += 26
		var nome: String = Regole.nome(S, g)
		var tipo: String = S["gioc"][g]["tipo"]
		var suff := " (computer)" if tipo == "ia" else ""
		_lab(riga, xx + 6, 3, cw * 0.5, nome + suff, 18, AVORIO, font_m)
		var cubi := 0
		var dischi := 0
		for pz in S["pezzi"]:
			if int(S["ctrl"][int(pz["k"])]) == g:
				if pz["cubo"]:
					cubi += 1
				else:
					dischi += 1
		_lab(riga, xx + 6, 23, cw * 0.5, "%d dischi, %d cubi" % [dischi, cubi], 15, GRIGIO)
		var info := ""
		if g == vista:
			info = "sei tu"
		elif aiuto_ded > 0 and not A.is_empty():
			var tot := 0
			var certo := ""
			for k in ks:
				tot += A["poss"][k].size()
				if A["poss"][k].size() == 1:
					certo = "certo!"
			info = certo if certo != "" else "%d indizi possibili" % tot
		var bt := _btn(riga, cw - 150, 5, 142, rh - 16, info, func():
			taccuino_k = ks[0]
			overlay = "taccuino"
			tut_taccuino = true
			sporco = true, PANNELLO, 15, g != vista and aiuto_ded > 0, Color(0.3, 0.3, 0.24))
		y += rh
	# --- diario
	y += 4
	var dh := mh - y - 10
	if dh > 60:
		var dp := _pan(p, x, y, cw, dh, Color(0.06, 0.07, 0.05), Color(0.25, 0.27, 0.2), 1, 6)
		_lab(dp, 10, 4, cw - 120, "Diario", 18, ORO2, font_s)
		_btn(dp, cw - 104, 4, 96, 28, "Tutto", func():
			overlay = "diario"
			sporco = true, PANNELLO2, 15)
		_disegna_blocchi(dp, 6, 34, cw - 12, dh - 40, _blocchi_diario(), 1)

func _umani_locali() -> int:
	if ospite:
		return 1
	var n := 0
	for g in int(S["n"]):
		if S["gioc"][g]["tipo"] == "umano":
			n += 1
	return n

func _azioni(az: Control, cw: float, ah: float) -> void:
	var io := _io_decido()
	var f: String = S["fase"]
	if f == "fine":
		_lab(az, 12, 10, cw - 24, "Partita finita", 22, ORO2, font_s)
		_btn(az, 12, 50, cw - 24, 48, "Indizi e risultato", func():
			overlay = "fine"
			sporco = true, VERDE, 20)
		_btn(az, 12, 108, cw - 24, 48, "Replay della partita", _avvia_replay, PANNELLO2, 20)
		return
	if sel < 0:
		_lab(az, 12, 10, cw - 24, "Nessuna casella scelta", 20, ORO2, font_s)
		var t := "Tocca una casella della mappa."
		if io and f == "turno":
			t = "Tocca una casella per chiedere a un altro cercatore se la creatura può essere lì, oppure per cercarla."
		elif io and f in ["condivisione", "cubo"]:
			t = "Tocca una casella evidenziata in giallo: lì il tuo indizio dice «no» e puoi mettere un cubo."
		elif io and f == "disco":
			t = "Tocca una casella evidenziata in azzurro per mettere il disco."
		elif f == "risposta" and io:
			t = ""
		_rtl(az, 12, 44, cw - 24, 100, t, 18, GRIGIO)
	else:
		_lab(az, 12, 8, cw - 24, "Casella " + Regole.nome_cella(sel), 22, ORO2, font_s)
		_rtl(az, 12, 38, cw - 24, 30, Regole.descrivi_cella(S, sel), 17, AVORIO)
		var pz := Regole.pezzi_in(S, sel)
		var xx := 12.0
		for q in pz:
			_quadratino(az, xx, 68, 22, Dati.COLORI[int(q["k"])], bool(q["cubo"]))
			xx += 26
		if pz.is_empty():
			_lab(az, 12, 66, cw - 24, "nessun pezzo", 16, GRIGIO)
	var y := 98.0
	if f == "risposta" and io and S["pend"]["ris"]["cubo"].size() <= 1:
		var ris: Dictionary = S["pend"]["ris"]
		var g := Regole.attore(S)
		var si: bool = ris["cubo"].is_empty()
		_rtl(az, 12, y - 4, cw - 24, 60, "%s ti chiede se la creatura può essere in %s. Secondo il tuo indizio: [b]%s[/b]." % [Regole.nome(S, int(S["pend"]["g"])), Regole.nome_cella(int(S["pend"]["c"])), "sì, può essere qui" if si else "no, non può essere qui"], 16)
		_btn(az, 12, y + 58, cw - 24, 48, "Metti il disco" if si else "Metti il cubo", func(): _manda({"t": "rispondi", "g": g, "k": (-1 if si else int(ris["cubo"][0]))}), VERDE if si else ROSSO, 19)
		return
	if f == "risposta" and io:
		var ris: Dictionary = S["pend"]["ris"]
		var g := Regole.attore(S)
		_rtl(az, 12, y - 4, cw - 24, 60, "%s ti chiede se la creatura può essere in %s. Il tuo indizio dice di no per due colori: scegli quale cubo mettere." % [Regole.nome(S, int(S["pend"]["g"])), Regole.nome_cella(int(S["pend"]["c"]))], 16)
		var bw := (cw - 34) / 2
		var i := 0
		for k in ris["cubo"]:
			var kk := int(k)
			_btn(az, 12 + i * (bw + 10), y + 58, bw, 48, "Cubo " + Dati.NOMI_COLORI[kk], func(): _manda({"t": "rispondi", "g": g, "k": kk}), Dati.COLORI[kk].darkened(0.3), 18)
			i += 1
		return
	if io and f == "turno":
		var g := Regole.attore(S)
		if sel >= 0:
			var bers := Regole.bersagli(S, g, sel)
			if Regole.cubo_in(S, sel):
				_rtl(az, 12, y, cw - 24, 50, "C'è un cubo: questa casella è fuori gioco.", 17, GRIGIO)
			else:
				_lab(az, 12, y, 120, "Chiedi a:", 17, GRIGIO)
				var n := maxi(bers.size(), 1)
				var bw := (cw - 24 - (n - 1) * 6) / n
				var i := 0
				for b in bers:
					var bb := int(b)
					_btn(az, 12 + i * (bw + 6), y + 24, bw, 44, Regole.nome(S, bb), func():
						_manda({"t": "domanda", "g": g, "b": bb, "c": sel})
						sel = -1, Dati.COLORI[Regole.colori_di(S, bb)[0]].darkened(0.35), 17)
					i += 1
				if bers.is_empty():
					_lab(az, 110, y, cw - 130, "tutti hanno già risposto qui", 16, GRIGIO)
				var puo := Regole.ricerca_lecita(S, g, sel)
				_btn(az, 12, y + 76, cw - 140, 44, "Cerca qui" if puo else "Cerca: impossibile per te", func():
					_manda({"t": "ricerca", "g": g, "c": sel})
					sel = -1, ROSSO if puo else PANNELLO, 18, puo)
		_btn(az, cw - 120, y + 76, 108, 44, "Consiglio", _consiglio, PANNELLO2, 17)
	elif io and f in ["condivisione", "cubo", "disco"]:
		_btn(az, cw - 120, y + 76, 108, 44, "Consiglio", _consiglio, PANNELLO2, 17)
	elif not io and f != "fine":
		var a := Regole.attore(S)
		var t := ""
		if S["gioc"][a]["tipo"] == "ia":
			t = "%s sta pensando..." % Regole.nome(S, a)
		elif S["gioc"][a]["tipo"] in ["telefono", "casa"]:
			t = "Aspetto la mossa di %s..." % Regole.nome(S, a)
		_rtl(az, 12, y + 30, cw - 24, 60, t, 17, GRIGIO)

## il diario diviso per turni: {"tit", "g", "righe": [testo BBCode], "esito": "si"/"no"/"vinto"/""}
func _blocchi_diario() -> Array:
	var bl := []
	var cur := {}
	var giro := 0
	var primo := int(S["primo"])
	for e in S["reg"]:
		var g := int(e.get("g", -1))
		match e["t"]:
			"inizio":
				cur = {"tit": "Condivisione iniziale", "sot": "comincia %s, due cubi a testa" % Regole.nome(S, g), "g": -1, "righe": [], "esito": ""}
				bl.append(cur)
			"domanda", "ricerca":
				if g == primo or giro == 0:
					giro += 1
				cur = {"tit": "Giro %d - %s" % [giro, Regole.nome(S, g)], "sot": "", "g": g, "righe": [], "esito": ""}
				bl.append(cur)
				if e["t"] == "domanda":
					cur["righe"].append("Chiede a %s in [b]%s[/b] (%s)" % [_nome_col(int(e["b"])), Regole.nome_cella(int(e["c"])), Regole.descrivi_cella(S, int(e["c"])).to_lower()])
				else:
					cur["righe"].append("[color=#ffb070][b]Cerca la creatura in %s[/b][/color] (%s)" % [Regole.nome_cella(int(e["c"])), Regole.descrivi_cella(S, int(e["c"])).to_lower()])
					cur["sot"] = "ricerca"
			"pezzo":
				if cur.is_empty():
					continue
				var k := int(e["k"])
				var chi := "[color=#%s]%s[/color]" % [Dati.COLORI[k].lightened(0.15).to_html(false), Regole.nome_colore(S, k)]
				var cel := Regole.nome_cella(int(e["c"]))
				match str(e.get("m", "")):
					"condivisione":
						cur["righe"].append("%s: cubo in [b]%s[/b] (%s)" % [chi, cel, Regole.descrivi_cella(S, int(e["c"])).to_lower()])
					"risposta":
						if e["cubo"]:
							cur["righe"].append("%s: [b]cubo[/b] - non può essere qui" % chi)
							cur["esito"] = "no"
						else:
							cur["righe"].append("%s: disco - può essere qui" % chi)
							if cur["esito"] == "":
								cur["esito"] = "si"
					"ricerca":
						cur["righe"].append("%s mette il suo disco sulla casella cercata" % chi)
					"disco_altrove":
						cur["righe"].append("%s aveva già un disco lì: ne mette uno in [b]%s[/b]" % [chi, cel])
					"obbligo":
						cur["righe"].append("%s deve mettere un cubo: [b]%s[/b] (%s)" % [chi, cel, Regole.descrivi_cella(S, int(e["c"])).to_lower()])
			"passa":
				if not cur.is_empty():
					cur["righe"].append("%s ha già un disco lì: passa" % _nome_col(g))
			"vittoria":
				if not cur.is_empty():
					cur["righe"].append("[color=#f0d38a][b]Nessun cubo: %s trova la creatura![/b][/color]" % Regole.nome(S, g))
					cur["esito"] = "vinto"
	return bl

func _nome_col(g: int) -> String:
	var k: int = Regole.colori_di(S, g)[0]
	return "[color=#%s]%s[/color]" % [Dati.COLORI[k].lightened(0.15).to_html(false), Regole.nome(S, g)]

func _altezza_blocco(b: Dictionary, cw: float) -> float:
	var righe := 0
	for r in b["righe"]:
		righe += 1 + int(_lunghezza_visibile(r) * 8.2 / maxf(cw - 26, 100))
	return 30.0 + righe * 20.0 + 6.0

func _lunghezza_visibile(t: String) -> int:
	var re := RegEx.new()
	re.compile("\\[[^\\]]*\\]")
	return re.sub(t, "", true).length()

func _blocco(padre: Control, x: float, y: float, w: float, b: Dictionary, ultimo: bool) -> float:
	var hb := _altezza_blocco(b, w)
	var g := int(b["g"])
	var tinta: Color = Dati.COLORI[Regole.colori_di(S, g)[0]] if g >= 0 else ORO
	var sf := Color(0.14, 0.15, 0.11) if not ultimo else Color(0.22, 0.21, 0.13)
	var p := _pan(padre, x, y, w, hb, sf, ORO2 if ultimo else Color(0.27, 0.28, 0.21), 2 if ultimo else 1, 6)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fascia := _pan(p, 0, 0, 7, hb, tinta, Color(0, 0, 0, 0), 0, 3)
	fascia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var esiti := {"si": "  -  risposta: sì", "no": "  -  risposta: no", "vinto": "  -  TROVATA!"}
	var tit: String = b["tit"] + esiti.get(b["esito"], "")
	if b["esito"] == "no" and b["sot"] == "ricerca":
		tit = b["tit"] + "  -  ricerca fallita"
	_lab(p, 16, 4, w - 24, tit, 17, ORO2 if ultimo else AVORIO, font_m)
	if b["sot"] != "" and b["sot"] != "ricerca":
		_lab(p, 16 + minf(font_m.get_string_size(tit, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 10, w * 0.6), 6, w * 0.4 - 20, b["sot"], 14, GRIGIO)
	var r := _rtl(p, 16, 28, w - 24, hb - 30, "\n".join(b["righe"]), 15, Color(0.86, 0.84, 0.77))
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return hb

## disegna gli ultimi blocchi che entrano nello spazio, in ordine dall'alto in basso; l'ultimo è evidenziato
func _disegna_blocchi(padre: Control, x: float, y: float, w: float, h: float, bl: Array, _col: int) -> void:
	var scelti := []
	var tot := 0.0
	for i in range(bl.size() - 1, -1, -1):
		var hb := _altezza_blocco(bl[i], w) + 5
		if tot + hb > h and not scelti.is_empty():
			break
		scelti.push_front(bl[i])
		tot += hb
	var yy := y
	for i in scelti.size():
		yy += _blocco(padre, x, yy, w, scelti[i], i == scelti.size() - 1) + 5

func _righe_diario() -> Array:
	var r := []
	for e in S["reg"]:
		var s := ""
		var g := int(e.get("g", -1))
		match e["t"]:
			"inizio":
				s = "Comincia [b]%s[/b]. Condivisione iniziale: due cubi a testa." % Regole.nome(S, g)
			"via":
				s = "[color=#f0d38a]Primo turno di %s.[/color]" % Regole.nome(S, g)
			"domanda":
				s = "[b]%s[/b] chiede a [b]%s[/b] in %s" % [Regole.nome(S, g), Regole.nome(S, int(e["b"])), Regole.nome_cella(int(e["c"]))]
			"ricerca":
				s = "[color=#ff9a6a][b]%s[/b] cerca in %s![/color]" % [Regole.nome(S, g), Regole.nome_cella(int(e["c"]))]
			"pezzo":
				var k := int(e["k"])
				s = "   [color=#%s]%s[/color]: %s in %s" % [Dati.COLORI[k].to_html(false), Regole.nome_colore(S, k), "[b]cubo[/b]" if e["cubo"] else "disco", Regole.nome_cella(int(e["c"]))]
			"passa":
				s = "   %s ha già un disco lì: passa" % Regole.nome(S, g)
			"vittoria":
				s = "[color=#f0d38a][b]%s trova la creatura in %s![/b][/color]" % [Regole.nome(S, g), Regole.nome_cella(int(e["c"]))]
		if s != "":
			r.append(s)
	return r

func _passa(w: float, h: float) -> void:
	var p := _pan(radice, 0, 0, w, h, Color(0.05, 0.06, 0.04, 0.98), Color(0, 0, 0, 0), 0, 0)
	_lab(p, 0, h * 0.3, w, "Passa il dispositivo a", 30, AVORIO, font_s, HORIZONTAL_ALIGNMENT_CENTER)
	_lab(p, 0, h * 0.3 + 50, w, Regole.nome(S, passa_a), 64, ORO2, font_t, HORIZONTAL_ALIGNMENT_CENTER)
	_lab(p, 0, h * 0.3 + 140, w, "Gli altri non guardino: tra poco vedrai il tuo indizio.", 20, GRIGIO, font_b, HORIZONTAL_ALIGNMENT_CENTER)
	_btn(p, (w - 300) / 2, h * 0.3 + 200, 300, 60, "Sono io, continua", func():
		visto_da = passa_a
		passa_a = -1
		_deduci()
		sporco = true, ROSSO, 24)

# ---------------------------------------------------------------- finestre sopra al tavolo

func _overlay(w: float, h: float) -> void:
	if overlay == "evento":
		_ov_evento(w, h)
		return
	var velo := _pan(radice, 0, 0, w, h, Color(0, 0, 0, 0.6), Color(0, 0, 0, 0), 0, 0)
	match overlay:
		"regole":
			_ov_regole(w, h)
		"taccuino":
			_ov_taccuino(w, h)
		"dedotto":
			_ov_dedotto(w, h)
		"fine":
			_ov_fine(w, h)
		"diario":
			_ov_diario(w, h)
		"colore":
			_ov_colore(w, h)
		"aiuto":
			_ov_aiuto(w, h)
		"menu_partita":
			_ov_menu_partita(w, h)

func _finestra(w: float, h: float, pw: float, ph: float, titolo: String) -> Panel:
	pw = minf(pw, w - 20)
	ph = minf(ph, h - 20)
	var p := _pan(radice, (w - pw) / 2, (h - ph) / 2, pw, ph, Color(0.08, 0.09, 0.07, 0.99), ORO, 2, 12)
	_lab(p, 20, 12, pw - 160, titolo, 30, ORO2, font_t)
	_btn(p, pw - 130, 12, 110, 44, "Chiudi", func():
		overlay = ""
		_deduci()
		sporco = true, PANNELLO2, 19)
	return p

func _ov_evento(w: float, h: float) -> void:
	var b: Dictionary = overlay_dati.get("b", {})
	if b.is_empty():
		overlay = ""
		return
	# striscia bassa in fondo alla mappa: testo a sinistra, pulsanti a destra
	var verticale := h > w * 1.05
	var mw := w if verticale else w - (DESTRA if w >= 1000.0 else minf(360.0, w * 0.42))
	var fondo := h if not verticale else ALTO + (h - ALTO) * 0.56
	var bw := mw - 20
	var colb := 200.0
	var tw := bw - colb - 44
	var righe := 0
	for r in b["righe"]:
		righe += 1 + int(_lunghezza_visibile(r) * 8.6 / maxf(tw, 100))
	var bh := maxf(118.0, 46.0 + righe * 22.0)
	var x := 10.0
	var y := fondo - bh - 10
	if tutorial >= 0:
		y = ALTO + 70
	var g := int(b["g"])
	var tinta: Color = Dati.COLORI[Regole.colori_di(S, g)[0]] if g >= 0 else ORO
	var p := _pan(radice, x, y, bw, bh, Color(0.08, 0.09, 0.06, 0.93), ORO2, 2, 10)
	_pan(p, 0, 0, 8, bh, tinta, Color(0, 0, 0, 0), 0, 4)
	var esiti := {"si": "risposta: sì, può essere qui", "no": "risposta: no, non può essere qui", "vinto": "TROVATA!"}
	var es: String = esiti.get(b["esito"], "")
	if b["esito"] == "no" and b["sot"] == "ricerca":
		es = "ricerca fallita"
	var tit: String = b["tit"]
	_lab(p, 20, 8, tw, tit, 21, ORO2, font_t)
	if es != "":
		var lt := font_t.get_string_size(tit, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		_lab(p, 34 + lt, 11, tw - lt - 20, "-  " + es, 18, C_SI if b["esito"] != "no" else Color("ff9a7a"), font_m)
	var r := _rtl(p, 20, 40, tw, bh - 44, "\n".join(b["righe"]), 17, AVORIO)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var auto := vista < 0 or _umani_locali() == 0 and not ospite
	_btn(p, bw - colb - 14, 10, colb, 52, "Continua" if not auto else "Continua (%d)" % int(ceil(evento_t)), func():
		overlay = ""
		_deduci()
		sporco = true, VERDE, 21)
	_btn(p, bw - colb - 14, 70, colb, 36, "Non fermarti più", func():
		pausa_turni = false
		overlay = ""
		_salva_impostazioni()
		sporco = true, PANNELLO2, 16)

func _ov_regole(w: float, h: float) -> void:
	var pagine := Guida.pagine_regolamento()
	pagina_regole = clampi(pagina_regole, 0, pagine.size() - 1)
	var p := _finestra(w, h, 1100, 900, "Regolamento")
	var pw := p.size.x
	var ph := p.size.y
	# indice a sinistra
	var iw := minf(300.0, pw * 0.3)
	var y := 70.0
	var bh := minf(52.0, (ph - 90) / pagine.size() - 4)
	for i in pagine.size():
		var ii := i
		_btn(p, 16, y, iw, bh, pagine[i]["titolo"], func():
			pagina_regole = ii
			sporco = true, VERDE if i == pagina_regole else PANNELLO2, 16)
		y += bh + 4
	var pg: Dictionary = pagine[pagina_regole]
	var tx := iw + 36
	var carta := _pan(p, tx, 70, pw - tx - 16, ph - 86, CARTA, INCHIOSTRO, 2, 8)
	_lab(carta, 20, 14, carta.size.x - 40, pg["titolo"], 26, INCHIOSTRO, font_s)
	var testo: String = pg["testo"]
	testo = testo.replace("#e8c46c", "#7a4a12").replace("#c9ccd0", "#6b6e72").replace("#5aa0e8", "#1f5fa8").replace("#e9b824", "#9a7400").replace("#a68bbd", "#5b3e72")
	var dim := 19 if carta.size.x > 600 else 17
	_rtl(carta, 20, 56, carta.size.x - 40, carta.size.y - 70, testo, dim, INCHIOSTRO)

func _ov_taccuino(w: float, h: float) -> void:
	var p := _finestra(w, h, 1240, 920, "Taccuino")
	var pw := p.size.x
	var ph := p.size.y
	var nk := Regole.ncolori(S)
	taccuino_k = clampi(taccuino_k, 0, nk - 1)
	# schede dei colori
	var x := 20.0
	var tw := minf(220.0, (pw - 40) / nk - 8)
	for k in nk:
		var kk := k
		var g := int(S["ctrl"][k])
		var et: String = Regole.nome_colore(S, k) if not S["due"] else Dati.NOMI_COLORI[k] + " - " + Regole.nome(S, g)
		_btn(p, x, 66, tw, 46, et, func():
			taccuino_k = kk
			sporco = true, Dati.COLORI[k].darkened(0.25 if k == taccuino_k else 0.6), 17, true, ORO2 if k == taccuino_k else Color(0.3, 0.3, 0.25))
		x += tw + 8
	var k := taccuino_k
	var y := 124.0
	if A.is_empty() or aiuto_ded == 0:
		_rtl(p, 20, y, pw - 40, 80, "La deduzione automatica è spenta: si attiva dal Menu della partita.", 20)
		_impostazioni_taccuino(p, pw, ph)
		return
	var noto: bool = A["noto"][k]
	var poss: Array = A["poss"][k]
	var cand: Array = A["cand"][k]
	var testo := ""
	if noto:
		testo = "È il tuo indizio: [b]%s[/b]" % Dati.INDIZI[int(S["ind"][k])]["testo"]
	elif poss.size() == 1:
		testo = "[color=#6be08a]Indizio certo:[/color] [b]%s[/b]" % Dati.INDIZI[poss[0]]["testo"]
	else:
		testo = "Restano [b]%d[/b] indizi possibili su %d." % [poss.size(), Dati.pool(bool(S["avanzato"])).size()]
		if aiuto_ded == 2 and cand.size() > poss.size():
			testo += " (%d compatibili con i pezzi; gli altri esclusi dalle garanzie del gioco)" % cand.size()
	_rtl(p, 20, y, pw - 40, 34, testo, 19)
	y += 40
	# griglia degli indizi
	var pool := Dati.pool(bool(S["avanzato"]))
	var col := 2 if pool.size() <= 24 else 3
	var righe := int(ceil(pool.size() / float(col)))
	var spazio := ph - y - 120
	var rh := minf(46.0, spazio / righe)
	var cwid := (pw - 40 - (col - 1) * 8) / col
	var dim := 16 if rh >= 30 else 13
	for i in pool.size():
		var id: int = pool[i]
		var cx := 20 + (i / righe) * (cwid + 8)
		var cy := y + (i % righe) * rh
		var stato := 0  # 0 escluso dai pezzi, 1 escluso per deduzione, 2 possibile, 3 certo/noto
		if noto:
			stato = 3 if id == int(S["ind"][k]) else 0
		elif id in poss:
			stato = 3 if poss.size() == 1 else 2
		elif id in cand:
			stato = 1
		var sf: Color = [Color(0.13, 0.12, 0.1), Color(0.2, 0.16, 0.1), Color(0.18, 0.25, 0.15), Color(0.25, 0.45, 0.22)][stato]
		var tc: Color = [Color(0.5, 0.48, 0.42), Color(0.75, 0.62, 0.45), AVORIO, Color(1, 1, 0.9)][stato]
		var idd := id
		var b := _btn(p, cx, cy, cwid, rh - 4, ("" if stato >= 2 else "x  ") + str(Dati.INDIZI[id]["corto"]), func():
			overlay_dati = {"id": idd}
			sporco = true, sf, dim, true, Color(0.35, 0.33, 0.27) if overlay_dati.get("id", -1) != id else ORO2)
		b.add_theme_color_override("font_color", tc)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	# motivo dell'indizio selezionato
	var sid := int(overlay_dati.get("id", -1))
	var spieg := "Tocca un indizio per sapere perché è escluso o possibile."
	if sid >= 0:
		var m := Deduzione.motivo(S, k, sid)
		if noto:
			spieg = "Questo è il tuo colore: conosci già il tuo indizio."
		elif m != "":
			spieg = "[b]%s[/b] è escluso: %s %s." % [Dati.INDIZI[sid]["corto"], Regole.nome_colore(S, k), m]
		elif sid in cand and not (sid in poss):
			spieg = "[b]%s[/b] va d'accordo con i pezzi di %s, ma con nessuna combinazione degli indizi possibili degli altri si arriva a una sola casella in cui ogni indizio serve: è impossibile." % [Dati.INDIZI[sid]["corto"], Regole.nome_colore(S, k)]
		else:
			spieg = "[b]%s[/b] è ancora possibile: va d'accordo con tutti i pezzi di %s." % [Dati.INDIZI[sid]["corto"], Regole.nome_colore(S, k)]
	_rtl(p, 20, ph - 110, pw - 40, 50, spieg, 17)
	_impostazioni_taccuino(p, pw, ph)

func _impostazioni_taccuino(p: Control, pw: float, ph: float) -> void:
	var y := ph - 56
	_lab(p, 20, y + 8, 120, "Trasparenza:", 17, GRIGIO)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = sbiadisci
	sl.position = Vector2(110, y + 10)
	sl.size = Vector2(220, 24)
	sl.value_changed.connect(func(v): _imposta_trasparenza(v))
	p.add_child(sl)
	var ded := ["Spenta", "Dai pezzi", "Completa"]
	_lab(p, 360, y + 8, 110, "Deduzione:", 17, GRIGIO)
	for i in 3:
		var ii := i
		_btn(p, 460 + i * 132, y, 126, 40, ded[i], func():
			aiuto_ded = ii
			_salva_impostazioni()
			_deduci()
			sporco = true, VERDE if aiuto_ded == i else PANNELLO2, 16)
	_btn(p, pw - 250, y, 230, 40, "Avvisi: " + ("sì" if avvisi_dedotti else "no"), func():
		avvisi_dedotti = not avvisi_dedotti
		_salva_impostazioni()
		sporco = true, PANNELLO2, 16)

func _ov_dedotto(w: float, h: float) -> void:
	var k := int(overlay_dati.get("k", 0))
	var p := _finestra(w, h, 760, 560, "Indizio dedotto")
	var pw := p.size.x
	var ph := p.size.y
	_quadratino(p, 24, 78, 30, Dati.COLORI[k], false)
	_lab(p, 64, 76, pw - 90, Regole.nome_colore(S, k), 26, AVORIO, font_m)
	var id: int = A["poss"][k][0] if not A.is_empty() and A["poss"][k].size() == 1 else -1
	if id >= 0:
		var carta := _pan(p, 20, 122, pw - 40, 64, CARTA, INCHIOSTRO, 2, 6)
		_rtl(carta, 14, 14, pw - 68, 44, "[b]%s[/b]" % Dati.INDIZI[id]["testo"], 21, INCHIOSTRO)
	_lab(p, 20, 200, pw - 40, "Perché è ormai certo", 21, ORO2, font_s)
	_rtl(p, 20, 234, pw - 40, ph - 320, str(overlay_dati.get("testo", "")), 18)
	_rtl(p, 20, ph - 84, pw - 280, 70, "Le caselle incompatibili vengono sbiadite sulla mappa.", 16, GRIGIO)
	_btn(p, pw - 240, ph - 70, 220, 52, "Continua", func():
		overlay = ""
		_deduci()
		sporco = true, VERDE, 21)

func _ov_fine(w: float, h: float) -> void:
	var p := _finestra(w, h, 880, 740, "Fine della partita")
	var pw := p.size.x
	var ph := p.size.y
	var v := int(S["vinc"])
	_lab(p, 20, 74, pw - 40, "%s ha trovato la creatura in %s!" % [Regole.nome(S, v), Regole.nome_cella(int(S["sol"]))], 26, ORO2, font_m)
	_rtl(p, 20, 112, pw - 40, 30, "Habitat: " + Regole.descrivi_cella(S, int(S["sol"])).to_lower() + ". Ecco gli indizi di tutti:", 18, GRIGIO)
	var y := 150.0
	for k in Regole.ncolori(S):
		var riga := _pan(p, 20, y, pw - 40, 58, CARTA, INCHIOSTRO, 1, 6)
		_quadratino(riga, 10, 14, 30, Dati.COLORI[k], false)
		_lab(riga, 50, 4, pw - 110, Regole.nome_colore(S, k), 18, INCHIOSTRO, font_m)
		_lab(riga, 50, 28, pw - 110, Dati.INDIZI[int(S["ind"][k])]["testo"], 18, INCHIOSTRO)
		y += 64
	_rtl(p, 20, y + 6, pw - 40, 40, "Giri giocati: %d. Pezzi sulla mappa: %d." % [int(S["giro"]), S["pezzi"].size()], 17, GRIGIO)
	var bw := (pw - 60) / 3
	_btn(p, 20, ph - 74, bw, 56, "Replay", _avvia_replay, PANNELLO2, 20)
	_btn(p, 30 + bw, ph - 74, bw, 56, "Rivincita", func():
		if ospite:
			return
		_nuova_partita(), VERDE, 20, not ospite)
	_btn(p, 40 + 2 * bw, ph - 74, bw, 56, "Menu", func():
		overlay = ""
		schermo = "menu"
		S = {}
		sporco = true, PANNELLO2, 20)

func _ov_diario(w: float, h: float) -> void:
	var p := _finestra(w, h, 1300, 940, "Diario della partita")
	var pw := p.size.x
	var ph := p.size.y
	var col := 3 if pw > 1100 else 2 if pw > 700 else 1
	var bl := _blocchi_diario()
	var pagina := int(overlay_dati.get("pag", 0))
	# dalla fine all'indietro: pagina 0 = gli ultimi turni
	var cw := (pw - 40 - (col - 1) * 12) / col
	var alt := ph - 140
	var fine := bl.size()
	for k in pagina:
		fine -= _quanti_entrano(bl.slice(0, fine), alt, col, cw)
	fine = maxi(fine, 0)
	var n := _quanti_entrano(bl.slice(0, fine), alt, col, cw)
	var parte := bl.slice(maxi(0, fine - n), fine)
	var x := 20.0
	var y := 70.0
	var colonna := 0
	for i in parte.size():
		var hb := _altezza_blocco(parte[i], cw)
		if y + hb > 70 + alt and colonna < col - 1:
			colonna += 1
			x += cw + 12
			y = 70.0
		_blocco(p, x, y, cw, parte[i], i == parte.size() - 1 and pagina == 0)
		y += hb + 6
	_btn(p, 20, ph - 62, 220, 46, "Turni precedenti", func():
		overlay_dati["pag"] = pagina + 1
		sporco = true, PANNELLO2, 18, fine - n > 0)
	_btn(p, 250, ph - 62, 220, 46, "Turni successivi", func():
		overlay_dati["pag"] = maxi(0, pagina - 1)
		sporco = true, PANNELLO2, 18, pagina > 0)
	_lab(p, 490, ph - 52, pw - 510, "Turni %d-%d di %d, dall'alto in basso e da sinistra a destra" % [maxi(0, fine - n) + 1, fine, bl.size()], 17, GRIGIO)

## quanti blocchi (dalla fine) entrano in col colonne alte alt
func _quanti_entrano(bl: Array, alt: float, col: int, cw: float) -> int:
	var tot := 0.0
	var colonna := 0
	var n := 0
	for i in range(bl.size() - 1, -1, -1):
		var hb := _altezza_blocco(bl[i], cw) + 6
		if tot + hb > alt:
			colonna += 1
			tot = 0.0
			if colonna >= col:
				break
		tot += hb
		n += 1
	return maxi(n, 1) if not bl.is_empty() else 0

func _ov_colore(w: float, h: float) -> void:
	var p := _finestra(w, h, 560, 260, "Di che colore?")
	var cols: Array = overlay_dati["cols"]
	var c := int(overlay_dati["c"])
	_rtl(p, 20, 70, p.size.x - 40, 50, "In %s puoi mettere il cubo di entrambi i colori: scegli quale." % Regole.nome_cella(c), 18)
	var bw := (p.size.x - 50) / 2
	for i in cols.size():
		var k := int(cols[i])
		_btn(p, 20 + i * (bw + 10), 150, bw, 60, "Cubo " + Dati.NOMI_COLORI[k], func():
			overlay = ""
			_manda({"t": str(overlay_dati["t"]), "g": Regole.attore(S), "k": k, "c": c})
			sel = -1, Dati.COLORI[k].darkened(0.3), 20)

func _ov_aiuto(w: float, h: float) -> void:
	var p := _finestra(w, h, 760, 520, "Chiedere un aiuto")
	var pw := p.size.x
	var dati: Array = S.get("aiuti", [])
	var t := "Se tutti sono d'accordo si può chiedere un aiuto: una frase vera su TUTTI gli indizi in gioco. Come nel regolamento, va usato solo se il tavolo è bloccato."
	if not dati.is_empty():
		t += "\n\n[b]Aiuti già dati:[/b]\n• " + "\n• ".join(dati)
	_rtl(p, 20, 70, pw - 40, 300, t, 19)
	var possibili := Regole.aiuti_possibili(S) if not S.has("seme") or true else []
	var resta := []
	for a in possibili:
		if not (a in dati):
			resta.append(a)
	_btn(p, 20, p.size.y - 76, pw - 40, 56, "Tutti d'accordo: chiedi un aiuto" if not resta.is_empty() else "Non ci sono altri aiuti", func():
		if ospite or resta.is_empty():
			return
		S["aiuti"].append(resta[0])
		_dopo_mossa()
		overlay = "aiuto"
		sporco = true, VERDE, 20, not resta.is_empty() and not ospite and S.has("seme"))

func _ov_menu_partita(w: float, h: float) -> void:
	var p := _finestra(w, h, 560, 700, "Menu")
	var pw := p.size.x
	var y := 80.0
	_btn(p, 30, y, pw - 60, 56, "Torna alla partita", func():
		overlay = ""
		sporco = true, VERDE, 21)
	y += 68
	_btn(p, 30, y, pw - 60, 56, "Coordinate sulla mappa: " + ("sì" if mappa2d.mostra_coord else "no"), func():
		mappa2d.mostra_coord = not mappa2d.mostra_coord
		mappa2d.queue_redraw()
		sporco = true, PANNELLO2, 20)
	y += 68
	_btn(p, 30, y, pw - 60, 56, "Rilievi nella vista 3D: " + ("sì" if mappa3d.rilievi else "no"), func():
		mappa3d.imposta_rilievi(not mappa3d.rilievi)
		_salva_impostazioni()
		sporco = true, PANNELLO2, 20)
	y += 68
	_btn(p, 30, y, pw - 60, 56, "Riquadro con Continua a ogni turno: " + ("sì" if pausa_turni else "no"), func():
		pausa_turni = not pausa_turni
		_salva_impostazioni()
		sporco = true, PANNELLO2, 20)
	y += 68
	_btn(p, 30, y, pw - 60, 56, "Taccuino e deduzione", func():
		overlay = "taccuino"
		sporco = true, PANNELLO2, 20)
	y += 68
	_btn(p, 30, y, pw - 60, 56, "Schermo intero", func(): rete.schermo_intero(), PANNELLO2, 20)
	y += 68
	if not ospite and S["fase"] != "fine":
		_btn(p, 30, y, pw - 60, 56, "Fine anticipata: svela gli indizi", func():
			S["fase"] = "fine"
			S["vinc"] = -1
			overlay = "fine"
			sporco = true, PANNELLO2, 20)
		y += 68
	_btn(p, 30, y, pw - 60, 56, "Esci al menu (la partita resta salvata)", func():
		overlay = ""
		schermo = "menu"
		tutorial = -1
		sporco = true, ROSSO, 20)

# ============================================================================ prove automatiche

## ?prova=... per gli screenshot automatici e le prove della pagina dei telefoni
var prova_tv := false

func _prova(cosa: String) -> void:
	await get_tree().process_frame
	if cosa == "online":
		modo = "online"
		posti_cfg = [{"nome": "Ada", "tipo": "ia", "livello": 1}, {"nome": "Ospite", "tipo": "casa", "livello": 1}, {"nome": "Bruno", "tipo": "ia", "livello": 0}]
		prova_tv = true
		while rete.web and not rete.pronto_rete():
			await get_tree().create_timer(0.3).timeout
		_crea_stanza()
		return
	if cosa == "tv":
		modo = "tv"
		posti_cfg = [{"nome": "Cercatore 1", "tipo": "telefono", "livello": 1}, {"nome": "Cercatore 2", "tipo": "telefono", "livello": 1}, {"nome": "Ada", "tipo": "ia", "livello": 0}]
		prova_tv = true
		while rete.web and not rete.pronto_rete():
			await get_tree().create_timer(0.3).timeout
		_crea_stanza()
		return
	match cosa:
		"partita", "taccuino", "fine", "3d", "dedotto", "regole", "tutorial", "nuova", "due", "diario", "evento":
			if cosa == "tutorial":
				_avvia_tutorial()
			elif cosa == "nuova":
				schermo = "nuova"
				sporco = true
			else:
				if cosa == "due":
					posti_cfg = posti_cfg.slice(0, 2)
				if cosa == "dedotto":
					aiuto_ded = 2
				_nuova_partita()
				# un po' di partita automatica
				var passi := 14 if not cosa in ["fine", "diario"] else (400 if cosa == "fine" else 34)
				for i in passi:
					if S["fase"] == "fine":
						break
					var a := Regole.attore(S)
					Regole.applica(S, IA.scegli(S, 1))
				_dopo_mossa()
				if overlay == "evento":
					overlay = ""
				sel = 40
			if cosa == "diario":
				overlay = "diario"
			if cosa == "evento":
				overlay = ""
				blocchi_mostrati = 0
				while S["fase"] != "turno":
					Regole.applica(S, IA.scegli(S, 1))
				_controlla_evento()
			if cosa == "taccuino":
				overlay = "taccuino"
				taccuino_k = 1
			if cosa == "3d":
				vista3d = true
				if par.has("trasp"):
					_imposta_trasparenza(float(par["trasp"]) / 100.0)
				if par.has("dist"):
					mappa3d.dist = float(par["dist"])
					mappa3d.pitch = deg_to_rad(float(par.get("incl", "45")))
					mappa3d._camera()
			if cosa == "regole":
				overlay = "regole"
				pagina_regole = 2
			sporco = true
	if par.has("animale"):
		for i in 40:
			await get_tree().process_frame
		if not mappa3d.nodo_rilievi._animali.is_empty():
			var an: Node3D = mappa3d.nodo_rilievi._animali[int(par["animale"]) % mappa3d.nodo_rilievi._animali.size()]["n"]
			mappa3d.bersaglio = an.global_position
			mappa3d.dist = 3.2
			mappa3d.pitch = deg_to_rad(30)
			mappa3d._camera()
		overlay = ""
		sporco = true
	if par.has("foto"):
		for i in 90:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(str(par["foto"]))
		get_tree().quit()
