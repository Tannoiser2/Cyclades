class_name Tavolo3D
extends Control
## L'arcipelago in 3D: le tessere originali composte sul tavolo, aree evidenziate con uno shader (raster delle aree),
## miniature del modulo TTS per eroi, creature, truppe, flotte, metropoli; segnalini per edifici e prosperità.
## Le pedine restano ferme sul tavolo con il loro orientamento (non girano verso la camera).
## Mouse: trascina = sposta, tasto destro = ruota/inclina, rotella = zoom.
## Tocco (iPad): un dito sposta, due dita pizzicano (zoom), ruotano (nel verso delle dita) e inclinano (su/giù insieme).

signal area_cliccata(i: int)
signal area_sopra(i: int)

var vp: SubViewport
var cam: Camera3D
var radice: Node3D
var piano: MeshInstance3D
var mat_mappa: ShaderMaterial
var centro := Vector3(6, 0, -9)
var dist := 34.0
var yaw := 0.0
var pitch := 1.12
var tocco := ToccoMappa.new()
var premuto := Vector2.ZERO
var trascinato := false
var M: Motore
var nodi := {}            # chiave -> Node3D
var mat := {}
var scene := {}
var img_sel: Image
var tex_sel: ImageTexture
var img_pro: Image
var tex_pro: ImageTexture
var img_tess: Image
var tex_tess: ImageTexture
var raster: Image
var geo: Dictionary
var selezionabili: Array = []
var sopra := -1
var t := 0.0
var lampi: Array = []
var limiti := Rect2()

const SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D mappa : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D aree : filter_nearest, repeat_disable;
uniform sampler2D sel : filter_nearest;
uniform sampler2D pro : filter_nearest;
uniform sampler2D tess : filter_nearest;
uniform vec2 passo;
int idx_at(vec2 uv) {
	return int(texture(aree, uv).r * 255.0 + 0.5);
}
void fragment() {
	vec4 c = texture(mappa, UV);
	vec4 l = texture(aree, UV);
	int t = int(l.g * 255.0 + 0.5);
	float att = texture(tess, vec2((float(t) + 0.5) / 16.0, 0.5)).r;
	if (c.a < 0.5 || att < 0.5) { discard; }
	int i = int(l.r * 255.0 + 0.5);
	vec3 col = c.rgb;
	vec4 p = texture(pro, vec2((float(i) + 0.5) / 128.0, 0.5));
	col = mix(col, p.rgb, p.a);
	vec4 s = texture(sel, vec2((float(i) + 0.5) / 128.0, 0.5));
	float puls = 0.65 + 0.35 * sin(TIME * 4.0);
	col = mix(col, s.rgb, s.a * puls);
	// bordo delle aree selezionabili
	if (s.a > 0.05 && i > 0) {
		int a1 = idx_at(UV + vec2(passo.x, 0.0));
		int a2 = idx_at(UV - vec2(passo.x, 0.0));
		int a3 = idx_at(UV + vec2(0.0, passo.y));
		int a4 = idx_at(UV - vec2(0.0, passo.y));
		if (a1 != i || a2 != i || a3 != i || a4 != i) { col = mix(col, vec3(1.0, 0.92, 0.55), 0.85); }
	}
	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
}
"""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	Dati.carica()
	geo = Dati.geo()
	var cont := SubViewportContainer.new()
	cont.stretch = true
	cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cont)
	cont.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.gui_disable_input = true
	cont.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.07, 0.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.86, 0.9)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	# luce morbida, niente bianchi bruciati
	var sole := DirectionalLight3D.new()
	sole.rotation_degrees = Vector3(-60, 30, 0)
	sole.light_energy = 0.48
	sole.light_color = Color(1.0, 0.96, 0.9)
	sole.shadow_enabled = true
	sole.shadow_opacity = 0.4
	sole.directional_shadow_max_distance = 80.0
	vp.add_child(sole)
	# tavolo di legno scuro
	var tavolo := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(160, 160)
	tavolo.mesh = pl
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.11, 0.08, 0.06)
	mt.roughness = 1.0
	tavolo.material_override = mt
	tavolo.position.y = -0.05
	vp.add_child(tavolo)
	# mappa composta
	var w: float = float(geo["w"]) / float(geo["ppu"])
	var h: float = float(geo["h"]) / float(geo["ppu"])
	var minx: float = geo["minx"]
	var minz: float = geo["minz_g"]
	limiti = Rect2(minx, minz, w, h)
	piano = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, h)
	piano.mesh = pm
	piano.position = Vector3(minx + w / 2.0, 0, minz + h / 2.0)
	var sh := Shader.new()
	sh.code = SHADER
	mat_mappa = ShaderMaterial.new()
	mat_mappa.shader = sh
	mat_mappa.set_shader_parameter("mappa", load("res://assets/img/mappa.webp"))
	raster = load("res://assets/img/aree.png").get_image()
	var tr := ImageTexture.create_from_image(raster)
	mat_mappa.set_shader_parameter("aree", tr)
	mat_mappa.set_shader_parameter("passo", Vector2(1.6 / raster.get_width(), 1.6 / raster.get_height()))
	img_sel = Image.create(128, 1, false, Image.FORMAT_RGBA8)
	tex_sel = ImageTexture.create_from_image(img_sel)
	img_pro = Image.create(128, 1, false, Image.FORMAT_RGBA8)
	tex_pro = ImageTexture.create_from_image(img_pro)
	img_tess = Image.create(16, 1, false, Image.FORMAT_RGBA8)
	img_tess.fill(Color(1, 1, 1, 1))
	tex_tess = ImageTexture.create_from_image(img_tess)
	mat_mappa.set_shader_parameter("sel", tex_sel)
	mat_mappa.set_shader_parameter("pro", tex_pro)
	mat_mappa.set_shader_parameter("tess", tex_tess)
	piano.material_override = mat_mappa
	piano.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vp.add_child(piano)
	# spessore di cartone sotto le tessere
	var sotto := MeshInstance3D.new()
	var bm := PlaneMesh.new()
	bm.size = Vector2(w, h)
	sotto.mesh = bm
	sotto.position = piano.position + Vector3(0.25, -0.03, 0.25)
	var ms := StandardMaterial3D.new()
	ms.albedo_color = Color(0, 0, 0, 0.0)
	ms.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sotto.material_override = ms
	radice = Node3D.new()
	vp.add_child(radice)
	cam = Camera3D.new()
	cam.fov = 38
	cam.far = 400
	vp.add_child(cam)
	_camera()

var margini := Rect2(0, 0, 0, 0)   # spazio occupato dai pannelli: x=sinistra, y=sopra, w=destra, h=sotto (pixel)
var _estensione := Rect2()

func imposta_margini(sx: float, su: float, dx: float, giu: float) -> void:
	margini = Rect2(sx, su, dx, giu)
	_inquadra()

func imposta_tessere(attive_tessere: Array) -> void:
	img_tess.fill(Color(0, 0, 0, 1))
	for n in attive_tessere:
		img_tess.set_pixel(int(n), 0, Color(1, 1, 1, 1))
	tex_tess.update(img_tess)
	# centra la vista sulle tessere in gioco
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for i in range(1, Dati.aree.size()):
		if attive_tessere.has(int(Dati.aree[i]["tessera"])):
			var c := Dati.centro(i)
			mn = Vector2(min(mn.x, c.x), min(mn.y, c.y))
			mx = Vector2(max(mx.x, c.x), max(mx.y, c.y))
	if mn.x < INF:
		_estensione = Rect2(mn.x - 4.0, mn.y - 4.0, mx.x - mn.x + 8.0, mx.y - mn.y + 8.0)
		_inquadra()

## inquadra le tessere in gioco nello spazio libero fra i pannelli
func _inquadra() -> void:
	if _estensione.size.x <= 0:
		return
	var vs := get_viewport_rect().size
	if size.x > 10:
		vs = size
	var lw: float = max(200.0, vs.x - margini.position.x - margini.size.x)
	var lh: float = max(200.0, vs.y - margini.position.y - margini.size.y)
	var k := 2.0 * tan(deg_to_rad(cam.fov * 0.5)) / vs.y      # unità del mondo per pixel, a distanza 1
	pitch = 1.22
	yaw = 0.0
	dist = max(_estensione.size.x / (lw * k), _estensione.size.y / (lh * k) * 0.95) * 1.02
	var wpp := dist * k
	var off := Vector2((margini.position.x - margini.size.x) / 2.0, (margini.position.y - margini.size.y) / 2.0)
	var c := _estensione.get_center()
	centro = Vector3(c.x - off.x * wpp, 0, c.y - off.y * wpp / sin(pitch))
	_centro_iniziale = centro
	_dist_iniziale = dist

var _centro_iniziale := Vector3.ZERO
var _dist_iniziale := 34.0

func vista_iniziale() -> void:
	centro = _centro_iniziale
	dist = _dist_iniziale
	yaw = 0.0
	pitch = 1.22

# ------------------------------------------------------------------ evidenziazione aree

func evidenzia(aree: Array, colore := Color(1.0, 0.85, 0.3)) -> void:
	selezionabili = aree.duplicate()
	img_sel.fill(Color(0, 0, 0, 0))
	for i in aree:
		img_sel.set_pixel(int(i), 0, Color(colore.r, colore.g, colore.b, 0.42))
	if sopra > 0 and aree.has(sopra):
		img_sel.set_pixel(sopra, 0, Color(1, 1, 1, 0.55))
	tex_sel.update(img_sel)

func _proprieta() -> void:
	img_pro.fill(Color(0, 0, 0, 0))
	if M == null or M.S.is_empty():
		tex_pro.update(img_pro)
		return
	for i in M.S["attive"]:
		var f: int = M.A(i)["f"]
		if f >= 0 and (M.terra(i) or M.A(i)["t"] > 0):
			var c: Color = Dati.COLORE[M.fz(f)["col"]]
			img_pro.set_pixel(i, 0, Color(c.r, c.g, c.b, 0.16 if M.terra(i) else 0.12))
	tex_pro.update(img_pro)

# ------------------------------------------------------------------ pezzi

func _scena(nome: String) -> PackedScene:
	if not scene.has(nome):
		var p := "res://assets/modelli/%s.glb" % nome
		scene[nome] = load(p) if ResourceLoader.exists(p) else null
	return scene[nome]

func _tex(p: String) -> Texture2D:
	return load(p) if ResourceLoader.exists(p) else null

func _mat_col(c: Color, trasp := false) -> StandardMaterial3D:
	var k := c.to_html() + ("t" if trasp else "")
	if not mat.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.7
		if trasp:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat[k] = m
	return mat[k]

func _mat_img(p: String, scissor := false) -> StandardMaterial3D:
	if not mat.has(p):
		var m := StandardMaterial3D.new()
		m.albedo_texture = _tex(p)
		m.roughness = 0.85
		m.metallic_specular = 0.2
		if scissor:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.4
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat[p] = m
	return mat[p]

## modello del modulo (o, per il nero, il blu scurito)
func _modello(tipo: String, col: String) -> Node3D:
	var nome := "%s_%s" % [tipo, col]
	var scuro := false
	if col == "nero":
		nome = "%s_blu" % tipo
		scuro = true
	var ps := _scena(nome)
	if ps == null:
		var n := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5, 0.8, 0.5)
		n.mesh = bm
		n.material_override = _mat_col(Dati.COLORE.get(col, Color.GRAY))
		var nn := Node3D.new()
		nn.add_child(n)
		n.position.y = 0.4
		return nn
	var x: Node3D = ps.instantiate()
	if scuro:
		_scurisci(x)
	return x

func _scurisci(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.2, 0.2, 0.22)
			m.roughness = 0.6
			c.material_override = m
		_scurisci(c)

func _sagoma(img: String, alt: float, base_col: Color) -> Node3D:
	var n := Node3D.new()
	var tx := _tex(img)
	var w := alt
	if tx:
		w = alt * float(tx.get_width()) / tx.get_height()
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(w, alt)
	q.mesh = qm
	q.material_override = _mat_img(img, true)
	q.position = Vector3(0, alt / 2.0 + 0.06, 0)
	n.add_child(q)
	# cornice di cartone dietro
	var r := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w + 0.06, alt + 0.06, 0.04)
	r.mesh = bm
	r.material_override = _mat_col(Color(0.82, 0.74, 0.58))
	r.position = Vector3(0, alt / 2.0 + 0.06, -0.025)
	n.add_child(r)
	n.add_child(_base(base_col, w * 0.45))
	return n

func _base(c: Color, raggio: float) -> MeshInstance3D:
	var b := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = raggio
	cy.bottom_radius = raggio * 1.06
	cy.height = 0.08
	b.mesh = cy
	b.material_override = _mat_col(c)
	b.position.y = 0.04
	return b

func _etichetta(testo: String, dim: int, col := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = testo
	l.font = load("res://assets/font/AlegreyaSans-Bold.ttf")
	l.font_size = dim
	l.pixel_size = 0.006
	l.outline_size = 14
	l.modulate = col
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.rotation_degrees = Vector3(-70, 0, 0)
	return l

func _gettone(img: String, raggio: float) -> Node3D:
	var n := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = raggio
	cy.bottom_radius = raggio
	cy.height = 0.08
	n.mesh = cy
	n.material_override = _mat_img(img)
	n.position.y = 0.04
	var nn := Node3D.new()
	nn.add_child(n)
	return nn

func _p3(p) -> Vector3:
	return Vector3(float(p[0]), 0.0, float(p[1]))

## elenco dei pezzi da mostrare: chiave -> {crea: Callable, pos: Vector3, firma: String}
func aggiorna(m: Motore) -> void:
	M = m
	if M == null or M.S.is_empty():
		return
	_proprieta()
	var vis := {}
	for i in M.S["attive"]:
		var d: Dictionary = Dati.aree[i]
		var a: Dictionary = M.A(i)
		var anc: Array = d["ancore"]
		var na := anc.size()
		var col := ""
		if a["f"] >= 0:
			col = M.fz(a["f"])["col"]
		var k := 0
		if M.terra(i):
			if a["t"] > 0:
				_pezzo(vis, "t%d" % i, "truppa:%s:%d" % [col, a["t"]], _p3(anc[k % na]))
				k += 1
			if a["m"] > 0:
				_pezzo(vis, "m%d" % i, "merc:%s:%d" % [col, a["m"]], _p3(anc[k % na]))
				k += 1
			for e in a["e"]:
				_pezzo(vis, "e:" + e, "eroe:%s:%s" % [e, col], _p3(anc[k % na]))
				k += 1
			if a["c"] and a["f"] >= 0:
				_pezzo(vis, "c%d" % i, "ctrl:%s" % col, _p3(d["centro"]))
			var ss: Array = d.get("siti", [])
			for s in a["ed"]:
				var e2: Dictionary = a["ed"][s]
				var sp: Array = ss[int(s)]["p"]
				_pezzo(vis, "ed%d_%s" % [i, s], "ed:%s" % e2["b"], _p3(sp))
		else:
			if a["t"] > 0 and a["f"] >= 0:
				_pezzo(vis, "f%d" % i, "flotta:%s:%d" % [col, a["t"]], _p3(anc[0]))
			k = 1
		if a["cr"] != "":
			var kk := "cr:%s:%d" % [a["cr"], i]
			var cc := ""
			if a["crf"] >= 0:
				cc = M.fz(a["crf"])["col"]
			_pezzo(vis, kk, "cre:%s:%s" % [a["cr"], cc], _p3(anc[(na - 1) % na]))
		if a["pro"] > 0:
			_pezzo(vis, "p%d" % i, "pro:%d" % a["pro"], _p3(anc[(k + 1) % na]) + Vector3(0.4, 0, 0.4))
		if a["oro"] > 0:
			_pezzo(vis, "o%d" % i, "oro:%d" % a["oro"], _p3(d["centro"]) + Vector3(-0.5, 0, 0.5))
	# togli quelli spariti
	for kx in nodi.keys():
		if not vis.has(kx):
			nodi[kx].queue_free()
			nodi.erase(kx)

func _pezzo(vis: Dictionary, k: String, firma: String, pos: Vector3) -> void:
	vis[k] = true
	if nodi.has(k) and nodi[k].get_meta("firma", "") != firma:
		var vecchio: Node3D = nodi[k]
		var p := vecchio.position
		vecchio.queue_free()
		nodi.erase(k)
		var n := _crea(firma)
		if n:
			n.set_meta("firma", firma)
			n.position = p
			n.set_meta("dest", pos)
			radice.add_child(n)
			nodi[k] = n
		return
	if not nodi.has(k):
		var n := _crea(firma)
		if n == null:
			return
		n.set_meta("firma", firma)
		n.position = pos
		radice.add_child(n)
		nodi[k] = n
	nodi[k].set_meta("dest", pos)

const SCALA := 1.9

func _crea(firma: String) -> Node3D:
	var n := _crea_base(firma)
	if n:
		n.scale = Vector3.ONE * SCALA
	return n

func _crea_base(firma: String) -> Node3D:
	var p := firma.split(":")
	match p[0]:
		"truppa", "merc":
			var n := Node3D.new()
			var q := int(p[2])
			var mostra := mini(q, 3)
			for j in mostra:
				var x := _modello("truppa", p[1]) if p[0] == "truppa" else _scena("mercenario").instantiate()
				x.position = Vector3((j - (mostra - 1) / 2.0) * 0.55, 0, (j % 2) * 0.25)
				n.add_child(x)
				if p[0] == "merc" and p[1] != "":
					var b := _base(Dati.COLORE.get(p[1], Color.GRAY), 0.22)
					b.position = x.position + Vector3(0, 0.0, 0)
					n.add_child(b)
			if q > 3 or q > 1:
				var l := _etichetta(str(q), 64, Color(1, 0.95, 0.8))
				l.position = Vector3(0, 1.45, 0.2)
				n.add_child(l)
			return n
		"flotta":
			var n := Node3D.new()
			var q := int(p[2])
			var mostra := mini(q, 3)
			for j in mostra:
				var x := _modello("flotta", p[1])
				x.position = Vector3((j - (mostra - 1) / 2.0) * 0.7, 0, (j % 2) * 0.35)
				n.add_child(x)
			if q > 1:
				var l := _etichetta(str(q), 64, Color(1, 0.95, 0.8))
				l.position = Vector3(0, 1.1, 0.2)
				n.add_child(l)
			return n
		"ctrl":
			return _modello("controllo", p[1])
		"eroe":
			var e := p[1]
			var c: Color = Dati.COLORE.get(p[2], Color.GRAY)
			var ps := _scena(e)
			if ps:
				var n := Node3D.new()
				n.add_child(_base(c, 0.36))
				var x: Node3D = ps.instantiate()
				x.position.y = 0.08
				n.add_child(x)
				return n
			return _sagoma("res://assets/img/sagome/%s.webp" % e, 1.3, c)
		"cre":
			var cr := p[1]
			var c: Color = Dati.COLORE.get(p[2], Color(0.5, 0.45, 0.4)) if p[2] != "" else Color(0.5, 0.45, 0.4)
			var ps := _scena(cr)
			if ps:
				var n := Node3D.new()
				n.add_child(_base(c, 0.55))
				var x: Node3D = ps.instantiate()
				x.position.y = 0.08
				n.add_child(x)
				return n
			return _sagoma("res://assets/img/sagome/%s.webp" % cr, 1.6, c)
		"ed":
			if p[1] == "metropoli":
				var ps := _scena("metropoli")
				if ps:
					return ps.instantiate()
			return _gettone("res://assets/img/segnalini/%s.webp" % p[1], 0.42)
		"pro":
			var n := Node3D.new()
			for j in int(p[1]):
				var g := _gettone("res://assets/img/segnalini/prosperita.webp", 0.3)
				g.position = Vector3(j * 0.12, j * 0.09, 0)
				n.add_child(g)
			return n
		"oro":
			var n := Node3D.new()
			var g := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 0.25
			cy.bottom_radius = 0.25
			cy.height = 0.08
			g.mesh = cy
			g.material_override = _mat_col(Color(0.95, 0.75, 0.2))
			n.add_child(g)
			var l := _etichetta(p[1], 48, Color(1, 0.9, 0.4))
			l.position = Vector3(0, 0.5, 0)
			n.add_child(l)
			return n
	return null

# ------------------------------------------------------------------ effetti

func lampo(i: int, col: Color) -> void:
	if i <= 0 or i >= Dati.aree.size():
		return
	var a := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.8
	tm.outer_radius = 1.0
	a.mesh = tm
	var m := _mat_col(Color(col.r, col.g, col.b, 0.8), true).duplicate()
	a.material_override = m
	a.position = _p3(Dati.aree[i]["centro"]) + Vector3(0, 0.1, 0)
	radice.add_child(a)
	lampi.append([a, 0.0])

func centra_su(i: int) -> void:
	if i <= 0 or i >= Dati.aree.size():
		return
	var tw := create_tween()
	tw.tween_property(self, "centro", _p3(Dati.aree[i]["centro"]), 0.6).set_trans(Tween.TRANS_SINE)

func _process(d: float) -> void:
	t += d
	for k in nodi:
		var n: Node3D = nodi[k]
		var dest: Vector3 = n.get_meta("dest", n.position)
		if n.position.distance_to(dest) > 0.01:
			var p := n.position.lerp(dest, minf(1.0, d * 3.5))
			var resto := p.distance_to(dest)
			p.y = minf(1.2, resto * 0.35)
			n.position = p
		elif n.position.y != 0.0:
			n.position = dest
	for l in lampi:
		l[1] += d
		var k: float = l[1] / 1.2
		l[0].scale = Vector3.ONE * (1.0 + k * 3.0)
		l[0].material_override.albedo_color.a = 0.8 * (1.0 - k)
	for l in lampi.filter(func(l): return l[1] >= 1.2):
		l[0].queue_free()
	lampi = lampi.filter(func(l): return l[1] < 1.2)
	_camera()

func _camera() -> void:
	dist = clampf(dist, 6.0, 90.0)
	pitch = clampf(pitch, 0.35, 1.52)
	centro.x = clampf(centro.x, limiti.position.x - 4, limiti.end.x + 4)
	centro.z = clampf(centro.z, limiti.position.y - 4, limiti.end.y + 4)
	cam.position = centro + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	cam.look_at(centro, Vector3.UP)

func _sposta(rel: Vector2) -> void:
	var k := dist * 0.0013
	var destra := Vector3(cos(yaw), 0, -sin(yaw))
	var avanti := Vector3(sin(yaw), 0, cos(yaw))
	centro -= destra * rel.x * k
	centro -= avanti * rel.y * k

func area_in(p: Vector2) -> int:
	var scala := Vector2(vp.size) / size if size.x > 0 else Vector2.ONE
	var q := p * scala
	var o := cam.project_ray_origin(q)
	var dd := cam.project_ray_normal(q)
	if absf(dd.y) < 0.0001:
		return -1
	var hit := o + dd * (-o.y / dd.y)
	var px := int((hit.x - float(geo["minx"])) * float(geo["ppu"]))
	var py := int((hit.z - float(geo["minz_g"])) * float(geo["ppu"]))
	if px < 0 or py < 0 or px >= raster.get_width() or py >= raster.get_height():
		return -1
	var c := raster.get_pixel(px, py)
	var i := int(round(c.r * 255.0))
	if i <= 0 or M == null or not M.attiva(i):
		return -1
	return i

func _clic(p: Vector2) -> void:
	var i := area_in(p)
	if i > 0:
		area_cliccata.emit(i)

func _gui_input(e: InputEvent) -> void:
	var g := tocco.evento(e)
	if not g.is_empty():
		if g["clic"]:
			_clic(g["centro"])
		dist /= g["zoom"]
		yaw += g["ruota"]
		pitch += g["inclina"] * 0.004
		_sposta(g["sposta"])
		_camera()
		accept_event()
		return
	if e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist *= 0.92
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist *= 1.08
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				premuto = e.position
				trascinato = false
			elif not trascinato:
				_clic(e.position)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			yaw -= e.relative.x * 0.006
			pitch += e.relative.y * 0.005
		elif e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			if e.position.distance_to(premuto) > 6.0:
				trascinato = true
			_sposta(e.relative)
		else:
			var i := area_in(e.position)
			if i != sopra:
				sopra = i
				evidenzia(selezionabili)
				area_sopra.emit(i)
	elif e is InputEventMagnifyGesture:
		dist /= e.factor
	elif e is InputEventPanGesture:
		_sposta(-e.delta * 12.0)
