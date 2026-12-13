extends SceneTree
## Il tutorial si può completare: ogni lezione avanza con il pulsante o con la mossa richiesta.
var main
var passi := 0
func _initialize():
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	passi += 1
	if passi == 3:
		main._avvia_tutorial()
	if passi < 4:
		return false
	var L = Guida.lezioni()
	if main.tutorial >= L.size() or main.S["fase"] == "fine":
		print("TUTORIAL OK: lezione ", main.tutorial, " di ", L.size(), " fase ", main.S["fase"], " passi ", passi)
		return true
	var att = L[main.tutorial]["attende"]
	if main.overlay != "":
		main.overlay = ""
	if att == "avanti":
		main.tutorial += 1
	elif att == "taccuino":
		main.tut_taccuino = true
		main.tutorial += 1
	elif main._io_decido():
		var m = IA.scegli(main.S, 2)
		if att == "domanda" and main.S["fase"] == "turno" and m["t"] == "ricerca":
			var g = Regole.attore(main.S)
			for c in 108:
				var b = Regole.bersagli(main.S, g, c)
				if not b.is_empty():
					m = {"t": "domanda", "g": g, "b": b[0], "c": c}
					break
		if m["t"] in ["cubo", "disco"]:
			main._casella(int(m["c"]))
		else:
			main._manda(m)
	main.attesa = 5.0
	if passi > 5000:
		print("TUTORIAL BLOCCATO alla lezione ", main.tutorial, " fase ", main.S["fase"])
		return true
	return false
