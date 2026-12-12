extends SceneTree
func _init() -> void:
	await process_frame
	printerr("avvio")
	var m := Motore.new()
	root.add_child(m)
	var ia := IA.new(m)
	var fz: Array = []
	for i in 3:
		fz.append({"col": Dati.COLORI[i], "ia": true})
	m.nuova_partita({"fazioni": fz, "seme": 5})
	var n := [0]
	m.richiesta.connect(func(f, req):
		n[0] += 1
		var r = ia.rispondi(f, req)
		if n[0] < 400 or n[0] % 500 == 0:
			printerr(n[0], " f", f, " ", req.get("chiave"), " -> ", r, "   [", req.get("testo","").left(50), "]")
		if n[0] < 6000:
			m.rispondi(int(req["id"]), r))
	m.gioca()
	var t := 0
	while not m.S["finita"] and t < 30000 and n[0] < 20000:
		await process_frame
		t += 1
	printerr("ciclo ", m.S["ciclo"], " fase ", m.S["fase"], " finita ", m.S["finita"], " richieste ", n[0])
	for f in 3:
		printerr(m.fz(f)["nome"], " terre ", m.terre_di(f), " oro ", m.oro(f), " truppe ", m.truppe_sul_tabellone(f))
	for l in m.S["log"].slice(-40):
		printerr("  ", l)
	quit()
