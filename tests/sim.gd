extends SceneTree
## Partite automatiche IA contro IA: godot --headless --path . --script res://tests/sim.gd -- <partite> <livello> <avanzato 0/1> [giocatori]
func _init():
	var a = OS.get_cmdline_user_args()
	var np = int(a[0]) if a.size() > 0 else 3
	var liv = int(a[1]) if a.size() > 1 else 1
	var av = a.size() > 2 and a[2] == "1"
	var ng = int(a[3]) if a.size() > 3 else 0
	var rng = RandomNumberGenerator.new()
	rng.seed = 42
	var vinte = {}
	var turni = []
	var t0 = Time.get_ticks_msec()
	for p in np:
		var n = ng if ng > 0 else 2 + p % 4
		var g = []
		for i in n: g.append({"nome": "IA%d" % i, "tipo": "ia", "livello": (liv if liv >= 0 else i % 3)})
		var S = Regole.nuova(g, av, 1000 + p)
		var mosse = 0
		var tmax = 0
		while S["fase"] != "fine" and mosse < 600:
			var t1 = Time.get_ticks_msec()
			var att = Regole.attore(S)
			var m = IA.scegli(S, int(S["gioc"][att]["livello"]), rng)
			tmax = max(tmax, Time.get_ticks_msec() - t1)
			if m.is_empty() or not Regole.applica(S, m):
				print("ERRORE mossa ", m, " fase ", S["fase"])
				break
			mosse += 1
		var v = int(S["vinc"])
		vinte[S["gioc"][v]["livello"] if v >= 0 else -1] = vinte.get(S["gioc"][v]["livello"] if v >= 0 else -1, 0) + 1
		turni.append(S["giro"])
		print("partita ", p, " n=", n, " giri=", S["giro"], " mosse=", mosse, " vince ", v, " pezzi=", S["pezzi"].size(), " max ms/mossa=", tmax)
	print("vittorie per livello ", vinte, " ms totali ", Time.get_ticks_msec() - t0)
	quit()
