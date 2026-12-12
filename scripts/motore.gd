class_name Motore
extends Node
## Regole di Cyclades (Legendary Edition). Tutto lo stato della partita sta nel dizionario S (salvabile in JSON).
## Il motore gira come una sequenza con await: quando serve una decisione emette `richiesta(f, req)` e aspetta
## `rispondi(id, valore)` (dal giocatore umano, dall'IA o da un giocatore online).

signal richiesta(f: int, req: Dictionary)
signal cambiato
signal evento(tipo: String, d: Dictionary)
signal finita(vincitori: Array)
signal _risposto(r: Array)

var S: Dictionary = {}
var richiesta_attuale: Dictionary = {}
var _nreq := 0
var _att := {}            # aree attive (cache)
var pausa_animazioni := 0.0   # secondi di attesa per le animazioni (0 nei test)
var rng := RandomNumberGenerator.new()

# ===================================================================== preparazione

## config: {fazioni: [{col, nome, ia}], squadre: bool, seme: int}
## 2 giocatori = 4 fazioni a squadre (ognuno ne guida due); 6 fazioni = sempre a squadre
func nuova_partita(config: Dictionary) -> void:
	Dati.carica()
	var fz: Array = config.get("fazioni", [])
	var n := fz.size()
	var squadre: bool = config.get("squadre", false) or n == 6
	rng.seed = int(config.get("seme", Time.get_ticks_usec()))
	S = {"versione": 1, "ciclo": 0, "fase": "piazzamento", "passo": 0, "squadre": squadre, "log": [], "finita": false,
		"vincitori": [], "fz": [], "casse": [], "metropoli_vittoria": int(config.get("metropoli", 3))}
	var casse := {}
	for i in n:
		var d: Dictionary = fz[i]
		var sq := (i / 2) if squadre else i
		if squadre and config.has("coppie"):
			sq = int(config["coppie"][i])
		if not casse.has(sq):
			casse[sq] = S["casse"].size()
			S["casse"].append(10 if squadre else 5)
		S["fz"].append({"col": d.get("col", Dati.COLORI[i]), "nome": d.get("nome", Dati.FAZIONI[Dati.COLORI[i]]),
			"giocatore": int(d.get("giocatore", i)), "squadra": sq, "cassa": casse[sq], "sac": 0, "fil": 0,
			"eroi": [], "eroi_ciclo": [], "creature": [], "sotto_eracle": [], "metro_carta": 0, "eliminata": false,
			"ia": bool(d.get("ia", false))})
	# aree attive e stato delle aree
	var tessere: Array = Dati.disposizione(n)
	S["attive"] = []
	S["A"] = [null]
	for i in range(1, Dati.aree.size()):
		var a: Dictionary = Dati.aree[i]
		var on := tessere.has(int(a["tessera"]))
		if on:
			S["attive"].append(i)
		S["A"].append({"f": -1, "t": 0, "m": 0, "e": [], "c": false, "pro": 0, "oro": 0, "cr": "", "crf": -1, "ed": {}})
	_ricalcola_cache()
	# dei
	var dei := Dati.DEI.duplicate()
	_mescola(dei)
	S["dei"] = dei
	S["n_visibili"] = n - 1
	S["off"] = {}
	# mazzi
	var cm: Array = []
	for c in Dati.lista_creature():
		cm.append(c["id"])
	_mescola(cm)
	S["cre_mazzo"] = cm
	S["cre_scarti"] = []
	S["cre_traccia"] = ["", "", "", ""]
	S["cre_prenota"] = {}
	var em: Array = []
	for e in Dati.lista_eroi():
		em.append(e["id"])
	_mescola(em)
	S["eroi_mazzo"] = em
	S["eroi_scarti"] = []
	S["eroi_traccia"] = ["", ""]
	var bon := Dati.BONUS.duplicate()
	_mescola(bon)
	S["bonus"] = bon
	for k in 4:
		S["cre_traccia"][k] = _pesca_creatura()
	for k in 2:
		S["eroi_traccia"][k] = _pesca_eroe()
	var ordine: Array = range(n)
	_mescola(ordine)
	S["ordine"] = ordine
	S["mosse_eroiche"] = {}
	S["seme"] = rng.seed
	scrivi("Inizia la partita: %d fazioni%s." % [n, " a squadre" if squadre else ""])

func _ricalcola_cache() -> void:
	_att.clear()
	for i in S["attive"]:
		_att[int(i)] = true

func carica_stato(d: Dictionary) -> void:
	Dati.carica()
	S = d
	# JSON trasforma gli interi in float: li riporto a interi dove serve
	S["attive"] = S["attive"].map(func(x): return int(x))
	S["ordine"] = S["ordine"].map(func(x): return int(x))
	for i in range(1, S["A"].size()):
		var a: Dictionary = S["A"][i]
		for k in ["f", "t", "m", "pro", "oro", "crf"]:
			a[k] = int(a[k])
	for k in S["off"]:
		S["off"][k] = [int(S["off"][k][0]), int(S["off"][k][1])]
	for i in S["casse"].size():
		S["casse"][i] = int(S["casse"][i])
	for f in S["fz"]:
		for k in ["giocatore", "squadra", "cassa", "sac", "fil", "metro_carta"]:
			f[k] = int(f[k])
	var pr := {}
	for k in S["cre_prenota"]:
		pr[str(k)] = int(S["cre_prenota"][k])
	S["cre_prenota"] = pr
	rng.seed = int(S.get("seme", 1)) + int(S["ciclo"]) * 7919
	_ricalcola_cache()

func _mescola(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

func scrivi(t: String) -> void:
	S["log"].append(t)
	if S["log"].size() > 80:
		S["log"].pop_front()
	evento.emit("log", {"t": t})

func dado() -> int:
	return Dati.DADO[rng.randi_range(0, 5)]

# ===================================================================== richieste

func chiedi(f: int, req: Dictionary):
	_nreq += 1
	req["id"] = _nreq
	req["f"] = f
	richiesta_attuale = req
	cambiato.emit()
	richiesta.emit(f, req)
	while true:
		var r: Array = await _risposto
		if int(r[0]) == int(req["id"]):
			richiesta_attuale = {}
			return r[1]

func rispondi(id: int, v) -> void:
	# al fotogramma successivo: niente catene infinite di chiamate differite nello stesso fotogramma
	if is_inside_tree():
		get_tree().process_frame.connect(_emetti.bind(id, v), CONNECT_ONE_SHOT)
	else:
		call_deferred("_emetti", id, v)

func _emetti(id: int, v) -> void:
	_risposto.emit([id, v])

func attendi(t: float) -> void:
	if pausa_animazioni <= 0.0 or not is_inside_tree():
		return
	await get_tree().create_timer(t * pausa_animazioni).timeout

## scelta di un'area fra quelle date (con eventuali pulsanti extra)
func scegli_area(f: int, chiave: String, testo: String, aree: Array, extra: Array = [], dati: Dictionary = {}):
	if aree.is_empty() and extra.is_empty():
		return null
	var req := {"tipo": "aree", "chiave": chiave, "testo": testo, "aree": aree, "extra": extra}
	req.merge(dati)
	return await chiedi(f, req)

func scegli(f: int, chiave: String, testo: String, opzioni: Array, dati: Dictionary = {}):
	if opzioni.is_empty():
		return null
	var req := {"tipo": "scelta", "chiave": chiave, "testo": testo, "opzioni": opzioni}
	req.merge(dati)
	return await chiedi(f, req)

func numero(f: int, chiave: String, testo: String, minimo: int, massimo: int, dati: Dictionary = {}) -> int:
	if massimo <= minimo:
		return minimo
	var req := {"tipo": "numero", "chiave": chiave, "testo": testo, "min": minimo, "max": massimo}
	req.merge(dati)
	return int(await chiedi(f, req))

# ===================================================================== interrogazioni

func A(i: int) -> Dictionary:
	return S["A"][i]

func attiva(i: int) -> bool:
	return _att.has(i)

func terra(i: int) -> bool:
	return Dati.aree[i]["tipo"] == "T"

func n_fz() -> int:
	return S["fz"].size()

func fz(f: int) -> Dictionary:
	return S["fz"][f]

func alleati(f: int, g: int) -> bool:
	if f < 0 or g < 0:
		return false
	return f == g or (S["squadre"] and fz(f)["squadra"] == fz(g)["squadra"])

func oro(f: int) -> int:
	return int(S["casse"][fz(f)["cassa"]])

func paga(f: int, x: int) -> void:
	S["casse"][fz(f)["cassa"]] = max(0, oro(f) - x)

func incassa(f: int, x: int) -> void:
	S["casse"][fz(f)["cassa"]] = oro(f) + x

func vicini(i: int) -> Array:
	var r: Array = []
	for j in Dati.aree[i]["adj"]:
		if _att.has(j):
			r.append(j)
	return r

func terre_di(f: int) -> Array:
	var r: Array = []
	for i in S["attive"]:
		if terra(i) and A(i)["f"] == f:
			r.append(i)
	return r

func mari_di(f: int) -> Array:
	var r: Array = []
	for i in S["attive"]:
		if not terra(i) and A(i)["f"] == f and A(i)["t"] > 0:
			r.append(i)
	return r

func truppe_sul_tabellone(f: int) -> int:
	var n := 0
	for i in S["attive"]:
		if terra(i) and A(i)["f"] == f:
			n += int(A(i)["t"])
	return n

func flotte_sul_tabellone(f: int) -> int:
	var n := 0
	for i in S["attive"]:
		if not terra(i) and A(i)["f"] == f:
			n += int(A(i)["t"])
	return n

func mercenari_liberi() -> int:
	var n := 16
	for i in S["attive"]:
		n -= int(A(i)["m"])
	return n

func creatura_in(i: int) -> String:
	return A(i)["cr"]

func area_creatura(id: String) -> int:
	for i in S["attive"]:
		if A(i)["cr"] == id:
			return i
	return -1

func aree_creatura(id: String) -> Array:
	var r: Array = []
	for i in S["attive"]:
		if A(i)["cr"] == id:
			r.append(i)
	return r

## l'area è bloccata dal Cinghiale Calidonio
func inaccessibile(i: int) -> bool:
	return A(i)["cr"] == "cinghiale"

## il mare è chiuso alle flotte (Kraken nel mare, Polifemo su una terra adiacente)
func mare_chiuso(i: int) -> bool:
	if A(i)["cr"] == "kraken":
		return true
	for j in vicini(i):
		if terra(j) and A(j)["cr"] == "polifemo":
			return true
	return false

## mari adiacenti per le flotte di f (con Cariddi e Scilla)
func mari_vicini(i: int, f: int) -> Array:
	var r: Array = []
	for j in vicini(i):
		if not terra(j):
			r.append(j)
	if A(i)["cr"] == "cariddi" and A(i)["crf"] == f:
		for j in aree_creatura("cariddi"):
			if j != i and not r.has(j):
				r.append(j)
	return r

## edificio senza effetto per il Tifone in un mare adiacente
func annullato(i: int) -> bool:
	for j in vicini(i):
		if not terra(j) and A(j)["cr"] == "tifone":
			return true
	return false

func siti(i: int) -> Array:
	return Dati.aree[i].get("siti", [])

func siti_liberi(i: int) -> Array:
	var r: Array = []
	var ed: Dictionary = A(i)["ed"]
	for k in siti(i).size():
		if not ed.has(str(k)):
			r.append(k)
	return r

## numero di edifici base effettivi per tipo, di una fazione o della sua squadra
func edifici_di(f: int, squadra := false) -> Dictionary:
	var n := {"porto": 0, "fortezza": 0, "tempio": 0, "universita": 0, "metropoli": 0}
	for i in S["attive"]:
		if not terra(i):
			continue
		var g: int = A(i)["f"]
		if g < 0 or not (g == f or (squadra and alleati(f, g))):
			continue
		for k in A(i)["ed"]:
			var b: String = A(i)["ed"][k]["b"]
			if b == "metropoli":
				n["metropoli"] += 1
			elif not annullato(i):
				n[b] += 1
	return n

func metropoli(f: int) -> int:
	var n := int(fz(f)["metro_carta"])
	for i in S["attive"]:
		if terra(i) and A(i)["f"] == f:
			for k in A(i)["ed"]:
				if A(i)["ed"][k]["b"] == "metropoli":
					n += 1
	return n

func metropoli_squadra(f: int) -> int:
	var n := 0
	for g in n_fz():
		if alleati(f, g):
			n += metropoli(g)
	return n

func ha_metropoli(i: int) -> bool:
	for k in A(i)["ed"]:
		if A(i)["ed"][k]["b"] == "metropoli":
			return true
	return false

func templi(f: int) -> int:
	var e := edifici_di(f)
	return e["tempio"] + e["metropoli"]

## forza di un'area di terra (per l'IA e per l'interfaccia)
func forza_terra(i: int) -> int:
	var a := A(i)
	var s: int = a["t"] + a["m"]
	for e in a["e"]:
		s += 2 if e == "aiace" else 1
	if a["cr"] == "minotauro" and a["crf"] == a["f"] and a["f"] >= 0:
		s += 2
	return s

func fortezze(i: int, ippolita := false) -> int:
	if annullato(i):
		return 0
	var n := 0
	for k in A(i)["ed"]:
		var b: String = A(i)["ed"][k]["b"]
		if b == "fortezza" or b == "metropoli" or (ippolita and b == "porto"):
			n += 1
	return n

## porti di f che danno forza nel mare m
func porti_nel_mare(m: int, f: int, ippolita := false) -> int:
	var n := 0
	for j in vicini(m):
		if not terra(j) or A(j)["f"] != f or annullato(j):
			continue
		var ss: Array = siti(j)
		for k in A(j)["ed"]:
			var b: String = A(j)["ed"][k]["b"]
			if int(ss[int(k)]["mare"]) != m:
				continue
			if b == "porto" or b == "metropoli" or (ippolita and b == "fortezza"):
				n += 1
	return n

func isola(i: int) -> int:
	return int(Dati.aree[i].get("isola", -1))

func n_terre_isola(isola_id: int) -> int:
	var n := 0
	for i in S["attive"]:
		if terra(i) and isola(i) == isola_id:
			n += 1
	return n

## mari attraversabili da f per i movimenti di terra (flotte proprie o alleate; con Giasone anche nemiche)
func mare_ponte(m: int, f: int, giasone := false) -> bool:
	var a := A(m)
	if a["t"] <= 0 or a["f"] < 0:
		return false
	if mare_chiuso(m):
		return false
	return alleati(a["f"], f) or giasone

## aree di terra raggiungibili da i con un movimento (stessa isola adiacente o via catena di flotte)
func terre_raggiungibili(i: int, f: int, giasone := false) -> Array:
	var r: Array = []
	if A(i)["cr"] == "medusa":
		return r
	for j in vicini(i):
		if terra(j):
			r.append(j)
	var visti := {}
	var coda: Array = []
	for j in vicini(i):
		if not terra(j) and mare_ponte(j, f, giasone):
			coda.append(j)
			visti[j] = true
	while not coda.is_empty():
		var m: int = coda.pop_front()
		for j in mari_vicini(m, f):
			if not visti.has(j) and mare_ponte(j, f, giasone):
				visti[j] = true
				coda.append(j)
		for j in vicini(m):
			if terra(j) and j != i and not r.has(j):
				r.append(j)
	var ok: Array = []
	for j in r:
		if inaccessibile(j) or A(j)["cr"] == "medusa":
			continue
		var g: int = A(j)["f"]
		if g >= 0 and g != f and alleati(f, g):
			continue
		ok.append(j)
	return ok

func ultima_terra(g: int, i: int) -> bool:
	var t := terre_di(g)
	return t.size() == 1 and t[0] == i

## si può attaccare l'area? (non l'ultima terra di un giocatore, salvo vincere; non la Metropoli di Pentesilea)
func attaccabile(f: int, j: int) -> bool:
	var g: int = A(j)["f"]
	if g < 0 or alleati(f, g):
		return true
	if ultima_terra(g, j):
		var dopo := metropoli_squadra(f) + (1 if ha_metropoli(j) else 0)
		return dopo >= int(S["metropoli_vittoria"])
	return true

func dio_di(f: int) -> String:
	for d in S["off"]:
		if int(S["off"][d][0]) == f:
			return d
	return ""

func dei_visibili() -> Array:
	return S["dei"].slice(0, int(S["n_visibili"]))

# ===================================================================== flusso della partita

func gioca() -> void:
	while not S["finita"]:
		match S["fase"]:
			"piazzamento":
				await fase_piazzamento()
				S["fase"] = "ciclo"
				S["passo"] = 0
			"ciclo":
				await inizio_ciclo()
				S["fase"] = "offerte"
				salvataggio()
			"offerte":
				await fase_offerte()
				S["fase"] = "mantenimento"
			"mantenimento":
				await fase_mantenimento()
				S["fase"] = "azioni"
				S["passo"] = 0
				salvataggio()
			"azioni":
				await fase_azioni()
				S["fase"] = "fine"
			"fine":
				fine_ciclo()
				if not S["finita"]:
					S["fase"] = "ciclo"
	cambiato.emit()

signal da_salvare

func salvataggio() -> void:
	da_salvare.emit()
	cambiato.emit()

# ------------------------------------------------------------------ piazzamento

func fase_piazzamento() -> void:
	var ordine: Array = S["ordine"]
	var passo := int(S["passo"])
	# 1° giro: due terre su isole diverse, ognuna con una flotta
	var giri: Array = []
	for f in ordine:
		giri.append([f, 1])
		giri.append([f, 1])
	var rev := ordine.duplicate()
	rev.reverse()
	for f in rev:
		giri.append([f, 2])
	while passo < giri.size():
		var f: int = giri[passo][0]
		await piazza_una(f, int(giri[passo][1]))
		passo += 1
		S["passo"] = passo
		cambiato.emit()
	# truppe: 3 per fazione sulle sue 3 terre
	for f in rev:
		await piazza_truppe_iniziali(f)
	scrivi("Piazzamento concluso: inizia il primo Ciclo.")

func piazza_una(f: int, giro: int) -> void:
	var libere: Array = []
	var mie_isole := {}
	for i in terre_di(f):
		mie_isole[isola(i)] = true
	var compagni_isole := {}
	if S["squadre"]:
		for g in n_fz():
			if g != f and alleati(f, g):
				for i in terre_di(g):
					compagni_isole[isola(i)] = true
	for i in S["attive"]:
		if not terra(i) or A(i)["f"] >= 0:
			continue
		if giro == 1 and (mie_isole.has(isola(i)) or compagni_isole.has(isola(i))):
			continue
		# serve un mare adiacente libero per la flotta
		var mare := false
		for j in vicini(i):
			if not terra(j) and A(j)["f"] < 0:
				mare = true
		if mare:
			libere.append(i)
	if libere.is_empty():
		for i in S["attive"]:
			if terra(i) and A(i)["f"] < 0:
				libere.append(i)
	var testo := "Scegli una terra libera%s per i tuoi coloni." % (" su un'isola nuova" if giro == 1 else "")
	var t = await scegli_area(f, "piazza_terra", testo, libere, [], {"giro": giro})
	if t == null:
		return
	t = int(t)
	A(t)["f"] = f
	A(t)["c"] = true
	if Dati.aree[t]["sac"] > 0:
		fz(f)["sac"] += 1
		scrivi("%s prende una Sacerdotessa dall'area del tempio." % fz(f)["nome"])
	evento.emit("piazza", {"a": t, "f": f})
	cambiato.emit()
	var mari: Array = []
	for j in vicini(t):
		if not terra(j) and A(j)["f"] < 0:
			mari.append(j)
	var m = await scegli_area(f, "piazza_flotta", "Scegli un mare libero accanto per la flotta.", mari)
	if m != null:
		m = int(m)
		A(m)["f"] = f
		A(m)["t"] = 1
		evento.emit("piazza", {"a": m, "f": f})
	cambiato.emit()

func piazza_truppe_iniziali(f: int) -> void:
	var mie := terre_di(f)
	for k in 3:
		var t = await scegli_area(f, "piazza_truppa", "Metti una truppa (%d di 3) su una delle tue terre." % (k + 1), mie)
		if t == null:
			break
		A(int(t))["t"] += 1
		A(int(t))["c"] = false
		evento.emit("piazza", {"a": int(t), "f": f})
		cambiato.emit()

# ------------------------------------------------------------------ ciclo

func inizio_ciclo() -> void:
	S["ciclo"] += 1
	S["mosse_eroiche"] = {}
	scrivi("— Ciclo %d —" % S["ciclo"])
	for f in S["fz"]:
		f["eroi_ciclo"] = []
	if S["ciclo"] > 1:
		# dei: il primo va in fondo
		var d: Array = S["dei"]
		var primo = d.pop_front()
		d.append(primo)
		# eroi
		for k in 2:
			if S["eroi_traccia"][k] == "":
				S["eroi_traccia"][k] = _pesca_eroe()
		# creature: quella da 2 si scarta, le altre scendono
		var tr: Array = S["cre_traccia"]
		if tr[0] != "":
			_scarta_creatura(tr[0])
			S["cre_prenota"].erase("0")
			tr[0] = ""
		var nuove: Array = []
		var pren := {}
		for k in 4:
			if tr[k] != "":
				if S["cre_prenota"].has(str(k)):
					pren[str(nuove.size())] = S["cre_prenota"][str(k)]
				nuove.append(tr[k])
		while nuove.size() < 4:
			nuove.append(_pesca_creatura())
		S["cre_traccia"] = nuove
		S["cre_prenota"] = pren
	# reddito
	for f in n_fz():
		if not fz(f)["eliminata"]:
			reddito(f)
	cambiato.emit()

func _pesca_creatura() -> String:
	if S["cre_mazzo"].is_empty():
		S["cre_mazzo"] = S["cre_scarti"]
		S["cre_scarti"] = []
		_mescola(S["cre_mazzo"])
	if S["cre_mazzo"].is_empty():
		return ""
	return S["cre_mazzo"].pop_front()

func _scarta_creatura(id: String) -> void:
	if id == "":
		return
	S["cre_scarti"].append(id)
	if id == "chimera":
		S["cre_mazzo"].append_array(S["cre_scarti"])
		S["cre_scarti"] = []
		_mescola(S["cre_mazzo"])

func _pesca_eroe() -> String:
	if S["eroi_mazzo"].is_empty():
		return ""
	return S["eroi_mazzo"].pop_front()

func reddito_area(i: int) -> int:
	var x: int = Dati.aree[i]["corn"] + A(i)["pro"]
	if A(i)["cr"] == "idra":
		x *= 2
	return x

func reddito(f: int, ripetuto := false) -> int:
	var tot := 0
	for i in S["attive"]:
		var a := A(i)
		var chi: int = a["f"]
		if (a["cr"] == "cerbero" or a["cr"] == "nereide") and a["crf"] >= 0:
			chi = a["crf"]
		if chi != f:
			continue
		if terra(i) or a["t"] > 0:
			tot += reddito_area(i)
		if a["oro"] > 0 and a["f"] == f:
			tot += a["oro"]
			if not ripetuto:
				a["oro"] = 0
	incassa(f, tot)
	scrivi("%s incassa %d oro." % [fz(f)["nome"], tot])
	return tot

# ------------------------------------------------------------------ offerte

func fase_offerte() -> void:
	S["off"] = {}
	var ordine: Array = S["ordine"].duplicate()
	var vis := dei_visibili()
	for f in ordine:
		if fz(f)["eliminata"]:
			continue
		var da_piazzare: Array = [[f, ""]]
		while not da_piazzare.is_empty():
			var x: Array = da_piazzare.pop_front()
			var g: int = x[0]
			S["_vietato"] = x[1]
			var testo := "Fai la tua offerta a un dio (o scegli Apollo)."
			if x[1] != "":
				testo = "Sei stato scalzato da %s: fai un'offerta a un altro dio (o scegli Apollo)." % Dati.NOME_DIO[x[1]]
			var r = await chiedi(g, {"tipo": "offerta", "chiave": "offerta", "testo": testo, "dei": vis, "vietato": x[1]})
			if not valida_offerta(g, r):
				r = {"dio": "apollo"} if not S["off"].has("apollo") else _offerta_minima(g)
			var dio: String = r["dio"]
			var val := int(r.get("valore", 0))
			if dio == "apollo":
				S["off"]["apollo"] = [g, 0]
				scrivi("%s sceglie Apollo." % fz(g)["nome"])
			else:
				if S["off"].has(dio):
					var vecchio: int = S["off"][dio][0]
					da_piazzare.push_front([vecchio, dio])
					scrivi("%s offre %d a %s e scalza %s." % [fz(g)["nome"], val, Dati.NOME_DIO[dio], fz(vecchio)["nome"]])
				else:
					scrivi("%s offre %d a %s." % [fz(g)["nome"], val, Dati.NOME_DIO[dio]])
				S["off"][dio] = [g, val]
			evento.emit("offerta", {"f": g, "dio": dio, "v": val})
			cambiato.emit()
	S.erase("_vietato")
	# pagamento (sacerdotesse = sconto)
	for d in S["off"]:
		var f: int = S["off"][d][0]
		var v: int = S["off"][d][1]
		var costo = max(0, v - int(fz(f)["sac"]))
		paga(f, costo)

## offerte valide per f: quelle su dei liberi o più alte dell'attuale, che può pagare
func offerte_possibili(f: int, dio: String) -> Array:
	var r: Array = []
	var minimo := 0
	if S["off"].has(dio):
		if int(S["off"][dio][0]) == f:
			return r
		minimo = int(S["off"][dio][1]) + 1
	var budget := oro(f) + int(fz(f)["sac"])
	if S["squadre"]:
		# l'oro è comune: tolgo quanto ha già offerto il compagno
		for d in S["off"]:
			var g: int = S["off"][d][0]
			if g != f and alleati(f, g):
				budget -= max(0, int(S["off"][d][1]) - int(fz(g)["sac"]))
	for v in Dati.OFFERTE:
		if v >= minimo and v <= budget:
			r.append(v)
	return r

## un'offerta qualsiasi valida (se un giocatore risponde male): il primo dio libero a 0
func _offerta_minima(f: int) -> Dictionary:
	for d in dei_visibili():
		if not S["off"].has(d) and d != S.get("_vietato", ""):
			return {"dio": d, "valore": 0}
	for d in dei_visibili():
		var p := offerte_possibili(f, d)
		if not p.is_empty() and d != S.get("_vietato", ""):
			return {"dio": d, "valore": p[0]}
	return {"dio": "apollo"}

func valida_offerta(f: int, r) -> bool:
	if not (r is Dictionary):
		return false
	var dio: String = r.get("dio", "")
	if dio == S.get("_vietato", "") and dio != "":
		return false
	if dio == "apollo":
		return not S["off"].has("apollo")
	if not dei_visibili().has(dio):
		return false
	return offerte_possibili(f, dio).has(int(r.get("valore", -1)))

# ------------------------------------------------------------------ mantenimento creature

func fase_mantenimento() -> void:
	for f in n_fz():
		var mie: Array = fz(f)["creature"].duplicate()
		for id in mie:
			var dove := aree_creatura(id)
			if dove.is_empty():
				fz(f)["creature"].erase(id)
				continue
			var tiene := false
			if fz(f)["sac"] > 0:
				var r = await scegli(f, "mantieni", "Tieni %s scartando una Sacerdotessa?" % Dati.creature[id]["n"],
					[{"id": "si", "et": "Tieni (−1 Sacerdotessa)"}, {"id": "no", "et": "Lascia andare"}], {"creatura": id})
				tiene = r == "si"
			if not tiene:
				_togli_creatura(id)
				scrivi("%s lascia andare %s." % [fz(f)["nome"], Dati.creature[id]["n"]])
				continue
			fz(f)["sac"] -= 1
			scrivi("%s mantiene %s." % [fz(f)["nome"], Dati.creature[id]["n"]])
			# spostamento facoltativo
			if id != "cariddi":
				var da: int = dove[0]
				var dest: Array = _mete_creatura(id, da, f)
				if not dest.is_empty():
					var a = await scegli_area(f, "sposta_creatura", "Puoi spostare %s in un'area adiacente." % Dati.creature[id]["n"], dest,
						[{"id": "resta", "et": "Resta dov'è"}], {"creatura": id, "da": da})
					if a != null and str(a) != "resta":
						await _metti_creatura(id, int(a), f, da)
			if id == "idra":
				await _effetto_idra(f, area_creatura("idra"))
	cambiato.emit()

func _mete_creatura(id: String, da: int, f: int) -> Array:
	var r: Array = []
	var tipo_m: String = Dati.creature[id].get("mini", "")
	for j in vicini(da):
		if A(j)["cr"] != "":
			continue
		if tipo_m == "mare" and terra(j):
			continue
		if (tipo_m == "terra" or tipo_m == "terra_tua") and not terra(j):
			continue
		if tipo_m == "terra_tua" and A(j)["f"] != f:
			continue
		if A(j)["cr"] == "chirone":
			continue
		r.append(j)
	return r

func _togli_creatura(id: String) -> void:
	for i in aree_creatura(id):
		A(i)["cr"] = ""
		A(i)["crf"] = -1
	for f in S["fz"]:
		f["creature"].erase(id)
	_scarta_creatura(id)
	evento.emit("creatura_via", {"id": id})

# ------------------------------------------------------------------ azioni degli dei

func fase_azioni() -> void:
	var seq: Array = []
	for d in dei_visibili():
		if S["off"].has(d):
			seq.append(d)
	if S["off"].has("apollo"):
		seq.append("apollo")
	var passo := int(S["passo"])
	var nuovo_ordine: Array = S.get("_nuovo_ordine", [])
	while passo < seq.size():
		var d: String = seq[passo]
		var f: int = S["off"][d][0]
		S["dio_corrente"] = d
		S["giocatore_corrente"] = f
		S["acquisti"] = {"flotte": 0, "truppe": 0, "mercenari": 0, "extra": false, "occhio": false, "eroe": false, "mosse": 0}
		cambiato.emit()
		if not fz(f)["eliminata"]:
			scrivi("%s riceve il favore di %s." % [fz(f)["nome"], Dati.NOME_DIO[d]])
			evento.emit("turno", {"f": f, "dio": d})
			await turno_dio(f, d)
		nuovo_ordine.push_front(f)
		passo += 1
		S["passo"] = passo
		S["_nuovo_ordine"] = nuovo_ordine
		salvataggio()
		if S["finita"]:
			return
	S["ordine"] = nuovo_ordine
	S.erase("_nuovo_ordine")
	S["dio_corrente"] = ""
	S["giocatore_corrente"] = -1

func turno_dio(f: int, d: String) -> void:
	await azioni_gratuite(f, d)
	if d == "apollo" and not fz(f)["eroi"].has("leto"):
		return
	# azioni a pagamento, in qualsiasi ordine
	while not S["finita"]:
		await controlla_metropoli(f)
		var ops := opzioni_turno(f, d)
		var r = await scegli(f, "menu", "%s: scegli un'azione oppure concludi il turno." % Dati.NOME_DIO[d], ops, {"dio": d})
		if r == null or r == "fine":
			break
		await esegui_azione(f, d, str(r))
	await controlla_metropoli(f)

func azioni_gratuite(f: int, d: String) -> void:
	match d:
		"atena":
			await costruisci(f, "universita")
			await prendi_filosofo(f)
		"zeus":
			await costruisci(f, "tempio")
			fz(f)["sac"] += 1
			scrivi("%s riceve una Sacerdotessa." % fz(f)["nome"])
		"poseidone":
			await costruisci(f, "porto")
			await recluta_flotta(f)
		"ares":
			await costruisci(f, "fortezza")
			await recluta_truppa(f)
		"era":
			var mancanti: Array = []
			var e := edifici_di(f)
			for b in Dati.EDIFICI:
				if e[b] == 0:
					mancanti.append({"id": b, "et": Dati.NOME_EDIFICIO[b]})
			if mancanti.is_empty():
				for b in Dati.EDIFICI:
					mancanti.append({"id": b, "et": Dati.NOME_EDIFICIO[b]})
			var b = await scegli(f, "era_edificio", "Era: scegli quale Edificio base costruire.", mancanti)
			if b != null:
				await costruisci(f, str(b))
			await recluta_mercenario(f)
		"apollo":
			await dono_apollo(f)
	cambiato.emit()

func opzioni_turno(f: int, d: String) -> Array:
	var o: Array = []
	var acq: Dictionary = S["acquisti"]
	var soldi := oro(f)
	match d:
		"atena":
			if not acq["extra"]:
				o.append({"id": "filosofo", "et": "Altro Filosofo", "costo": 4, "ok": soldi >= 4})
		"zeus":
			if not acq["extra"]:
				o.append({"id": "sacerdotessa", "et": "Altra Sacerdotessa", "costo": 4, "ok": soldi >= 4})
			if not acq["occhio"] and not S["cre_mazzo"].is_empty():
				o.append({"id": "occhio", "et": "Guarda la prima Creatura del mazzo", "costo": 0, "ok": true})
		"poseidone":
			if acq["flotte"] < 3:
				var c: int = Dati.COSTO_FLOTTE[acq["flotte"]]
				o.append({"id": "flotta", "et": "Recluta una Flotta", "costo": c, "ok": soldi >= c and flotte_sul_tabellone(f) < 8 and not _mari_per_flotta(f).is_empty()})
			o.append({"id": "muovi_mare", "et": "Muovi Flotte", "costo": 1, "ok": soldi >= 1 and not _origini_mare(f).is_empty()})
		"ares":
			if acq["truppe"] < 3:
				var c: int = Dati.COSTO_TRUPPE[acq["truppe"]]
				o.append({"id": "truppa", "et": "Recluta una Truppa", "costo": c, "ok": soldi >= c and truppe_sul_tabellone(f) < 8 and not terre_di(f).is_empty()})
			o.append({"id": "muovi_terra", "et": "Muovi Truppe ed Eroi", "costo": 1, "ok": soldi >= 1 and not _origini_terra(f, false).is_empty()})
		"era":
			if acq["mercenari"] < 3:
				var c: int = Dati.COSTO_MERCENARI[acq["mercenari"]]
				o.append({"id": "mercenario", "et": "Recluta un Mercenario", "costo": c, "ok": soldi >= c and mercenari_liberi() > 0 and not terre_di(f).is_empty()})
			if not acq["eroe"]:
				o.append({"id": "eroe", "et": "Recluta un Eroe", "costo": 4, "ok": soldi >= 4 and S["eroi_traccia"].any(func(x): return x != "") and not terre_di(f).is_empty()})
	if d != "apollo":
		var cc := _creature_comprabili(f)
		if not cc.is_empty():
			o.append({"id": "creatura", "et": "Compra una Creatura", "costo": cc.map(func(x): return x[1]).min(), "ok": true})
	if d != "ares" and (d != "apollo" or fz(f)["eroi"].has("leto")):
		var orig := _origini_terra(f, true)
		if not orig.is_empty():
			o.append({"id": "mossa_eroica", "et": "Mossa eroica", "costo": 1, "ok": soldi >= 1})
	if d != "apollo" or fz(f)["eroi"].has("leto"):
		for e in fz(f)["eroi"]:
			if not fz(f)["eroi_ciclo"].has(e) and puo_sacrificare(f, e):
				if d == "apollo" and e != "leto":
					continue
				o.append({"id": "sacrifica:" + e, "et": "Sacrifica " + Dati.eroi[e]["n"], "costo": 0, "ok": true, "eroe": e})
	o.append({"id": "fine", "et": "Concludi il turno", "costo": 0, "ok": true})
	return o

func esegui_azione(f: int, d: String, id: String) -> void:
	var acq: Dictionary = S["acquisti"]
	if id.begins_with("sacrifica:"):
		await sacrifica_eroe(f, id.substr(10))
		return
	match id:
		"filosofo":
			if oro(f) >= 4:
				paga(f, 4)
				acq["extra"] = true
				await prendi_filosofo(f)
		"sacerdotessa":
			if oro(f) >= 4:
				paga(f, 4)
				acq["extra"] = true
				fz(f)["sac"] += 1
				scrivi("%s compra una Sacerdotessa." % fz(f)["nome"])
		"occhio":
			acq["occhio"] = true
			var top: String = S["cre_mazzo"][0]
			var ops: Array = [{"id": "no", "et": "Rimettila nel mazzo"}]
			if oro(f) >= 1:
				ops.push_front({"id": "si", "et": "Giocala per 1 oro"})
			var r = await scegli(f, "occhio", "La prima Creatura del mazzo è %s." % Dati.creature[top]["n"], ops, {"carta": top})
			if r == "si":
				paga(f, 1)
				S["cre_mazzo"].pop_front()
				await gioca_creatura(f, top)
		"flotta":
			var c: int = Dati.COSTO_FLOTTE[acq["flotte"]]
			if oro(f) >= c:
				if await recluta_flotta(f):
					paga(f, c)
					acq["flotte"] += 1
		"truppa":
			var c: int = Dati.COSTO_TRUPPE[acq["truppe"]]
			if oro(f) >= c:
				if await recluta_truppa(f):
					paga(f, c)
					acq["truppe"] += 1
		"mercenario":
			var c: int = Dati.COSTO_MERCENARI[acq["mercenari"]]
			if oro(f) >= c:
				if await recluta_mercenario(f):
					paga(f, c)
					acq["mercenari"] += 1
		"eroe":
			await recluta_eroe(f)
		"muovi_mare":
			await movimento_mare(f, true)
		"muovi_terra":
			await movimento_terra(f, false)
		"mossa_eroica":
			await movimento_terra(f, true)
		"creatura":
			await compra_creatura(f)
	cambiato.emit()

# ------------------------------------------------------------------ costruzioni e reclutamenti

## costruisce un edificio (base o metropoli) su un sito libero di una terra di f; se non ci sono siti liberi
## si può sostituire un proprio edificio base. Ritorna l'area o -1.
func costruisci(f: int, b: String, solo_area := -1, obbligo := false) -> int:
	var aree: Array = []
	var terre: Array = [solo_area] if solo_area >= 0 else terre_di(f)
	for i in terre:
		if not siti_liberi(i).is_empty():
			aree.append(i)
	var sostituisci := false
	if aree.is_empty():
		for i in terre:
			for k in A(i)["ed"]:
				if A(i)["ed"][k]["b"] != "metropoli":
					aree.append(i)
					break
		sostituisci = true
	if aree.is_empty():
		scrivi("%s non ha dove costruire: %s perso." % [fz(f)["nome"], Dati.NOME_EDIFICIO[b]])
		return -1
	var extra: Array = []
	if not obbligo and b != "metropoli":
		extra.append({"id": "rinuncia", "et": "Rinuncia a costruire"})
	var testo := "Scegli dove costruire: %s%s." % [Dati.NOME_EDIFICIO[b], " (sostituirà un tuo edificio)" if sostituisci else ""]
	var a = await scegli_area(f, "costruisci", testo, aree, extra, {"edificio": b})
	if a == null or str(a) == "rinuncia":
		return -1
	a = int(a)
	var sito := -1
	var libero := siti_liberi(a)
	if not libero.is_empty():
		sito = libero[0]
	else:
		var ops: Array = []
		for k in A(a)["ed"]:
			if A(a)["ed"][k]["b"] != "metropoli":
				ops.append({"id": int(k), "et": "Sostituisci " + Dati.NOME_EDIFICIO[A(a)["ed"][k]["b"]]})
		var s = await scegli(f, "sostituisci", "Quale edificio sostituisci?", ops, {"area": a})
		sito = int(s) if s != null else int(ops[0]["id"])
	A(a)["ed"][str(sito)] = {"b": b}
	scrivi("%s costruisce: %s." % [fz(f)["nome"], Dati.NOME_EDIFICIO[b]])
	evento.emit("costruito", {"a": a, "s": sito, "b": b, "f": f})
	cambiato.emit()
	return a

func prendi_filosofo(f: int) -> void:
	fz(f)["fil"] += 1
	scrivi("%s recluta un Filosofo (%d)." % [fz(f)["nome"], fz(f)["fil"]])
	if fz(f)["fil"] >= 4:
		fz(f)["fil"] -= 4
		scrivi("Quattro Filosofi: %s fonda una Metropoli della cultura!" % fz(f)["nome"])
		await nuova_metropoli(f)

func _mari_per_flotta(f: int) -> Array:
	var r: Array = []
	for i in terre_di(f):
		for j in vicini(i):
			if terra(j) or r.has(j) or mare_chiuso(j):
				continue
			if A(j)["f"] < 0 or A(j)["t"] == 0 or A(j)["f"] == f:
				r.append(j)
	return r

func recluta_flotta(f: int, mari: Array = []) -> bool:
	if flotte_sul_tabellone(f) >= 8:
		scrivi("%s non ha più Flotte in riserva." % fz(f)["nome"])
		return false
	if mari.is_empty():
		mari = _mari_per_flotta(f)
	var m = await scegli_area(f, "recluta_flotta", "Scegli il mare dove mettere la nuova Flotta.", mari)
	if m == null:
		return false
	m = int(m)
	A(m)["f"] = f
	A(m)["t"] += 1
	evento.emit("piazza", {"a": m, "f": f})
	cambiato.emit()
	return true

func recluta_truppa(f: int, terre: Array = []) -> bool:
	if truppe_sul_tabellone(f) >= 8:
		scrivi("%s non ha più Truppe in riserva." % fz(f)["nome"])
		return false
	if terre.is_empty():
		terre = terre_di(f)
	var t = await scegli_area(f, "recluta_truppa", "Scegli la terra dove mettere la nuova Truppa.", terre)
	if t == null:
		return false
	t = int(t)
	A(t)["t"] += 1
	A(t)["c"] = false
	evento.emit("piazza", {"a": t, "f": f})
	cambiato.emit()
	return true

func recluta_mercenario(f: int) -> bool:
	if mercenari_liberi() <= 0:
		return false
	var t = await scegli_area(f, "recluta_mercenario", "Scegli la terra dove mettere il Mercenario.", terre_di(f))
	if t == null:
		return false
	t = int(t)
	A(t)["m"] += 1
	A(t)["c"] = false
	evento.emit("piazza", {"a": t, "f": f})
	cambiato.emit()
	return true

func recluta_eroe(f: int) -> void:
	var ops: Array = []
	for k in 2:
		var e: String = S["eroi_traccia"][k]
		if e != "":
			ops.append({"id": k, "et": Dati.eroi[e]["n"], "carta": e})
	if ops.is_empty() or oro(f) < 4:
		return
	var k = await scegli(f, "scegli_eroe", "Scegli l'Eroe da reclutare (4 oro).", ops, {"annulla": true})
	if k == null or str(k) == "annulla":
		return
	k = int(k)
	var e: String = S["eroi_traccia"][k]
	var t = await scegli_area(f, "posa_eroe", "Dove metti %s?" % Dati.eroi[e]["n"], terre_di(f))
	if t == null:
		return
	paga(f, 4)
	S["acquisti"]["eroe"] = true
	S["eroi_traccia"][k] = ""
	fz(f)["eroi"].append(e)
	fz(f)["eroi_ciclo"].append(e)
	A(int(t))["e"].append(e)
	A(int(t))["c"] = false
	scrivi("%s recluta l'Eroe %s." % [fz(f)["nome"], Dati.eroi[e]["n"]])
	evento.emit("piazza", {"a": int(t), "f": f})

func dono_apollo(f: int) -> void:
	incassa(f, 2)
	var t = await scegli_area(f, "prosperita", "Apollo: metti un segnalino Prosperità su una tua terra.", terre_di(f))
	if t != null:
		A(int(t))["pro"] += 1
	var m = await scegli_area(f, "prosperita", "Apollo: metti un segnalino Prosperità su un tuo mare.", mari_di(f))
	if m != null:
		A(int(m))["pro"] += 1
	scrivi("%s riceve 2 oro e la Prosperità di Apollo." % fz(f)["nome"])

# ------------------------------------------------------------------ metropoli

## dopo ogni azione: 4 edifici diversi -> metropoli (anche con il compagno di squadra)
func controlla_metropoli(f: int) -> void:
	while true:
		var e := edifici_di(f, S["squadre"])
		if e["porto"] > 0 and e["fortezza"] > 0 and e["tempio"] > 0 and e["universita"] > 0:
			for b in Dati.EDIFICI:
				_togli_edificio_tipo(f, b, S["squadre"])
			scrivi("Porto, Fortezza, Tempio e Università: %s fonda una Metropoli!" % fz(f)["nome"])
			await nuova_metropoli(f)
		else:
			break

func _togli_edificio_tipo(f: int, b: String, squadra := false) -> void:
	for i in S["attive"]:
		if not terra(i):
			continue
		var g: int = A(i)["f"]
		if g < 0 or not (g == f or (squadra and alleati(f, g))) or annullato(i):
			continue
		for k in A(i)["ed"].keys():
			if A(i)["ed"][k]["b"] == b:
				A(i)["ed"].erase(k)
				evento.emit("demolito", {"a": i})
				return

func nuova_metropoli(f: int) -> void:
	# Pentesilea sacrificata: la metropoli va sulla carta, inattaccabile
	if fz(f)["eroi"].has("pentesilea") and not fz(f)["eroi_ciclo"].has("pentesilea") and S.get("dio_corrente", "") != "apollo":
		var r = await scegli(f, "pentesilea", "Sacrifichi Pentesilea e metti la Metropoli sulla sua carta (inattaccabile)?",
			[{"id": "si", "et": "Sì, sulla carta"}, {"id": "no", "et": "No, sul tabellone"}])
		if r == "si":
			_togli_eroe(f, "pentesilea", false)
			fz(f)["metro_carta"] += 1
			scrivi("%s mette la Metropoli sulla carta di Pentesilea." % fz(f)["nome"])
			await bonus_metropoli(f)
			_controlla_fine_immediata()
			return
	var a := await costruisci(f, "metropoli", -1, true)
	if a < 0:
		return
	for k in A(a)["ed"]:
		if A(a)["ed"][k]["b"] == "metropoli" and not A(a)["ed"][k].has("bon"):
			A(a)["ed"][k]["bon"] = S["bonus"].pop_front() if not S["bonus"].is_empty() else "tre_oro"
			await applica_bonus(f, A(a)["ed"][k]["bon"])
	evento.emit("metropoli", {"a": a, "f": f})
	_controlla_fine_immediata()

func bonus_metropoli(f: int) -> void:
	var b: String = S["bonus"].pop_front() if not S["bonus"].is_empty() else "tre_oro"
	await applica_bonus(f, b)

func applica_bonus(f: int, b: String) -> void:
	scrivi("Bonus della Metropoli per %s: %s." % [fz(f)["nome"], Dati.NOME_BONUS[b]])
	match b:
		"due_flotte":
			for k in 2:
				if not mari_di(f).is_empty():
					await recluta_flotta(f, mari_di(f))
		"due_truppe":
			for k in 2:
				await recluta_truppa(f)
		"truppa_flotta":
			await recluta_truppa(f)
			if not mari_di(f).is_empty():
				await recluta_flotta(f, mari_di(f))
		"sacerdotessa":
			fz(f)["sac"] += 1
		"edificio":
			var ops: Array = []
			for x in Dati.EDIFICI:
				ops.append({"id": x, "et": Dati.NOME_EDIFICIO[x]})
			var x = await scegli(f, "bonus_edificio", "Bonus: scegli l'Edificio base da costruire.", ops)
			if x != null:
				await costruisci(f, str(x))
		"prosperita":
			var aree := terre_di(f) + mari_di(f)
			var t = await scegli_area(f, "prosperita", "Bonus: metti un segnalino Prosperità su una tua area.", aree)
			if t != null:
				A(int(t))["pro"] += 1
		"creatura":
			var ops: Array = []
			for k in 4:
				if S["cre_traccia"][k] != "" and not S["cre_prenota"].has(str(k)):
					ops.append({"id": k, "et": Dati.creature[S["cre_traccia"][k]]["n"], "carta": S["cre_traccia"][k]})
			var k = await scegli(f, "prenota", "Bonus: prenota una Creatura del tracciato (solo tu potrai comprarla).", ops)
			if k != null:
				S["cre_prenota"][str(int(k))] = f
		"tre_oro":
			incassa(f, 3)
	cambiato.emit()

func _controlla_fine_immediata() -> void:
	cambiato.emit()

# ------------------------------------------------------------------ movimenti

func _origini_mare(f: int) -> Array:
	var r: Array = []
	for m in mari_di(f):
		if mare_chiuso(m):
			continue
		for j in mari_vicini(m, f):
			if _mare_entrabile(j, f):
				r.append(m)
				break
	return r

func _mare_entrabile(j: int, f: int) -> bool:
	if mare_chiuso(j):
		return false
	var g: int = A(j)["f"]
	if g >= 0 and g != f and alleati(f, g) and A(j)["t"] > 0:
		return false
	return true

## un movimento di flotte (1 oro con Poseidone)
func movimento_mare(f: int, a_pagamento: bool) -> void:
	var orig := _origini_mare(f)
	var o = await scegli_area(f, "mare_da", "Da quale mare muovi le Flotte?", orig, [{"id": "annulla", "et": "Annulla"}])
	if o == null or str(o) == "annulla":
		return
	o = int(o)
	var dest: Array = []
	for j in mari_vicini(o, f):
		if _mare_entrabile(j, f):
			dest.append(j)
	var d = await scegli_area(f, "mare_a", "Verso quale mare?", dest, [{"id": "annulla", "et": "Annulla"}], {"da": o})
	if d == null or str(d) == "annulla":
		return
	d = int(d)
	var n := await numero(f, "quante_flotte", "Quante Flotte muovi?", 1, int(A(o)["t"]), {"da": o, "a": d})
	if a_pagamento:
		paga(f, 1)
	A(o)["t"] -= n
	if A(o)["t"] <= 0:
		A(o)["t"] = 0
		A(o)["f"] = -1
	evento.emit("muovi", {"da": o, "a": d, "f": f, "n": n, "tipo": "flotta"})
	await attendi(0.6)
	var g: int = A(d)["f"]
	if g >= 0 and g != f and A(d)["t"] > 0:
		await battaglia_mare(f, d, n, o)
	else:
		A(d)["f"] = f
		A(d)["t"] += n
	cambiato.emit()

func _origini_terra(f: int, eroica: bool) -> Array:
	var r: Array = []
	for i in terre_di(f):
		var a := A(i)
		if eroica and a["e"].is_empty():
			continue
		if not eroica and a["t"] + a["m"] + a["e"].size() == 0:
			continue
		if a["cr"] == "medusa":
			continue
		var gias: bool = eroica and a["e"].has("giasone")
		if not terre_raggiungibili(i, f, gias).is_empty():
			r.append(i)
	return r

func costo_mossa_eroica(f: int, eroe: String) -> int:
	if eroe == "pericle":
		return 1
	var k := "%d:%s" % [f, eroe]
	return int(S["mosse_eroiche"].get(k, 0)) + 1

## movimento di terra: con Ares (1 oro) oppure mossa eroica con un Eroe (1, 2, 3... oro)
func movimento_terra(f: int, eroica: bool, gratis := false) -> void:
	var orig := _origini_terra(f, eroica)
	var o = await scegli_area(f, "terra_da", "Da quale terra parti?", orig, [{"id": "annulla", "et": "Annulla"}], {"eroica": eroica})
	if o == null or str(o) == "annulla":
		return
	o = int(o)
	var a := A(o)
	var eroe := ""
	var costo := 1
	if eroica:
		var ops: Array = []
		for e in a["e"]:
			var c := costo_mossa_eroica(f, e)
			if S.get("dio_corrente", "") == "apollo" and e != "leto":
				continue
			if oro(f) >= c:
				ops.append({"id": e, "et": "%s (%d oro)" % [Dati.eroi[e]["n"], c], "carta": e})
		if ops.is_empty():
			return
		eroe = str(await scegli(f, "quale_eroe", "Quale Eroe muove?", ops))
		costo = costo_mossa_eroica(f, eroe)
	var gias: bool = eroica and eroe == "giasone"
	var dest := terre_raggiungibili(o, f, gias)
	var dd: Array = []
	for j in dest:
		if attaccabile(f, j):
			dd.append(j)
	var d = await scegli_area(f, "terra_a", "Verso quale terra?", dd, [{"id": "annulla", "et": "Annulla"}], {"da": o, "eroe": eroe})
	if d == null or str(d) == "annulla":
		return
	d = int(d)
	# chi parte
	var gruppo := await _scegli_gruppo(f, o, eroe, eroica)
	if gruppo["t"] + gruppo["m"] + gruppo["e"].size() == 0:
		return
	if not gratis:
		paga(f, costo)
	if eroica:
		S["mosse_eroiche"]["%d:%s" % [f, eroe]] = int(S["mosse_eroiche"].get("%d:%s" % [f, eroe], 0)) + 1
	await sposta_gruppo(f, o, d, gruppo)

func _scegli_gruppo(f: int, o: int, eroe: String, eroica: bool) -> Dictionary:
	var a := A(o)
	var g := {"t": 0, "m": 0, "e": []}
	if eroica:
		g["e"] = [eroe]
	else:
		g["e"] = a["e"].duplicate()
		if a["e"].size() > 0 and a["t"] + a["m"] > 0:
			var r = await scegli(f, "con_eroi", "Muovi anche gli Eroi?", [{"id": "si", "et": "Sì, tutti"}, {"id": "no", "et": "No, restano"}])
			if r == "no":
				g["e"] = []
	if a["t"] > 0:
		var minimo := 0 if (eroica or g["e"].size() > 0 or a["m"] > 0) else 1
		g["t"] = await numero(f, "quante_truppe", "Quante Truppe muovi?", minimo, int(a["t"]), {"da": o})
	if a["m"] > 0:
		var minimo2 := 0 if (eroica or g["e"].size() > 0 or g["t"] > 0) else 1
		g["m"] = await numero(f, "quanti_mercenari", "Quanti Mercenari muovi?", minimo2, int(a["m"]), {"da": o})
	return g

## sposta un gruppo da o a d (con battaglia se nemico)
func sposta_gruppo(f: int, o: int, d: int, g: Dictionary, teletrasporto := false) -> void:
	var a := A(o)
	a["t"] -= g["t"]
	a["m"] -= g["m"]
	for e in g["e"]:
		a["e"].erase(e)
	if a["t"] + a["m"] + a["e"].size() == 0:
		a["c"] = true
	evento.emit("muovi", {"da": o, "a": d, "f": f, "n": g["t"] + g["m"] + g["e"].size(), "tipo": "truppa"})
	await attendi(0.6)
	# Eracle distrugge le creature dove arriva
	if g["e"].has("eracle") and A(d)["cr"] != "" and A(d)["cr"] != "chirone":
		var cr: String = A(d)["cr"]
		_togli_creatura_senza_scarto(cr)
		fz(f)["sotto_eracle"].append(cr)
		scrivi("Eracle abbatte %s!" % Dati.creature[cr]["n"])
	var b := A(d)
	var nemico: int = b["f"]
	if nemico >= 0 and nemico != f and (b["t"] + b["m"] + b["e"].size() > 0 or (b["cr"] == "minotauro" and b["crf"] == nemico)):
		await battaglia_terra(f, d, g, o)
	else:
		if nemico >= 0 and nemico != f:
			scrivi("%s conquista una terra sguarnita di %s." % [fz(f)["nome"], fz(nemico)["nome"]])
			_conquista(d, f, nemico)
		b["f"] = f
		b["c"] = false
		b["t"] += g["t"]
		b["m"] += g["m"]
		for e in g["e"]:
			b["e"].append(e)
		_prendi_sacerdotessa(f, d)
	cambiato.emit()

func _togli_creatura_senza_scarto(id: String) -> void:
	for i in aree_creatura(id):
		A(i)["cr"] = ""
		A(i)["crf"] = -1
	for f in S["fz"]:
		f["creature"].erase(id)
	evento.emit("creatura_via", {"id": id})

func _prendi_sacerdotessa(f: int, d: int) -> void:
	if Dati.aree[d]["sac"] > 0:
		fz(f)["sac"] += 1
		scrivi("%s prende una Sacerdotessa." % fz(f)["nome"])

## passaggio di proprietà di una terra: gli edifici restano; chi perde una Metropoli ne riceve il bonus
func _conquista(d: int, f: int, perdente: int) -> void:
	for k in A(d)["ed"]:
		if A(d)["ed"][k]["b"] == "metropoli" and perdente >= 0:
			_bonus_perdente.append([perdente, A(d)["ed"][k].get("bon", "tre_oro")])
			scrivi("%s conquista una Metropoli di %s!" % [fz(f)["nome"], fz(perdente)["nome"]])
	A(d)["f"] = f

var _bonus_perdente: Array = []

func _paga_bonus_perdenti() -> void:
	while not _bonus_perdente.is_empty():
		var x: Array = _bonus_perdente.pop_front()
		await applica_bonus(int(x[0]), str(x[1]))

# ------------------------------------------------------------------ battaglie

func _tiro(f: int, eroi: Array, avversario_lancio := -1) -> int:
	var v := dado()
	if eroi.has("elena"):
		v = 2
	if eroi.has("antigone") and v == 0:
		v = 3
	return v

func battaglia_terra(att: int, d: int, g: Dictionary, o: int) -> void:
	var b := A(d)
	var dif: int = b["f"]
	var A_t: int = g["t"]
	var A_m: int = g["m"]
	var A_e: Array = g["e"].duplicate()
	scrivi("Battaglia di terra: %s attacca %s." % [fz(att)["nome"], fz(dif)["nome"]])
	evento.emit("battaglia", {"a": d, "att": att, "dif": dif, "tipo": "terra"})
	# Pandora: i mercenari nemici passano dalla sua parte
	if A_e.has("pandora") and b["m"] > 0:
		A_m += b["m"]
		scrivi("Pandora convince %d Mercenari a cambiare bandiera." % b["m"])
		b["m"] = 0
	elif b["e"].has("pandora") and A_m > 0:
		b["m"] += A_m
		scrivi("Pandora convince %d Mercenari a cambiare bandiera." % A_m)
		A_m = 0
	# Ettore: distrugge una truppa invasore prima della battaglia
	if b["e"].has("ettore") and A_t + A_m > 0:
		if A_m > 0:
			A_m -= 1
		else:
			A_t -= 1
			_gerione()
		scrivi("Ettore abbatte un invasore prima della battaglia.")
	var round := 0
	while true:
		var forza_a := A_t + A_m
		for e in A_e:
			forza_a += 2 if e == "aiace" else 1
		var forza_d := forza_terra(d)
		if forza_a <= 0 or forza_d <= 0:
			break
		round += 1
		var da := _tiro(att, A_e)
		var dd := _tiro(dif, b["e"])
		var fort := 0 if A_e.has("odisseo") else fortezze(d, fz(dif)["eroi"].has("ippolita") and b["e"].has("ippolita"))
		var tot_a := forza_a + da
		var tot_d := forza_d + dd + fort
		# Creso: ritira il dado pagando 1 oro
		if A_e.has("creso"):
			while tot_a <= tot_d and oro(att) >= 1:
				var r = await scegli(att, "creso", "Creso: ritiri il dado per 1 oro? (%d contro %d)" % [tot_a, tot_d],
					[{"id": "si", "et": "Ritira (1 oro)"}, {"id": "no", "et": "Tieni"}])
				if r != "si":
					break
				paga(att, 1)
				da = _tiro(att, A_e)
				tot_a = forza_a + da
		if b["e"].has("creso"):
			while tot_d <= tot_a and oro(dif) >= 1:
				var r = await scegli(dif, "creso", "Creso: ritiri il dado per 1 oro? (%d contro %d)" % [tot_d, tot_a],
					[{"id": "si", "et": "Ritira (1 oro)"}, {"id": "no", "et": "Tieni"}])
				if r != "si":
					break
				paga(dif, 1)
				dd = _tiro(dif, b["e"])
				tot_d = forza_d + dd + fort
		var perde_a := tot_a <= tot_d
		var perde_d := tot_d <= tot_a
		if tot_a == tot_d:
			if A_e.has("pentesilea") and not b["e"].has("pentesilea"):
				perde_a = false
			elif b["e"].has("pentesilea") and not A_e.has("pentesilea"):
				perde_d = false
		evento.emit("dadi", {"a": d, "att": att, "dif": dif, "da": da, "dd": dd, "ta": tot_a, "td": tot_d, "round": round})
		scrivi("Round %d: %s %d (dado %d) contro %s %d (dado %d)." % [round, fz(att)["nome"], tot_a, da, fz(dif)["nome"], tot_d, dd])
		await attendi(1.0)
		if perde_a:
			var x := _perdita_gruppo(att, [A_t, A_m, A_e], o)
			A_t = x[0]; A_m = x[1]; A_e = x[2]
		if perde_d:
			_perdita_area(d)
		# Achille: chi perde un round deve ritirarsi o è distrutto
		if perde_d and A_e.has("achille") and forza_terra(d) > 0:
			await _ritirata_forzata_difensore(dif, d)
		if perde_a and b["e"].has("achille") and A_t + A_m + A_e.size() > 0:
			var rit := _ritirate_terra(att, o, d, true)
			if rit.has(o):
				_rientra(att, o, A_t, A_m, A_e)
			else:
				for e in A_e:
					_togli_eroe(att, e, true)
			A_t = 0; A_m = 0; A_e = []
		var vivi_a := A_t + A_m + A_e.size()
		var vivi_d := forza_terra(d)
		if vivi_a <= 0 or vivi_d <= 0:
			break
		# ritirata: prima il difensore, poi l'attaccante
		var rd := _ritirate_terra(dif, d, -1, false)
		if not rd.is_empty() and (b["cr"] != "minotauro" or b["crf"] != dif or b["t"] + b["m"] + b["e"].size() > 0):
			var r = await scegli_area(dif, "ritirata", "Battaglia in corso (%d contro %d): vuoi ritirarti?" % [vivi_d, vivi_a], rd,
				[{"id": "resta", "et": "Combatti ancora"}], {"battaglia": d, "ruolo": "dif"})
			if r != null and str(r) != "resta":
				_ritira_area(dif, d, int(r))
				if b["cr"] == "minotauro" and b["crf"] == dif:
					_togli_creatura("minotauro")
				break
		var ra := _ritirate_terra(att, o, d, true)
		if not ra.is_empty():
			var r2 = await scegli_area(att, "ritirata", "Battaglia in corso (%d contro %d): vuoi ritirarti?" % [vivi_a, vivi_d], ra,
				[{"id": "resta", "et": "Combatti ancora"}], {"battaglia": d, "ruolo": "att"})
			if r2 != null and str(r2) != "resta":
				_rientra(att, int(r2), A_t, A_m, A_e)
				A_t = 0; A_m = 0; A_e = []
				break
	# esito
	var vivi_a2 := A_t + A_m + A_e.size()
	if vivi_a2 > 0 and forza_terra(d) <= 0:
		if b["cr"] == "minotauro" and b["crf"] == dif:
			_togli_creatura("minotauro")
		_conquista(d, att, dif)
		b["f"] = att
		b["c"] = false
		b["t"] = A_t
		b["m"] = A_m
		b["e"] = A_e
		scrivi("%s conquista la terra!" % fz(att)["nome"])
		_prendi_sacerdotessa(att, d)
		_controlla_eliminazione(dif)
	elif vivi_a2 > 0:
		_rientra(att, o, A_t, A_m, A_e)
	else:
		if forza_terra(d) <= 0:
			b["c"] = true    # entrambi eliminati: il difensore mantiene il controllo
		scrivi("L'attacco di %s è respinto." % fz(att)["nome"])
	evento.emit("fine_battaglia", {"a": d})
	await _paga_bonus_perdenti()
	cambiato.emit()

func _gerione() -> void:
	var g := area_creatura("gerione")
	if g >= 0:
		A(g)["oro"] += 1

## perdita di una unità del gruppo attaccante (mercenari, poi truppe, poi eroi). Perseo: le truppe si ritirano.
func _perdita_gruppo(f: int, x: Array, o: int) -> Array:
	var t: int = x[0]
	var m: int = x[1]
	var e: Array = x[2]
	var perseo := e.has("perseo")
	if m > 0:
		m -= 1
		if perseo and _rientra_una(f, o, "m"):
			pass
		else:
			_gerione()
	elif t > 0:
		t -= 1
		if perseo and _rientra_una(f, o, "t"):
			pass
		else:
			_gerione()
	elif not e.is_empty():
		var via: String = e.pop_back()
		_togli_eroe(f, via, true)
	return [t, m, e]

func _rientra_una(f: int, o: int, k: String) -> bool:
	if A(o)["f"] == f or A(o)["f"] < 0:
		A(o)["f"] = f
		A(o)[k] += 1
		A(o)["c"] = false
		return true
	return false

func _perdita_area(d: int) -> void:
	var b := A(d)
	if b["m"] > 0:
		b["m"] -= 1
		_gerione()
	elif b["t"] > 0:
		b["t"] -= 1
		_gerione()
	elif b["cr"] == "minotauro" and b["crf"] == b["f"]:
		_togli_creatura("minotauro")
	elif not b["e"].is_empty():
		var via: String = b["e"].pop_back()
		_togli_eroe(b["f"], via, true)

func _togli_eroe(f: int, e: String, scarta: bool) -> void:
	fz(f)["eroi"].erase(e)
	for i in S["attive"]:
		A(i)["e"].erase(e)
	if scarta:
		S["eroi_scarti"].append(e)
		scrivi("L'Eroe %s cade." % Dati.eroi[e]["n"])
	evento.emit("eroe_via", {"e": e})

## dove può ritirarsi f dall'area d: terre accessibili vuote o proprie
func _ritirate_terra(f: int, origine: int, d: int, attaccante: bool) -> Array:
	var r: Array = []
	if attaccante:
		if A(origine)["f"] == f or A(origine)["f"] < 0:
			r.append(origine)
		return r
	for j in terre_raggiungibili(origine, f):
		var g: int = A(j)["f"]
		if g == f or g < 0:
			r.append(j)
	return r

func _ritira_area(f: int, d: int, dest: int) -> void:
	var b := A(d)
	var c := A(dest)
	c["f"] = f
	c["c"] = false
	c["t"] += b["t"]
	c["m"] += b["m"]
	for e in b["e"]:
		c["e"].append(e)
	evento.emit("muovi", {"da": d, "a": dest, "f": f, "n": b["t"] + b["m"], "tipo": "truppa"})
	b["t"] = 0
	b["m"] = 0
	b["e"] = []
	scrivi("%s si ritira." % fz(f)["nome"])

func _ritirata_forzata_difensore(f: int, d: int) -> void:
	var rd := _ritirate_terra(f, d, -1, false)
	if rd.is_empty():
		var b := A(d)
		for e in b["e"].duplicate():
			_togli_eroe(f, e, true)
		b["t"] = 0
		b["m"] = 0
		scrivi("Achille travolge i difensori, che non possono ritirarsi.")
	else:
		var r = await scegli_area(f, "ritirata_achille", "Achille ti costringe alla ritirata: dove?", rd)
		_ritira_area(f, d, int(r) if r != null else rd[0])

func _rientra(f: int, dest: int, t: int, m: int, e: Array) -> void:
	var c := A(dest)
	c["f"] = f
	c["c"] = false
	c["t"] += t
	c["m"] += m
	for x in e:
		c["e"].append(x)
	scrivi("%s si ritira." % fz(f)["nome"])

func battaglia_mare(att: int, d: int, n: int, o: int) -> void:
	var b := A(d)
	var dif: int = b["f"]
	var na := n
	scrivi("Battaglia navale: %s attacca %s." % [fz(att)["nome"], fz(dif)["nome"]])
	evento.emit("battaglia", {"a": d, "att": att, "dif": dif, "tipo": "mare"})
	var round := 0
	while na > 0 and b["t"] > 0:
		round += 1
		var da := dado()
		var dd := dado()
		var ip_a: bool = fz(att)["eroi"].has("ippolita")
		var ip_d: bool = fz(dif)["eroi"].has("ippolita")
		var tot_a := na + da + porti_nel_mare(d, att, ip_a) + _penelope(att, d)
		var tot_d: int = b["t"] + dd + porti_nel_mare(d, dif, ip_d) + _penelope(dif, d)
		evento.emit("dadi", {"a": d, "att": att, "dif": dif, "da": da, "dd": dd, "ta": tot_a, "td": tot_d, "round": round})
		scrivi("Round %d: %s %d (dado %d) contro %s %d (dado %d)." % [round, fz(att)["nome"], tot_a, da, fz(dif)["nome"], tot_d, dd])
		await attendi(1.0)
		if tot_a <= tot_d:
			na -= 1
			_gerione()
		if tot_d <= tot_a:
			b["t"] -= 1
			_gerione()
		if na <= 0 or b["t"] <= 0:
			break
		var rd: Array = []
		for j in mari_vicini(d, dif):
			if not mare_chiuso(j) and (A(j)["f"] == dif or A(j)["f"] < 0 or A(j)["t"] == 0):
				rd.append(j)
		if not rd.is_empty():
			var r = await scegli_area(dif, "ritirata", "Battaglia navale (%d contro %d): vuoi ritirarti?" % [b["t"], na], rd,
				[{"id": "resta", "et": "Combatti ancora"}], {"battaglia": d, "ruolo": "dif"})
			if r != null and str(r) != "resta":
				var dest := A(int(r))
				dest["f"] = dif
				dest["t"] += b["t"]
				evento.emit("muovi", {"da": d, "a": int(r), "f": dif, "n": b["t"], "tipo": "flotta"})
				b["t"] = 0
				scrivi("%s si ritira." % fz(dif)["nome"])
				break
		if A(o)["f"] == att or A(o)["f"] < 0 or A(o)["t"] == 0:
			var r2 = await scegli_area(att, "ritirata", "Battaglia navale (%d contro %d): vuoi ritirarti?" % [na, b["t"]], [o],
				[{"id": "resta", "et": "Combatti ancora"}], {"battaglia": d, "ruolo": "att"})
			if r2 != null and str(r2) != "resta":
				A(o)["f"] = att
				A(o)["t"] += na
				evento.emit("muovi", {"da": d, "a": o, "f": att, "n": na, "tipo": "flotta"})
				na = 0
				scrivi("%s si ritira." % fz(att)["nome"])
				break
	if b["t"] <= 0:
		b["t"] = 0
		if na > 0:
			b["f"] = att
			b["t"] = na
			scrivi("%s conquista il mare." % fz(att)["nome"])
		else:
			b["f"] = -1
	elif na <= 0:
		scrivi("L'attacco navale di %s è respinto." % fz(att)["nome"])
	evento.emit("fine_battaglia", {"a": d})
	cambiato.emit()

func _penelope(f: int, m: int) -> int:
	for j in vicini(m):
		if terra(j) and A(j)["f"] == f and A(j)["e"].has("penelope"):
			return 2
	return 0

func _controlla_eliminazione(g: int) -> void:
	if terre_di(g).is_empty():
		fz(g)["eliminata"] = true
		scrivi("%s è stato eliminato!" % fz(g)["nome"])
		S["eliminazione"] = true

# ------------------------------------------------------------------ eroi: sacrificio

func puo_sacrificare(f: int, e: String) -> bool:
	var ed := edifici_di(f)
	match e:
		"odisseo":
			for b in Dati.EDIFICI:
				if ed[b] >= 3:
					return true
			return false
		"pandora":
			for x in S["eroi_traccia"]:
				if x != "" and x != "pandora" and puo_sacrificare(f, x):
					return true
			return false
		"creso":
			return oro(f) >= 15
		"aiace":
			return terre_di(f).size() >= 7
		"elena":
			var coppie := 0
			for b in Dati.EDIFICI:
				if ed[b] >= 2:
					coppie += 1
			return coppie >= 2
		"giasone":
			return flotte_sul_tabellone(f) >= 8
		"ettore":
			return fz(f)["sac"] >= 2
		"perseo":
			return not terre_di(f).filter(func(i): return A(i)["t"] + A(i)["m"] + A(i)["e"].size() > (1 if A(i)["e"].has("perseo") else 0) and A(i)["cr"] != "medusa").is_empty()
		"pentesilea":
			return false   # si usa quando si costruisce una Metropoli
		"achille":
			for i in terre_di(f):
				if siti(i).size() >= 2:
					return true
			return false
		"eracle":
			return fz(f)["sotto_eracle"].size() >= 2
		"penelope":
			return mari_di(f).size() >= 6
		"leto":
			return fz(f)["creature"].size() >= 2
		"ippolita":
			return fz(f)["eroi"].size() >= 3
		"antigone":
			var p := 0
			for i in terre_di(f) + mari_di(f):
				p += int(A(i)["pro"])
			return p >= 3
		"pericle":
			return truppe_sul_tabellone(f) >= 8
	return false

func sacrifica_eroe(f: int, e: String) -> void:
	if not puo_sacrificare(f, e):
		return
	scrivi("%s sacrifica l'Eroe %s." % [fz(f)["nome"], Dati.eroi[e]["n"]])
	_togli_eroe(f, e, false)
	await potere_sacrificio(f, e)

func potere_sacrificio(f: int, e: String) -> void:
	match e:
		"odisseo":
			var ed := edifici_di(f)
			for b in Dati.EDIFICI:
				if ed[b] >= 3:
					for k in 3:
						_togli_edificio_tipo(f, b)
					break
			await nuova_metropoli(f)
		"pandora":
			var ops: Array = []
			for x in S["eroi_traccia"]:
				if x != "" and x != "pandora" and puo_sacrificare(f, x):
					ops.append({"id": x, "et": Dati.eroi[x]["n"], "carta": x})
			var x = await scegli(f, "pandora", "Pandora: quale potere di sacrificio usi?", ops)
			if x != null:
				await potere_sacrificio(f, str(x))
		"creso":
			paga(f, 15)
			await nuova_metropoli(f)
		"aiace", "giasone", "eracle", "penelope", "leto", "ippolita", "pericle":
			if e == "eracle":
				for c in fz(f)["sotto_eracle"]:
					_scarta_creatura(c)
				fz(f)["sotto_eracle"] = []
			await nuova_metropoli(f)
		"elena":
			var ed := edifici_di(f)
			var n := 0
			for b in Dati.EDIFICI:
				if ed[b] >= 2 and n < 2:
					_togli_edificio_tipo(f, b)
					_togli_edificio_tipo(f, b)
					n += 1
			await nuova_metropoli(f)
		"ettore":
			while fz(f)["sac"] >= 2:
				fz(f)["sac"] -= 2
				await prendi_filosofo(f)
				if fz(f)["sac"] < 2:
					break
				var r = await scegli(f, "ettore", "Trasformi altre 2 Sacerdotesse in un Filosofo?", [{"id": "si", "et": "Sì"}, {"id": "no", "et": "No"}])
				if r != "si":
					break
		"perseo":
			await teletrasporto(f, "perseo")
		"achille":
			var aree: Array = []
			for i in terre_di(f):
				if siti(i).size() >= 2:
					aree.append(i)
			var a = await scegli_area(f, "achille", "Achille: in quale terra costruisci 2 Edifici base?", aree)
			if a != null:
				for k in 2:
					var ops: Array = []
					for b in Dati.EDIFICI:
						ops.append({"id": b, "et": Dati.NOME_EDIFICIO[b]})
					var b = await scegli(f, "bonus_edificio", "Achille: scegli l'Edificio base (%d di 2)." % (k + 1), ops)
					await costruisci(f, str(b), int(a), true)
		"antigone":
			var tolti := 0
			while tolti < 3:
				var aree: Array = []
				for i in terre_di(f) + mari_di(f):
					if A(i)["pro"] > 0:
						aree.append(i)
				if aree.is_empty():
					break
				var a = await scegli_area(f, "antigone", "Antigone: togli un segnalino Prosperità (%d di 3)." % (tolti + 1), aree)
				A(int(a))["pro"] -= 1
				tolti += 1
			await nuova_metropoli(f)

## Pegaso e Perseo: sposta truppe ed eroi da una terra a un'altra qualsiasi
func teletrasporto(f: int, chi: String) -> void:
	var orig: Array = []
	for i in terre_di(f):
		if A(i)["t"] + A(i)["m"] + A(i)["e"].size() > 0 and A(i)["cr"] != "medusa":
			orig.append(i)
	var o = await scegli_area(f, "teletrasporto_da", "%s: da quale terra partono le truppe?" % ("Pegaso" if chi == "pegaso" else "Perseo"), orig)
	if o == null:
		return
	o = int(o)
	var dest: Array = []
	for j in S["attive"]:
		if terra(j) and j != o and not inaccessibile(j) and A(j)["cr"] != "medusa" and attaccabile(f, j):
			var g: int = A(j)["f"]
			if g >= 0 and g != f and alleati(f, g):
				continue
			dest.append(j)
	var d = await scegli_area(f, "teletrasporto_a", "Verso quale terra (anche lontana)?", dest, [], {"da": o})
	if d == null:
		return
	var gruppo := await _scegli_gruppo(f, o, "", false)
	if gruppo["t"] + gruppo["m"] + gruppo["e"].size() == 0:
		return
	await sposta_gruppo(f, o, int(d), gruppo, true)

# ------------------------------------------------------------------ creature

func _creature_comprabili(f: int) -> Array:
	var r: Array = []
	var sconto := templi(f)
	for k in 4:
		var c: String = S["cre_traccia"][k]
		if c == "":
			continue
		if S["cre_prenota"].has(str(k)) and int(S["cre_prenota"][str(k)]) != f:
			continue
		var disp = max(0, sconto - int(S.get("_sconto_usato", {}).get(str(f), 0)))
		var costo = max(0, Dati.COSTO_CREATURA[k] - disp)
		if oro(f) >= costo:
			r.append([k, costo])
	return r

func compra_creatura(f: int) -> void:
	var cc := _creature_comprabili(f)
	if cc.is_empty():
		return
	var ops: Array = []
	for x in cc:
		ops.append({"id": x[0], "et": "%s (%d oro)" % [Dati.creature[S["cre_traccia"][x[0]]]["n"], x[1]], "carta": S["cre_traccia"][x[0]], "costo": x[1]})
	var k = await scegli(f, "compra_creatura", "Quale Creatura compri?", ops, {"annulla": true})
	if k == null or str(k) == "annulla":
		return
	k = int(k)
	var costo := 0
	for x in cc:
		if x[0] == k:
			costo = x[1]
	var c: String = S["cre_traccia"][k]
	paga(f, costo)
	# lo sconto dei templi vale una volta per ciclo per tempio
	var usato: Dictionary = S.get("_sconto_usato", {})
	usato[str(f)] = int(usato.get(str(f), 0)) + (Dati.COSTO_CREATURA[k] - costo)
	S["_sconto_usato"] = usato
	S["cre_traccia"][k] = ""
	S["cre_prenota"].erase(str(k))
	await gioca_creatura(f, c)

## bersagli validi: le aree con Chirone non possono essere bersaglio
func protetta(i: int) -> bool:
	return A(i)["cr"] == "chirone"

func gioca_creatura(f: int, c: String) -> void:
	var dc: Dictionary = Dati.creature[c]
	scrivi("%s evoca %s." % [fz(f)["nome"], dc["n"]])
	evento.emit("creatura", {"f": f, "c": c})
	await attendi(0.8)
	var avversari: Array = []
	for g in n_fz():
		if not alleati(f, g) and not fz(g)["eliminata"]:
			avversari.append(g)
	if dc.has("mini"):
		await posa_mini(f, c)
		return
	match c:
		"silfide":
			var mari: Array = []
			for i in S["attive"]:
				if not terra(i) and A(i)["t"] > 0 and not protetta(i):
					mari.append(i)
			if mari.size() >= 2:
				var a = await scegli_area(f, "silfide1", "Silfide: primo mare da scambiare.", mari)
				var b = await scegli_area(f, "silfide2", "Silfide: secondo mare da scambiare.", mari.filter(func(x): return x != int(a)))
				if a != null and b != null:
					var x := A(int(a))
					var y := A(int(b))
					var tf: int = x["f"]; var tt: int = x["t"]
					x["f"] = y["f"]; x["t"] = y["t"]
					y["f"] = tf; y["t"] = tt
					scrivi("Silfide scambia due flotte.")
		"sfinge":
			var tre: Array = []
			for k in 3:
				var p := _pesca_creatura()
				if p != "":
					tre.append(p)
			if not tre.is_empty():
				var ops: Array = []
				for p in tre:
					ops.append({"id": p, "et": Dati.creature[p]["n"], "carta": p})
				var sc = await scegli(f, "sfinge", "Sfinge: quale Creatura giochi gratis? Le altre vanno scartate.", ops)
				for p in tre:
					if p != sc:
						_scarta_creatura(p)
				if sc != null:
					await gioca_creatura(f, str(sc))
		"satiro":
			var ops := _avversari_con(avversari, "fil")
			var g = await scegli(f, "satiro", "Satiro: a chi rubi un Filosofo?", ops)
			if g != null:
				fz(int(g))["fil"] -= 1
				await prendi_filosofo(f)
		"pegaso":
			await teletrasporto(f, "pegaso")
		"graie":
			reddito(f, true)
		"arpia":
			var aree: Array = []
			for i in S["attive"]:
				if terra(i) and A(i)["t"] + A(i)["m"] > 0 and not protetta(i):
					aree.append(i)
			var a = await scegli_area(f, "arpia", "Arpia: in quale terra distruggi una Truppa?", aree)
			if a != null:
				var b := A(int(a))
				if b["m"] > 0 and (b["t"] == 0 or b["f"] == f):
					b["m"] -= 1
				elif b["t"] > 0:
					b["t"] -= 1
				else:
					b["m"] -= 1
				_gerione()
				if b["t"] + b["m"] + b["e"].size() == 0:
					b["c"] = true
				scrivi("L'Arpia ghermisce una Truppa.")
		"grifone":
			var ops: Array = []
			for g in avversari:
				ops.append({"id": g, "et": fz(g)["nome"]})
			var g = await scegli(f, "grifone", "Grifone: a chi rubi metà dell'oro?", ops)
			if g != null:
				var x := oro(int(g)) / 2
				paga(int(g), x)
				incassa(f, x)
				scrivi("Il Grifone ruba %d oro a %s." % [x, fz(int(g))["nome"]])
		"gigante":
			var aree: Array = []
			for i in S["attive"]:
				if terra(i) and A(i)["m"] > 0 and A(i)["f"] != f and not protetta(i):
					aree.append(i)
			var a = await scegli_area(f, "gigante", "Gigante: da quale terra rubi i Mercenari?", aree)
			if a != null:
				var n: int = A(int(a))["m"]
				A(int(a))["m"] = 0
				if A(int(a))["t"] + A(int(a))["e"].size() == 0:
					A(int(a))["c"] = true
				for k in n:
					var t = await scegli_area(f, "posa_mercenario", "Gigante: dove metti il Mercenario (%d di %d)?" % [k + 1, n], terre_di(f))
					if t != null:
						A(int(t))["m"] += 1
		"driade":
			var ops := _avversari_con(avversari, "sac")
			var g = await scegli(f, "driade", "Driade: a chi rubi una Sacerdotessa?", ops)
			if g != null:
				fz(int(g))["sac"] -= 1
				fz(f)["sac"] += 1
		"ciclope":
			var aree: Array = []
			for i in terre_di(f):
				for k in A(i)["ed"]:
					if A(i)["ed"][k]["b"] != "metropoli" and not protetta(i):
						aree.append(i)
						break
			var a = await scegli_area(f, "ciclope", "Ciclope: in quale terra scambi un Edificio?", aree)
			if a != null:
				var ops: Array = []
				for k in A(int(a))["ed"]:
					if A(int(a))["ed"][k]["b"] != "metropoli":
						ops.append({"id": k, "et": Dati.NOME_EDIFICIO[A(int(a))["ed"][k]["b"]]})
				var k = await scegli(f, "ciclope_quale", "Quale Edificio togli?", ops)
				var ops2: Array = []
				for b in Dati.EDIFICI:
					ops2.append({"id": b, "et": Dati.NOME_EDIFICIO[b]})
				var b = await scegli(f, "bonus_edificio", "Con quale Edificio lo sostituisci?", ops2)
				A(int(a))["ed"][str(k)] = {"b": str(b)}
				evento.emit("costruito", {"a": int(a)})
		"chimera":
			if S["cre_scarti"].filter(func(x): return x != "chimera").is_empty():
				_scarta_creatura("chimera")
				return
			var ops: Array = []
			for p in S["cre_scarti"]:
				if p != "chimera":
					ops.append({"id": p, "et": Dati.creature[p]["n"], "carta": p})
			var p = await scegli(f, "chimera", "Chimera: quale Creatura degli scarti giochi gratis?", ops)
			_scarta_creatura("chimera")
			if p != null:
				S["cre_scarti"].erase(str(p))
				S["cre_mazzo"].erase(str(p))
				await gioca_creatura(f, str(p))
			return
		"caronte":
			var miei: Array = fz(f)["eroi"]
			var disp: Array = S["eroi_traccia"].filter(func(x): return x != "")
			if miei.is_empty() or disp.is_empty():
				pass
			else:
				var ops: Array = []
				for e in miei:
					ops.append({"id": e, "et": Dati.eroi[e]["n"], "carta": e})
				var mio = await scegli(f, "caronte_mio", "Caronte: quale tuo Eroe scambi?", ops)
				var ops2: Array = []
				for e in disp:
					ops2.append({"id": e, "et": Dati.eroi[e]["n"], "carta": e})
				var nuovo = await scegli(f, "caronte_nuovo", "Caronte: con quale Eroe del tracciato?", ops2)
				if mio != null and nuovo != null:
					var k: int = S["eroi_traccia"].find(str(nuovo))
					S["eroi_traccia"][k] = str(mio)
					fz(f)["eroi"].erase(str(mio))
					fz(f)["eroi"].append(str(nuovo))
					fz(f)["eroi_ciclo"].append(str(nuovo))
					for i in S["attive"]:
						var ix: int = A(i)["e"].find(str(mio))
						if ix >= 0:
							A(i)["e"][ix] = str(nuovo)
					scrivi("Caronte traghetta %s al posto di %s." % [Dati.eroi[str(nuovo)]["n"], Dati.eroi[str(mio)]["n"]])
		"tritone":
			var aree: Array = []
			for i in S["attive"]:
				if terra(i) and A(i)["f"] >= 0 and not alleati(f, A(i)["f"]) and not protetta(i):
					for k in A(i)["ed"]:
						if A(i)["ed"][k]["b"] != "metropoli":
							aree.append(i)
							break
			var a = await scegli_area(f, "tritone", "Tritone: da quale terra nemica rubi un Edificio?", aree)
			if a != null:
				var ops: Array = []
				for k in A(int(a))["ed"]:
					if A(int(a))["ed"][k]["b"] != "metropoli":
						ops.append({"id": k, "et": Dati.NOME_EDIFICIO[A(int(a))["ed"][k]["b"]]})
				var k = await scegli(f, "tritone_quale", "Quale Edificio rubi?", ops)
				var b: String = A(int(a))["ed"][str(k)]["b"]
				A(int(a))["ed"].erase(str(k))
				evento.emit("demolito", {"a": int(a)})
				await costruisci(f, b, -1, true)
		"manticora":
			var ops: Array = []
			for i in S["attive"]:
				if protetta(i):
					continue
				if A(i)["cr"] != "" and A(i)["cr"] != "chirone":
					ops.append({"id": "c:" + A(i)["cr"], "et": Dati.creature[A(i)["cr"]]["n"], "carta": A(i)["cr"]})
				for e in A(i)["e"]:
					ops.append({"id": "e:" + e, "et": Dati.eroi[e]["n"], "carta": e})
			var x = await scegli(f, "manticora", "Manticora: quale Creatura o Eroe distruggi?", ops)
			if x != null:
				var s := str(x)
				if s.begins_with("c:"):
					_togli_creatura(s.substr(2))
				else:
					var e := s.substr(2)
					for g in n_fz():
						if fz(g)["eroi"].has(e):
							_togli_eroe(g, e, true)
		"erinni":
			var aree: Array = []
			for i in S["attive"]:
				if A(i)["pro"] > 0 and not protetta(i):
					aree.append(i)
			var a = await scegli_area(f, "erinni_da", "Erinni: da quale area sposti un segnalino Prosperità?", aree)
			if a != null:
				var tutte: Array = S["attive"].filter(func(x): return x != int(a) and not protetta(x))
				var b = await scegli_area(f, "erinni_a", "Erinni: in quale area lo metti?", tutte)
				if b != null:
					A(int(a))["pro"] -= 1
					A(int(b))["pro"] += 1
		"ippocampo":
			var mari := mari_di(f)
			var a = await scegli_area(f, "ippocampo", "Ippocampo: quali Flotte trasformi in Mercenari?", mari)
			if a != null:
				var n := mini(int(A(int(a))["t"]), mercenari_liberi())
				n = await numero(f, "quante_flotte", "Quante Flotte trasformi?", 1, n)
				A(int(a))["t"] -= n
				if A(int(a))["t"] <= 0:
					A(int(a))["t"] = 0
					A(int(a))["f"] = -1
				for k in n:
					var t = await scegli_area(f, "posa_mercenario", "Dove metti il Mercenario (%d di %d)?" % [k + 1, n], terre_di(f))
					if t != null:
						A(int(t))["m"] += 1
		"ippalettrione":
			while true:
				var mie: Array = terre_di(f).filter(func(i): return A(i)["m"] > 0)
				var tot := 0
				for i in mie:
					tot += A(i)["m"]
				if tot < 2:
					break
				var r = await scegli(f, "ippalettrione", "Ippalettrione: trasformi 2 tuoi Mercenari?",
					[{"id": "pro", "et": "In una Prosperità"}, {"id": "sac", "et": "In una Sacerdotessa"}, {"id": "fil", "et": "In un Filosofo"}, {"id": "no", "et": "Basta così"}])
				if r == null or r == "no":
					break
				for k in 2:
					var t = await scegli_area(f, "togli_mercenario", "Quale Mercenario restituisci (%d di 2)?" % (k + 1), terre_di(f).filter(func(i): return A(i)["m"] > 0))
					A(int(t))["m"] -= 1
					if A(int(t))["t"] + A(int(t))["m"] + A(int(t))["e"].size() == 0:
						A(int(t))["c"] = true
				match r:
					"pro":
						var t2 = await scegli_area(f, "prosperita", "Dove metti il segnalino Prosperità?", S["attive"])
						A(int(t2))["pro"] += 1
					"sac":
						fz(f)["sac"] += 1
					"fil":
						await prendi_filosofo(f)
		"empusa":
			var d: String = S.get("dio_corrente", "")
			if d != "" and d != "apollo":
				await azioni_gratuite(f, d)
		"echidna":
			var ops: Array = []
			for g in avversari:
				for id in fz(g)["creature"]:
					var ai := aree_creatura(id)
					if not ai.is_empty() and not protetta(ai[0]):
						ops.append({"id": id, "et": "%s di %s" % [Dati.creature[id]["n"], fz(g)["nome"]], "carta": id})
			var id = await scegli(f, "echidna", "Echidna: quale Creatura rubi?", ops)
			if id != null:
				id = str(id)
				for g in n_fz():
					fz(g)["creature"].erase(id)
				fz(f)["creature"].append(id)
				for i in aree_creatura(id):
					A(i)["crf"] = f
				if id != "cariddi":
					var da := area_creatura(id)
					var dest := _aree_per_mini(f, id)
					var a = await scegli_area(f, "sposta_creatura", "Echidna: vuoi spostare %s?" % Dati.creature[id]["n"], dest, [{"id": "resta", "et": "Resta dov'è"}])
					if a != null and str(a) != "resta":
						await _metti_creatura(id, int(a), f, da)
	_scarta_creatura(c)
	cambiato.emit()

func _avversari_con(avv: Array, k: String) -> Array:
	var r: Array = []
	for g in avv:
		if int(fz(g)[k]) > 0:
			r.append({"id": g, "et": "%s (%d)" % [fz(g)["nome"], fz(g)[k]]})
	return r

func _aree_per_mini(f: int, c: String) -> Array:
	var t: String = Dati.creature[c].get("mini", "")
	var r: Array = []
	for i in S["attive"]:
		if A(i)["cr"] != "" or protetta(i):
			continue
		match t:
			"mare", "mare2":
				if terra(i):
					continue
			"terra":
				if not terra(i):
					continue
			"terra_tua":
				if not terra(i) or A(i)["f"] != f:
					continue
		r.append(i)
	return r

func posa_mini(f: int, c: String) -> void:
	var dest := _aree_per_mini(f, c)
	if dest.is_empty():
		_scarta_creatura(c)
		return
	var a = await scegli_area(f, "posa_creatura", "Dove metti %s?" % Dati.creature[c]["n"], dest, [], {"creatura": c})
	if a == null:
		_scarta_creatura(c)
		return
	fz(f)["creature"].append(c)
	await _metti_creatura(c, int(a), f, -1)
	if c == "cariddi":
		var dest2: Array = _aree_per_mini(f, c).filter(func(x): return x != int(a))
		var b = await scegli_area(f, "posa_creatura", "Dove metti la seconda creatura (Scilla)?", dest2, [], {"creatura": c})
		if b != null:
			A(int(b))["cr"] = "cariddi"
			A(int(b))["crf"] = f
	if c == "idra":
		await _effetto_idra(f, int(a))
	cambiato.emit()

## mette (o sposta) una creatura e ne applica gli effetti d'arrivo
func _metti_creatura(c: String, a: int, f: int, da: int) -> void:
	if da >= 0:
		A(da)["cr"] = ""
		A(da)["crf"] = -1
	A(a)["cr"] = c
	A(a)["crf"] = f
	evento.emit("creatura_posata", {"a": a, "c": c, "f": f})
	await attendi(0.6)
	match c:
		"kraken":
			if A(a)["t"] > 0:
				scrivi("Il Kraken affonda %d Flotte!" % A(a)["t"])
				for k in A(a)["t"]:
					_gerione()
				A(a)["t"] = 0
				A(a)["f"] = -1
		"polifemo":
			for j in vicini(a):
				if not terra(j) and A(j)["t"] > 0:
					await _sfratta_flotte(f, j)
		"cinghiale":
			if A(a)["t"] + A(a)["m"] + A(a)["e"].size() > 0:
				await _sfratta_truppe(f, a)

func _sfratta_flotte(chi: int, m: int) -> void:
	var g: int = A(m)["f"]
	var dest: Array = []
	for j in vicini(m):
		if not terra(j) and not mare_chiuso(j) and (A(j)["f"] == g or A(j)["t"] == 0):
			dest.append(j)
	var n: int = A(m)["t"]
	A(m)["t"] = 0
	A(m)["f"] = -1
	if dest.is_empty():
		scrivi("Polifemo distrugge %d Flotte." % n)
		return
	var d = await scegli_area(chi, "sfratto", "Polifemo: dove vanno le flotte cacciate?", dest)
	var x := A(int(d) if d != null else dest[0])
	x["f"] = g
	x["t"] += n

func _sfratta_truppe(chi: int, a: int) -> void:
	var g: int = A(a)["f"]
	var dest: Array = []
	for j in vicini(a):
		if terra(j) and not inaccessibile(j) and (A(j)["f"] == g or A(j)["f"] < 0):
			dest.append(j)
	var b := A(a)
	if dest.is_empty():
		for e in b["e"].duplicate():
			_togli_eroe(g, e, true)
		b["t"] = 0
		b["m"] = 0
		b["c"] = true
		scrivi("Il Cinghiale travolge le truppe che non hanno scampo.")
		return
	var d = await scegli_area(chi, "sfratto", "Cinghiale: dove vanno le truppe cacciate?", dest)
	_ritira_area(g, a, int(d) if d != null else dest[0])
	b["c"] = true
	b["f"] = g

func _effetto_idra(f: int, a: int) -> void:
	if a < 0:
		return
	var bers: Array = []
	for j in [a] + vicini(a):
		if protetta(j):
			continue
		if terra(j) and A(j)["t"] + A(j)["m"] > 0:
			bers.append(j)
		elif not terra(j) and A(j)["t"] > 0:
			bers.append(j)
	if bers.is_empty():
		return
	var x = await scegli_area(f, "idra", "Idra: distruggi una Truppa o una Flotta qui o accanto (per la Prosperità).", bers)
	if x == null:
		return
	var b := A(int(x))
	if terra(int(x)):
		if b["m"] > 0:
			b["m"] -= 1
		else:
			b["t"] -= 1
		if b["t"] + b["m"] + b["e"].size() == 0:
			b["c"] = true
	else:
		b["t"] -= 1
		if b["t"] <= 0:
			b["t"] = 0
			b["f"] = -1
	_gerione()
	A(a)["pro"] += 1
	scrivi("L'Idra divora e la sua area prospera.")

# ------------------------------------------------------------------ fine ciclo

func fine_ciclo() -> void:
	S.erase("_sconto_usato")
	var vin: Array = []
	var meta := int(S["metropoli_vittoria"])
	for f in n_fz():
		var m := metropoli_squadra(f) if S["squadre"] else metropoli(f)
		if m >= meta:
			vin.append(f)
	if not vin.is_empty() or S.get("eliminazione", false):
		var migliori: Array = []
		var best := -1
		var best_oro := -1
		for f in n_fz():
			if fz(f)["eliminata"]:
				continue
			var m := metropoli_squadra(f) if S["squadre"] else metropoli(f)
			var o := oro(f)
			if m > best or (m == best and o > best_oro):
				best = m
				best_oro = o
				migliori = [f]
			elif m == best and o == best_oro:
				migliori.append(f)
		if S["squadre"]:
			var tutti: Array = []
			for f in n_fz():
				for g in migliori:
					if alleati(f, g) and not tutti.has(f):
						tutti.append(f)
			migliori = tutti
		S["finita"] = true
		S["vincitori"] = migliori
		var nomi: Array = migliori.map(func(x): return fz(x)["nome"])
		scrivi("Fine della partita! Vince %s." % " e ".join(nomi))
		finita.emit(migliori)
	cambiato.emit()

# ===================================================================== riepiloghi per interfaccia e IA

func riepilogo(f: int) -> Dictionary:
	var e := edifici_di(f)
	return {"oro": oro(f), "sac": fz(f)["sac"], "fil": fz(f)["fil"], "metropoli": metropoli(f), "edifici": e,
		"truppe": 8 - truppe_sul_tabellone(f), "flotte": 8 - flotte_sul_tabellone(f), "terre": terre_di(f).size(), "mari": mari_di(f).size()}
