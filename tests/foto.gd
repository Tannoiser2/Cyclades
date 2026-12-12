extends SceneTree
## Screenshot della partita: godot --path . --script tests/foto.gd -- <uscita.png> [larghezza altezza] [scenario]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0] if a.size() > 0 else "/tmp/foto.png"
	var w := int(a[1]) if a.size() > 1 else 1440
	var h := int(a[2]) if a.size() > 2 else 1080
	var scen := a[3] if a.size() > 3 else "partita"
	root.size = Vector2i(w, h)
	DisplayServer.window_set_size(Vector2i(w, h))
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	if scen == "menu":
		pass
	elif scen == "config":
		main._schermata_configura()
	elif scen == "regole":
		main._mostra_regolamento(int(a[4]) if a.size() > 4 else 0)
	else:
		var tipi := ["umano", "ia", "ia", "ia", "ia", "ia"]
		var n := int(a[4]) if a.size() > 4 else 3
		main.controllo = []
		var fz: Array = []
		for i in n:
			fz.append({"col": Dati.COLORI[i], "ia": scen != "partita" or i > 0})
			main.controllo.append("ia" if (scen != "partita" or i > 0) else "umano")
		main.velocita_ia = 50.0
		main._inizia_partita({"fazioni": fz, "squadre": n == 6, "seme": 7})
		main.M.pausa_animazioni = 0.0
		var passi := int(a[5]) if a.size() > 5 else 200
		var cerca := a[6] if a.size() > 6 else ""
		main.guida = cerca != ""
		for k in passi:
			await process_frame
			if cerca != "" and not main.req.is_empty():
				if main.popup and is_instance_valid(main.popup) and k < passi - 40:
					main.popup.queue_free()
				if main.req.get("chiave", "") == cerca and int(main.M.S["ciclo"]) >= 2:
					break
				var v = main.ia.rispondi(int(main.req["f"]), main.req)
				main._rispondi(v)
	for k in 30:
		await process_frame
	var img := root.get_texture().get_image()
	img.save_png(out)
	print("salvato ", out)
	quit()
