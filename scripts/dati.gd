class_name Dati
extends RefCounted
## Dati fissi di Cryptid: le sei tessere della mappa, i territori animali, i 48 indizi, i colori dei giocatori.
## Le tessere sono descritte come nel modulo TTS (Sionar): 18 caselle per tessera, a gruppi di 3 per colonna
## (dall'alto in basso), 6 colonne da sinistra a destra. Le colonne dispari (seconda, quarta, sesta) sono
## spostate in basso di mezza casella.

## F foresta, D deserto, W acqua, S palude, M montagna
const MAPPA := [
	["W","S","S", "W","S","S", "W","W","D", "W","D","D", "F","F","D", "F","F","F"],
	["S","S","S", "F","S","M", "F","F","M", "F","D","M", "F","D","M", "F","D","D"],
	["S","S","M", "S","S","M", "F","F","M", "F","M","M", "F","W","W", "W","W","W"],
	["D","D","D", "D","D","D", "M","M","D", "M","W","F", "M","W","F", "M","W","F"],
	["S","S","D", "S","D","D", "S","D","W", "M","W","W", "M","M","W", "M","M","W"],
	["D","M","M", "D","M","W", "S","S","W", "S","S","W", "S","F","W", "F","F","F"],
]
const ORSO := [
	[0,0,0, 0,0,0, 0,0,0, 0,0,1, 0,0,1, 0,0,1],
	[0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0],
	[0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0],
	[0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0],
	[0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,1, 0,1,1],
	[1,1,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0],
]
const PUMA := [
	[0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0],
	[1,0,0, 1,0,0, 1,0,0, 0,0,0, 0,0,0, 0,0,0],
	[0,1,1, 0,1,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0],
	[0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,1,1],
	[0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0],
	[0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0],
]

const TERRENO := {"F": "foresta", "D": "deserto", "W": "acqua", "S": "palude", "M": "montagna"}
const TERRENO_MAIUSC := {"F": "Foresta", "D": "Deserto", "W": "Acqua", "S": "Palude", "M": "Montagna"}
const COLORE_TERRENO := {"F": Color("3f8f3a"), "D": Color("e9b824"), "W": Color("2f7fd1"), "S": Color("4e3460"), "M": Color("a9adb2")}
const STRUTTURA := {"O": "pietra eretta", "T": "capanna abbandonata"}
const COLORE_STR := {"W": "bianca", "B": "blu", "G": "verde", "D": "nera"}
const TINTA_STR := {"W": Color("f4f1ea"), "B": Color("2f63e0"), "G": Color("2fbf4a"), "D": Color("1d1d1f")}
const ANIMALE := {"B": "orso", "C": "puma"}

## Colori dei cercatori (come i pezzi del modulo)
const NOMI_COLORI := ["Rosso", "Turchese", "Viola", "Marrone", "Rosa"]
const COLORI := [Color("d93b30"), Color("21b3a0"), Color("9a32e6"), Color("8a5a2e"), Color("f07cc8")]

## I 48 indizi: i primi 24 sono quelli del gioco normale (il 24° - struttura nera - solo nell'avanzato),
## gli altri 24 sono gli indizi inversi del gioco avanzato.
## tipo: terreno | animale | tipo_str | colore_str ; d = distanza (0, 1, 2, 3); inv = indizio negativo
static var INDIZI: Array = []

static func _static_init() -> void:
	var base := []
	var coppie := [["F","D"],["F","W"],["F","S"],["F","M"],["D","W"],["D","S"],["D","M"],["W","S"],["W","M"],["S","M"]]
	for c in coppie:
		base.append({"tipo": "terreno", "d": 0, "v": c})
	for t in ["F","D","S","M","W"]:
		base.append({"tipo": "terreno", "d": 1, "v": [t]})
	base.append({"tipo": "animale", "d": 1, "v": ["B","C"]})
	base.append({"tipo": "tipo_str", "d": 2, "v": ["O"]})
	base.append({"tipo": "tipo_str", "d": 2, "v": ["T"]})
	base.append({"tipo": "animale", "d": 2, "v": ["B"]})
	base.append({"tipo": "animale", "d": 2, "v": ["C"]})
	for c in ["W","B","G","D"]:
		base.append({"tipo": "colore_str", "d": 3, "v": [c]})
	INDIZI = []
	for inv in [false, true]:
		for b in base:
			var x: Dictionary = b.duplicate(true)
			x["inv"] = inv
			x["id"] = INDIZI.size()
			x["testo"] = _testo(x)
			x["corto"] = _corto(x)
			INDIZI.append(x)

static func _distanza(d: int) -> String:
	return ["", "una casella", "due caselle", "tre caselle"][d]

static func _testo(x: Dictionary) -> String:
	var v: Array = x["v"]
	var s := ""
	match x["tipo"]:
		"terreno":
			if x["d"] == 0:
				s = "su %s o %s" % [TERRENO[v[0]], TERRENO[v[1]]]
			else:
				s = "entro una casella da %s" % TERRENO[v[0]]
		"animale":
			if v.size() == 2:
				s = "entro una casella da un territorio animale (orso o puma)"
			else:
				s = "entro due caselle dal territorio %s" % ("dell'orso" if v[0] == "B" else "del puma")
		"tipo_str":
			s = "entro due caselle da %s" % ("una pietra eretta" if v[0] == "O" else "una capanna abbandonata")
		"colore_str":
			s = "entro tre caselle da una struttura %s" % COLORE_STR[v[0]]
	if x["inv"]:
		return "L'habitat NON è " + s
	return "L'habitat è " + s

static func _corto(x: Dictionary) -> String:
	var t: String = x["testo"]
	t = t.replace("L'habitat NON è ", "NON ").replace("L'habitat è ", "")
	return t.substr(0, 1).to_upper() + t.substr(1)

## famiglia per gli aiuti e per spiegare (stessa divisione del regolamento)
static func famiglia(id: int) -> String:
	var x: Dictionary = INDIZI[id]
	match int(x["d"]):
		0: return "terreno"
		1: return "entro1"
		2: return "entro2"
	return "entro3"

## colori delle strutture in gioco
static func colori_strutture(avanzato: bool) -> Array:
	return ["W", "B", "G", "D"] if avanzato else ["W", "B", "G"]

## quanti indizi si usano: 0..22 nel normale (la struttura nera non c'è), 0..47 nell'avanzato
static func pool(avanzato: bool) -> Array:
	var r := []
	for i in range(48 if avanzato else 23):
		r.append(i)
	return r
