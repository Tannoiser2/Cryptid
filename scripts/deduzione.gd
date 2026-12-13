class_name Deduzione
extends RefCounted
## Deduzione automatica: dai pezzi sulla mappa (dischi = "può essere qui", cubi = "non può essere qui")
## ricava gli indizi ancora possibili per ogni colore, spiega perché gli altri sono esclusi e trova le
## caselle che sicuramente non sono l'habitat.
##
## Si ragiona da un punto di vista: un giocatore conosce i propri indizi (vista >= 0); il tavolo vede solo
## le informazioni pubbliche (vista = -1). Oltre ai pezzi si usano le garanzie del gioco:
##   1. gli indizi sono tutti diversi;
##   2. tutti insieme indicano UNA sola casella;
##   3. ognuno serve (togliendone uno le caselle possibili sarebbero più di una).

const LIMITE_NODI := 120000

## indizi compatibili con i pezzi del colore k
static func candidati(S: Dictionary, k: int) -> Array:
	var tab := Regole.tabella(S)
	var r := []
	var miei := []
	for p in S["pezzi"]:
		if int(p["k"]) == k:
			miei.append(p)
	for id in Dati.pool(bool(S["avanzato"])):
		var ok := true
		for p in miei:
			if Regole.m_ha(tab[id], int(p["c"])) == bool(p["cubo"]):
				ok = false
				break
		if ok:
			r.append(id)
	return r

## perché l'indizio id è escluso per il colore k (testo vuoto se non è escluso dai pezzi)
static func motivo(S: Dictionary, k: int, id: int) -> String:
	var tab := Regole.tabella(S)
	for p in S["pezzi"]:
		if int(p["k"]) != k:
			continue
		var c := int(p["c"])
		var v := Regole.m_ha(tab[id], c)
		if p["cubo"] and v:
			return "ha messo un cubo in %s (%s), dove questo indizio direbbe «può essere qui»" % [Regole.nome_cella(c), Regole.descrivi_cella(S, c).to_lower()]
		if not p["cubo"] and not v:
			return "ha messo un disco in %s (%s), dove questo indizio direbbe «non può essere qui»" % [Regole.nome_cella(c), Regole.descrivi_cella(S, c).to_lower()]
	return ""

## analisi completa dal punto di vista "vista" (giocatore, oppure -1 per il tavolo)
## restituisce:
##   cand:     per colore gli indizi compatibili con i suoi pezzi (o l'indizio vero, se è un colore di vista)
##   poss:     per colore gli indizi che compaiono in almeno una combinazione valida
##   noto:     per colore true se è un colore di vista
##   completo: true se tutte le combinazioni sono state esaminate
##   ncomb:    quante combinazioni valide
##   celle:    {casella: numero di combinazioni in cui è l'habitat}
##   comb:     un campione di combinazioni (array di indizi per colore)
##   escluse:  maschera delle caselle che sicuramente non sono l'habitat
## meta: 0 = solo i pezzi; 1 = anche "una sola casella"; 2 = anche "ogni indizio serve" (ragionamento completo)
static func analisi(S: Dictionary, vista: int, limite := LIMITE_NODI, campione := 1500, meta := 2) -> Dictionary:
	var tab := Regole.tabella(S)
	var nk := Regole.ncolori(S)
	var cand := []
	var noto := []
	for k in nk:
		if vista >= 0 and int(S["ctrl"][k]) == vista:
			cand.append([int(S["ind"][k])])
			noto.append(true)
		else:
			cand.append(candidati(S, k))
			noto.append(false)
	# ordine di esplorazione: prima i colori con meno candidati
	var ordine := range(nk)
	ordine.sort_custom(func(a, b): return cand[a].size() < cand[b].size())
	var st := {"nodi": 0, "rotto": false, "ncomb": 0, "celle": {}, "comb": [], "visti": [], "camp": campione, "meta": meta}
	for k in nk:
		st["visti"].append({})
	var scelta := []
	scelta.resize(nk)
	if meta <= 0:
		st["rotto"] = true
	else:
		_esplora(tab, cand, ordine, 0, Regole.m_piena(), scelta, st, limite)
	var r := {"meta": meta, "cand": cand, "noto": noto, "completo": not st["rotto"], "ncomb": st["ncomb"], "celle": st["celle"], "comb": st["comb"]}
	var poss := []
	if st["rotto"]:
		poss = cand.duplicate(true)
	else:
		for k in nk:
			var l := []
			for id in cand[k]:
				if st["visti"][k].has(id):
					l.append(id)
			poss.append(l)
	r["poss"] = poss
	# caselle escluse
	var possibili := Regole.m_vuota()
	if not st["rotto"]:
		for c in st["celle"]:
			Regole.m_metti(possibili, int(c))
	else:
		possibili = Regole.m_piena()
		for k in nk:
			var u := Regole.m_vuota()
			for id in poss[k]:
				u = [u[0] | tab[id][0], u[1] | tab[id][1]]
			possibili = Regole.m_e(possibili, u)
		for p in S["pezzi"]:
			if p["cubo"]:
				var m := Regole.m_vuota()
				Regole.m_metti(m, int(p["c"]))
				possibili = Regole.m_e(possibili, Regole.m_non(m))
	r["escluse"] = Regole.m_non(possibili)
	return r

static func _esplora(tab: Array, cand: Array, ordine: Array, livello: int, m: Array, scelta: Array, st: Dictionary, limite: int) -> void:
	if st["rotto"]:
		return
	st["nodi"] = int(st["nodi"]) + 1
	if int(st["nodi"]) > limite:
		st["rotto"] = true
		return
	if livello == ordine.size():
		if Regole.m_conta(m) != 1:
			return
		# ogni indizio deve servire
		for i in (scelta.size() if int(st["meta"]) >= 2 else 0):
			var mm := Regole.m_piena()
			for j in scelta.size():
				if j != i:
					mm = Regole.m_e(mm, tab[scelta[j]])
			if Regole.m_conta(mm) <= 1:
				return
		var c := Regole.m_prima(m)
		st["ncomb"] = int(st["ncomb"]) + 1
		st["celle"][c] = int(st["celle"].get(c, 0)) + 1
		for k in scelta.size():
			st["visti"][k][scelta[k]] = true
		if st["comb"].size() < int(st["camp"]):
			st["comb"].append(scelta.duplicate())
		elif randi() % int(st["ncomb"]) < int(st["camp"]):
			st["comb"][randi() % int(st["camp"])] = scelta.duplicate()
		return
	var k: int = ordine[livello]
	for id in cand[k]:
		var dup := false
		for l in livello:
			if scelta[ordine[l]] == id:
				dup = true
				break
		if dup:
			continue
		var nm := Regole.m_e(m, tab[id])
		if nm[0] == 0 and nm[1] == 0:
			continue
		scelta[k] = id
		_esplora(tab, cand, ordine, livello + 1, nm, scelta, st, limite)
		if st["rotto"]:
			return
	scelta[k] = null

## spiegazione per un indizio diventato certo (poss[k] ha un solo elemento)
static func spiega_certo(S: Dictionary, A: Dictionary, k: int) -> String:
	var id: int = A["poss"][k][0]
	var nomec := Regole.nome_colore(S, k)
	var righe := []
	var miei := 0
	for p in S["pezzi"]:
		if int(p["k"]) == k:
			miei += 1
	righe.append("[b]%s[/b] ha messo %d pezzi sulla mappa. Ogni pezzo è una risposta onesta: un disco dice «può essere qui», un cubo «non può essere qui»." % [nomec, miei])
	var esclusi_pezzi := 0
	for x in Dati.pool(bool(S["avanzato"])):
		if x != id and motivo(S, k, x) != "":
			esclusi_pezzi += 1
	righe.append("%d indizi su %d sono contraddetti da almeno uno di questi pezzi." % [esclusi_pezzi, Dati.pool(bool(S["avanzato"])).size() - 1])
	var altri: Array = A["cand"][k].duplicate()
	altri.erase(id)
	if not altri.is_empty():
		var nomi := []
		for x in altri:
			nomi.append("«" + Dati.INDIZI[x]["corto"] + "»")
		righe.append("Restavano compatibili anche %s, ma con nessuno di questi gli indizi possibili degli altri giocatori portano a una sola casella in cui ogni indizio serve: quindi sono impossibili." % ", ".join(nomi))
	righe.append("Resta solo: [b]%s[/b]." % Dati.INDIZI[id]["testo"])
	return "\n".join(righe)
