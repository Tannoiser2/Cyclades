extends SceneTree
## Partita completa con tutti i giocatori "umani" guidati da un pilota automatico che usa l'interfaccia
## (tocchi sulle aree, sui pulsanti, sulle tessere degli dei): verifica che l'interfaccia non si blocchi.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 3
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.guida = a.size() > 1 and a[1] == "g"
	main.controllo = []
	var fz: Array = []
	for i in n:
		fz.append({"col": Dati.COLORI[i], "ia": false, "giocatore": (i / 2) if n == 4 and a.size() > 2 else i})
		main.controllo.append("umano")
	main._inizia_partita({"fazioni": fz, "squadre": n == 6 or a.size() > 2, "coppie": [0, 0, 1, 1, 2, 2], "seme": 99})
	main.M.pausa_animazioni = 0.0
	var passi := 0
	var risposte := 0
	while not main.M.S["finita"] and passi < 60000 and main.M.S["ciclo"] < 30:
		await process_frame
		passi += 1
		var r: Dictionary = main.req
		if r.is_empty():
			continue
		var f := int(r["f"])
		var v = main.ia.rispondi(f, r)
		if main.popup and is_instance_valid(main.popup):
			main.popup.queue_free()
		if r["tipo"] == "offerta":
			main._clic_dio(v["dio"])
			if v["dio"] != "apollo":
				main._rispondi(v)
		elif r["tipo"] == "aree" and (v is int or v is float):
			main._area_cliccata(int(v))
		else:
			main._rispondi(v)
		risposte += 1
	print("fine: ciclo ", main.M.S["ciclo"], " finita ", main.M.S["finita"], " vincitori ", main.M.S["vincitori"], " risposte ", risposte)
	quit()
