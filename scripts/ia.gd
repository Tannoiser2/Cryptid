class_name IA
extends RefCounted
## Il cercatore del computer. Tre livelli: 0 Facile, 1 Normale, 2 Esperto.
##
## Come ragiona (consigli dei giocatori esperti e dei risolutori di Cryptid che si trovano in rete):
## - tiene conto di tutti i pezzi sulla mappa e delle garanzie del gioco (indizi diversi, una sola casella,
##   ogni indizio serve) per elencare le combinazioni di indizi ancora possibili;
## - cerca quando è sicuro (l'Esperto anche quando una casella è molto probabile: un fallimento obbliga
##   gli altri a rivelare qualcosa, ma costa un cubo);
## - altrimenti fa la domanda che divide meglio le possibilità, preferendo le caselle ancora candidate;
## - quando deve mettere un cubo o un disco depista: sceglie la casella che lascia aperti più indizi
##   possibili agli occhi degli altri (ad esempio un altro cubo su un terreno già "negato").
## - l'Esperto evita le domande che probabilmente lo costringeranno a mettere un cubo rivelatore.

const LIMITI := [15000, 80000, 160000]
const SOGLIE := [1.0, 1.0, 1.0]
const META := [0, 0, 2]

static func scegli(S: Dictionary, livello: int, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var g := Regole.attore(S)
	match S["fase"]:
		"condivisione", "cubo":
			return _cubo(S, g, livello, rng)
		"disco":
			return _disco(S, g, livello, rng)
		"risposta":
			return _rispondi(S, g, livello)
		"turno":
			return _turno(S, g, livello, rng)
	return {}

## quanti indizi (visti dagli altri) restano aperti per il colore k se mette un pezzo in c
static func _apertura(S: Dictionary, k: int, c: int, cubo: bool) -> int:
	var tab := Regole.tabella(S)
	var n := 0
	for id in Deduzione.candidati(S, k):
		if Regole.m_ha(tab[id], c) != cubo:
			n += 1
	return n

static func _cubo(S: Dictionary, g: int, livello: int, rng: RandomNumberGenerator) -> Dictionary:
	var mosse := Regole.mosse_cubo(S)
	if mosse.is_empty():
		return {}
	if livello == 0:
		return mosse[rng.randi_range(0, mosse.size() - 1)]
	var migliori := []
	var meglio := -1.0
	for m in mosse:
		var v := float(_apertura(S, int(m["k"]), int(m["c"]), true)) + rng.randf() * 0.5
		if v > meglio:
			meglio = v
			migliori = [m]
		elif absf(v - meglio) < 0.01:
			migliori.append(m)
	return migliori[rng.randi_range(0, migliori.size() - 1)]

static func _disco(S: Dictionary, g: int, livello: int, rng: RandomNumberGenerator) -> Dictionary:
	var mosse := Regole.mosse_disco(S)
	if mosse.is_empty():
		return {}
	if livello == 0:
		return mosse[rng.randi_range(0, mosse.size() - 1)]
	var best: Dictionary = mosse[0]
	var meglio := -1.0
	for m in mosse:
		var v := float(_apertura(S, int(m["k"]), int(m["c"]), false)) + rng.randf() * 0.5
		if v > meglio:
			meglio = v
			best = m
	return best

static func _rispondi(S: Dictionary, g: int, livello: int) -> Dictionary:
	var ris: Dictionary = S["pend"]["ris"]
	if ris["cubo"].is_empty():
		return {"t": "rispondi", "g": g, "k": -1}
	var best: int = ris["cubo"][0]
	var meglio := -1
	for k in ris["cubo"]:
		var v := _apertura(S, int(k), int(S["pend"]["c"]), true)
		if v > meglio:
			meglio = v
			best = int(k)
	return {"t": "rispondi", "g": g, "k": best}

static func _turno(S: Dictionary, g: int, livello: int, rng: RandomNumberGenerator) -> Dictionary:
	var A := Deduzione.analisi(S, g, LIMITI[livello], 600, _meta(S, livello))
	var tab := Regole.tabella(S)
	var nk := Regole.ncolori(S)
	# --- cercare?
	if A["completo"] and int(A["ncomb"]) > 0:
		var tot := float(A["ncomb"])
		var best := -1
		var pbest := 0.0
		for c in A["celle"]:
			var p := float(A["celle"][c]) / tot
			if p > pbest and Regole.ricerca_lecita(S, g, int(c)):
				pbest = p
				best = int(c)
		var soglia: float = SOGLIE[livello]
		if int(S["giro"]) >= 8:
			soglia = 0.5
		if best >= 0 and pbest >= soglia - 0.0001:
			return {"t": "ricerca", "g": g, "c": best}
	elif not A["completo"]:
		# senza l'elenco completo: cerca se una sola casella resta possibile
		var poss := Regole.m_celle(Regole.m_non(A["escluse"]))
		if poss.size() == 1 and Regole.ricerca_lecita(S, g, poss[0]):
			return {"t": "ricerca", "g": g, "c": poss[0]}
	# --- la domanda migliore
	var miglior := {}
	var meglio := -INF
	var comb: Array = A["comb"]
	var sols := []
	for cmb in comb:
		sols.append(Regole.m_prima(_inters(tab, cmb)))
	var candidate := {}
	for c in A["celle"]:
		candidate[int(c)] = true
	for c in Regole.NC:
		if Regole.cubo_in(S, c):
			continue
		var mio_vero := Regole.ricerca_lecita(S, g, c)
		for b in Regole.bersagli(S, g, c):
			var colb := []
			for k in Regole.colori_di(S, b):
				if Regole.pezzo_di(S, k, c).is_empty():
					colb.append(k)
			var v := 0.0
			var pno := 0.5
			if A["completo"] and comb.size() > 0:
				# divide le combinazioni secondo la risposta e conta le caselle che restano
				var si := 0
				var no := 0
				var cs := {}
				var cn := {}
				for ic in comb.size():
					var cmb: Array = comb[ic]
					var tutto := true
					for k in colb:
						if not Regole.m_ha(tab[cmb[k]], c):
							tutto = false
							break
					var sol: int = sols[ic]
					if tutto:
						si += 1
						cs[sol] = true
					else:
						no += 1
						cn[sol] = true
				var n := float(comb.size())
				var resto := (si * cs.size() + no * cn.size()) / n
				var celle_ora := float(A["celle"].size())
				v = (celle_ora - resto) / maxf(celle_ora, 1.0)
				v += 0.35 * (1.0 - (si * si + no * no) / (n * n))
				pno = no / n
			else:
				var parti := 0.0
				for k in colb:
					var C: Array = A["cand"][k]
					if C.is_empty():
						continue
					var y := 0
					for id in C:
						if Regole.m_ha(tab[id], c):
							y += 1
					parti += float(mini(y, C.size() - y)) / C.size()
					pno = 1.0 - float(y) / C.size()
				v = parti
				if mio_vero:
					v *= 1.25
			if livello == 2:
				v -= 0.12 * pno
				if candidate.has(c):
					v += 0.05
			if livello == 0:
				v = v * 0.3 + rng.randf()
			else:
				v += rng.randf() * 0.02
			if v > meglio:
				meglio = v
				miglior = {"t": "domanda", "g": g, "b": b, "c": c}
	if not miglior.is_empty():
		return miglior
	for c in Regole.NC:
		if Regole.ricerca_lecita(S, g, c):
			return {"t": "ricerca", "g": g, "c": c}
	return {}

static func _inters(tab: Array, cmb: Array) -> Array:
	var m := Regole.m_piena()
	for id in cmb:
		m = Regole.m_e(m, tab[id])
	return m

## profondità del ragionamento: il Normale usa "una sola casella" dal sesto giro, l'Esperto ragiona
## per intero dal secondo giro (al primo giro si limita a "una sola casella", per lasciare giocare tutti)
static func _meta(S: Dictionary, livello: int) -> int:
	var giro := int(S["giro"])
	if livello == 1:
		return 1 if giro >= 6 else 0
	if livello == 2:
		return 2 if giro >= 2 else 1
	return 0
