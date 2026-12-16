class_name Gesto
extends Control
# I gesti del Canto I (meccaniche, "Un videogioco, non un racconto"): il giocatore fa, non legge.
# Ogni gesto è un piccolo schermo a sé che si chiude da solo e chiama done(result).
#   marsupio  trascina lo Scrigno nel marsupio
#   stendardi i cinque stendardi visti dalla finestra della Sala: tocca quello sbagliato
#   lente     passa il dito sulla pagina del registro: le righe compaiono sotto il dito
#   carillon  gira il dito attorno al carillon per caricarlo
#   carrello  fai scivolare il carrello sotto il Congegno
#   vedetta   la pianura e la luce di Riga uno; la mappa della Cittadella nel Diario
#   foto      il flash dell'Edizione Buio
# Si chiudono tutti con un tocco su "Salta" o con Esc: nessun gesto blocca la storia.

signal done(result)

var kind := ""
var data := {}
var t := 0.0
var finished := false
var card: Control
var hint: Label
var drag := false
var last := Vector2.ZERO
var acc := 0.0
var nodes := {}
var errors := 0

func _init(k: String, d := {}) -> void:
	kind = k; data = d
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	var bg := ColorRect.new(); bg.color = Color(Game.INK, 0.92 if kind != "foto" else 0.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(bg)
	card = Control.new(); card.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(card)
	hint = Game.label("", 17, Color("cfd8e3"), Game.inter_i); hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; add_child(hint)
	call("_build_" + kind)
	match kind:
		"marsupio": Audio.sfx("sfx_marsupio")
		"stendardi": Audio.sfx("sfx_zoom")
		"lente": Audio.sfx("sfx_lente")
		"vedetta": Audio.sfx("sfx_mappa")
	if kind != "foto":
		var skip := Game.button("Salta", func(): _finish(null), 120, 44, 15, true); skip.name = "skip"; add_child(skip)
	resized.connect(_layout); _layout()
	modulate.a = 0; create_tween().tween_property(self, "modulate:a", 1.0, 0.25)

func _layout() -> void:
	card.size = size
	hint.position = Vector2(30, size.y * 0.12); hint.size = Vector2(size.x - 60, 60)
	if has_node("skip"): get_node("skip").position = Vector2(size.x - 140, size.y - 70)
	if has_method("_lay_" + kind): call("_lay_" + kind)

func _finish(result) -> void:
	if finished: return
	finished = true
	var tw := create_tween(); tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func(): done.emit(result); queue_free())

func pic(name: String, sc: float) -> TextureRect:
	var r := TextureRect.new(); r.texture = Game.tex(name); r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_SCALE
	if r.texture: r.size = r.texture.get_size() * sc
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE; card.add_child(r)
	return r

func center(c: Control, y: float) -> void: c.position = Vector2((size.x - c.size.x) / 2, y)

# ------------------------------------------------------------------ marsupio
func _build_marsupio() -> void:
	hint.text = "Il Prodigio dell'anno. Trascina lo Scrigno nel marsupio."
	nodes.bag = pic("marsupio", 10); nodes.box = pic("scrigno", 6)
func _lay_marsupio() -> void:
	center(nodes.bag, size.y * 0.55)
	if not drag: nodes.box.position = Vector2((size.x - nodes.box.size.x) / 2, size.y * 0.27)

# ------------------------------------------------------------------ stendardi
func _build_stendardi() -> void:
	hint.text = "Da questa finestra se ne vedono cinque. Uno ha gli spazi sbagliati."
	nodes.img = pic("zoom_stendardi_960", 1)
func _lay_stendardi() -> void:
	var w: float = min(size.x - 20, 960.0)
	var s := w / 960.0
	nodes.img.size = Vector2(960, 540) * s; center(nodes.img, size.y * 0.5 - nodes.img.size.y / 2)
	nodes.scale = s
func _pick_banner(p: Vector2) -> int:
	var lp: Vector2 = (p - nodes.img.position) / float(nodes.scale)
	if lp.y < 20 or lp.y > 470: return -1
	for i in 5:
		var x0 := 32 + i * 184
		if lp.x >= x0 - 8 and lp.x <= x0 + 168: return i
	return -1

# ------------------------------------------------------------------ lente
func _build_lente() -> void:
	hint.text = "Trascina col mouse sulla pagina."
	var page := Panel.new(); var sb := StyleBoxFlat.new(); sb.bg_color = Color("e9dcc0"); sb.set_corner_radius_all(6)
	sb.border_color = Color("8a6a3a"); sb.set_border_width_all(3); page.add_theme_stylebox_override("panel", sb)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE; card.add_child(page); nodes.page = page
	nodes.lines = []
	for ln in data.lines:
		var l := Game.label(ln, 19, Color("3a2a18"), Game.inter_i, HORIZONTAL_ALIGNMENT_LEFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.modulate.a = 0.0; page.add_child(l); nodes.lines.append(l)
	nodes.legs = TextureRect.new(); nodes.legs.texture = Game.tex("mastro_toppa_sotto"); nodes.legs.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	nodes.legs.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; nodes.legs.size = Vector2(96, 32) if nodes.legs.texture else Vector2.ZERO
	nodes.legs.modulate = Color(0.25, 0.18, 0.1, 0.0); page.add_child(nodes.legs)
	nodes.lens = Panel.new(); var ls := StyleBoxFlat.new(); ls.bg_color = Color(1, 1, 1, 0.08); ls.border_color = Color("b58a3a")
	ls.set_border_width_all(4); ls.set_corner_radius_all(40); nodes.lens.add_theme_stylebox_override("panel", ls); nodes.lens.size = Vector2(80, 80)
	nodes.lens.mouse_filter = Control.MOUSE_FILTER_IGNORE; nodes.lens.visible = false; add_child(nodes.lens)
	nodes.seen = 0
func _lay_lente() -> void:
	var w: float = min(size.x - 40, 520.0)
	nodes.page.size = Vector2(w, 420); center(nodes.page, size.y * 0.25)
	for i in nodes.lines.size():
		nodes.lines[i].position = Vector2(30, 40 + i * 72); nodes.lines[i].size = Vector2(w - 60, 60)
	nodes.legs.position = Vector2(w - 120, 370)

# ------------------------------------------------------------------ carillon
func _build_carillon() -> void:
	hint.text = "Gira col mouse attorno al carillon, tenendo premuto, per caricarlo."
	nodes.box = pic("carillon_aperto", 12)
	nodes.ring = Panel.new(); var rs := StyleBoxFlat.new(); rs.bg_color = Color(0, 0, 0, 0); rs.border_color = Color(Game.GOLD, 0.35)
	rs.set_border_width_all(2); rs.set_corner_radius_all(170); nodes.ring.add_theme_stylebox_override("panel", rs); nodes.ring.size = Vector2(340, 340)
	nodes.ring.mouse_filter = Control.MOUSE_FILTER_IGNORE; card.add_child(nodes.ring)
	nodes.played = false
func _lay_carillon() -> void:
	center(nodes.box, size.y * 0.5 - nodes.box.size.y / 2); center(nodes.ring, size.y * 0.5 - 170)

# ------------------------------------------------------------------ carrello
func _build_carrello() -> void:
	hint.text = "Fai scivolare il carrello sotto il Congegno."
	nodes.cg = pic("congegno_fronte_0", 2)
	nodes.cart = pic("carrello_con_nome", 5)
func _lay_carrello() -> void:
	center(nodes.cg, size.y * 0.3)
	if not drag: nodes.cart.position = Vector2(20, nodes.cg.position.y + nodes.cg.size.y + 40)

# ------------------------------------------------------------------ vedetta
func _build_vedetta() -> void:
	hint.text = ""
	nodes.view = pic("fondale_riga_uno_1280", 1)
	nodes.map = pic("mappa_cittadella", 1); nodes.map.modulate.a = 0.0
	nodes.line = Game.label("«Tre torri, una piazza, un portone chiuso. Facile.»", 18, Game.TEXT, Game.inter_i); nodes.line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nodes.line.modulate.a = 0.0; card.add_child(nodes.line)
func _lay_vedetta() -> void:
	var s: float = maxf(1.0, floorf(size.x / 640.0))
	nodes.view.size = Vector2(1280, 360) * s * 0.5; center(nodes.view, size.y * 0.16)
	var ms: float = minf(1.0, (size.y * 0.5) / 600.0)
	nodes.map.size = Vector2(480, 600) * ms; center(nodes.map, nodes.view.position.y + nodes.view.size.y + 20)
	nodes.line.size = Vector2(size.x - 60, 60); nodes.line.position = Vector2(30, nodes.view.position.y + nodes.view.size.y - 70)

# ------------------------------------------------------------------ foto
func _build_foto() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	nodes.flash = ColorRect.new(); nodes.flash.color = Color(1, 1, 1, 1); nodes.flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nodes.flash.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(nodes.flash)
	Audio.sfx("sfx_foto_presa")
	nodes.text = Game.title("Edizione Buio! Con lo Scrigno!", 22, Color("ff5ab4")); nodes.text.position.y = 0; add_child(nodes.text)

# ------------------------------------------------------------------ ciclo
func _process(dt: float) -> void:
	t += dt
	match kind:
		"foto":
			nodes.flash.color.a = maxf(0.0, 1.0 - t * 1.6)
			nodes.text.size = Vector2(size.x, 40); nodes.text.position = Vector2(0, size.y * 0.3)
			nodes.text.modulate.a = 1.0 if t < 4.0 else maxf(0.0, 5.0 - t)
			if t > 5.0: _finish(true)
		"vedetta":
			nodes.line.modulate.a = clampf(t - 0.8, 0.0, 1.0)
			nodes.map.modulate.a = clampf(t - 2.4, 0.0, 1.0)
			if t > 2.4 and hint.text == "": hint.text = "Il Lanternaio ti mette in mano la mappa della Cittadella. Clicca per chiudere."
		"lente":
			if nodes.seen >= nodes.lines.size() and not finished:
				var last_l: Label = nodes.lines[-1]
				last_l.add_theme_color_override("font_color", Color("b5790a").lerp(Color("e8a820"), 0.5 + sin(t * 4) * 0.5))
				nodes.legs.modulate.a = minf(0.6, nodes.legs.modulate.a + dt * 0.5)

func _gui_input(e: InputEvent) -> void:
	if Kit.emulated(e): accept_event(); return
	var p := Vector2.ZERO; var pressed := false; var released := false; var moved := false
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT: p = e.position; pressed = e.pressed; released = not e.pressed
	elif e is InputEventMouseMotion: p = e.position; moved = true
	elif e is InputEventScreenTouch: p = e.position; pressed = e.pressed; released = not e.pressed
	elif e is InputEventScreenDrag: p = e.position; moved = true
	else: return
	accept_event()
	match kind:
		"marsupio":
			if pressed and Rect2(nodes.box.position, nodes.box.size).grow(30).has_point(p): drag = true
			if moved and drag: nodes.box.position = p - nodes.box.size / 2
			if released:
				var r := Rect2(nodes.bag.position, nodes.bag.size).grow(30)
				if (drag and r.has_point(p)) or (not drag and r.has_point(p)):
					Audio.sfx("sfx_sigillo"); nodes.box.visible = false; hint.text = "Ci sta. Più o meno."
					_later(0.7)
				drag = false; _lay_marsupio()
		"stendardi":
			if released:
				var i := _pick_banner(p)
				if i < 0: return
				if i == 2: hint.text = "Hai guardato."; Audio.sfx("sfx_raccolta"); _later(0.6)
				else:
					errors += 1
					hint.text = ["Guarda meglio.", "No. E l'hai detto con sicurezza, che è peggio.", "Gli spazi. Le lettere le guardano tutti: per questo siamo messi così."][mini(errors - 1, 2)]
					hint.add_theme_color_override("font_color", Game.GOLD)
					var tw := create_tween(); var x0: float = nodes.img.position.x
					tw.tween_property(nodes.img, "position:x", x0 + 8, 0.05); tw.tween_property(nodes.img, "position:x", x0, 0.05)
		"lente":
			if pressed: drag = true
			if released: drag = false; nodes.lens.visible = false
			if (moved and drag) or pressed:
				nodes.lens.visible = true; nodes.lens.position = p - nodes.lens.size / 2
				var lp: Vector2 = p - nodes.page.position
				for i in nodes.lines.size():
					var l: Label = nodes.lines[i]
					if absf(lp.y - (l.position.y + 20)) < 50 and l.modulate.a < 1.0:
						l.modulate.a = minf(1.0, l.modulate.a + 0.12)
						if l.modulate.a >= 1.0:
							nodes.seen += 1
							Audio.sfx("sfx_riga_illumina" if nodes.seen == nodes.lines.size() else "sfx_tocco", true)
				if nodes.seen >= nodes.lines.size() and not nodes.has("ending"):
					nodes.ending = true; hint.text = ""
					_later(3.2)
		"carillon":
			var c: Vector2 = nodes.box.position + nodes.box.size / 2
			if pressed: drag = true; last = p - c
			if released: drag = false
			if moved and drag:
				var v := p - c
				if v.length() > 30 and last.length() > 30:
					var before := int(acc / 0.8)
					acc += absf(last.angle_to(v))
					if int(acc / 0.8) > before: Audio.sfx("sfx_carillon_scatto", true)
				last = v
				if acc > 0.6 and not nodes.played: nodes.played = true; Audio.music("stato_carillon")
				nodes.box.rotation = 0.0
				nodes.ring.modulate = Color(1, 1, 1, 0.4 + minf(1.0, acc / 12.0) * 0.6)
				if acc > 12.0: hint.text = ""; _finish(true)
		"carrello":
			if pressed and Rect2(nodes.cart.position, nodes.cart.size).grow(40).has_point(p): drag = true
			if moved and drag: nodes.cart.position = p - nodes.cart.size / 2
			if released and drag:
				drag = false
				var gap := Rect2(nodes.cg.position + Vector2(nodes.cg.size.x * 0.25, nodes.cg.size.y * 0.55), Vector2(nodes.cg.size.x * 0.5, nodes.cg.size.y * 0.6))
				if gap.has_point(p):
					nodes.cart.visible = false; Audio.sfx("sfx_carrello"); _finish(true)
				else: _lay_carrello()
		"vedetta":
			if released and t > 2.6: _finish(true)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE: _finish(null); get_viewport().set_input_as_handled()
		elif e.keycode in [KEY_SPACE, KEY_ENTER] and kind in ["marsupio", "carrello", "vedetta", "carillon", "lente"] and t > 0.5:
			# da tastiera il gesto si fa con un tasto
			if kind == "carillon" and not nodes.played: Audio.music("stato_carillon")
			_finish(true); get_viewport().set_input_as_handled()

func _later(sec: float) -> void:
	var tm := Timer.new(); tm.one_shot = true; tm.wait_time = sec; add_child(tm)
	tm.timeout.connect(_finish.bind(true)); tm.start()
