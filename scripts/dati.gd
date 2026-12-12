class_name Dati
extends RefCounted
## Dati fissi di Cyclades (Legendary Edition): dei, costi, eroi, creature, mappa dell'arcipelago.

const DEI := ["zeus", "atena", "poseidone", "ares", "era"]
const NOME_DIO := {"zeus": "Zeus", "atena": "Atena", "poseidone": "Poseidone", "ares": "Ares", "era": "Era", "apollo": "Apollo"}
const OFFERTE := [0, 1, 2, 3, 5, 7, 10, 15, 20, 25]
const COSTO_CREATURA := [2, 3, 4, 5]
const COSTO_FLOTTE := [1, 2, 3]
const COSTO_TRUPPE := [2, 3, 4]
const COSTO_MERCENARI := [1, 3, 5]
const EDIFICI := ["porto", "fortezza", "tempio", "universita"]
const NOME_EDIFICIO := {"porto": "Porto", "fortezza": "Fortezza", "tempio": "Tempio", "universita": "Università", "metropoli": "Metropoli"}
const EDIFICIO_DIO := {"zeus": "tempio", "atena": "universita", "poseidone": "porto", "ares": "fortezza"}
const DADO := [0, 1, 1, 2, 2, 3]
const COLORI := ["blu", "giallo", "rosso", "verde", "viola", "nero"]
const NOME_COLORE := {"blu": "Blu", "giallo": "Giallo", "rosso": "Rosso", "verde": "Verde", "viola": "Viola", "nero": "Nero"}
const COLORE := {
	"blu": Color(0.12, 0.45, 0.95), "giallo": Color(0.98, 0.82, 0.12), "rosso": Color(0.86, 0.16, 0.12),
	"verde": Color(0.16, 0.68, 0.24), "viola": Color(0.62, 0.22, 0.86), "nero": Color(0.18, 0.18, 0.2)}
const FAZIONI := {"blu": "Atene", "giallo": "Corinto", "rosso": "Sparta", "verde": "Tebe", "viola": "Argo", "nero": "Creta"}
const BONUS := ["due_flotte", "due_flotte", "due_flotte", "due_truppe", "due_truppe", "due_truppe", "creatura", "creatura", "creatura",
	"sacerdotessa", "sacerdotessa", "sacerdotessa", "edificio", "edificio", "edificio", "prosperita", "prosperita", "prosperita",
	"truppa_flotta", "truppa_flotta", "truppa_flotta", "tre_oro", "tre_oro", "tre_oro"]
const NOME_BONUS := {"due_flotte": "Due Flotte", "due_truppe": "Due Truppe", "creatura": "Prenota una Creatura",
	"sacerdotessa": "Una Sacerdotessa", "edificio": "Un Edificio base", "prosperita": "Un segnalino Prosperità",
	"truppa_flotta": "Una Truppa e una Flotta", "tre_oro": "3 oro"}

static var _carte := {}
static var _mappa := {}
static var creature := {}     # id -> dati
static var eroi := {}
static var aree := []          # indice -> dati (0 vuoto)

static func carica() -> void:
	if not aree.is_empty():
		return
	var f := FileAccess.open("res://assets/dati/carte.json", FileAccess.READ)
	_carte = JSON.parse_string(f.get_as_text())
	for c in _carte["creature"]:
		creature[c["id"]] = c
	for e in _carte["eroi"]:
		eroi[e["id"]] = e
	f = FileAccess.open("res://assets/dati/mappa.json", FileAccess.READ)
	_mappa = JSON.parse_string(f.get_as_text())
	aree = []
	aree.resize(_mappa["aree"].size() + 1)
	aree[0] = {}
	for a in _mappa["aree"]:
		var i := int(a["i"])
		var adj: Array = []
		for x in a["adj"]:
			adj.append(int(x))
		a["adj"] = adj
		a["i"] = i
		a["tessera"] = int(a["tessera"])
		a["corn"] = int(a["corn"])
		a["sac"] = int(a["sac"])
		if a.has("isola"):
			a["isola"] = int(a["isola"])
		aree[i] = a

static func geo() -> Dictionary:
	return _mappa["geo"]

static func disposizione(n_fazioni: int) -> Array:
	var k := "3" if n_fazioni <= 3 else ("4" if n_fazioni == 4 else "5")
	var r: Array = []
	for x in _mappa["disposizioni"][k]:
		r.append(int(x))
	return r

static func lista_creature() -> Array:
	return _carte["creature"]

static func lista_eroi() -> Array:
	return _carte["eroi"]

static func nome_area(i: int) -> String:
	var a: Dictionary = aree[i]
	if a.is_empty():
		return "?"
	return ("Terra " if a["tipo"] == "T" else "Mare ") + str(a["tessera"]) + "-" + str(int(a["gid"]) % 100)

## posizione in Godot (x, z) del centro di un'area
static func centro(i: int) -> Vector2:
	var c: Array = aree[i]["centro"]
	return Vector2(c[0], c[1])
