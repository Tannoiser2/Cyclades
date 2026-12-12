extends Control
## Cyclades: schermate, interfaccia di gioco, giocatori (umani, IA, online) e salvataggi.

const VERSIONE := "1.0"
const ORO := Color(0.98, 0.83, 0.42)
const PERGAMENA := Color(0.96, 0.91, 0.8)
const BLU_NOTTE := Color(0.05, 0.1, 0.16, 0.94)

var M: Motore
var ia: IA
var rete: Rete
var tavolo: Tavolo3D
var ui: Control
var font_titolo: Font
var font_testo: Font
var font_grassetto: Font
var font_corsivo: Font
var tema: Theme

var controllo: Array = []        # per fazione: "umano", "ia", "remoto"
var nomi_giocatori: Array = []
var modalita := "locale"          # locale, host, casa
var mio_slot := -1                # in modalità casa: il posto occupato in stanza
var mie_fazioni: Array = []       # in modalità casa: le fazioni che guido
var guida := false
var velocita_ia := 1.0
var req: Dictionary = {}          # richiesta mostrata al giocatore
var preselezione := {}            # risposte già decise con un tocco sulle carte
var offerta_dio := ""             # dio scelto durante l'offerta (in attesa del valore)
var pannello_partita: Control
var top: Control
var sx: Control
var dx: Control
var basso: Control
var azione: VBoxContainer
var testo_azione: RichTextLabel
var bottoni_azione: HFlowContainer
var diario: RichTextLabel
var dadi_lbl: Label
var banner: Label
var dei_box: HBoxContainer
var traccia_cre: HBoxContainer
var traccia_eroi: HBoxContainer
var fazioni_box: VBoxContainer
var zoom_carta: Control
var popup: Control
var _ia_timer := 0.0
var _ia_coda: Array = []
var _invio_stato := 0.0
var _stato_cambiato := false
var config_partita := {}
var guida_viste := {}
var _larg_dx := 360.0
var _alt_dx := 800.0

func _ready() -> void:
	Dati.carica()
	randomize()
	_crea_tema()
	theme = tema
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento_rete)
	tavolo = Tavolo3D.new()
	add_child(tavolo)
	tavolo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tavolo.area_cliccata.connect(_area_cliccata)
	tavolo.area_sopra.connect(_area_sopra)
	ui = Control.new()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_ridimensiona)
	var p := rete.parametri()
	if p.has("prova") and rete.web:
		_prova_cb = JavaScriptBridge.create_callback(_prova)
		JavaScriptBridge.get_interface("window").cycProva = _prova_cb
	if p.has("s"):
		_schermata_entra(str(p["s"]).to_upper())
	else:
		_menu_iniziale()
		if rete.web:
			rete.inizia()

# comandi di prova per i test automatici nel browser (solo con ?prova nell'indirizzo)
var _prova_cb
func _prova(args: Array) -> void:
	var c := str(args[0]) if args.size() > 0 else ""
	var x := c.split(":")
	match x[0]:
		"online":
			_cfg_n = 3
			_schermata_online()
		"crea":
			_avvia_da_config(true)
		"via":
			_inizia_online()
		"entra":
			modalita = "casa"
			rete.entra(x[1], x[2])
		"rispondi":
			if not req.is_empty():
				var v = ia.rispondi(int(req["f"]), req)
				if req["tipo"] == "offerta":
					_rispondi(v)
				else:
					_rispondi(v)
	var st := {"modalita": modalita, "codice": rete.codice, "posti": posti.size(), "req": req.get("chiave", ""),
		"ciclo": M.S.get("ciclo", -1) if M else -1, "fase": M.S.get("fase", "") if M else "", "mie": mie_fazioni}
	JavaScriptBridge.eval("window.cycStato = %s" % JSON.stringify(JSON.stringify(st)))

# ===================================================================== tema grafico

func _crea_tema() -> void:
	font_titolo = load("res://assets/font/Cinzel-Bold.ttf")
	font_testo = load("res://assets/font/AlegreyaSans-Regular.ttf")
	font_grassetto = load("res://assets/font/AlegreyaSans-Bold.ttf")
	font_corsivo = load("res://assets/font/AlegreyaSans-Italic.ttf")
	tema = Theme.new()
	tema.default_font = font_testo
	tema.default_font_size = 20
	var pan := StyleBoxFlat.new()
	pan.bg_color = BLU_NOTTE
	pan.border_color = Color(0.78, 0.62, 0.3)
	pan.set_border_width_all(2)
	pan.set_corner_radius_all(10)
	pan.content_margin_left = 10
	pan.content_margin_right = 10
	pan.content_margin_top = 8
	pan.content_margin_bottom = 8
	pan.shadow_color = Color(0, 0, 0, 0.45)
	pan.shadow_size = 6
	tema.set_stylebox("panel", "PanelContainer", pan)
	tema.set_stylebox("panel", "Panel", pan)
	var b := StyleBoxFlat.new()
	b.bg_color = Color(0.55, 0.16, 0.1)
	b.border_color = Color(0.86, 0.7, 0.36)
	b.set_border_width_all(2)
	b.set_corner_radius_all(8)
	b.content_margin_left = 12
	b.content_margin_right = 12
	b.content_margin_top = 6
	b.content_margin_bottom = 6
	var bh := b.duplicate()
	bh.bg_color = Color(0.68, 0.22, 0.13)
	var bp := b.duplicate()
	bp.bg_color = Color(0.42, 0.12, 0.08)
	var bd := b.duplicate()
	bd.bg_color = Color(0.25, 0.22, 0.2)
	bd.border_color = Color(0.45, 0.4, 0.32)
	tema.set_stylebox("normal", "Button", b)
	tema.set_stylebox("hover", "Button", bh)
	tema.set_stylebox("pressed", "Button", bp)
	tema.set_stylebox("disabled", "Button", bd)
	tema.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	tema.set_color("font_color", "Button", PERGAMENA)
	tema.set_color("font_hover_color", "Button", Color(1, 0.96, 0.85))
	tema.set_color("font_disabled_color", "Button", Color(0.6, 0.57, 0.52))
	tema.set_font("font", "Button", font_grassetto)
	tema.set_font_size("font_size", "Button", 20)
	tema.set_color("font_color", "Label", PERGAMENA)
	tema.set_color("default_color", "RichTextLabel", PERGAMENA)
	tema.set_font("normal_font", "RichTextLabel", font_testo)
	tema.set_font("bold_font", "RichTextLabel", font_grassetto)
	tema.set_font("italics_font", "RichTextLabel", font_corsivo)
	tema.set_font_size("normal_font_size", "RichTextLabel", 19)
	tema.set_font_size("bold_font_size", "RichTextLabel", 19)
	tema.set_font_size("italics_font_size", "RichTextLabel", 19)
	var le := StyleBoxFlat.new()
	le.bg_color = Color(0.1, 0.14, 0.2)
	le.border_color = Color(0.6, 0.5, 0.3)
	le.set_border_width_all(1)
	le.set_corner_radius_all(6)
	le.content_margin_left = 8
	tema.set_stylebox("normal", "LineEdit", le)
	tema.set_color("font_color", "LineEdit", PERGAMENA)

func _lbl(t: String, dim := 20, col := PERGAMENA, f: Font = null) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", dim)
	l.add_theme_color_override("font_color", col)
	if f:
		l.add_theme_font_override("font", f)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _titolo(t: String, dim := 30) -> Label:
	var l := _lbl(t, dim, ORO, font_titolo)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	return l

func _btn(t: String, cb: Callable, dim := 20) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", dim)
	b.pressed.connect(cb)
	b.custom_minimum_size = Vector2(0, 44)
	return b

func _pulisci() -> void:
	for c in ui.get_children():
		c.queue_free()
	pannello_partita = null
	popup = null
	zoom_carta = null

func _pannello() -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	return p

# ===================================================================== menu iniziale

func _sfondo() -> TextureRect:
	var s := TextureRect.new()
	s.texture = load("res://assets/img/copertina.webp")
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	s.modulate = Color(0.5, 0.55, 0.62)
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	return s

func _menu_iniziale() -> void:
	_pulisci()
	tavolo.visible = false
	var s := _sfondo()
	ui.add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	ui.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	var spazio := Control.new()
	spazio.custom_minimum_size = Vector2(0, get_viewport_rect().size.y * 0.22)
	v.add_child(spazio)
	var st := _lbl("Edizione Leggendaria — il favore degli dei nell'arcipelago delle Cicladi", 24, PERGAMENA, font_corsivo)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(st)
	v.add_child(Control.new())
	var g := VBoxContainer.new()
	g.add_theme_constant_override("separation", 10)
	g.custom_minimum_size = Vector2(460, 0)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(g)
	g.add_child(_btn("Nuova partita", _schermata_configura, 26))
	g.add_child(_btn("Partita guidata (tutorial)", _avvia_tutorial, 26))
	var salv := _carica_locale()
	if not salv.is_empty():
		g.add_child(_btn("Riprendi la partita salvata", func(): _riprendi(salv), 26))
	if rete.web:
		g.add_child(_btn("Gioca online con gli amici", _schermata_online, 26))
		g.add_child(_btn("Entra nella stanza di un amico", func(): _schermata_entra(""), 26))
	g.add_child(_btn("Regolamento completo", func(): _mostra_regolamento(0), 26))
	var piede := _lbl("Conversione digitale per la ludoteca — versione %s" % VERSIONE, 16, Color(0.75, 0.75, 0.75))
	piede.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(piede)

# ------------------------------------------------------------------ configurazione

var _cfg_n := 3
var _cfg_tipi: Array = ["umano", "ia", "ia", "ia", "ia", "ia"]
var _cfg_squadre := false
var _cfg_online := false

func _schermata_configura(online := false) -> void:
	_cfg_online = online
	_pulisci()
	tavolo.visible = false
	var s := _sfondo()
	ui.add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := _pannello()
	ui.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(760, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(_titolo("Nuova partita" + (" online" if online else ""), 36))
	var h := HBoxContainer.new()
	h.add_child(_lbl("Fazioni in gioco:", 22))
	for n in [2, 3, 4, 5, 6]:
		var b := _btn(str(n), func(): _cfg_n = n; _schermata_configura(online))
		b.custom_minimum_size = Vector2(56, 44)
		if n == _cfg_n:
			b.add_theme_color_override("font_color", ORO)
			b.add_theme_stylebox_override("normal", tema.get_stylebox("pressed", "Button"))
		h.add_child(b)
	v.add_child(h)
	var nota := ""
	match _cfg_n:
		2:
			nota = "Due giocatori: ognuno guida due fazioni alleate (regole a squadre, mappa da 4)."
		3:
			nota = "Tre fazioni, ognuna per conto suo."
		4:
			nota = "Quattro fazioni: ognuno per sé oppure due squadre da due."
		5:
			nota = "Cinque fazioni, ognuna per conto suo."
		6:
			nota = "Sei fazioni: si gioca per forza in tre squadre da due."
	var nl := _lbl(nota, 18, Color(0.85, 0.85, 0.8), font_corsivo)
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.custom_minimum_size = Vector2(700, 0)
	v.add_child(nl)
	if _cfg_n == 4:
		var cb := CheckButton.new()
		cb.text = "Gioco a squadre (Blu e Giallo contro Rosso e Verde)"
		cb.button_pressed = _cfg_squadre
		cb.toggled.connect(func(x): _cfg_squadre = x)
		v.add_child(cb)
	var nf := _cfg_n * 2 if _cfg_n == 2 else _cfg_n
	if _cfg_n == 2:
		nf = 4
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	var righe := _cfg_n if _cfg_n != 2 else 2
	for i in righe:
		var col: String = Dati.COLORI[i]
		var nome: String = Dati.FAZIONI[col] + " (" + Dati.NOME_COLORE[col] + ")"
		if _cfg_n == 2:
			nome = "Giocatore %d: %s e %s" % [i + 1, Dati.FAZIONI[Dati.COLORI[i * 2]], Dati.FAZIONI[Dati.COLORI[i * 2 + 1]]]
		var l := _lbl(nome, 22, Dati.COLORE[col].lightened(0.35) if _cfg_n != 2 else PERGAMENA)
		l.custom_minimum_size = Vector2(380, 0)
		grid.add_child(l)
		var hb := HBoxContainer.new()
		var tipi := ["umano", "ia"]
		if online:
			tipi.append("remoto")
		for tp in tipi:
			var et: String = {"umano": "Qui", "ia": "Computer", "remoto": "Online"}[tp]
			var b := _btn(et, func(): _cfg_tipi[i] = tp; _schermata_configura(online), 18)
			b.custom_minimum_size = Vector2(110, 40)
			if _cfg_tipi[i] == tp:
				b.add_theme_stylebox_override("normal", tema.get_stylebox("pressed", "Button"))
				b.add_theme_color_override("font_color", ORO)
			hb.add_child(b)
		grid.add_child(hb)
	var cg := CheckButton.new()
	cg.text = "Guida passo passo (spiegazioni e suggerimenti a ogni decisione)"
	cg.button_pressed = guida
	cg.toggled.connect(func(x): guida = x)
	v.add_child(cg)
	var hh := HBoxContainer.new()
	hh.alignment = BoxContainer.ALIGNMENT_END
	hh.add_theme_constant_override("separation", 12)
	hh.add_child(_btn("Indietro", _menu_iniziale))
	hh.add_child(_btn("Inizia", func(): _avvia_da_config(online), 24))
	v.add_child(hh)

func _avvia_da_config(online: bool) -> void:
	var fz: Array = []
	controllo = []
	var squadre := _cfg_squadre and _cfg_n == 4
	var coppie: Array = []
	if _cfg_n == 2:
		squadre = true
		for i in 4:
			var g := i / 2
			fz.append({"col": Dati.COLORI[i], "ia": _cfg_tipi[g] == "ia", "giocatore": g})
			controllo.append(_cfg_tipi[g])
			coppie.append(g)
	else:
		for i in _cfg_n:
			fz.append({"col": Dati.COLORI[i], "ia": _cfg_tipi[i] == "ia", "giocatore": i})
			controllo.append(_cfg_tipi[i])
			coppie.append(i / 2)
	if _cfg_n == 6:
		squadre = true
	var cfg := {"fazioni": fz, "squadre": squadre, "coppie": coppie, "seme": randi()}
	if online:
		modalita = "host"
		config_partita = cfg
		_lobby_host()
		return
	modalita = "locale"
	_inizia_partita(cfg)

func _avvia_tutorial() -> void:
	guida = true
	_cfg_n = 3
	controllo = ["umano", "ia", "ia"]
	modalita = "locale"
	velocita_ia = 1.4
	_inizia_partita({"fazioni": [{"col": "blu", "ia": false}, {"col": "giallo", "ia": true}, {"col": "rosso", "ia": true}],
		"squadre": false, "seme": 42, "tutorial": true})
	_mostra_popup_testo("Benvenuto a Cyclades!", Guida.INTRO_TUTORIAL)

# ===================================================================== partita

func _nuovo_motore() -> void:
	if M:
		M.queue_free()
	M = Motore.new()
	add_child(M)
	M.pausa_animazioni = 1.0
	ia = IA.new(M)
	M.richiesta.connect(_richiesta)
	M.cambiato.connect(func(): _stato_cambiato = true)
	M.evento.connect(_evento_motore)
	M.da_salvare.connect(_salva)
	M.finita.connect(_fine_partita)

func _inizia_partita(cfg: Dictionary) -> void:
	_nuovo_motore()
	M.nuova_partita(cfg)
	config_partita = cfg
	_schermata_partita()
	M.gioca()

func _riprendi(d: Dictionary) -> void:
	_nuovo_motore()
	M.carica_stato(d["S"])
	controllo = d.get("controllo", [])
	for i in controllo.size():
		if controllo[i] == "remoto":
			controllo[i] = "ia"
	guida = d.get("guida", false)
	modalita = "locale"
	_schermata_partita()
	M.gioca()

func _salva() -> void:
	if modalita == "casa" or M == null:
		return
	var d := {"S": M.S, "controllo": controllo, "guida": guida, "versione": VERSIONE}
	var j := JSON.stringify(d)
	if rete.web:
		rete.salva("cyclades_partita", j)
		rete.salva_remoto(j)
	else:
		var f := FileAccess.open("user://partita.json", FileAccess.WRITE)
		if f:
			f.store_string(j)

func _carica_locale() -> Dictionary:
	var j := ""
	if rete.web:
		j = rete.carica("cyclades_partita")
	elif FileAccess.file_exists("user://partita.json"):
		j = FileAccess.get_file_as_string("user://partita.json")
	if j == "":
		return {}
	var d = JSON.parse_string(j)
	if d is Dictionary and d.has("S") and not d["S"].get("finita", false):
		return d
	return {}

func _cancella_salvataggio() -> void:
	if rete.web:
		rete.salva("cyclades_partita", "")
		rete.salva_remoto("")
	elif FileAccess.file_exists("user://partita.json"):
		DirAccess.remove_absolute("user://partita.json")

# ------------------------------------------------------------------ schermata di gioco

func _schermata_partita() -> void:
	_pulisci()
	tavolo.visible = true
	tavolo.imposta_tessere(Dati.disposizione(M.n_fz()))
	pannello_partita = Control.new()
	pannello_partita.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(pannello_partita)
	pannello_partita.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# barra in alto: dei e offerte
	top = _pannello()
	pannello_partita.add_child(top)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	top.add_child(tv)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	tv.add_child(th)
	var tit := _titolo("CYCLADES", 26)
	th.add_child(tit)
	banner = _lbl("", 22, ORO, font_grassetto)
	banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.clip_text = true
	th.add_child(banner)
	th.add_child(_btn("Vista", func(): tavolo.vista_iniziale(), 17))
	th.add_child(_btn("Regole", func(): _mostra_regolamento(0), 17))
	th.add_child(_btn("Menu", _menu_partita, 17))
	dei_box = HBoxContainer.new()
	dei_box.add_theme_constant_override("separation", 6)
	dei_box.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_child(dei_box)
	# a sinistra: fazioni
	sx = _pannello()
	pannello_partita.add_child(sx)
	fazioni_box = VBoxContainer.new()
	fazioni_box.add_theme_constant_override("separation", 6)
	sx.add_child(fazioni_box)
	# a destra: creature, eroi, azioni
	dx = _pannello()
	pannello_partita.add_child(dx)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	dx.add_child(dv)
	dv.add_child(_lbl("Creature mitologiche", 18, ORO, font_titolo))
	traccia_cre = HBoxContainer.new()
	traccia_cre.add_theme_constant_override("separation", 5)
	dv.add_child(traccia_cre)
	dv.add_child(_lbl("Eroi", 18, ORO, font_titolo))
	traccia_eroi = HBoxContainer.new()
	traccia_eroi.add_theme_constant_override("separation", 5)
	dv.add_child(traccia_eroi)
	var sep := HSeparator.new()
	dv.add_child(sep)
	azione = VBoxContainer.new()
	azione.add_theme_constant_override("separation", 6)
	azione.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(azione)
	testo_azione = RichTextLabel.new()
	testo_azione.bbcode_enabled = true
	testo_azione.fit_content = true
	testo_azione.scroll_active = false
	testo_azione.mouse_filter = Control.MOUSE_FILTER_IGNORE
	azione.add_child(testo_azione)
	bottoni_azione = HFlowContainer.new()
	bottoni_azione.add_theme_constant_override("h_separation", 6)
	bottoni_azione.add_theme_constant_override("v_separation", 6)
	azione.add_child(bottoni_azione)
	# in basso: diario e dadi
	basso = _pannello()
	pannello_partita.add_child(basso)
	var bh := HBoxContainer.new()
	basso.add_child(bh)
	diario = RichTextLabel.new()
	diario.bbcode_enabled = true
	diario.scroll_active = false
	diario.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diario.mouse_filter = Control.MOUSE_FILTER_IGNORE
	diario.add_theme_font_size_override("normal_font_size", 17)
	bh.add_child(diario)
	dadi_lbl = _lbl("", 24, ORO, font_grassetto)
	dadi_lbl.custom_minimum_size = Vector2(300, 0)
	dadi_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dadi_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dadi_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bh.add_child(dadi_lbl)
	_ridimensiona()
	_aggiorna_tutto()

func _ridimensiona() -> void:
	if pannello_partita == null or not is_instance_valid(pannello_partita):
		return
	var s := get_viewport_rect().size
	var larg_sx := clampf(s.x * 0.2, 240.0, 330.0)
	var larg_dx := clampf(s.x * 0.25, 300.0, 400.0)
	_larg_dx = larg_dx
	_alt_dx = s.y - 128.0 - 104.0 - 30
	sx.clip_contents = true
	dx.clip_contents = true
	testo_azione.custom_minimum_size = Vector2(larg_dx - 26, 0)
	testo_azione.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottoni_azione.custom_minimum_size = Vector2(larg_dx - 26, 0)
	var alt_top := 128.0
	var alt_basso := 104.0
	top.position = Vector2(8, 6)
	top.size = Vector2(s.x - 16, alt_top)
	sx.position = Vector2(8, alt_top + 14)
	sx.size = Vector2(larg_sx, s.y - alt_top - alt_basso - 30)
	dx.position = Vector2(s.x - larg_dx - 8, alt_top + 14)
	dx.size = Vector2(larg_dx, s.y - alt_top - alt_basso - 30)
	basso.position = Vector2(8, s.y - alt_basso - 8)
	basso.size = Vector2(s.x - 16, alt_basso)
	tavolo.imposta_margini(larg_sx + 16, alt_top + 14, larg_dx + 16, alt_basso + 16)
	_aggiorna_tutto()

func _process(d: float) -> void:
	if _stato_cambiato and M and not M.S.is_empty():
		_stato_cambiato = false
		_aggiorna_tutto()
		if modalita == "host":
			_invio_stato = 0.15
	if _invio_stato > 0.0:
		_invio_stato -= d
		if _invio_stato <= 0.0:
			_invia_stato()
	if not _ia_coda.is_empty():
		_ia_timer -= d
		if _ia_timer <= 0.0:
			var x: Array = _ia_coda.pop_front()
			if M and int(x[1]["id"]) == int(M.richiesta_attuale.get("id", -1)):
				M.rispondi(int(x[1]["id"]), ia.rispondi(int(x[0]), x[1]))
			_ia_timer = _ritardo_ia(x[1])

func _ritardo_ia(r: Dictionary) -> float:
	var k: String = r.get("chiave", "")
	var base := 0.25
	if k in ["menu", "offerta", "piazza_terra"]:
		base = 0.6
	return base / max(0.2, velocita_ia)

# ------------------------------------------------------------------ aggiornamento interfaccia

func _aggiorna_tutto() -> void:
	if M == null or M.S.is_empty() or pannello_partita == null or not is_instance_valid(pannello_partita):
		return
	tavolo.aggiorna(M)
	_aggiorna_dei()
	_aggiorna_fazioni()
	_aggiorna_tracce()
	_aggiorna_diario()
	_aggiorna_banner()

func _aggiorna_banner() -> void:
	var t := "Ciclo %d" % max(1, M.S["ciclo"])
	match M.S["fase"]:
		"piazzamento":
			t = "Piazzamento iniziale"
		"offerte":
			t += " — Offerte agli dei"
		"mantenimento":
			t += " — Mantenimento delle creature"
		"azioni":
			var f := int(M.S.get("giocatore_corrente", -1))
			if f >= 0:
				t += " — %s col favore di %s" % [M.fz(f)["nome"], Dati.NOME_DIO[M.S["dio_corrente"]]]
	if not M.richiesta_attuale.is_empty():
		var f2 := int(M.richiesta_attuale["f"])
		t += "   ·   tocca a %s" % M.fz(f2)["nome"]
	if M.S["finita"]:
		t = "Partita finita"
	banner.text = t

func _tex(p: String) -> Texture2D:
	return load(p) if ResourceLoader.exists(p) else null

func _aggiorna_dei() -> void:
	for c in dei_box.get_children():
		c.queue_free()
	var vis := M.dei_visibili()
	var offerta: bool = not req.is_empty() and req.get("tipo") == "offerta"
	var w := clampf((get_viewport_rect().size.x - 100) / 6.4, 120.0, 210.0)
	for i in 5:
		var d: String = M.S["dei"][i]
		dei_box.add_child(_tessera_dio(d, vis.has(d), w, offerta))
	dei_box.add_child(_tessera_dio("apollo", true, w, offerta))

func _tessera_dio(d: String, visibile: bool, w: float, offerta: bool) -> Control:
	var b := TextureButton.new()
	var p := "res://assets/img/dei/%s.webp" % d if visibile else "res://assets/img/dei/%s_retro.webp" % d
	b.texture_normal = _tex(p)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = Vector2(w, w * 573.0 / 1518.0 if d != "apollo" else w * 356.0 / 1100.0)
	if d == "apollo":
		b.custom_minimum_size = Vector2(w, w * 573.0 / 1518.0)
	if not visibile:
		b.modulate = Color(0.55, 0.55, 0.55)
	var cliccabile := offerta and visibile and _offerta_possibile(d)
	if cliccabile:
		b.pressed.connect(func(): _clic_dio(d))
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	else:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE if not offerta else Control.MOUSE_FILTER_STOP
	if offerta and visibile and not cliccabile:
		b.modulate = Color(0.6, 0.6, 0.6)
	# pedina dell'offerta
	if M.S["off"].has(d):
		var o: Array = M.S["off"][d]
		var f: int = o[0]
		var pd := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Dati.COLORE[M.fz(f)["col"]]
		sb.set_corner_radius_all(20)
		sb.border_color = Color.WHITE
		sb.set_border_width_all(2)
		pd.add_theme_stylebox_override("panel", sb)
		pd.size = Vector2(44, 44)
		pd.position = Vector2(w - 50, 4)
		pd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pd)
		var l := _lbl(str(o[1]) if d != "apollo" else "", 22, Color.WHITE, font_grassetto)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 5)
		l.size = Vector2(44, 44)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pd.add_child(l)
	if d == M.S.get("dio_corrente", "") and M.S["fase"] == "azioni":
		var r := ReferenceRect.new()
		r.border_color = ORO
		r.border_width = 4
		r.editor_only = false
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(r)
	if offerta and offerta_dio == d:
		var r2 := ReferenceRect.new()
		r2.border_color = Color(1, 1, 1)
		r2.border_width = 4
		r2.editor_only = false
		r2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		r2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(r2)
	return b

func _offerta_possibile(d: String) -> bool:
	if req.is_empty():
		return false
	var f := int(req["f"])
	if d == "apollo":
		return not M.S["off"].has("apollo")
	if d == req.get("vietato", ""):
		return false
	return not M.offerte_possibili(f, d).is_empty()

func _oro_visibile(f: int) -> bool:
	if modalita == "casa":
		return mie_fazioni.has(f) or _alleato_mio(f)
	var umani := 0
	for c in controllo:
		if c == "umano":
			umani += 1
	if controllo.size() > f and controllo[f] == "umano":
		return true
	if M.S["squadre"]:
		for g in M.n_fz():
			if controllo.size() > g and controllo[g] == "umano" and M.alleati(f, g):
				return true
	return umani == 0

func _alleato_mio(f: int) -> bool:
	for g in mie_fazioni:
		if M.alleati(f, g):
			return true
	return false

func _aggiorna_fazioni() -> void:
	for c in fazioni_box.get_children():
		c.queue_free()
	var n := M.n_fz()
	var alt := (sx.size.y - 20) / n - 6
	for f in n:
		var fd: Dictionary = M.fz(f)
		var box := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		var col: Color = Dati.COLORE[fd["col"]]
		sb.bg_color = Color(col.r * 0.25, col.g * 0.25, col.b * 0.25, 0.85)
		sb.border_color = col
		sb.set_border_width_all(2)
		if not M.richiesta_attuale.is_empty() and int(M.richiesta_attuale["f"]) == f:
			sb.set_border_width_all(4)
			sb.border_color = ORO
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 8
		sb.content_margin_right = 6
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		box.add_theme_stylebox_override("panel", sb)
		box.custom_minimum_size = Vector2(0, min(alt, 170))
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		box.add_child(v)
		var h := HBoxContainer.new()
		var chi := ""
		if controllo.size() > f:
			chi = {"umano": "", "ia": " (computer)", "remoto": " (online)"}.get(controllo[f], "")
		if modalita == "casa" and mie_fazioni.has(f):
			chi = " (tu)"
		var nome := _lbl(fd["nome"] + chi, 20, col.lightened(0.45), font_grassetto)
		nome.clip_text = true
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nome)
		var met := _lbl("Metropoli %d" % M.metropoli(f), 18, ORO, font_grassetto)
		h.add_child(met)
		v.add_child(h)
		var oro_t := str(M.oro(f)) if _oro_visibile(f) else "?"
		var r1 := _lbl("Oro %s   Sacerdotesse %d   Filosofi %d" % [oro_t, fd["sac"], fd["fil"]], 16)
		r1.clip_text = true
		v.add_child(r1)
		var e := M.edifici_di(f)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 3)
		for b in Dati.EDIFICI:
			var ic := TextureRect.new()
			ic.texture = _tex("res://assets/img/segnalini/%s.webp" % b)
			ic.custom_minimum_size = Vector2(22, 22)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.modulate = Color.WHITE if e[b] > 0 else Color(1, 1, 1, 0.3)
			hb.add_child(ic)
			hb.add_child(_lbl(str(e[b]), 16))
		var rr := _lbl("  T%d F%d" % [8 - M.truppe_sul_tabellone(f), 8 - M.flotte_sul_tabellone(f)], 15, Color(0.8, 0.8, 0.8))
		rr.tooltip_text = "Truppe e Flotte ancora in riserva"
		hb.add_child(rr)
		v.add_child(hb)
		if not fd["eroi"].is_empty() and alt > 90:
			var he := HBoxContainer.new()
			he.add_theme_constant_override("separation", 3)
			for er in fd["eroi"]:
				var cb := _carta_piccola("res://assets/img/carte/er_%s.webp" % er, 30, func(): _clic_eroe_mio(f, er))
				he.add_child(cb)
			v.add_child(he)
		if fd["eliminata"]:
			nome.text += " — eliminata"
		fazioni_box.add_child(box)

func _carta_piccola(p: String, alt: float, cb: Callable) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = _tex(p)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = Vector2(alt * 609.0 / 941.0, alt)
	b.pressed.connect(cb)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b

func _aggiorna_tracce() -> void:
	for c in traccia_cre.get_children():
		c.queue_free()
	for c in traccia_eroi.get_children():
		c.queue_free()
	var larg := (_larg_dx - 46) / 4.0 - 5.0
	var alt := larg * 941.0 / 609.0
	var lim_alt := (_alt_dx - 120) * 0.26
	if alt > lim_alt:
		alt = lim_alt
		larg = alt * 609.0 / 941.0
	var f_menu := _fazione_menu()
	var sconto := M.templi(f_menu) if f_menu >= 0 else 0
	for k in 4:
		var c: String = M.S["cre_traccia"][k]
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		if c != "":
			var b := _carta_piccola("res://assets/img/carte/cr_%s.webp" % c, alt, func(): _clic_creatura(k))
			v.add_child(b)
			if M.S["cre_prenota"].has(str(k)):
				var pf := int(M.S["cre_prenota"][str(k)])
				b.modulate = Dati.COLORE[M.fz(pf)["col"]].lightened(0.5)
		else:
			var vuoto := Control.new()
			vuoto.custom_minimum_size = Vector2(larg, alt)
			v.add_child(vuoto)
		var costo: int = Dati.COSTO_CREATURA[k]
		var et := "%d oro" % costo
		if f_menu >= 0 and sconto > 0:
			et = "%d oro (%d)" % [costo, max(0, costo - sconto)]
		var l := _lbl(et, 15, ORO)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		traccia_cre.add_child(v)
	for k in 2:
		var e: String = M.S["eroi_traccia"][k]
		if e != "":
			traccia_eroi.add_child(_carta_piccola("res://assets/img/carte/er_%s.webp" % e, alt * 0.8, func(): _clic_eroe_traccia(k)))
	var info := _lbl("Mazzo creature: %d   Eroi: %d" % [M.S["cre_mazzo"].size(), M.S["eroi_mazzo"].size()], 14, Color(0.75, 0.75, 0.75))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	traccia_eroi.add_child(info)

## la fazione umana che sta scegliendo nel menu del dio (per sconti e carte cliccabili)
func _fazione_menu() -> int:
	if req.is_empty():
		return -1
	return int(req["f"])

func _aggiorna_diario() -> void:
	var righe: Array = M.S["log"].slice(-4)
	diario.text = "\n".join(righe.map(func(x): return str(x)))

# ------------------------------------------------------------------ richieste del motore

func _mio(f: int) -> bool:
	if modalita == "casa":
		return mie_fazioni.has(f)
	return controllo.size() > f and controllo[f] == "umano"

func _richiesta(f: int, r: Dictionary) -> void:
	if modalita == "casa":
		return
	if controllo.size() > f and controllo[f] == "ia":
		_ia_coda.append([f, r])
		if _ia_coda.size() == 1:
			_ia_timer = _ritardo_ia(r)
		return
	if controllo.size() > f and controllo[f] == "remoto":
		_mostra_attesa(f, r)
		_invio_stato = 0.05
		return
	# preselezione da un tocco su una carta
	var k: String = r.get("chiave", "")
	if preselezione.has(k):
		var v = preselezione[k]
		preselezione.erase(k)
		M.rispondi(int(r["id"]), v)
		return
	_mostra_richiesta(f, r)

func _mostra_attesa(f: int, r: Dictionary) -> void:
	req = {}
	tavolo.evidenzia([])
	if testo_azione == null:
		return
	testo_azione.text = "[i]Aspetto la scelta di %s...[/i]" % M.fz(f)["nome"]
	for c in bottoni_azione.get_children():
		c.queue_free()

func _mostra_richiesta(f: int, r: Dictionary) -> void:
	req = r
	offerta_dio = ""
	if testo_azione == null or not is_instance_valid(testo_azione):
		return
	for c in bottoni_azione.get_children():
		c.queue_free()
	var col: Color = Dati.COLORE[M.fz(f)["col"]]
	var t := "[b][color=#%s]%s[/color][/b]\n%s" % [col.lightened(0.4).to_html(false), M.fz(f)["nome"], r.get("testo", "")]
	if guida:
		var g := Guida.spiega(M, f, r)
		if g != "":
			t += "\n[color=#bfe0ff][i]%s[/i][/color]" % g
	testo_azione.text = t
	tavolo.evidenzia([])
	if guida:
		var fase: String = M.S["fase"]
		var kk := fase
		if fase == "azioni":
			kk = "dio_" + str(M.S.get("dio_corrente", ""))
		if not guida_viste.has(kk) and Guida.FASI.has(kk):
			guida_viste[kk] = true
			_mostra_popup_testo(Guida.FASI[kk][0], Guida.FASI[kk][1])
	match r["tipo"]:
		"aree":
			tavolo.evidenzia(r["aree"])
			for e in r.get("extra", []):
				bottoni_azione.add_child(_btn(e["et"], func(): _rispondi(e["id"]), 18))
			if guida:
				_suggerimento(f, r)
			if r["aree"].size() == 1 and r["aree"][0] > 0:
				tavolo.centra_su(int(r["aree"][0]))
		"scelta":
			for o in r["opzioni"]:
				var et: String = o["et"]
				if o.get("costo", 0) > 0 and r.get("chiave") == "menu":
					et += "  (%d oro)" % o["costo"]
				var b := _btn(et, func(): _rispondi(o["id"]), 18)
				b.disabled = not o.get("ok", true)
				if o.has("carta") and str(o["carta"]) != "":
					var c := str(o["carta"])
					var p := "res://assets/img/carte/%s_%s.webp" % ["er" if Dati.eroi.has(c) else "cr", c]
					var tb := _carta_piccola(p, 120, func(): _rispondi(o["id"]))
					tb.tooltip_text = et
					bottoni_azione.add_child(tb)
				else:
					bottoni_azione.add_child(b)
			if r.get("annulla", false):
				bottoni_azione.add_child(_btn("Annulla", func(): _rispondi("annulla"), 18))
			if guida:
				_suggerimento(f, r)
		"numero":
			for n in range(int(r["min"]), int(r["max"]) + 1):
				var b := _btn(str(n), func(): _rispondi(n), 22)
				b.custom_minimum_size = Vector2(54, 48)
				bottoni_azione.add_child(b)
		"offerta":
			testo_azione.text += "\n[i]Tocca la tessera di un dio in alto, poi scegli quanto offrire. Le Sacerdotesse scontano 1 oro ciascuna.[/i]"
			if not M.S["off"].has("apollo"):
				bottoni_azione.add_child(_btn("Scegli Apollo (gratis)", func(): _rispondi({"dio": "apollo"}), 18))
			if guida:
				var s = ia.offerta(f, r)
				var ts := "Apollo" if s["dio"] == "apollo" else "%s con %d" % [Dati.NOME_DIO[s["dio"]], s.get("valore", 0)]
				bottoni_azione.add_child(_btn("Suggerimento: " + ts, func(): _rispondi(s), 17))
	_aggiorna_tutto()

func _suggerimento(f: int, r: Dictionary) -> void:
	var s = ia.rispondi(f, r)
	if s == null:
		return
	var et := ""
	if r["tipo"] == "aree":
		if s is int or s is float:
			et = "Suggerimento: l'area evidenziata in azzurro"
			var bl: Array = r["aree"]
			tavolo.evidenzia(bl)
			tavolo.img_sel.set_pixel(int(s), 0, Color(0.3, 0.8, 1.0, 0.6))
			tavolo.tex_sel.update(tavolo.img_sel)
		else:
			for e in r.get("extra", []):
				if e["id"] == s:
					et = "Suggerimento: " + e["et"]
	else:
		for o in r.get("opzioni", []):
			if o["id"] == s:
				et = "Suggerimento: " + o["et"]
	if et != "":
		bottoni_azione.add_child(_btn(et, func(): _rispondi(s), 16))

func _rispondi(v) -> void:
	if req.is_empty():
		return
	var r := req
	req = {}
	offerta_dio = ""
	tavolo.evidenzia([])
	for c in bottoni_azione.get_children():
		c.queue_free()
	testo_azione.text = ""
	if modalita == "casa":
		rete.atto(mio_slot, "r", JSON.stringify({"id": r["id"], "v": v}))
		_aggiorna_tutto()
		return
	M.rispondi(int(r["id"]), v)

func _area_cliccata(i: int) -> void:
	if req.is_empty():
		_info_area(i)
		return
	if req.get("tipo") == "aree" and req["aree"].has(i):
		_rispondi(i)
	else:
		_info_area(i)

func _area_sopra(i: int) -> void:
	pass

func _info_area(i: int) -> void:
	if M == null:
		return
	var a := M.A(i)
	var t := "%s" % ("Terra" if M.terra(i) else "Mare")
	if a["f"] >= 0:
		t += " di %s" % M.fz(a["f"])["nome"]
	var x: Array = []
	var corn: int = Dati.aree[i]["corn"] + a["pro"]
	if corn > 0:
		x.append("reddito %d" % corn)
	if M.terra(i):
		if a["t"] > 0:
			x.append("%d truppe" % a["t"])
		if a["m"] > 0:
			x.append("%d mercenari" % a["m"])
		for e in a["e"]:
			x.append(Dati.eroi[e]["n"])
		var ed: Array = []
		for k in a["ed"]:
			ed.append(Dati.NOME_EDIFICIO[a["ed"][k]["b"]])
		if not ed.is_empty():
			x.append(", ".join(ed))
		x.append("siti liberi %d" % M.siti_liberi(i).size())
	else:
		if a["t"] > 0:
			x.append("%d flotte" % a["t"])
	if a["cr"] != "":
		x.append(Dati.creature[a["cr"]]["n"])
	dadi_lbl.text = t + (": " + ", ".join(x) if not x.is_empty() else "")

func _clic_dio(d: String) -> void:
	if req.is_empty() or req.get("tipo") != "offerta":
		return
	var f := int(req["f"])
	if d == "apollo":
		_rispondi({"dio": "apollo"})
		return
	offerta_dio = d
	for c in bottoni_azione.get_children():
		c.queue_free()
	testo_azione.text = "Quanto offri a [b]%s[/b]?%s" % [Dati.NOME_DIO[d], "  (sconto Sacerdotesse: %d)" % M.fz(f)["sac"] if M.fz(f)["sac"] > 0 else ""]
	if guida:
		testo_azione.text += "\n[color=#bfe0ff][i]%s[/i][/color]" % Guida.DIO.get(d, "")
	for v in M.offerte_possibili(f, d):
		var b := _btn(str(v), func(): _rispondi({"dio": d, "valore": v}), 22)
		b.custom_minimum_size = Vector2(56, 48)
		bottoni_azione.add_child(b)
	bottoni_azione.add_child(_btn("Indietro", func(): _mostra_richiesta(f, req), 18))
	_aggiorna_dei()

func _clic_creatura(k: int) -> void:
	var c: String = M.S["cre_traccia"][k]
	if not req.is_empty() and req.get("chiave") == "menu":
		for o in req["opzioni"]:
			if o["id"] == "creatura":
				for x in M._creature_comprabili(int(req["f"])):
					if x[0] == k:
						preselezione["compra_creatura"] = k
						_rispondi("creatura")
						return
	if not req.is_empty() and req.get("chiave") in ["compra_creatura", "prenota"]:
		for o in req["opzioni"]:
			if int(o["id"]) == k:
				_rispondi(k)
				return
	_zoom("res://assets/img/carte/cr_%s.webp" % c)

func _clic_eroe_traccia(k: int) -> void:
	var e: String = M.S["eroi_traccia"][k]
	if not req.is_empty() and req.get("chiave") == "menu":
		for o in req["opzioni"]:
			if o["id"] == "eroe" and o.get("ok", false):
				preselezione["scegli_eroe"] = k
				_rispondi("eroe")
				return
	if not req.is_empty() and req.get("chiave") == "scegli_eroe":
		_rispondi(k)
		return
	_zoom("res://assets/img/carte/er_%s.webp" % e)

func _clic_eroe_mio(f: int, e: String) -> void:
	if not req.is_empty() and req.get("chiave") == "menu" and int(req["f"]) == f:
		for o in req["opzioni"]:
			if o["id"] == "sacrifica:" + e:
				_rispondi(o["id"])
				return
	_zoom("res://assets/img/carte/er_%s.webp" % e)

func _zoom(p: String) -> void:
	if zoom_carta and is_instance_valid(zoom_carta):
		zoom_carta.queue_free()
	var s := get_viewport_rect().size
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.6)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tr := TextureRect.new()
	tr.texture = _tex(p)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var h := s.y * 0.8
	tr.size = Vector2(h * 609.0 / 941.0, h)
	tr.position = (s - tr.size) / 2.0
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(tr)
	c.gui_input.connect(func(e): if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed): c.queue_free())
	zoom_carta = c

# ------------------------------------------------------------------ eventi del motore

func _evento_motore(tipo: String, d: Dictionary) -> void:
	if tavolo == null:
		return
	match tipo:
		"battaglia":
			tavolo.lampo(int(d["a"]), Color(1, 0.3, 0.2))
			rete.suono("battaglia")
		"dadi":
			if dadi_lbl:
				dadi_lbl.text = "%s %d (dado %d)  contro  %s %d (dado %d)" % [M.fz(d["att"])["nome"], d["ta"], d["da"], M.fz(d["dif"])["nome"], d["td"], d["dd"]]
		"metropoli":
			tavolo.lampo(int(d["a"]), ORO)
			rete.suono("vittoria")
		"creatura":
			pass
		"creatura_posata":
			tavolo.lampo(int(d["a"]), Color(0.8, 0.3, 1.0))
		"costruito":
			if d.has("a"):
				tavolo.lampo(int(d["a"]), Color(1, 0.95, 0.6))
		"turno":
			if dadi_lbl:
				dadi_lbl.text = ""
	_stato_cambiato = true

func _fine_partita(vincitori: Array) -> void:
	_cancella_salvataggio()
	var nomi: Array = vincitori.map(func(x): return M.fz(x)["nome"])
	var t := "Vince %s!" % " e ".join(nomi)
	var righe: Array = []
	for f in M.n_fz():
		righe.append("%s: %d Metropoli, %s oro" % [M.fz(f)["nome"], M.metropoli(f), M.oro(f)])
	_mostra_popup_testo("Fine della partita", t + "\n\n" + "\n".join(righe), true)

# ------------------------------------------------------------------ popup

func _mostra_popup_testo(titolo: String, testo: String, fine := false) -> void:
	if popup and is_instance_valid(popup):
		popup.queue_free()
	var s := get_viewport_rect().size
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.5)
	c.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := _pannello()
	c.add_child(p)
	var w := minf(820.0, s.x - 60)
	p.custom_minimum_size = Vector2(w, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(_titolo(titolo, 32))
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.custom_minimum_size = Vector2(w - 30, 0)
	rt.text = testo
	rt.add_theme_font_size_override("normal_font_size", 21)
	v.add_child(rt)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	if fine:
		h.add_child(_btn("Torna al menu", func(): _menu_iniziale(), 20))
	h.add_child(_btn("Ho capito" if not fine else "Guarda la mappa", func(): c.queue_free(), 20))
	v.add_child(h)
	p.position = Vector2((s.x - w) / 2.0, s.y * 0.18)
	popup = c

func _menu_partita() -> void:
	if popup and is_instance_valid(popup):
		popup.queue_free()
	var s := get_viewport_rect().size
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Color(0, 0, 0, 0.5)
	c.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := _pannello()
	c.add_child(p)
	p.custom_minimum_size = Vector2(440, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(_titolo("Menu", 30))
	var cg := CheckButton.new()
	cg.text = "Guida passo passo"
	cg.button_pressed = guida
	cg.toggled.connect(func(x): guida = x; if not req.is_empty(): _mostra_richiesta(int(req["f"]), req))
	v.add_child(cg)
	var hv := HBoxContainer.new()
	hv.add_child(_lbl("Velocità del computer:", 19))
	for x in [[0.6, "Lenta"], [1.0, "Normale"], [2.5, "Veloce"]]:
		var b := _btn(x[1], func(): velocita_ia = x[0], 17)
		hv.add_child(b)
	v.add_child(hv)
	v.add_child(_btn("Regolamento", func(): c.queue_free(); _mostra_regolamento(0)))
	if rete.web:
		v.add_child(_btn("Schermo intero", func(): rete.schermo_intero()))
	if modalita != "casa":
		v.add_child(_btn("Salva ed esci al menu", func(): _salva(); c.queue_free(); _menu_iniziale()))
	else:
		v.add_child(_btn("Esci al menu", func(): c.queue_free(); _menu_iniziale()))
	v.add_child(_btn("Torna alla partita", func(): c.queue_free()))
	p.position = Vector2((s.x - 440) / 2.0, s.y * 0.2)
	popup = c

# ------------------------------------------------------------------ regolamento

func _mostra_regolamento(pagina: int) -> void:
	if popup and is_instance_valid(popup):
		popup.queue_free()
	var pagine: Array = Guida.REGOLAMENTO
	pagina = clampi(pagina, 0, pagine.size() - 1)
	var s := get_viewport_rect().size
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Color(0.02, 0.04, 0.07, 0.92)
	c.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := _pannello()
	c.add_child(p)
	p.position = Vector2(30, 24)
	p.size = Vector2(s.x - 60, s.y - 48)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var h0 := HBoxContainer.new()
	var tt := _titolo(pagine[pagina][0], 32)
	tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h0.add_child(tt)
	h0.add_child(_lbl("pagina %d di %d" % [pagina + 1, pagine.size()], 18, Color(0.8, 0.8, 0.8)))
	v.add_child(h0)
	var corpo := HBoxContainer.new()
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corpo.add_theme_constant_override("separation", 16)
	v.add_child(corpo)
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.scroll_active = false
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var dim := 20 if s.y > 900 else 17
	rt.add_theme_constant_override("line_separation", 4)
	rt.add_theme_font_size_override("normal_font_size", dim)
	rt.add_theme_font_size_override("bold_font_size", dim)
	rt.add_theme_font_size_override("italics_font_size", dim)
	rt.text = pagine[pagina][1]
	corpo.add_child(rt)
	if pagine[pagina].size() > 2 and pagine[pagina][2] != "":
		var img := TextureRect.new()
		img.texture = _tex(pagine[pagina][2])
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.custom_minimum_size = Vector2(minf(420, s.x * 0.3), 0)
		corpo.add_child(img)
	# indice
	var idx := HFlowContainer.new()
	idx.add_theme_constant_override("h_separation", 4)
	idx.add_theme_constant_override("v_separation", 4)
	for i in pagine.size():
		var b := _btn(str(i + 1), func(): _mostra_regolamento(i), 15)
		b.custom_minimum_size = Vector2(38, 34)
		b.tooltip_text = pagine[i][0]
		if i == pagina:
			b.add_theme_stylebox_override("normal", tema.get_stylebox("pressed", "Button"))
		idx.add_child(b)
	v.add_child(idx)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_theme_constant_override("separation", 10)
	h.add_child(_btn("Indietro", func(): _mostra_regolamento(pagina - 1)))
	h.add_child(_btn("Avanti", func(): _mostra_regolamento(pagina + 1)))
	h.add_child(_btn("Chiudi", func(): c.queue_free()))
	v.add_child(h)
	popup = c

# ===================================================================== online

var posti := {}        # slot -> {uid, nome}
var lobby: Control

func _schermata_online() -> void:
	_cfg_tipi = ["umano", "remoto", "remoto", "ia", "ia", "ia"]
	_schermata_configura(true)

func _lobby_host() -> void:
	_pulisci()
	tavolo.visible = false
	var s := _sfondo()
	ui.add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := _pannello()
	ui.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(760, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(_titolo("Stanza online", 34))
	lobby = v
	var l := _lbl("Creo la stanza su Firebase...", 20)
	l.name = "stato"
	v.add_child(l)
	rete.avvia("")

func _aggiorna_lobby() -> void:
	if lobby == null or not is_instance_valid(lobby):
		return
	for c in lobby.get_children():
		c.queue_free()
	lobby.add_child(_titolo("Stanza %s" % rete.codice, 34))
	var info := _lbl("Manda questo link agli amici (o fai inquadrare il codice QR): ognuno entra con il suo nome.", 19)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(700, 0)
	lobby.add_child(info)
	var hl := HBoxContainer.new()
	var link := LineEdit.new()
	link.text = rete.url
	link.editable = false
	link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hl.add_child(link)
	hl.add_child(_btn("Copia", func(): rete.copia(rete.url), 17))
	lobby.add_child(hl)
	var qr := rete.qr(rete.url)
	if qr != "":
		lobby.add_child(_disegno_qr(qr, 200))
	var gr := _giocatori_remoti(config_partita["fazioni"])
	var online := gr.size()
	for k in gr.size():
		var nomi_f: Array = []
		var col := ""
		for f in controllo.size():
			if controllo[f] == "remoto" and int(config_partita["fazioni"][f].get("giocatore", f)) == gr[k]:
				col = config_partita["fazioni"][f]["col"]
				nomi_f.append(Dati.FAZIONI[col])
		var chi := "in attesa..."
		if posti.has(k):
			chi = posti[k]["nome"]
		lobby.add_child(_lbl("%s: %s" % [" e ".join(nomi_f), chi], 20, Dati.COLORE[col].lightened(0.4)))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_child(_btn("Annulla", _menu_iniziale))
	var pronti := posti.size() >= online
	var b := _btn("Inizia la partita" if pronti else "Inizia (chi manca gioca il computer)", _inizia_online, 20)
	h.add_child(b)
	lobby.add_child(h)

func _disegno_qr(bits: String, lato: int) -> Control:
	var n := int(sqrt(bits.length()))
	var img := Image.create(n + 2, n + 2, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	for y in n:
		for x in n:
			if bits[y * n + x] == "1":
				img.set_pixel(x + 1, y + 1, Color.BLACK)
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.custom_minimum_size = Vector2(lato, lato)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return tr

## giocatori online in ordine di posto: ogni posto è un giocatore (con 2 giocatori guida due fazioni)
func _giocatori_remoti(fazioni: Array) -> Array:
	var r: Array = []
	for g in controllo.size():
		if controllo[g] == "remoto":
			var gi := int(fazioni[g].get("giocatore", g))
			if not r.has(gi):
				r.append(gi)
	return r

func _fazione_di_slot(s: int) -> Array:
	var r: Array = []
	var gr := _giocatori_remoti(M.S["fz"])
	if s < 0 or s >= gr.size():
		return r
	for g in controllo.size():
		if controllo[g] == "remoto" and int(M.fz(g)["giocatore"]) == gr[s]:
			r.append(g)
	return r

func _inizia_online() -> void:
	# chi non è arrivato lo gioca il computer
	var gr := _giocatori_remoti(config_partita["fazioni"])
	for f in controllo.size():
		if controllo[f] == "remoto":
			var k := gr.find(int(config_partita["fazioni"][f].get("giocatore", f)))
			if not posti.has(k):
				controllo[f] = "ia"
				config_partita["fazioni"][f]["ia"] = true
	_inizia_partita(config_partita)

func _invia_stato() -> void:
	if modalita != "host" or M == null or M.S.is_empty():
		return
	var s := M.S.duplicate()
	s["log"] = M.S["log"].slice(-6)
	var d := {"S": s, "req": M.richiesta_attuale, "ctrl": controllo}
	rete.stato(d)

func _evento_rete(e: Dictionary) -> void:
	match e.get("e", ""):
		"pronto":
			pass
		"stanza":
			_aggiorna_lobby()
		"posto":
			posti[int(e["s"])] = {"uid": e.get("uid", ""), "nome": e.get("nome", "")}
			_aggiorna_lobby()
		"via":
			posti.erase(int(e["s"]))
			_aggiorna_lobby()
		"atto":
			if modalita == "host" and M and str(e.get("k", "")) == "r":
				var d = JSON.parse_string(str(e.get("v", "")))
				if d is Dictionary and int(d.get("id", -1)) == int(M.richiesta_attuale.get("id", -2)):
					var f := int(M.richiesta_attuale["f"])
					if _fazione_di_slot(int(e["s"])).has(f):
						M.rispondi(int(d["id"]), d["v"])
		"seduto":
			mio_slot = int(e.get("slot", -1))
			_attesa_casa("Sei nella stanza %s. Aspetta che chi l'ha creata avvii la partita." % rete.codice)
		"gioco":
			_ricevi_gioco(e.get("d"))
		"errore_stanza":
			_attesa_casa(str(e.get("msg", "Errore")), true)
		"cacciato":
			_attesa_casa("Sei uscito dalla stanza.", true)
		"errore":
			if lobby and is_instance_valid(lobby):
				lobby.add_child(_lbl("Errore di rete: " + str(e.get("msg", "")), 18, Color(1, 0.5, 0.4)))

# ------------------------------------------------------------------ da casa (giocatore online)

func _schermata_entra(codice: String) -> void:
	_pulisci()
	tavolo.visible = false
	var s := _sfondo()
	ui.add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := _pannello()
	ui.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(600, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(_titolo("Entra nella partita", 34))
	var cod := LineEdit.new()
	cod.placeholder_text = "Codice della stanza (4 lettere)"
	cod.text = codice
	cod.custom_minimum_size = Vector2(0, 48)
	cod.add_theme_font_size_override("font_size", 24)
	v.add_child(cod)
	var nome := LineEdit.new()
	nome.placeholder_text = "Il tuo nome"
	nome.text = rete.carica("cyclades_nome")
	nome.custom_minimum_size = Vector2(0, 48)
	nome.add_theme_font_size_override("font_size", 24)
	v.add_child(nome)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_child(_btn("Indietro", _menu_iniziale))
	h.add_child(_btn("Entra", func():
		var n := nome.text.strip_edges().left(20)
		if n == "":
			n = "Giocatore"
		rete.salva("cyclades_nome", n)
		modalita = "casa"
		rete.entra(cod.text.strip_edges().to_upper(), n)
		_attesa_casa("Entro nella stanza..."), 22))
	v.add_child(h)

func _attesa_casa(testo: String, errore := false) -> void:
	_pulisci()
	tavolo.visible = false
	var s := _sfondo()
	ui.add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := _pannello()
	ui.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(600, 0)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(_titolo("Cyclades online", 32))
	var l := _lbl(testo, 21)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(560, 0)
	v.add_child(l)
	if errore:
		v.add_child(_btn("Torna al menu", _menu_iniziale))

func _ricevi_gioco(d) -> void:
	if d is String:
		d = JSON.parse_string(d)
	if not (d is Dictionary):
		return
	if M == null or pannello_partita == null or not is_instance_valid(pannello_partita):
		M = Motore.new()
		add_child(M)
		ia = IA.new(M)
		M.carica_stato(d["S"])
		controllo = d.get("ctrl", [])
		_calcola_mie_fazioni()
		_schermata_partita()
	else:
		M.carica_stato(d["S"])
		controllo = d.get("ctrl", [])
		_calcola_mie_fazioni()
	var r = d.get("req", {})
	if r is Dictionary and not r.is_empty() and mie_fazioni.has(int(r.get("f", -1))):
		if req.is_empty() or int(req.get("id", -1)) != int(r["id"]):
			_mostra_richiesta(int(r["f"]), r)
	elif r is Dictionary and not r.is_empty():
		req = {}
		_mostra_attesa(int(r.get("f", 0)), r)
	_aggiorna_tutto()
	if M.S.get("finita", false) and (popup == null or not is_instance_valid(popup)):
		_fine_partita(M.S["vincitori"])

func _calcola_mie_fazioni() -> void:
	mie_fazioni = _fazione_di_slot(mio_slot)
