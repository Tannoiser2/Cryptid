extends SceneTree
## Prova dell'interfaccia: partita sullo stesso schermo (un umano + computer), l'umano gioca con i consigli
## toccando la mappa e i pulsanti come farebbe una persona. godot --headless --path . --script res://tests/interfaccia.gd
var main
var passi := 0
var conf := 0
const CONF := [
	[[{"nome": "Prova", "tipo": "umano", "livello": 1}, {"nome": "Ada", "tipo": "ia", "livello": 1}, {"nome": "Bruno", "tipo": "ia", "livello": 2}], false],
	[[{"nome": "Prova", "tipo": "umano", "livello": 1}, {"nome": "Ada", "tipo": "ia", "livello": 2}], false],
	[[{"nome": "Uno", "tipo": "umano", "livello": 1}, {"nome": "Due", "tipo": "umano", "livello": 1}, {"nome": "Ada", "tipo": "ia", "livello": 0}, {"nome": "Bea", "tipo": "ia", "livello": 1}], true],
	[[{"nome": "Prova", "tipo": "umano", "livello": 1}, {"nome": "A", "tipo": "ia", "livello": 0}, {"nome": "B", "tipo": "ia", "livello": 1}, {"nome": "C", "tipo": "ia", "livello": 2}, {"nome": "D", "tipo": "ia", "livello": 1}], true],
]
var fine := false

func _initialize():
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _process(_d):
	passi += 1
	if passi == 5:
		main.posti_cfg = CONF[conf][0].duplicate(true)
		main.avanzato = CONF[conf][1]
		main.aiuto_ded = 2 if conf % 2 == 1 else 1
		main._nuova_partita()
	if main.passa_a >= 0:
		main.visto_da = main.passa_a
		main.passa_a = -1
	if passi > 5 and not main.S.is_empty():
		if main.overlay == "colore":
			var od = main.overlay_dati
			main.overlay = ""
			main._manda({"t": od["t"], "g": Regole.attore(main.S), "k": int(od["cols"][0]), "c": int(od["c"])})
		if main.overlay in ["dedotto", "evento"]:
			main.overlay = ""
		if main.S["fase"] == "fine":
			print("FINE vince ", main.S["vinc"], " giri ", main.S["giro"], " pezzi ", main.S["pezzi"].size(), " passi ", passi)
			main.overlay = "taccuino"
			main._ridisegna()
			main.overlay = "fine"
			main._ridisegna()
			main._avvia_replay()
			for i in 300:
				main._passo_replay(0.4)
			main._chiudi_replay()
			main.overlay = "regole"
			for pg in 11:
				main.pagina_regole = pg
				main._ridisegna()
			print("OK interfaccia ", conf)
			conf += 1
			if conf >= CONF.size():
				return true
			passi = 0
			main.S = {}
			return false
		if main._io_decido():
			main.attesa = 0
			main._consiglio()
			var m = main.consiglio_m
			match m.get("t", ""):
				"cubo", "disco":
					main._casella(int(m["c"]))
				"domanda", "ricerca", "rispondi":
					main._casella(int(m.get("c", 0)))
					main._manda(m)
		# accelera il computer
		main.attesa = 5.0
	if passi > 20000:
		print("TROPPO LUNGA fase=", main.S["fase"], " attore=", Regole.attore(main.S), " overlay=", main.overlay, " io=", main._io_decido(), " passa=", main.passa_a, " vista=", main.vista)
		return true
	return false
