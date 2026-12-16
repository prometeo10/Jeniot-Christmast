class_name Folla
extends Control
# La Folla della Vigilia, il puzzle di Mastro Toppa (omaggio a Lemmings, v2: livelli 1, 1b, 2, 3).
# Le regole stanno in FollaSim (identiche a simulatore.py); qui la tavola, i comandi e i fumetti.
# Prima si sceglie il compito, poi si tocca l'omino. Pausa (i compiti si danno anche in pausa), avanti veloce, ricomincia.
# Grafica: assets/puzzle (folla_0..3 a righe di stati, tavola/), da sostituire senza toccare il codice.

signal done(result)

const CELL := 32
const STEP := 0.3          # secondi per passo a velocità normale
const FAST := 0.1
const SKILLS := [
	["blocca", "Basta così", Color("d0453f"), "Di qua no."],
	["taglia", "Taglia corto", Color("e08a2e"), "Permesso."],
	["scava", "Va al sodo", Color("4caf6a"), "Sotto c'è altro slogan."],
	["scala", "Una riga alla volta", Color("efe3c2"), "Dal bordo, non prima."],
]
const ROWS := {"walk": 0, "fall": 1, "blocca": 2, "taglia": 3, "scava": 4, "scala": 5, "incantato": 6, "salvo": 7, "scoraggiato": 8}

var opts := {}
var levels: Array = []
var order: Array = []
var li := 0
var sim := FollaSim.new()
var acc := 0.0
var paused := false
var fast := false
var selected := ""
var hover := -1
var tries := 0
var stars := {}
var ended := false
var said := {}
var closed_at := {}
var flash := {}
var sky := 0.0

var board: Control
var top: Label
var count_big: Label
var count_sub: Label
var line_who: Label
var line_txt: Label
var skill_btns := {}
var ctrl_row: HBoxContainer
var panel: VBoxContainer
var endcard: PanelContainer
var pops: Array = []
var tex := {}
var layer: AudioStreamPlayer

func _init(o := {}) -> void:
	opts = o
	mouse_filter = Control.MOUSE_FILTER_STOP
	levels = JSON.parse_string(FileAccess.get_file_as_string("res://data/folla_livelli.json")).livelli
	order = [0, 1, 2, 3] if opts.get("grazio", false) else [0, 2, 3]
	for k in ["pietra_1", "pietra_2", "pietra_3", "pietra_bordo_alto", "pietra_ombra_sotto", "pietra_profonda", "fondo_muro", "finestra", "festone", "slogan",
			"slogan_riflesso", "slogan_richiuso", "gradino_lettere", "processione", "stella", "porta_balcone", "incanto", "sibilla", "toppa_carrello", "sottomacchina"]:
		tex[k] = Game.tex("puzzle/tavola/" + k)
	for v in 4: tex["folla_%d" % v] = Game.tex("puzzle/folla_%d" % v)

func _ready() -> void:
	var bg := ColorRect.new(); bg.color = Color("05080f"); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(bg)
	top = Game.title("", 15); top.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; add_child(top)
	board = Control.new(); board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; board.clip_contents = true
	board.draw.connect(_draw_board); board.gui_input.connect(_board_input); add_child(board)
	panel = VBoxContainer.new(); panel.add_theme_constant_override("separation", 8); add_child(panel)
	var crow := HBoxContainer.new(); crow.add_theme_constant_override("separation", 6); panel.add_child(crow)
	count_big = Game.label("0", 52, Game.TEXT, Game.inter, HORIZONTAL_ALIGNMENT_LEFT); crow.add_child(count_big)
	count_sub = Game.label("", 15, Game.MUTED, Game.inter, HORIZONTAL_ALIGNMENT_LEFT); count_sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER; crow.add_child(count_sub)
	var grid := GridContainer.new(); grid.columns = 2; grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8); panel.add_child(grid)
	for s in SKILLS:
		var b := Button.new(); b.custom_minimum_size = Vector2(200, 56); b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", Game.inter); b.add_theme_font_size_override("font_size", 15)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(_select.bind(s[0])); grid.add_child(b); skill_btns[s[0]] = b
	ctrl_row = HBoxContainer.new(); ctrl_row.add_theme_constant_override("separation", 10); panel.add_child(ctrl_row)
	ctrl_row.add_child(Game.button("Pausa", _toggle_pause, 108, 48, 15, true))
	ctrl_row.add_child(Game.button("Veloce", func(): fast = not fast; _refresh(), 108, 48, 15, true))
	ctrl_row.add_child(Game.button("Ricomincia", _restart, 140, 48, 15, true))
	line_who = Game.label("", 12, Game.GOLD, Game.cinzel, HORIZONTAL_ALIGNMENT_LEFT); add_child(line_who)
	line_txt = Game.label("", 18, Game.TEXT, Game.inter_i, HORIZONTAL_ALIGNMENT_LEFT); line_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; add_child(line_txt)
	resized.connect(_layout)
	get_viewport().size_changed.connect(_fit); _fit()
	_start_level(0)
	say("toppa", "Un attimo. Ci sono.")

# 1 unità della Folla = 1 punto CSS: sul web la tela è in pixel fisici, e senza questo
# sul telefono i testi uscivano a 5-7 px e in orizzontale il pannello usciva dallo schermo (bloccante, 16/12)
func _fit() -> void:
	var vp := get_viewport_rect().size
	var f := 1.0
	if OS.has_feature("web"): f = maxf(1.0, vp.x / maxf(1.0, float(JavaScriptBridge.eval("window.innerWidth", true))))
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	scale = Vector2.ONE * f; position = Vector2.ZERO; size = vp / f

func _layout() -> void:
	var land := size.x > size.y * 1.15
	var m := 16.0 if size.y < 500 else 20.0
	var grid: GridContainer = skill_btns.values()[0].get_parent()
	grid.columns = 1 if land else 2
	top.position = Vector2(m, 14); top.size = Vector2(size.x - 2 * m, 24)
	var bw: float
	if land:
		# i compiti in una colonna a destra; se non c'è spazio si rimpicciolisce la mappa, non il pannello
		var pw := 240.0
		var bh := 44.0 if size.y < 500 else 52.0
		bw = minf(size.x - 2 * m - pw - 16, (size.y - 48 - 70) * 2.0)
		board.position = Vector2(m, 44); board.size = Vector2(bw, bw / 2.0)
		panel.position = Vector2(board.position.x + bw + 16, 40); panel.size = Vector2(pw, size.y - 40 - m)
		for b in skill_btns.values(): b.custom_minimum_size = Vector2(pw, bh); b.clip_text = true
		var cw := [68.0, 68.0, 92.0]
		for i in ctrl_row.get_child_count(): ctrl_row.get_child(i).custom_minimum_size = Vector2(cw[i], 44)
		ctrl_row.add_theme_constant_override("separation", 6)
		count_big.add_theme_font_size_override("font_size", 40 if size.y < 500 else 52)
		line_who.position = Vector2(m, board.position.y + board.size.y + 8)
	else:
		bw = size.x - 2 * m
		board.position = Vector2(m, 64); board.size = Vector2(bw, bw / 2.0)
		panel.position = Vector2(m, board.position.y + board.size.y + 14); panel.size = Vector2(bw, 300)
		for b in skill_btns.values(): b.custom_minimum_size = Vector2(bw / 2 - 4, 56)
		for b in skill_btns.values(): b.clip_text = true
		var cw2 := [minf(108.0, (bw - 20) * 0.3), minf(108.0, (bw - 20) * 0.3), minf(140.0, (bw - 20) * 0.4)]
		for i in ctrl_row.get_child_count(): ctrl_row.get_child(i).custom_minimum_size = Vector2(cw2[i], 48)
		count_big.add_theme_font_size_override("font_size", 52)
		line_who.position = Vector2(m, panel.position.y + 290)
	line_who.size = Vector2((bw if land else size.x - 2 * m), 16)
	line_txt.position = line_who.position + Vector2(0, 18); line_txt.size = Vector2((bw if land else size.x - 2 * m), 60)
	if endcard: endcard.position = (size - endcard.size) / 2
	board.queue_redraw()

# ------------------------------------------------------------------ livelli
func level() -> Dictionary: return levels[order[li]]

# il JSON legge 1 come 1.0: l'id del livello sempre come testo ("1", "1b", "2", "3")
func lid(lv := {}) -> String:
	var v = (lv if not lv.is_empty() else level()).id
	return str(int(v)) if (v is float or v is int) else str(v)

func _start_level(i: int) -> void:
	_auto = []; _auto_done = {}
	li = i; tries = 0
	var lv := level()
	sim.setup(lv, opts.get("grazio", false))
	sim.rescue = opts.get("minimo", false)
	Audio.music("puzzle_folla_livello" + lid(lv))
	# lo strato dei salvati: stesso tempo del livello, sale con salvati/totale
	# sul web il volume di un lettore non cambia dopo play(): lo strato sale col volume del suo bus
	if layer == null: layer = AudioStreamPlayer.new(); layer.bus = "Strato"; add_child(layer)
	var ls: AudioStream = Audio.stream("puzzle_strato_salvati_livello" + lid(lv), true)
	if ls: AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Strato"), -30.0); layer.stream = ls; layer.volume_db = 0.0; layer.play()
	paused = false; fast = false; selected = ""; ended = false; acc = 0.0; flash = {}; closed_at = {}
	for s in skill_btns: if int(sim.left.get(s, 0)) > 0 and selected == "": selected = s
	top.text = "CANTO I  ·  LIVELLO %s  ·  %s" % [lid(lv).to_upper(), String(lv.nome).to_upper()]
	match lid(lv):
		"1":
			say("lanternaio", "Prima scegli il compito, poi clicca un omino. Un compito per ostacolo.")
			if opts.get("aiuto_banditore", false): later(4.0, func(): say("portatore", "Non passate vicino a Sibilla. Chi la guarda non riparte più."))
		"1b": say("grazio", "Questa scala la fai tu. Io guardo la spaziatura.")
		"2": (say("grazio", "C'è anche una strada alta, con la scala. Lassù non si perde nessuno.") if opts.get("grazio", false) else say("lanternaio", "Il balcone, il piano di mezzo, la piazza. Prima che la Processione li porti da Sibilla."))
		"3":
			say("toppa", "Un attimo. Ci sono.")
			if opts.get("aiuto_signora", false): later(3.5, func(): say("signora", "Rimetterà un pezzo. Lo fa sempre. Aspetta che passi."))
	_refresh(); _layout()

func _restart() -> void:
	if endcard: endcard.queue_free(); endcard = null
	var keep := tries
	_start_level(li); tries = keep

func _next() -> void:
	if endcard: endcard.queue_free(); endcard = null
	if li + 1 < order.size(): _start_level(li + 1)
	else: _finale()

func _stars_for(lv: Dictionary, s: int) -> int:
	match lid(lv):
		"1": return 3 if s >= 9 else (2 if s >= 8 else (1 if s >= 7 else 0))
		"1b": return 1 if s >= int(lv.da_salvare) else 0
		"2": return 3 if s >= 20 else (2 if s >= 19 else (1 if s >= 16 else 0))
		_: return 3 if s >= 20 else (2 if s >= 18 else (1 if s >= 16 else 0))

func _end_level() -> void:
	ended = true
	var lv := level()
	var s := sim.saved()
	var st := _stars_for(lv, s)
	var ok := s >= int(lv.da_salvare)
	tries += 1
	if ok:
		stars[lid(lv)] = maxi(st, int(stars.get(lid(lv), 0)))
		if lid(lv) == "1b":
			Audio.sfx("sfx_livello_1stella"); say("grazio", "Dritta. Quasi la firmo.")
		else:
			Audio.sfx(["sfx_livello_1stella", "sfx_livello_1stella", "sfx_livello_2stelle", "sfx_livello_3stelle"][st])
			if st == 3: say("banditrice", "Una frase sola, quella giusta.")
			elif s < sim.n: say("toppa", "Domanda. Ci sono arrivati tutti?")
	else:
		Audio.sfx("sfx_livello_fallito"); say("lanternaio", "Riproviamo. Facile.")
	_card(ok, s, st)

func _card(ok: bool, s: int, st: int) -> void:
	endcard = PanelContainer.new(); endcard.add_theme_stylebox_override("panel", Game.panel_style(0.95, 0.8))
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); endcard.add_child(v)
	var mc := MarginContainer.new()
	v.add_child(Game.title("Sotto la Stella: %d su %d" % [s, sim.n], 20))
	if lid() != "1b": v.add_child(Game.title("★".repeat(st) + "☆".repeat(3 - st), 30, Game.GOLD))
	v.add_child(Game.label("Ne servivano %d." % int(level().da_salvare) if not ok else ("Tutti. Nessuno è rimasto indietro." if s == sim.n else "Ce l'hanno fatta."), 15, Game.MUTED, Game.inter_i))
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 12); v.add_child(row)
	row.add_child(Game.button("Riprova", _restart, 150, 52, 17, ok))
	if ok: row.add_child(Game.button("Avanti", _next, 150, 52, 17))
	elif tries >= 3: row.add_child(Game.button("Passa oltre", _next, 170, 52, 17, true))   # nessuno resta bloccato in pausa pranzo
	endcard.custom_minimum_size = Vector2(380, 0)
	add_child(endcard)
	await get_tree().process_frame
	if endcard: endcard.position = (size - endcard.size) / 2

func _finale() -> void:
	ended = true
	sky = 1.6   # la Stella si riaccende per un secondo: l'hanno accesa le persone
	Audio.sfx("sfx_pero_funziona")
	say("toppa", "Però... funziona.")
	later(2.6, func(): say("toppa", "Domanda. Ci sono arrivati tutti?"))
	later(5.0, func():
		var tw := create_tween(); tw.tween_property(self, "modulate:a", 0.0, 0.5)
		if layer:
			var bi := AudioServer.get_bus_index("Strato")
			create_tween().tween_method(func(v: float): AudioServer.set_bus_volume_db(bi, v), AudioServer.get_bus_volume_db(bi), -60.0, 0.5)
		tw.tween_callback(func(): done.emit({"stelle": stars}); queue_free()))

# ------------------------------------------------------------------ comandi
func _select(sk: String) -> void:
	if int(sim.left.get(sk, 0)) <= 0: return
	selected = sk; _refresh()

func _toggle_pause() -> void: paused = not paused; _refresh()

func _refresh() -> void:
	var lv := level()
	if layer: AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Strato"), lerpf(-30.0, 0.0, float(sim.saved()) / maxf(1.0, float(sim.n))))
	count_big.text = str(sim.saved())
	count_sub.text = "/ %d\nsotto la Stella · ne servono %d" % [sim.n, int(lv.da_salvare)]
	for s in SKILLS:
		var b: Button = skill_btns[s[0]]
		var left := int(sim.left.get(s[0], 0)); var total := int(sim.skills.get(s[0], 0))
		b.visible = total > 0 or s[0] != "scala" or opts.get("grazio", false)
		b.text = "  %s  ×%d" % [s[1], left] + ("  · di Ser Grazio" if s[0] == "scala" and size.x > size.y else "")
		var on: bool = s[0] == selected and left > 0
		var sb := StyleBoxFlat.new(); sb.bg_color = Color(s[2], 0.28 if on else (0.10 if left > 0 else 0.03)); sb.set_corner_radius_all(28)
		sb.border_color = Color(s[2], 1.0 if on else (0.5 if left > 0 else 0.15)); sb.set_border_width_all(3 if on else 1)
		for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, sb)
		b.add_theme_color_override("font_color", Game.TEXT if left > 0 else Game.MUTED)
	(ctrl_row.get_child(0) as Button).text = "Avanti" if paused else "Pausa"
	(ctrl_row.get_child(1) as Button).text = "Normale" if fast else "Veloce"

func say(who: String, text: String) -> void:
	line_who.text = Game.speaker_name(who).to_upper() if who != "" else ""
	line_txt.text = text
	line_txt.modulate.a = 0; create_tween().tween_property(line_txt, "modulate:a", 1.0, 0.25)

# fumetto sopra un punto della tavola, al massimo uno per tipo ogni tanto
func pop(key: String, text: String, cell_pos: Vector2, gap := 3.0) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(said.get(key, -99.0)) < gap: return
	said[key] = now
	var l := Game.label(text, 13, Game.TEXT, Game.inter)
	var sb := Game.panel_style(0.92, 0.55, 8); sb.content_margin_left = 8; sb.content_margin_right = 8; sb.content_margin_top = 4; sb.content_margin_bottom = 5
	var pc := PanelContainer.new(); pc.add_theme_stylebox_override("panel", sb); pc.add_child(l); pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pc)
	pops.append({"box": pc, "at": cell_pos, "until": now + 2.2})

func _board_scale() -> float: return board.size.x / float(sim.Wd * CELL)

func _cell_to_ui(c: Vector2) -> Vector2: return board.position + c * CELL * _board_scale()

func _ui_to_cell(p: Vector2) -> Vector2: return p / (_board_scale() * CELL)

func _pick(p: Vector2) -> int:
	var c := _ui_to_cell(p)
	var best := -1; var bd := 1.1
	for w in sim.walkers:
		if w.st != "walk": continue
		var d := Vector2(c.x - (w.x + 0.5), (c.y - (w.y + 0.4)) * 0.8).length()
		if w.role != "": d += 0.25   # chi ha già un compito pesa meno
		if d < bd: bd = d; best = w.i
	return best

func _board_input(e: InputEvent) -> void:
	if ended or Kit.emulated(e): return
	if e is InputEventMouseMotion or e is InputEventScreenDrag: hover = _pick(e.position)
	var released: bool = (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed) or (e is InputEventScreenTouch and not e.pressed)
	var pressed: bool = (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed) or (e is InputEventScreenTouch and e.pressed)
	if pressed: hover = _pick(e.position)
	if released:
		var i := _pick(e.position)
		if i >= 0: _give(i)
		if DisplayServer.is_touchscreen_available(): hover = -1

func _give(i: int) -> void:
	if selected == "" or int(sim.left.get(selected, 0)) <= 0: return
	var w: Dictionary = sim.walkers[i]
	if w.role == "blocca": return
	sim.give(i, selected)
	Audio.sfx("sfx_folla_compito")
	for s in SKILLS:
		if s[0] == selected: pop("compito_" + selected, s[3], Vector2(w.x + 0.5, w.y), 0.5)
	# con il prossimo passo il compito parte; se è finito, si passa al compito che resta
	var will: int = int(sim.left[selected]) - _queued_count(selected)
	if will <= 0:
		for s in SKILLS:
			if int(sim.left.get(s[0], 0)) - _queued_count(s[0]) > 0: selected = s[0]; break
	if paused: board.queue_redraw()

func _queued_count(sk: String) -> int:
	var c := 0
	for q in sim.queued: if q[1] == sk: c += 1
	return c

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1: _select("blocca")
			KEY_2: _select("taglia")
			KEY_3: _select("scava")
			KEY_4: _select("scala")
			KEY_P, KEY_SPACE: _toggle_pause()
			KEY_F: fast = not fast; _refresh()
			KEY_R: _restart()

# ------------------------------------------------------------------ ciclo
func _process(dt: float) -> void:
	sky = maxf(0.0, sky - dt)
	if not ended and not paused:
		acc += dt
		var st := FAST if fast else STEP
		while acc >= st and not ended:
			acc -= st
			if not _auto.is_empty():
				sim.spawn(); _auto_tick(); sim.tick()
			else: sim.step()
			_events()
			_refresh()
			if sim.over: _end_level()
	var now := Time.get_ticks_msec() / 1000.0
	for p in pops.duplicate():
		if now > p.until or not is_instance_valid(p.box):
			if is_instance_valid(p.box): p.box.queue_free()
			pops.erase(p); continue
		var u := _cell_to_ui(p.at)
		p.box.position = (u - Vector2(p.box.size.x / 2, p.box.size.y + 6)).round()
	board.queue_redraw()

func _events() -> void:
	for ev in sim.events:
		match ev[0]:
			"salvo": Audio.sfx("sfx_folla_salvo", true)
			"luce": Audio.sfx("sfx_spia"); pop("luce", "Una piccola luce lo riporta sotto la Stella.", _wpos(ev[1]), 5.0)
			"incantato":
				Audio.sfx("sfx_folla_perso"); pop("sibilla", "Ve l'avevo detto.", _wpos(ev[1]) + Vector2(-1, -0.5), 4.0)
			"scoraggiato": Audio.sfx("sfx_folla_perso"); pop("casa", "Torno a casa.", _wpos(ev[1]), 3.0)
			"richiuso":
				var c := Vector2i(ev[2], ev[3])
				closed_at[c] = Time.get_ticks_msec() / 1000.0; flash[c] = 0.25
				Audio.sfx("sfx_toppa_rattoppa")
				pop("toppa", "Ecco. Sistemato.", Vector2(c.x + 0.5, c.y), 5.0)
			"scavo", "taglio":
				var c2 := Vector2i(ev[2], ev[3])
				if Time.get_ticks_msec() / 1000.0 - float(closed_at.get(c2, -99.0)) < 4.0: pop("ah", "Ah.", Vector2(sim.px + 0.5, sim.H - 1), 2.0)
			"compito":
				if ev[2] == "scala":
					var w: Dictionary = sim.walkers[ev[1]]
					if not w.wait: pass
	# Ser Grazio: se l'omino con la scala cade invece di costruire, aveva ragione
	for w in sim.walkers:
		if w.role == "scala" and w.fall > 0: pop("prima", "Prima.", Vector2(w.x + 0.5, w.y), 6.0)

func _wpos(i: int) -> Vector2:
	var w: Dictionary = sim.walkers[i]
	return Vector2(w.x + 0.5, w.y)

# ------------------------------------------------------------------ disegno
func _blit(name: String, frames: int, frame: int, dst: Vector2, flip := false, mod := Color.WHITE) -> void:
	var tx: Texture2D = tex.get(name)
	if tx == null: return
	var fw := tx.get_width() / frames
	var src := Rect2(fw * (frame % frames), 0, fw, tx.get_height())
	board.draw_texture_rect_region(tx, Rect2(dst, Vector2(fw * (-1 if flip else 1), tx.get_height())), src, mod)

func _draw_board() -> void:
	var s := _board_scale()
	board.draw_set_transform(Vector2.ZERO, 0, Vector2(s, s))
	var now := Time.get_ticks_msec() / 1000.0
	var W := sim.Wd; var H := sim.H
	# fondo
	for y in range(0, H * CELL, 64):
		for x in range(0, W * CELL, 64): _blit("fondo_muro", 1, 0, Vector2(x, y))
	# caselle
	for y in H:
		for x in W:
			var c := sim.cell(x, y)
			var p := Vector2(x * CELL, y * CELL)
			match c:
				"#":
					var up := sim.cell(x, y - 1); var dn := sim.cell(x, y + 1)
					var deep := up == "#" and dn == "#" and sim.cell(x - 1, y) == "#" and sim.cell(x + 1, y) == "#"
					_blit("pietra_profonda" if deep else "pietra_%d" % (1 + (x * 7 + y * 13) % 3), 1, 0, p)
					if up != "#": _blit("pietra_bordo_alto", 1, 0, p)
					if FollaSim.PASS.contains(dn): _blit("pietra_ombra_sotto", 1, 0, p + Vector2(0, CELL))
				"=":
					_blit("slogan", 1, 0, p)
					if Run.active == "grazio" or opts.get("grazio", false):
						var ph := int(now * 12 + x * 5 + y * 3) % 60
						if ph < 6: _blit("slogan_riflesso", 6, ph, p)
				"r": _blit("gradino_lettere", 6, (x + y) % 6, p)
				"<": _blit("processione", 8, int(now * 8) % 8, p)
				">": _blit("processione", 8, int(now * 8) % 8, p, true)
			if flash.has(Vector2i(x, y)):
				_blit("slogan_richiuso", 3, int((0.25 - float(flash[Vector2i(x, y)])) * 12) % 3, p)
	for k in flash.keys():
		flash[k] = float(flash[k]) - get_process_delta_time()
		if flash[k] <= 0: flash.erase(k)
	# ingresso, Stella, incanto e Sibilla
	var sib_done := false
	for y in H:
		for x in W:
			var c := sim.cell(x, y)
			var p := Vector2(x * CELL, y * CELL)
			if c == "E": _blit("porta_balcone", 1, 0, p + Vector2(-8, -32))
			elif c == "*":
				var glow := 1.0 + (2.0 if sky > 0 else 0.0)
				_blit("stella", 8, int(now * 8) % 8, p + Vector2(-8, -8), false, Color(glow, glow, glow, 1))
			elif c == "~":
				_blit("incanto", 4, int(now * 6) % 4, p + Vector2(0, CELL - 8))
				if not sib_done:
					sib_done = true
					_blit("sibilla", 2, int(now) % 2, p + Vector2(-26, -16))
	# Toppa sotto la macchina: l'ombra delle gambe scorre sul fondo; con il registro letto, la colonna dopo
	if sim.px >= 0:
		var tp := Vector2(sim.px * CELL - 16, (H - 1) * CELL)
		var repairing := flash.size() > 0
		_blit("toppa_carrello", 4, (2 if repairing else 0) + int(now * 6) % 2, tp)
		if opts.get("cuore", false):
			var nx := sim.toppa_next()
			if nx >= 0 and nx != sim.px: board.draw_rect(Rect2(nx * CELL, 0, CELL, (H - 1) * CELL), Color(1, 0.75, 0.3, 0.06))
	# la folla
	var u: float = clampf(acc / (FAST if fast else STEP), 0.0, 1.0)
	for w in sim.walkers:
		if w.st == "salvo" and int(w.get("gone", 0)) > 0: continue
		var fx: float = lerpf(float(w.ox), float(w.x), u) if w.st == "walk" else float(w.x)
		var fy: float = lerpf(float(w.oy), float(w.y), u) if w.st == "walk" else float(w.y)
		var row := 0; var nf := 4; var fps := 8.0
		if w.st == "walk":
			if w.fall > 0: row = ROWS.fall; nf = 2; fps = 6
			elif w.role in ["blocca", "taglia", "scava"] or (w.role == "scala" and not w.wait): row = ROWS[w.role]; nf = 2 if w.role == "blocca" else 4; fps = {"blocca": 3.0, "taglia": 10.0}.get(w.role, 8.0)
		elif w.st == "incantato": row = ROWS.incantato; nf = 2; fps = 3
		elif w.st == "scoraggiato": row = ROWS.scoraggiato; nf = 4; fps = 6
		elif w.st == "salvo": row = ROWS.salvo; nf = 4; fps = 10
		var tx: Texture2D = tex["folla_%d" % (w.i % 4)]
		if tx == null: continue
		var fr := int(now * fps + w.i) % nf
		var src := Rect2(fr * 16, row * 24, 16, 24)
		var dst := Rect2(Vector2(fx * CELL + 8, fy * CELL + 8), Vector2(16 * (-1 if w.d < 0 else 1), 24))
		if w.d < 0: dst.position.x += 16
		var mod := Color.WHITE
		if w.st == "salvo": mod.a = 0.7
		if w.i == hover and w.st == "walk":
			board.draw_rect(Rect2(fx * CELL + 4, fy * CELL + 2, 24, 30), Color(Game.GOLD, 0.9), false, 1.0)
		board.draw_texture_rect_region(tx, dst, src, mod)
	board.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

# ------------------------------------------------------------------ prove (?banco)
func state_str() -> String:
	var wk := []   # omini che camminano, in punti CSS (1 unità della Folla = 1 punto CSS, vedi _fit)
	for w in sim.walkers:
		if w.st == "walk":
			var q := _cell_to_ui(Vector2(w.x + 0.5, w.y + 0.4)) * scale
			wk.append([w.i, int(q.x), int(q.y)])
	return "%s saved=%d t=%d left=%s queued=%d paused=%s sel=%s over=%s ended=%s wk=%s" % [lid(), sim.saved(), sim.t, JSON.stringify(sim.left), sim.queued.size(), paused, selected, sim.over, ended, JSON.stringify(wk)]

func test_cmd(a: Array) -> void:
	match a[0]:
		"give": _give(int(a[1]))
		"sel": _select(a[1])
		"fast": fast = true
		"pause": paused = true; _refresh()
		"next": _next()
		"restart": _restart()
		"level": _start_level(clampi(int(a[1]), 0, order.size() - 1))
		"auto":   # gioca il livello con il piano della soluzione (trig del simulatore)
			var plans := {"1": [[7, 4, "taglia"], [11, 4, "scava"], [14, 8, "blocca"]], "1b": [[5, 5, "scala"]],
				"2": [[7, 4, "taglia"], [10, 4, "scala"], [21, 1, "scava"]] if opts.get("grazio", false) else [[7, 4, "taglia"], [11, 7, "scava"], [8, 10, "blocca"]],
				"3": [[7, 4, "taglia", 36], [12, 4, "scala"], [21, 1, "scava", 44]] if opts.get("grazio", false) else [[7, 4, "taglia"], [11, 7, "scava"], [8, 10, "blocca"]]}
			_restart()   # il piano vale dal primo passo
			_auto = plans[lid()]; _auto_done = {}

var _auto: Array = []
var _auto_done := {}
func _auto_tick() -> void:
	for j in _auto.size():
		if _auto_done.has(j): continue
		var tr: Array = _auto[j]
		if sim.t < (int(tr[3]) if tr.size() > 3 else 0): continue
		for w in sim.walkers:
			if w.st == "walk" and w.role == "" and w.x == tr[0] and w.y == tr[1] and w.fall == 0:
				selected = tr[2]; _give(w.i); _auto_done[j] = true; break

func later(sec: float, cb: Callable) -> void:
	var tm := Timer.new(); tm.one_shot = true; tm.wait_time = sec; add_child(tm)
	tm.timeout.connect(func(): tm.queue_free(); cb.call())
	tm.start()
