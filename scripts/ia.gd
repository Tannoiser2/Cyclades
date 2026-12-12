class_name IA
extends RefCounted
## Giocatore artificiale di Cyclades. Risponde alle richieste del motore secondo un piano per il turno.
## Strategia (da consigli di giocatori esperti): più strade verso le Metropoli insieme (edifici, Filosofi, Eroi,
## conquista), Metropoli sempre presidiate, attacchi solo con forza superiore, negare il dio che serve
## a chi sta per vincere, creature comprate quando cambiano la partita (Pegaso, Satiro, Grifone, Kraken...).

var m: Motore
var piani := {}        # fazione -> piano del turno in corso
var memoria := {}      # fazione -> dati del turno (contatori)

func _init(motore: Motore) -> void:
	m = motore

func rispondi(f: int, req: Dictionary):
	var k: String = req.get("chiave", "")
	match req.get("tipo", ""):
		"offerta":
			return offerta(f, req)
	match k:
		"piazza_terra":
			return _migliore(req["aree"], func(i): return _valore_partenza(f, i))
		"piazza_flotta":
			return _migliore(req["aree"], func(i): return _valore_mare(f, i))
		"piazza_truppa":
			return _migliore(req["aree"], func(i): return _minaccia(f, i) * 2.0 - m.forza_terra(i) * 1.5 + _valore_terra(i) * 0.3)
		"menu":
			return menu(f, req)
		"mantieni":
			return "si" if _vale_mantenere(f, req.get("creatura", "")) else "no"
		"sposta_creatura":
			return "resta"
		"costruisci":
			return _dove_costruire(f, req)
		"sostituisci":
			return req["opzioni"][0]["id"]
		"era_edificio", "bonus_edificio":
			return _edificio_mancante(f, req["opzioni"])
		"recluta_truppa", "recluta_mercenario", "posa_eroe", "posa_mercenario":
			return _terra_per_rinforzo(f, req["aree"])
		"recluta_flotta":
			return _mare_per_flotta(f, req["aree"])
		"prosperita":
			return _migliore(req["aree"], func(i): return -_minaccia(f, i) + (2.0 if m.terra(i) else 0.0) + m.forza_terra(i) * 0.2)
		"pentesilea":
			return "si"
		"prenota":
			return _migliore_carta(f, req["opzioni"])
		"scegli_eroe":
			return _migliore_eroe(req["opzioni"])
		"compra_creatura":
			return _scelta_creatura(f, req["opzioni"])
		"occhio":
			var c: String = req.get("carta", "")
			return "si" if _valore_creatura(f, c) >= 3.0 and m.oro(f) >= 1 else "no"
		"creso":
			return "si" if m.oro(f) >= 4 else "no"
		"ritirata", "ritirata_achille":
			return _ritirata(f, req)
		"con_eroi":
			return "si"
		"ettore":
			return "si"
	# piano di movimento in corso
	var p: Dictionary = piani.get(f, {})
	match k:
		"mare_da":
			return p.get("da", _primo(req))
		"mare_a":
			return p.get("a", _primo(req))
		"quante_flotte":
			return int(p.get("n", req["max"]))
		"terra_da", "teletrasporto_da":
			return p.get("da", _primo(req))
		"terra_a", "teletrasporto_a":
			if p.has("a") and req["aree"].has(p["a"]):
				return p["a"]
			return _primo(req)
		"quale_eroe":
			return p.get("eroe", req["opzioni"][0]["id"])
		"quante_truppe":
			return int(clamp(p.get("t", req["max"]), req["min"], req["max"]))
		"quanti_mercenari":
			return int(clamp(p.get("m", req["max"]), req["min"], req["max"]))
	# creature e casi vari: scelta ragionevole
	return _generico(f, req)

# ===================================================================== valutazioni

func _migliore(lista: Array, val: Callable):
	if lista.is_empty():
		return null
	var best = lista[0]
	var bv := -INF
	for x in lista:
		var v: float = val.call(x)
		v += randf() * 0.01
		if v > bv:
			bv = v
			best = x
	return best

func _primo(req: Dictionary):
	if req.get("tipo") == "aree":
		if not req["aree"].is_empty():
			return req["aree"][0]
		return req["extra"][0]["id"] if not req["extra"].is_empty() else null
	if req.get("tipo") == "scelta":
		return req["opzioni"][0]["id"]
	if req.get("tipo") == "numero":
		return req["max"]
	return null

func _valore_terra(i: int) -> float:
	var d: Dictionary = Dati.aree[i]
	var v: float = d["corn"] * 2.0 + m.A(i)["pro"] * 1.5 + d.get("siti", []).size() * 1.0 + d["sac"] * 1.5
	for k in m.A(i)["ed"]:
		v += 6.0 if m.A(i)["ed"][k]["b"] == "metropoli" else 1.5
	return v

func _valore_partenza(f: int, i: int) -> float:
	var v := _valore_terra(i)
	v += m.n_terre_isola(m.isola(i)) * 0.4
	var liberi := 0
	for j in m.vicini(i):
		if not m.terra(j) and m.A(j)["f"] < 0:
			liberi += 1
		if m.A(j)["f"] >= 0 and not m.alleati(f, m.A(j)["f"]):
			v -= 1.5
	v += liberi * 0.3
	return v

func _valore_mare(f: int, i: int) -> float:
	var v: float = Dati.aree[i]["corn"] * 2.0
	for j in m.vicini(i):
		if m.terra(j) and m.A(j)["f"] < 0:
			v += 0.5
	return v

## forza nemica che può arrivare sull'area i (truppe nelle terre da cui si raggiunge i)
func _minaccia(f: int, i: int) -> float:
	var tot := 0.0
	for j in m.S["attive"]:
		if not m.terra(j):
			continue
		var g: int = m.A(j)["f"]
		if g < 0 or m.alleati(f, g) or m.forza_terra(j) <= 0:
			continue
		if m.terre_raggiungibili(j, g).has(i):
			tot += m.forza_terra(j)
	return tot

func _minaccia_mare(f: int, i: int) -> float:
	var tot := 0.0
	for j in m.vicini(i):
		if not m.terra(j) and m.A(j)["t"] > 0 and not m.alleati(f, m.A(j)["f"]):
			tot += m.A(j)["t"]
	return tot

func _tipi_posseduti(f: int) -> Array:
	var e := m.edifici_di(f, m.S["squadre"])
	var r: Array = []
	for b in Dati.EDIFICI:
		if e[b] > 0:
			r.append(b)
	return r

func _edificio_mancante(f: int, opzioni: Array):
	var hai := _tipi_posseduti(f)
	for o in opzioni:
		if not hai.has(o["id"]):
			return o["id"]
	return opzioni[0]["id"]

func _dove_costruire(f: int, req: Dictionary):
	var aree: Array = req["aree"]
	if aree.is_empty():
		return req["extra"][0]["id"] if not req["extra"].is_empty() else null
	var metro: bool = req.get("edificio", "") == "metropoli"
	return _migliore(aree, func(i): return m.forza_terra(i) * (2.0 if metro else 1.0) - _minaccia(f, i) * (1.5 if metro else 0.5) + m.siti_liberi(i).size() * 0.5)

func _terra_per_rinforzo(f: int, aree: Array):
	var p: Dictionary = piani.get(f, {})
	if p.has("rinforzo") and aree.has(p["rinforzo"]):
		return p["rinforzo"]
	return _migliore(aree, func(i): return _minaccia(f, i) - m.forza_terra(i) + (4.0 if m.ha_metropoli(i) else 0.0) + _valore_terra(i) * 0.2)

func _mare_per_flotta(f: int, aree: Array):
	var p: Dictionary = piani.get(f, {})
	if p.has("mare") and aree.has(p["mare"]):
		return p["mare"]
	return _migliore(aree, func(i): return _minaccia_mare(f, i) + (1.0 if m.A(i)["f"] == f else 0.0) + Dati.aree[i]["corn"] * 1.5 + _terre_nemiche_vicine(f, i) * 0.8)

func _terre_nemiche_vicine(f: int, i: int) -> int:
	var n := 0
	for j in m.vicini(i):
		if m.terra(j) and m.A(j)["f"] >= 0 and not m.alleati(f, m.A(j)["f"]):
			n += 1
	return n

func _vale_mantenere(f: int, c: String) -> bool:
	if c in ["cerbero", "nereide", "minotauro", "kraken", "medusa"]:
		return true
	return c in ["idra", "chirone", "tifone", "polifemo", "gerione", "cinghiale"] and m.fz(f)["sac"] >= 2

func _migliore_eroe(opzioni: Array):
	var pref := ["aiace", "ettore", "odisseo", "pentesilea", "achille", "perseo", "elena", "creso", "pericle", "ippolita", "antigone", "giasone", "penelope", "eracle", "leto", "pandora"]
	var best = opzioni[0]["id"]
	var bi := 99
	for o in opzioni:
		var e: String = o.get("carta", "")
		var ix := pref.find(e)
		if ix >= 0 and ix < bi:
			bi = ix
			best = o["id"]
	return best

func _migliore_carta(f: int, opzioni: Array):
	return _migliore(opzioni.map(func(o): return o["id"]), func(k): return _valore_creatura(f, m.S["cre_traccia"][int(k)]))

func _ritirata(f: int, req: Dictionary):
	var d := int(req.get("battaglia", -1))
	var aree: Array = req["aree"]
	if aree.is_empty() or d < 0:
		return "resta"
	if m.terra(d):
		if req.get("ruolo") == "dif":
			if m.ha_metropoli(d):
				return "resta"
			return aree[0] if m.forza_terra(d) <= 1 else "resta"
		return "resta"
	if req.get("ruolo") == "dif" and m.A(d)["t"] <= 1:
		return aree[0]
	return "resta"

# ===================================================================== offerte

func _utilita(f: int, d: String) -> float:
	var hai := _tipi_posseduti(f)
	var mancanti := 4 - hai.size()
	var u := 0.0
	var oro := m.oro(f)
	var b: String = Dati.EDIFICIO_DIO.get(d, "")
	if b != "":
		if not hai.has(b):
			u += 3.0 + (10.0 if mancanti == 1 else 0.0) + (2.0 if mancanti == 2 else 0.0)
		else:
			u += 0.8
	match d:
		"atena":
			var fil: int = m.fz(f)["fil"]
			u += 2.5 + fil * 1.5
			if fil == 3:
				u += 10.0
			elif fil == 2 and oro >= 4:
				u += 7.0
		"zeus":
			u += 2.5 + (1.0 if m.fz(f)["sac"] < 2 else 0.0)
			u += _miglior_creatura_val(f) * 0.3
		"poseidone":
			u += 1.5 + _minaccia_navale(f) * 0.8
			u += _opportunita_navale(f) * 1.5
		"ares":
			u += 1.5 + _opportunita_terra(f) + _pericolo(f) * 0.6
		"era":
			u += 2.0
			if mancanti == 1:
				u += 9.0
			elif mancanti >= 2:
				u += 2.5
			if oro >= 6 and m.S["eroi_traccia"].any(func(x): return x != ""):
				u += 2.0
		"apollo":
			u = 3.5 + (1.5 if m.terre_di(f).size() <= 2 else 0.0) - oro / 8.0
	# negare il dio a chi sta per vincere
	for g in m.n_fz():
		if m.alleati(f, g):
			continue
		if m.metropoli_squadra(g) >= int(m.S["metropoli_vittoria"]) - 1 and d != "apollo":
			u += 3.0
	return u

func _miglior_creatura_val(f: int) -> float:
	var best := 0.0
	for c in m.S["cre_traccia"]:
		if c != "":
			best = max(best, _valore_creatura(f, c))
	return best

func _minaccia_navale(f: int) -> float:
	var t := 0.0
	for i in m.mari_di(f):
		t += _minaccia_mare(f, i)
	return t

func _opportunita_navale(f: int) -> float:
	var best := 0.0
	for i in m.mari_di(f):
		for j in m.mari_vicini(i, f):
			var g: int = m.A(j)["f"]
			if g >= 0 and not m.alleati(f, g) and m.A(j)["t"] < m.A(i)["t"]:
				best = max(best, float(m.A(i)["t"] - m.A(j)["t"]))
	return best

## miglior attacco di terra possibile ora: (valore del bersaglio) se la forza basta
func _opportunita_terra(f: int) -> float:
	var a := miglior_attacco(f, false)
	if a.is_empty():
		return 0.0
	return a["v"]

func _pericolo(f: int) -> float:
	var t := 0.0
	for i in m.terre_di(f):
		var mi := _minaccia(f, i)
		if mi > m.forza_terra(i) + m.fortezze(i):
			t += 1.0 + (3.0 if m.ha_metropoli(i) else 0.0)
	return t

func offerta(f: int, req: Dictionary) -> Dictionary:
	var vietato: String = req.get("vietato", "")
	var best := {"dio": "apollo"}
	var bv := -INF
	var apollo_libero: bool = not m.S["off"].has("apollo")
	if apollo_libero:
		bv = _utilita(f, "apollo")
	for d in req["dei"]:
		if d == vietato:
			continue
		var poss := m.offerte_possibili(f, d)
		if poss.is_empty():
			continue
		# niente guerre d'asta col compagno di squadra
		if m.S["off"].has(d) and m.alleati(f, int(m.S["off"][d][0])):
			continue
		var u := _utilita(f, d)
		var prezzo: int = poss[0]
		var peso := 0.9 if m.oro(f) < 10 else (0.6 if m.oro(f) < 20 else (0.4 if m.oro(f) < 35 else 0.25))
		var netto = u - max(0, prezzo - int(m.fz(f)["sac"])) * peso
		if netto > bv:
			bv = netto
			var val: int = prezzo
			# un gradino in più se il dio vale molto e nessuno l'ha ancora preso
			var ricco := m.oro(f) >= 20
			if ricco and poss.size() > 2 and u > 4.0:
				val = poss[min(3 if m.oro(f) >= 35 else 2, poss.size() - 1)]
			elif not m.S["off"].has(d) and u > 8.0 and poss.size() > 1:
				val = poss[min(2, poss.size() - 1)]
			elif not m.S["off"].has(d) and u > 5.0 and poss.size() > 1:
				val = poss[1]
			best = {"dio": d, "valore": val}
	if best["dio"] == "apollo" and not apollo_libero:
		# Apollo occupato: il dio meno caro
		for d in req["dei"]:
			if d == vietato:
				continue
			var poss := m.offerte_possibili(f, d)
			if not poss.is_empty():
				return {"dio": d, "valore": poss[0]}
	return best

# ===================================================================== turno del dio

func menu(f: int, req: Dictionary):
	var d: String = req.get("dio", "")
	var ops: Array = req["opzioni"]
	var ok := {}
	for o in ops:
		if o.get("ok", true):
			ok[o["id"]] = o
	var mem: Dictionary = memoria.get(f, {})
	if mem.get("turno", -1) != m.S["ciclo"] * 10 + Dati.DEI.find(d):
		mem = {"turno": m.S["ciclo"] * 10 + Dati.DEI.find(d), "mosse": 0, "creature": 0}
		memoria[f] = mem
	piani.erase(f)
	mem["passi"] = int(mem.get("passi", 0)) + 1
	if mem["passi"] > 25:
		return "fine"
	var oro := m.oro(f)
	# 1) sacrifici che danno una Metropoli
	for id in ok:
		if str(id).begins_with("sacrifica:"):
			var e := str(id).substr(10)
			if e != "ettore" or m.fz(f)["sac"] >= 2:
				return id
	# 2) creature che cambiano la partita
	if ok.has("creatura") and mem["creature"] < 2:
		var cc := m._creature_comprabili(f)
		var bestc := -1
		var bv := 2.5
		for x in cc:
			var v = _valore_creatura(f, m.S["cre_traccia"][x[0]]) - x[1]
			if v > bv - 2.5 and _valore_creatura(f, m.S["cre_traccia"][x[0]]) - x[1] * 0.8 > bv:
				bv = _valore_creatura(f, m.S["cre_traccia"][x[0]]) - x[1] * 0.8
				bestc = x[0]
		if bestc >= 0 and oro - _riserva(f, d) >= 0:
			mem["creatura_scelta"] = bestc
			mem["creature"] += 1
			return "creatura"
	match d:
		"atena":
			if ok.has("filosofo") and (m.fz(f)["fil"] >= 2 or oro >= 9):
				return "filosofo"
		"zeus":
			if ok.has("occhio"):
				return "occhio"
			if ok.has("sacerdotessa") and oro >= 8:
				return "sacerdotessa"
		"poseidone":
			var att := miglior_attacco_navale(f)
			if ok.has("muovi_mare") and not att.is_empty() and mem["mosse"] < 4:
				piani[f] = att
				mem["mosse"] += 1
				return "muovi_mare"
			if ok.has("flotta") and oro >= ok["flotta"]["costo"] + 1 and m.flotte_sul_tabellone(f) < 6:
				return "flotta"
		"ares":
			var att := miglior_attacco(f, false)
			if ok.has("truppa") and oro >= ok["truppa"]["costo"] + (1 if not att.is_empty() else 0):
				if not att.is_empty():
					piani[f] = {"rinforzo": att["da"]}
				return "truppa"
			if ok.has("muovi_terra") and not att.is_empty() and mem["mosse"] < 4:
				piani[f] = att
				mem["mosse"] += 1
				return "muovi_terra"
		"era":
			if ok.has("eroe") and oro >= 5:
				return "eroe"
			if ok.has("mercenario") and oro >= ok["mercenario"]["costo"] + 1:
				return "mercenario"
	# mosse eroiche d'attacco
	if ok.has("mossa_eroica") and mem["mosse"] < 3:
		var att := miglior_attacco(f, true)
		if not att.is_empty() and oro >= 2:
			piani[f] = att
			mem["mosse"] += 1
			return "mossa_eroica"
	return "fine"

## soldi da tenere per il prossimo ciclo
func _riserva(f: int, d: String) -> int:
	return 1

## miglior attacco di terra: {da, a, t, m, eroe, v}
func miglior_attacco(f: int, eroica: bool) -> Dictionary:
	var best := {}
	var bv := 0.0
	for o in m._origini_terra(f, eroica):
		var a := m.A(o)
		var eroi: Array = a["e"]
		var eroe := ""
		if eroica:
			var miglior_e := ""
			var c_min := 99
			for e in eroi:
				var c := m.costo_mossa_eroica(f, e)
				if c < c_min and c <= m.oro(f):
					c_min = c
					miglior_e = e
			if miglior_e == "":
				continue
			eroe = miglior_e
		var lasciare := 1 if (m.ha_metropoli(o) or _minaccia(f, o) > 0) else 0
		var t: int = max(0, a["t"] - lasciare)
		var mm: int = a["m"]
		var forza := t + mm
		for e in (eroi if not eroica else [eroe]):
			forza += 2 if e == "aiace" else 1
		if eroica:
			forza = t + mm + (2 if eroe == "aiace" else 1)
		for j in m.terre_raggiungibili(o, f, eroica and eroe == "giasone"):
			var g: int = m.A(j)["f"]
			if g == f or not m.attaccabile(f, j):
				continue
			var difesa := float(m.forza_terra(j)) + (0 if eroe == "odisseo" else m.fortezze(j))
			if g >= 0 and m.A(j)["e"].has("ettore"):
				difesa += 1.0
			var v := _valore_terra(j)
			if g < 0:
				if forza < 1:
					continue
				v *= 0.6
			elif difesa == 0:
				v *= 1.2
			else:
				if forza < difesa + 2:
					continue
				v += 2.0
				if m.metropoli_squadra(g) >= int(m.S["metropoli_vittoria"]) - 1:
					v += 6.0
			# non svuotare troppo le difese
			if v > bv:
				bv = v
				best = {"da": o, "a": j, "t": t, "m": mm, "eroe": eroe, "v": v}
	return best

func miglior_attacco_navale(f: int) -> Dictionary:
	var best := {}
	var bv := 0.0
	for o in m._origini_mare(f):
		var n: int = m.A(o)["t"]
		for j in m.mari_vicini(o, f):
			if not m._mare_entrabile(j, f):
				continue
			var g: int = m.A(j)["f"]
			var v := 0.0
			if g >= 0 and g != f and m.A(j)["t"] > 0:
				var dif: float = m.A(j)["t"] + m.porti_nel_mare(j, g)
				if n + m.porti_nel_mare(j, f) < dif + 2:
					continue
				v = 3.0 + Dati.aree[j]["corn"] * 2.0 + _terre_nemiche_vicine(f, j)
			elif m.A(j)["t"] == 0:
				# espansione: mari con reddito o che aprono la strada verso terre nemiche
				v = Dati.aree[j]["corn"] * 1.5 + _terre_nemiche_vicine(f, j) * 0.6
				if n <= 1:
					v -= 0.5
				if v < 1.0:
					continue
			if v > bv:
				bv = v
				best = {"da": o, "a": j, "n": n if (g >= 0 and g != f) else max(1, n - (1 if Dati.aree[o]["corn"] > 0 else 0))}
	return best

# ===================================================================== creature

func _valore_creatura(f: int, c: String) -> float:
	var avv: Array = []
	for g in m.n_fz():
		if not m.alleati(f, g):
			avv.append(g)
	match c:
		"pegaso":
			return 8.0 if _bersaglio_teletrasporto(f).size() > 0 else 1.0
		"satiro":
			if m.fz(f)["fil"] == 3 and avv.any(func(g): return m.fz(g)["fil"] > 0):
				return 14.0
			return 2.0 if avv.any(func(g): return m.fz(g)["fil"] >= 2) else 0.5
		"grifone":
			var mx := 0
			for g in avv:
				mx = max(mx, m.oro(g))
			return mx / 2.0
		"graie":
			var tot := 0.0
			for i in m.terre_di(f) + m.mari_di(f):
				tot += m.reddito_area(i)
			return tot
		"kraken":
			var mx := 0
			for i in m.S["attive"]:
				if not m.terra(i) and m.A(i)["f"] >= 0 and not m.alleati(f, m.A(i)["f"]):
					mx = max(mx, int(m.A(i)["t"]))
			return mx * 1.8
		"tritone", "ciclope":
			var hai := _tipi_posseduti(f)
			return 12.0 if hai.size() == 3 else 1.5
		"empusa":
			var d: String = m.S.get("dio_corrente", "")
			if d == "atena" and m.fz(f)["fil"] >= 3:
				return 12.0
			return 3.0
		"minotauro":
			return 3.0 if _pericolo(f) > 0 else 1.0
		"cerbero", "nereide":
			return 3.0
		"arpia":
			return 2.0
		"sfinge":
			return 3.0
		"driade":
			return 2.0 if avv.any(func(g): return m.fz(g)["sac"] > 0) else 0.0
		"idra":
			return 3.0
		"medusa":
			return 2.0 if _pericolo(f) > 0 else 1.0
		"chirone":
			return 1.0
	return 1.0

func _bersaglio_teletrasporto(f: int) -> Dictionary:
	var best := {}
	var bv := 0.0
	for o in m.terre_di(f):
		var forza := m.forza_terra(o) - 1
		if forza < 2:
			continue
		for j in m.S["attive"]:
			if not m.terra(j):
				continue
			var g: int = m.A(j)["f"]
			if g < 0 or m.alleati(f, g) or not m.attaccabile(f, j):
				continue
			var dif := m.forza_terra(j) + m.fortezze(j)
			if forza >= dif + 2:
				var v := _valore_terra(j)
				if v > bv:
					bv = v
					best = {"da": o, "a": j, "t": max(0, m.A(o)["t"] - 1), "m": m.A(o)["m"]}
	return best

func _scelta_creatura(f: int, opzioni: Array):
	var mem: Dictionary = memoria.get(f, {})
	if mem.has("creatura_scelta"):
		var k = mem["creatura_scelta"]
		mem.erase("creatura_scelta")
		for o in opzioni:
			if o["id"] == k:
				_prepara_piano_creatura(f, o.get("carta", ""))
				return k
	var o = opzioni[0]
	_prepara_piano_creatura(f, o.get("carta", ""))
	return o["id"]

func _prepara_piano_creatura(f: int, c: String) -> void:
	if c == "pegaso":
		piani[f] = _bersaglio_teletrasporto(f)

func _generico(f: int, req: Dictionary):
	var k: String = req.get("chiave", "")
	if req.get("tipo") == "numero":
		return req["max"]
	if req.get("tipo") == "scelta":
		var ops: Array = req["opzioni"]
		match k:
			"satiro", "driade", "grifone":
				return _migliore(ops.map(func(o): return o["id"]), func(g): return m.oro(int(g)) + m.fz(int(g))["fil"] * 3 + m.fz(int(g))["sac"])
			"sfinge", "chimera":
				return _migliore(ops.map(func(o): return o["id"]), func(c): return _valore_creatura(f, str(c)))
			"ippalettrione":
				return "fil" if m.fz(f)["fil"] >= 2 else "sac"
			"pandora":
				return ops[0]["id"]
		for o in ops:
			if str(o["id"]) not in ["annulla", "no", "resta"]:
				return o["id"]
		return ops[0]["id"]
	if req.get("tipo") == "aree":
		var aree: Array = req["aree"]
		if aree.is_empty():
			return req["extra"][0]["id"] if not req["extra"].is_empty() else null
		match k:
			"posa_creatura":
				return _dove_creatura(f, req.get("creatura", ""), aree)
			"arpia":
				return _migliore(aree, func(i): return (-5.0 if m.alleati(f, m.A(i)["f"]) else _valore_terra(i) + (3.0 if m.forza_terra(i) == 1 else 0.0)))
			"gigante", "tritone":
				return _migliore(aree, func(i): return m.A(i)["m"] + _valore_terra(i) * 0.2)
			"silfide1", "silfide2":
				return _migliore(aree, func(i): return (2.0 if m.A(i)["f"] == f else 0.0) + m.A(i)["t"])
			"idra":
				return _migliore(aree, func(i): return -5.0 if m.alleati(f, m.A(i)["f"]) else 1.0)
			"sfratto":
				return aree[0]
		return _migliore(aree, func(i): return (1.0 if m.A(i)["f"] == f else 0.0) + m.forza_terra(i) * 0.1)
	return _primo(req)

func _dove_creatura(f: int, c: String, aree: Array):
	match c:
		"kraken":
			return _migliore(aree, func(i): return (m.A(i)["t"] * 2.0 if m.A(i)["f"] >= 0 and not m.alleati(f, m.A(i)["f"]) else -3.0))
		"cerbero", "nereide", "cinghiale", "medusa":
			return _migliore(aree, func(i): return (_valore_terra(i) + m.forza_terra(i) if m.A(i)["f"] >= 0 and not m.alleati(f, m.A(i)["f"]) else -3.0))
		"polifemo", "tifone":
			return _migliore(aree, func(i): return float(_terre_nemiche_vicine(f, i)) - (2.0 if m.A(i)["f"] == f else 0.0))
		"minotauro", "chirone", "idra", "gerione":
			return _migliore(aree, func(i): return (_minaccia(f, i) + _valore_terra(i) if m.A(i)["f"] == f else -1.0))
	return aree[0]
