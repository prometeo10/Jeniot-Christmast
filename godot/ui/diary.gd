class_name Diary
extends Control
# Il Diario: un libro di pergamena con quattro linguette, Mappa, Compagnia, Ritratti e Pagine.
# Disegni della Grafica in assets/ui/diario (misure in stile.json: diario, diario_ritratti).
# Niente gergo: niente punti esperienza, niente «in uso». Si legge come un taccuino.

signal closed
signal quit

const TABS := [["mappa", "Mappa"], ["compagnia", "Compagnia"], ["ritratti", "Ritratti"], ["pagine", "Pagine"]]
const GRID := ["apprendista", "lanternaio", "mastro_toppa", "signora_dei_prodigi", "ser_grazio", "sibilla", "banditore", "banditrice_del_curvo", "portatori", "minimo"]

var is_open := false
var tab := "mappa"
var sel := ""
var t := 0.0
var bs := 1.0          # scala del libro (pixel fisici per pixel disegnato, diviso ft)
var bx := 0.0; var by := 0.0
var shade: ColorRect
var root: Control      # tutto ciò che si ricostruisce
var turn: TextureRect  # la pagina che gira
var turn_t := -1.0
var where := ""        # la zona dove sei, per la mappa
var portrait := false   # telefono in verticale: una pagina per volta, a caratteri pieni
var half := 0           # 0 pagina sinistra, 1 pagina destra

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	shade = ColorRect.new(); shade.color = Color(0, 0, 0, 0.66); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(shade)
	root = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root)
	resized.connect(func(): if is_open: rebuild())

func show_diary(zone_name := "") -> void:
	where = zone_name
	is_open = true; visible = true
	Ritratti.state("apprendista").met = true
	modulate.a = 0.0; create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	Audio.sfx("sfx_pagina")
	rebuild()

func hide_diary() -> void:
	is_open = false; visible = false
	closed.emit()

# ------------------------------------------------------------------ misure
# il libro è 600x300: a scala intera se entra, altrimenti quanto basta per entrare (telefono in verticale)
func _measure() -> void:
	Kit.measure(get_viewport())
	var phys_w: float = Kit.phys.x - (Kit.safe[0] + Kit.safe[2]) * Kit.n
	var m: float = Kit.n
	portrait = 620.0 * m > phys_w
	if portrait: m = maxf(1.0, minf(roundf(Kit.dpr), floorf(phys_w / 318.0)))
	bs = m / Kit.ft
	var W := Kit.phys.x / Kit.ft / bs
	var H := Kit.phys.y / Kit.ft / bs
	bx = floorf((W - 600.0) / 2.0)
	if portrait: bx = floorf(W / 2.0 - (152.0 if half == 0 else 448.0))
	by = floorf(clampf((H - 300.0 - 60.0) / 2.0 + 10.0, 40.0 + Kit.safe[1] * Kit.n / m, 66.0 + Kit.safe[1] * Kit.n / m))

# conversioni in unità per gli oggetti del libro (pixel del libro)
func bu(x: float, y: float) -> Vector2: return Vector2(bx + x, by + y) * bs
func bsz(w: float, h: float) -> Vector2: return Vector2(w, h) * bs
func fsz(pt: float) -> int: return maxi(6, int(roundf(pt * bs)))

func art(node: Control, x: float, y: float, w := -1.0, h := -1.0) -> void:
	node.scale = Vector2.ONE * bs; node.position = bu(roundf(x), roundf(y))
	if w >= 0: node.size = Vector2(w, h)
	root.add_child(node)

func txt(s: String, pt: float, col: Color, font: Font, x: float, y: float, w: float, h: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Kit.text(s, pt, col, font, align)
	l.remove_meta("pt")
	l.add_theme_font_size_override("font_size", fsz(pt))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = bu(x, y); l.size = bsz(w, h)
	root.add_child(l)
	return l

func pic(name: String, frames := 1, fr := 0) -> TextureRect:
	var r := TextureRect.new(); r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base := Game.tex(name)
	if frames > 1 and base:
		var at := AtlasTexture.new(); at.atlas = base; var fw := base.get_width() / frames
		at.region = Rect2(fr * fw, 0, fw, base.get_height()); r.texture = at
	else: r.texture = base
	return r

func hit(x: float, y: float, w: float, h: float, cb: Callable) -> Button:
	var b := Button.new(); b.flat = true
	for st in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.position = bu(x, y); b.size = bsz(w, h)
	b.pressed.connect(func(): Audio.sfx("sfx_tasto"); cb.call())
	root.add_child(b)
	return b

# ------------------------------------------------------------------ il libro
func rebuild() -> void:
	for c in root.get_children(): c.queue_free()
	_measure()
	# le linguette, sopra il libro: l'inattiva sta 3 punti più in basso
	for i in TABS.size():
		var id: String = TABS[i][0]
		var on := id == tab
		var lx := 4.0 + i * 118.0
		var ly := -26.0 + (0.0 if on else 3.0)
		var tb := pic("ui/diario/linguetta_" + id, 4, 1 if on else 0)
		if portrait:
			# in verticale le linguette stanno ferme in alto, alla scala del kit
			var ts := Kit.s()
			var x0 := (Kit.phys.x / Kit.ft - 470.0 * ts) / 2.0 + i * 118.0 * ts
			var y0 := by * bs - (26.0 - (0.0 if on else 3.0)) * ts
			tb.scale = Vector2.ONE * ts; tb.position = Vector2(x0, y0); tb.size = Vector2(116, 30); root.add_child(tb)
			var tl := Kit.text(String(TABS[i][1]).to_upper(), 10, Kit.INK_TITLE if on else Kit.HINT, Game.cinzel)
			tl.remove_meta("pt"); tl.position = Vector2(x0 + 28 * ts, y0 + 6 * ts); tl.size = Vector2(86, 20) * ts; root.add_child(tl)
			var hb := Button.new(); hb.flat = true
			for st in ["normal", "hover", "pressed", "focus"]: hb.add_theme_stylebox_override(st, StyleBoxEmpty.new())
			hb.position = Vector2(x0, y0 - 6 * ts); hb.size = Vector2(116, 40) * ts
			hb.pressed.connect(func(): Audio.sfx("sfx_tasto"); _go(id)); root.add_child(hb)
			continue
		art(tb, lx, ly, 116, 30)
		txt(String(TABS[i][1]).to_upper(), 11, Kit.INK_TITLE if on else Kit.HINT, Game.cinzel, lx + 30, ly + 7, 84, 18)
		hit(lx, ly - 6, 116, 36, _go.bind(id))
	art(pic("ui/diario/libro"), 0, 0, 600, 300)
	# il segnalibro esce dal bordo basso
	var sg := pic("ui/diario/segnalibro", 4, int(t * 3) % 4); sg.name = "segnalibro"
	art(sg, 540, 270, 16, 96)
	match tab:
		"mappa": _mappa()
		"compagnia": _compagnia()
		"ritratti": _ritratti()
		"pagine": _pagine()
	# sotto il libro: riprendi, salva ed esci
	var bw := 150.0 if not portrait else 170.0
	var b1 := Kit.button("Riprendi", hide_diary, bw, 40, 14)
	var b2 := Kit.button("Salva ed esci", func(): Run.save(); is_open = false; quit.emit(), bw, 40, 14)
	for b in [b1, b2]: root.add_child(b)
	if portrait:
		var cx := Kit.phys.x / Kit.ft / 2.0
		var y1 := (by + 312.0) * bs
		var b0 := Kit.button("Altra pagina" if half == 0 else "Pagina prima", func(): half = 1 - half; turn_t = 0.0; Audio.sfx("sfx_pagina"); rebuild(); turn.visible = true, bw, 40, 14)
		root.add_child(b0)
		b0.position = Vector2(cx - Kit.u(bw) / 2.0, y1)
		b1.position = Vector2(cx - Kit.u(bw) - Kit.u(6), y1 + Kit.u(48)); b2.position = Vector2(cx + Kit.u(6), y1 + Kit.u(48))
	else:
		b1.position = Vector2((bx + 300) * bs - Kit.u(bw + 8), (by + 312) * bs); b2.position = Vector2((bx + 300) * bs + Kit.u(8), (by + 312) * bs)
	turn = pic("ui/diario/pagina_gira", 6, 0); turn.visible = false; art(turn, 14, 12, 572, 276)

func _go(id: String) -> void:
	if id == tab: return
	tab = id
	half = 0
	turn_t = 0.0
	Audio.sfx("sfx_pagina")
	rebuild()
	turn.visible = true

func _process(dt: float) -> void:
	if not is_open: return
	t += dt
	var sg := root.get_node_or_null("segnalibro") as TextureRect
	if sg and sg.texture is AtlasTexture:
		(sg.texture as AtlasTexture).region.position.x = (int(t * 3) % 4) * 16
	if turn_t >= 0.0 and is_instance_valid(turn):
		turn_t += dt
		var f := int(turn_t * 14.0)
		if f >= 6: turn.visible = false; turn_t = -1.0
		else: (turn.texture as AtlasTexture).region.position.x = f * 572

# ------------------------------------------------------------------ Mappa
const PLACES := [["La Vedetta", 0.14, 0.14], ["La Sala", 0.86, 0.14], ["La Stella", 0.5, 0.09], ["Il Dritto", 0.5, 0.3],
	["La piazza", 0.5, 0.5], ["Il laboratorio", 0.14, 0.58], ["Il Curvo", 0.86, 0.58], ["Il Congegno", 0.5, 0.79], ["Il portone", 0.5, 0.94]]

func _mappa() -> void:
	var has_map := bool(Run.s.get("albo", {}).get("mappa", false))
	txt("La Cittadella", 14, Kit.INK_TITLE, Game.cinzel, 30, 30, 240, 20)
	var mx := 40.0; var my := 52.0; var mw := 192.0; var mh := 240.0
	if has_map:
		var m := TextureRect.new(); m.texture = Game.tex("mappa_cittadella"); m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		m.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR; m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.modulate = Color(1, 1, 1, 0.55)
		art(m, mx, my, mw, mh)
		for pl in PLACES:
			var l := txt(pl[0], 12, Kit.INK, Game.serif_i, mx + mw * pl[1] - 50, my + mh * pl[2] - 8, 100, 16, HORIZONTAL_ALIGNMENT_CENTER)
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
	else:
		txt("Ancora nessuna mappa. Il Lanternaio ne ha una, sulla Vedetta dello Storto.", 13, Kit.HINT, Game.serif_i, 30, 70, 240, 80)
	# pagina destra: dove sei, e l'albo della notte
	txt("Dove sei", 14, Kit.INK_TITLE, Game.cinzel, 338, 30, 220, 20)
	txt(where if where != "" else "Canto I, la Cittadella delle Tre Torri", 15, Kit.INK, Game.serif, 338, 54, 230, 40)
	txt("L'albo della notte", 14, Kit.INK_TITLE, Game.cinzel, 338, 104, 220, 20)
	var foto = Run.s.get("albo", {}).get("foto", "")
	if foto != "":
		var f := TextureRect.new(); f.texture = Game.tex("foto_ufficiale_lei" if Run.s.get("look", "m") == "f" else "foto_ufficiale_lui")
		f.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; f.mouse_filter = Control.MOUSE_FILTER_IGNORE; f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art(f, 338, 128, 124, 95)
		var cap := "Ci sei anche tu, venuto malissimo." if foto == "presa" else "In fondo, un portatore che ti somiglia."
		if foto == "presa" and Run.s.get("look", "m") == "f": cap = "Ci sei anche tu, venuta malissimo."
		txt("Foto ufficiale dell'Edizione Buio. " + cap, 12, Kit.INK, Game.serif_i, 470, 130, 100, 100)
	else:
		txt("Ancora niente da incollare.", 13, Kit.HINT, Game.serif_i, 338, 128, 220, 40)

# ------------------------------------------------------------------ Compagnia
func _compagnia() -> void:
	txt("La Compagnia della Lanterna", 14, Kit.INK_TITLE, Game.cinzel, 30, 30, 250, 20)
	var y := 58.0
	for id in Run.party:
		var h: Dictionary = Party.HEROES[id]
		var lead: bool = id == Run.active
		var m := Kit.medal_name(id)
		var mp := pic("ui/ritratti/%s_64" % m, 2, 0) if m != "" and Game.tex("ui/ritratti/%s_64" % m) else pic(Game.SPEAKERS.get(id, ["", ""])[1])
		art(mp, 30, y, 64, 64)
		var nm := ("Tu" if id == "tu" else String(h.short))
		if id == "tu" and Run.s.get("name", "") != "": nm = Run.s.name
		txt(nm, 15, Kit.INK_TITLE, Game.cinzel, 104, y + 4, 170, 20)
		txt(("Guida adesso." if lead else "Tocca per farti guidare."), 13, Kit.INK if lead else Kit.HINT, Game.serif_i, 104, y + 26, 170, 18)
		txt(String(h.field.name), 13, Kit.INK, Game.serif, 104, y + 44, 170, 18)
		hit(26, y - 2, 250, 68, _pick.bind(id))
		y += 78.0
	if Run.party.size() < 2:
		txt("Per ora siete in due: tu e lo Scrigno. Qualcuno, lungo la strada, si unirà.", 13, Kit.HINT, Game.serif_i, 30, y + 4, 240, 60)
	# pagina destra: cosa insegnano
	txt("Cosa ti insegnano", 14, Kit.INK_TITLE, Game.cinzel, 338, 30, 220, 20)
	var ry := 58.0
	for id in Run.party:
		if id == "tu": continue
		var h: Dictionary = Party.HEROES[id]
		txt(String(h.field.name), 14, Kit.INK_TITLE, Game.cinzel, 338, ry, 230, 18)
		var dsc := String(h.field.get("text", ""))
		if id == "grazio": dsc += " E nel puzzle: Una riga alla volta, le scale si scendono dal bordo."
		var l := txt(dsc, 13, Kit.INK, Game.serif, 338, ry + 20, 230, 70)
		ry += 30.0 + maxf(1, l.get_line_count()) * 18.0
	if Run.party.size() < 2:
		txt("Ogni maestro, lungo il viaggio, ti insegnerà un talento.", 13, Kit.HINT, Game.serif_i, 338, 58, 230, 60)

func _pick(id: String) -> void:
	if id == Run.active: return
	Run.set_active(id); rebuild()

# ------------------------------------------------------------------ Ritratti
func _ritratti() -> void:
	txt("Ritratti", 14, Kit.INK_TITLE, Game.cinzel, 30, 30, 120, 20)
	art(pic("ui/diario/ritratti/cartiglio_contatore"), 168, 26, 110, 22)
	txt("%d / %d" % [Ritratti.count(), GRID.size()], 12, Kit.INK_TITLE, Game.cinzel, 168, 29, 110, 18, HORIZONTAL_ALIGNMENT_CENTER)
	for i in GRID.size():
		var id: String = GRID[i]
		var st := Ritratti.state(id)
		var x := 20.0 + (i % 4) * 66.0; var y := 56.0 + (i / 4) * 74.0
		var gn := id
		if id == "apprendista": gn = "apprendista_lei" if Run.s.get("look", "m") == "f" else "apprendista_lui"
		var p := Ritratti.profile(id)
		if st.met:
			var fr := 2 if Ritratti.complete(id) else (1 if id == sel else 0)
			art(pic("ui/diario/ritratti/" + gn, 3, fr), x, y, 64, 64)
			var nm := String(p.get("nome", "")).trim_prefix("Il ").trim_prefix("La ").trim_prefix("L'").trim_prefix("I ")
			if id == "apprendista": nm = "Apprendista"
			var l := txt(nm, 12, Kit.INK, Game.serif, x - 2, y + 62, 68, 16, HORIZONTAL_ALIGNMENT_CENTER); l.autowrap_mode = TextServer.AUTOWRAP_OFF
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			hit(x, y, 64, 74, func(): sel = id; rebuild())
		else:
			art(pic("ui/diario/ritratti/ignoto"), x, y, 64, 64)
			txt("?", 12, Kit.HINT, Game.serif, x, y + 62, 64, 16, HORIZONTAL_ALIGNMENT_CENTER)
	if sel == "" or not Ritratti.state(sel).met:
		sel = ""
		for id in GRID:
			if Ritratti.state(id).met and id != "apprendista": sel = id
		if sel == "": sel = "apprendista"
	_scheda(sel)

func _scheda(id: String) -> void:
	var p := Ritratti.profile(id)
	var st := Ritratti.state(id)
	var full := Ritratti.complete(id)
	var x := 312.0; var y := 22.0
	art(pic("ui/diario/ritratti/cornice_scheda_" + ("completa" if full else "incompleta")), x, y, 270, 260)
	var gn := Kit.medal_name("tu") if id == "apprendista" else id
	art(pic("ui/medaglioni/" + gn, 2, 0), x + 16, y + 14, 80, 80)
	var nm := String(p.get("nome", ""))
	if id == "apprendista" and Run.s.get("name", "") != "": nm = Run.s.name
	txt(nm, 15, Kit.INK_TITLE, Game.cinzel, x + 104, y + 24, 152, 40)
	txt(String(p.get("epiteto", "")), 14, Kit.INK, Game.serif_i, x + 104, y + 54, 152, 36)
	var ly := y + 100.0
	var l1 := txt(String(p.get("presentazione", "")), 13, Kit.INK, Game.serif, x + 20, ly, 232, 54)
	ly += maxf(2, l1.get_line_count()) * 17.0 + 6.0
	if st.frase:
		var l2 := txt("«%s»" % p.get("frase", ""), 13, Kit.INK, Game.serif_i, x + 20, ly, 232, 40)
		ly += maxf(1, l2.get_line_count()) * 17.0 + 6.0
	else:
		art(pic("ui/diario/ritratti/riga_bloccata"), x + 20, ly + 2, 200, 14)
		txt("La frase che resta: ascolta ancora.", 12, Kit.HINT, Game.serif_i, x + 20, ly + 17, 232, 16)
		ly += 38.0
	if st.segreto:
		var sg := String(p.get("segreto", "")).replace("{nome}", Run.s.get("name", "") if Run.s.get("name", "") != "" else "?")
		txt(sg, 13, Kit.INK, Game.serif_i, x + 20, ly, 232, 70)
	else:
		art(pic("ui/diario/ritratti/riga_bloccata"), x + 20, ly + 2, 200, 14)
		txt("Il segreto: " + String(p.get("come", "")).to_lower() + ".", 12, Kit.HINT, Game.serif_i, x + 20, ly + 17, 232, 30)

# ------------------------------------------------------------------ Pagine
func _pagine() -> void:
	var j: Array = Run.s.journal
	txt("Le pagine della notte", 14, Kit.INK_TITLE, Game.cinzel, 30, 30, 250, 20)
	if j.is_empty():
		txt("Ancora nessuna pagina.", 14, Kit.HINT, Game.serif_i, 30, 60, 240, 30); return
	# le più recenti: a sinistra e poi a destra, dall'alto
	var cols := [[30.0, 58.0, 240.0], [338.0, 30.0, 230.0]]
	var ci := 0; var y: float = cols[0][1]
	for k in range(maxi(0, j.size() - 8), j.size()):
		var l := Label.new()
		var lbl := txt(String(j[k].text), 13, Kit.INK, Game.serif_i, cols[ci][0], y, cols[ci][2], 200)
		var lh := maxf(1, lbl.get_line_count()) * 17.0
		if y + lh > 280.0 and ci == 0:
			ci = 1; y = cols[1][1]
			lbl.position = bu(cols[1][0], y); lbl.size = bsz(cols[1][2], 200)
			lh = maxf(1, lbl.get_line_count()) * 17.0
		elif y + lh > 280.0:
			lbl.queue_free(); break
		lbl.size = bsz(cols[ci][2], lh + 4)
		y += lh + 10.0
		l.free()

func _unhandled_input(e: InputEvent) -> void:
	if not is_open: return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_ESCAPE, KEY_I, KEY_TAB]: hide_diary(); get_viewport().set_input_as_handled()
		elif e.keycode in [KEY_LEFT, KEY_RIGHT]:
			var i := 0
			for k in TABS.size(): if TABS[k][0] == tab: i = k
			i = (i + (1 if e.keycode == KEY_RIGHT else -1) + TABS.size()) % TABS.size()
			_go(TABS[i][0]); get_viewport().set_input_as_handled()
