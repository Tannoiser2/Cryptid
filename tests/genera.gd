extends SceneTree
func _init():
	var t0 = Time.get_ticks_msec()
	var stat = {}
	for av in [false, true]:
		for n in [2, 3, 4, 5]:
			var g = []
			for i in n: g.append({"nome": "G%d" % i, "tipo": "ia", "livello": 1})
			var t1 = Time.get_ticks_msec()
			var S = Regole.nuova(g, av, n * 7 + (1 if av else 0))
			var tab = Regole.tabella(S)
			var ok = Regole.indizi_validi(tab, S["ind"])
			var nomi = []
			for i in S["ind"]: nomi.append(Dati.INDIZI[i]["corto"])
			print(av, " n=", n, " ok=", ok, " sol=", Regole.nome_cella(S["sol"]), " ms=", Time.get_ticks_msec() - t1, " ", nomi)
	print("totale ms ", Time.get_ticks_msec() - t0)
	quit()
