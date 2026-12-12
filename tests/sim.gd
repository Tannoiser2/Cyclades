extends SceneTree
## Partite automatiche fra IA (godot --headless --script tests/sim.gd -- [fazioni] [partite] [squadre])

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var nf := int(a[0]) if a.size() > 0 else 3
	var np := int(a[1]) if a.size() > 1 else 3
	var sq := a.size() > 2 and a[2] == "s"
	await process_frame
	var vinte := {}
	var cicli_tot := 0
	for k in np:
		var m := Motore.new()
		root.add_child(m)
		var ia := IA.new(m)
		var fz: Array = []
		for i in nf:
			fz.append({"col": Dati.COLORI[i], "ia": true})
		m.nuova_partita({"fazioni": fz, "squadre": sq, "seme": 1000 + k})
		m.richiesta.connect(func(f, req): m.rispondi(int(req["id"]), ia.rispondi(f, req)))
		var t0 := Time.get_ticks_msec()
		var fine := [false]
		m.finita.connect(func(v): fine[0] = true)
		m.gioca()
		while not m.S["finita"] and m.S["ciclo"] < 40:
			await process_frame
		var v: Array = m.S["vincitori"]
		cicli_tot += int(m.S["ciclo"])
		var met: Array = []
		for f in nf:
			met.append("%s:%dM/%do/%dT" % [m.fz(f)["col"], m.metropoli(f), m.oro(f), m.terre_di(f).size()])
		print("partita %d: %d cicli, vince %s  [%s]  %d ms" % [k, m.S["ciclo"], str(v), ", ".join(met), Time.get_ticks_msec() - t0])
		for f in v:
			vinte[f] = vinte.get(f, 0) + 1
		m.queue_free()
	print("vittorie per posto: ", vinte, "  cicli medi: ", float(cicli_tot) / np)
	quit()
