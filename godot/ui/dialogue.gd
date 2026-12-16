class_name DialogueBox
extends Control
# Riquadro di dialogo. say(lines, done): ogni riga è {who, text} oppure {choices: [{text, action, reply}]}.
# who vuoto = voce narrante, in corsivo e senza ritratto. Tocca ovunque o premi Spazio per andare avanti:
# il primo tocco completa la riga, il secondo passa alla battuta dopo.
# Le scelte (fino a sette, in due colonne se non stanno in altezza) sono tasti d'oro dentro il riquadro, uno per riga; una scelta con "spent": true
# (domanda già fatta) resta al suo posto, spenta e non si tocca.
# Una scelta con "silent": true è il «resta in silenzio»: l'Apprendista non dice niente.
#
# Disegno (F3, Marco 16/12; La Grafica, stile.json voce dialogo_v2): riquadro grande in basso stile JRPG.
# L'arte del riquadro sta a 2 pt per pixel; il ritratto 64x64 nella sua cornice a 3 pt per pixel sugli schermi
# grandi, 2 sul telefono. Testo EB Garamond 30 pt (22 sul telefono), mai sotto 22.
# Campo e controcampo: chi parla ha il ritratto a sinistra, l'Apprendista a destra.

signal closed(action: String)
signal spoke(who: String, text: String)

var lines: Array = []
var i := -1
var full := ""
var shown := 0.0
var typing := false
var action := ""
var done: Callable
var opened_at := 0
var choosing: Array = []
var is_open := false
var who := ""
var t := 0.0

var veil: TextureRect
var box: NinePatchRect
var stud: TextureRect
var frame_r: TextureRect
var pic: TextureRect            # il ritratto: 2 fotogrammi 64x64 (fermo, parla)
var pic_at: AtlasTexture
var plate: NinePatchRect
var name_lbl: Label
var body: Label
var cont: TextureRect           # «continua», 4 fotogrammi
var cont_at: AtlasTexture
var opts: Array = []
var bx := 0.0; var by := 0.0; var bw := 0.0; var bh := 0.0
var body_pt := 30.0
var ps := 3.0                   # punti per pixel del ritratto

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	# un velo scuro sul 45% basso dello schermo
	veil = TextureRect.new()
	var gt := GradientTexture2D.new(); gt.fill_from = Vector2(0.5, 0); gt.fill_to = Vector2(0.5, 1)
	var gr := Gradient.new(); gr.set_color(0, Color(0, 0, 0, 0)); gr.set_color(1, Color(0, 0, 0, 150.0 / 255.0)); gt.gradient = gr
	veil.texture = gt; veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; veil.stretch_mode = TextureRect.STRETCH_SCALE
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(veil)
	box = Kit.nine("dialogo/pannello", 22); add_child(box)
	stud = _tex("ui/dialogo/borchia"); add_child(stud)
	pic = TextureRect.new(); pic_at = AtlasTexture.new(); pic.texture = pic_at
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; pic.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(pic)
	frame_r = _tex("ui/dialogo/cornice_ritratto"); add_child(frame_r)
	plate = Kit.nine("dialogo/targhetta_nome", 10); add_child(plate)
	name_lbl = Kit.text("", 20, Kit.TEXT, Game.cinzel, HORIZONTAL_ALIGNMENT_CENTER); name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; add_child(name_lbl)
	body = Kit.text("", 30, Kit.TEXT, Game.serif)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; add_child(body)
	cont = TextureRect.new(); cont_at = AtlasTexture.new(); cont_at.atlas = Game.tex("ui/dialogo/continua"); cont_at.region = Rect2(0, 0, 14, 12)
	cont.texture = cont_at; cont.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; cont.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(cont)
	for k in 7:
		var b := Kit.button("", choose.bind(k), 200, 52, 20)
		b.visible = false; add_child(b); opts.append(b)
	resized.connect(_layout)

func _tex(path: String) -> TextureRect:
	var r := TextureRect.new(); r.texture = Game.tex(path); r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_SCALE; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

# un pezzo d'arte a «a» punti per pixel: posizione e misura in punti dello schermo
func _art(c: Control, x_pt: float, y_pt: float, w_px: float, h_px: float, a: float) -> void:
	var P := Kit.pt(1.0)
	c.scale = Vector2.ONE * Kit.s() * P * a
	c.position = Kit.uv(x_pt * P, y_pt * P)
	c.size = Vector2(w_px, h_px)

func _put_pt(l: Control, x: float, y: float, w: float, h: float) -> void:
	var P := Kit.pt(1.0)
	Kit.put(l, x * P, y * P, w * P, h * P)

func _layout() -> void:
	Kit.measure(get_viewport()); Kit.refont(self)
	var P := Kit.pt(1.0)
	var Wp := Kit.W() / P; var Hp := Kit.H() / P             # lo schermo in punti
	var sl: float = Kit.safe[0] / P; var sr: float = Kit.safe[2] / P; var sb: float = Kit.safe[3] / P
	var narr := who == ""
	var me := who == "tu"
	var tall := Hp > Wp * 1.1
	var small := minf(Wp, Hp) < 600.0                         # telefono
	body_pt = 22.0 if small else 30.0
	var line_h := 30.0 if small else 40.0
	ps = 2.0 if small else 3.0
	var fr := 72.0 * ps                                       # la cornice del ritratto, in punti
	body.add_theme_font_size_override("font_size", Kit.fs(body_pt)); body.set_meta("pt", body_pt)
	name_lbl.add_theme_font_size_override("font_size", Kit.fs(15.0 if small else 20.0)); name_lbl.set_meta("pt", 15.0 if small else 20.0)
	var margin := 8.0 if small else 16.0
	bw = minf(992.0, Wp - sl - sr - margin * 2.0)
	bx = floorf((Wp - bw) / 2.0)
	# dove va il testo
	var tx: float; var ty: float; var tw: float
	var px: float; var py: float
	if tall:
		tx = bx + 26.0; tw = bw - 52.0
	else:
		tx = bx + (40.0 if narr or me else fr + 52.0); tw = bw - (tx - bx) - (fr + 52.0 if me else 30.0)
	body.text = full
	body.size = Kit.uv(tw * P, 10)
	var lines_n := maxi(1, body.get_line_count())
	# le scelte: misurate prima, così il riquadro le contiene tutte (QA P1-1: sul telefono verticale
	# "Vado." finiva fuori schermo). Sul telefono tasti più bassi e testo più piccolo.
	var opt_pt := 16.0 if small else 20.0
	var opt_h := 44.0 if small else 56.0
	var ptpx := Kit.u(P)                                       # pixel veri per punto
	var sizes := []
	var choices_h := 0.0
	for k in choosing.size():
		var lbl: Label = opts[k].get_node("lbl")
		lbl.add_theme_font_size_override("font_size", Kit.fs(opt_pt)); lbl.set_meta("pt", opt_pt)
		var wtxt := Game.cinzel.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.fs(opt_pt)).x / ptpx
		var w := clampf(ceilf(wtxt) + 40.0, 160.0 if small else 200.0, tw)
		var h := opt_h if wtxt + 40.0 <= w else opt_h + line_h
		sizes.append(Vector2(w, h)); choices_h += h + (6.0 if small else 8.0)
	# troppe scelte per l'altezza dello schermo (telefono orizzontale, menu lunghi): due colonne
	var cols := 1
	var room := Hp - sb - margin - 24.0 - (94.0 if tall else 70.0) - 30.0 - (lines_n * line_h if full != "" else 0.0) - (72.0 * ps * 0.6 if tall else 20.0)
	if choosing.size() > 3 and choices_h > room:
		cols = 2
		var cw := floorf((tw - 8.0) / 2.0)
		choices_h = 0.0
		for k in sizes.size():
			sizes[k] = Vector2(cw, opt_h if sizes[k].x <= cw else opt_h + line_h)
		for r in range(0, sizes.size(), 2):
			var hh: float = sizes[r].y
			if r + 1 < sizes.size(): hh = maxf(hh, sizes[r + 1].y)
			sizes[r].y = hh
			if r + 1 < sizes.size(): sizes[r + 1].y = hh
			choices_h += hh + (6.0 if small else 8.0)
	if tall:
		ty = 94.0 if not narr else 34.0
		if not narr: ty = maxf(ty, 72.0 * ps * 0.4 + 16.0)   # sotto il ritratto che sporge dal riquadro
		bh = ty + (lines_n * line_h if full != "" else 0.0) + 30.0 + choices_h
		bh = maxf(bh, 200.0 if small else 268.0)
	else:
		ty = 70.0 if not narr else 34.0
		bh = maxf(ty + lines_n * line_h + 30.0 + choices_h, (fr * 0.75 + 40.0) if not narr else 120.0)
		bh = maxf(bh, 160.0 if small else 232.0)
	by = floorf(Hp - sb - margin - bh)
	_art(box, bx, by, bw / 2.0, bh / 2.0, 2.0)
	_art(stud, bx + bw / 2.0 - 16.0, by - 6.0, 16, 8, 2.0)
	# il ritratto: sporge in alto dal riquadro
	if tall:
		px = bx + 16.0 if not me else bx + bw - 16.0 - fr
		py = by - fr + 70.0 * (ps / 3.0) if not small else by - 58.0 - fr + 72.0 * ps * 0.5
		py = by - fr * 0.6
	else:
		px = bx + 28.0 if not me else bx + bw - 28.0 - fr
		py = by - 20.0
	_art(frame_r, px, py, 72, 72, ps)
	_art(pic, px + 4.0 * ps, py + 4.0 * ps, 64, 64, ps)
	frame_r.visible = not narr; pic.visible = not narr and pic_at.atlas != null
	# la targhetta col nome
	var nm := name_lbl.text
	var nw := Game.cinzel.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.fs(name_lbl.get_meta("pt"))).x / P + 40.0
	var plx: float = (px + fr + 16.0) if (tall and not me) else (tx - 4.0)
	if tall and me: plx = bx + 26.0
	var ply := by + 12.0
	_art(plate, plx, ply, ceilf(nw / 2.0), 16, 2.0)
	_put_pt(name_lbl, plx, ply, nw, 32.0)
	plate.visible = not narr; name_lbl.visible = not narr
	if tall and not narr: ty = maxf(ty, (py + fr) - by + 16.0)
	body.add_theme_constant_override("line_spacing", int(maxf(0.0, Kit.u(line_h * P) - Game.serif.get_height(Kit.fs(body_pt)))))
	_put_pt(body, tx, by + ty, tw, lines_n * line_h + 8.0)
	_art(cont, bx + bw - 26.0 - 28.0, by + bh - 22.0 - 24.0, 14, 12, 2.0)
	# le scelte: tasti d'oro dentro il riquadro, uno per riga, sotto il testo
	var y := by + ty + (lines_n * line_h if full != "" else 0.0) + 8.0
	var y0 := y
	for k in choosing.size():
		var b: Button = opts[k]
		# su una riga sola niente a capo: un'etichetta che va a capo da sola cresce e scivola sotto il bordo del tasto
		var bl: Label = b.get_node("lbl")
		bl.autowrap_mode = TextServer.AUTOWRAP_OFF if sizes[k].y <= opt_h else TextServer.AUTOWRAP_WORD_SMART
		bl.size = Vector2.ZERO
		Kit.resize_button(b, sizes[k].x * P, sizes[k].y * P)
		if cols == 2:
			var yy := y0
			for r in range(0, k - k % 2, 2): yy += sizes[r].y + (6.0 if small else 8.0)
			b.position = Kit.uv((tx + (k % 2) * (sizes[k].x + 8.0)) * P, yy * P)
		else:
			b.position = Kit.uv(tx * P, y * P)
			y += sizes[k].y + (6.0 if small else 8.0)
	_art(veil, 0, Hp * 0.55, Wp, Hp * 0.45, 1.0)

var pending: Array = []   # dialoghi arrivati mentre un altro era aperto: in fila, nessuno si perde

func say(l: Array, cb := Callable()) -> void:
	if is_open:
		pending.append([l, cb]); return
	lines = l.duplicate(true); i = -1; action = ""; done = cb; is_open = true; visible = true
	opened_at = Time.get_ticks_msec()
	Audio.duck(true)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	advance(true)

func advance(first := false) -> void:
	if not is_open or not choosing.is_empty(): return
	if not first and Time.get_ticks_msec() - opened_at < 150: return
	if typing:
		typing = false; body.visible_characters = -1; return
	i += 1
	if i >= lines.size(): return close()
	var line: Dictionary = lines[i]
	if line.has("choices"): return ask(line.choices)
	who = line.get("who", "")
	full = line.text
	body.visible_characters = 0; shown = 0.0; typing = true
	cont.visible = false
	_show_speaker()
	_layout()
	spoke.emit(who, full)

func _show_speaker() -> void:
	var narr := who == ""
	if narr:
		body.add_theme_font_override("font", Game.serif_i); body.add_theme_color_override("font_color", Kit.BRASS)
		pic_at.atlas = null
		return
	body.add_theme_font_override("font", Game.serif); body.add_theme_color_override("font_color", Kit.TEXT)
	name_lbl.text = (Run.s.get("name", "") if who == "tu" and Run.s.get("name", "") != "" else ("Tu" if who == "tu" else Game.speaker_name(who))).to_upper()
	var m := Kit.medal_name(who)
	var tx: Texture2D = Game.tex("ui/ritratti/" + m + "_64") if m != "" else null
	if tx:
		pic_at.atlas = tx; pic_at.region = Rect2(0, 0, 64, 64)
	else:
		# nessun ritratto disegnato: lo sprite del personaggio, ingrandito, dentro la cornice
		var p := Game.portrait(who)
		if p:
			var src := p.get_image(); src.decompress()
			var img := Image.create(128, 64, false, Image.FORMAT_RGBA8); img.fill(Color("1a2a48"))
			var k := maxi(1, mini(64 / maxi(1, src.get_width()), 64 / maxi(1, src.get_height())))
			src.resize(src.get_width() * k, src.get_height() * k, Image.INTERPOLATE_NEAREST)
			for f in 2: img.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(f * 64 + (64 - src.get_width()) / 2, 64 - src.get_height()))
			pic_at.atlas = ImageTexture.create_from_image(img); pic_at.region = Rect2(0, 0, 64, 64)
		else: pic_at.atlas = null

func _process(dt: float) -> void:
	t += dt
	if typing:
		shown += dt * 45.0
		body.visible_characters = int(shown)
		if shown >= full.length(): typing = false; body.visible_characters = -1
	if pic_at.atlas and pic_at.atlas.get_width() >= 128:
		pic_at.region = Rect2((64 if typing and int(t * 6) % 2 == 1 else 0), 0, 64, 64)
	cont.visible = is_open and not typing and choosing.is_empty()
	if cont.visible: cont_at.region = Rect2(14 * (int(t * 6) % 4), 0, 14, 12)

func ask(ch: Array) -> void:
	choosing = ch
	typing = false; body.visible_characters = -1
	if i == 0 or full == "":
		who = "tu"; full = ""; _show_speaker()
	for k in opts.size():
		opts[k].visible = k < ch.size()
		if k < ch.size():
			Kit.set_button_text(opts[k], ch[k].text)
			# una domanda già fatta resta al suo posto, spenta
			var spent: bool = ch[k].get("spent", false)
			opts[k].disabled = spent; opts[k].modulate.a = 0.4 if spent else 1.0
	_layout()
	call_deferred("_layout")   # le etichette dei tasti si rimisurano al frame dopo: secondo passaggio

func choose(k: int) -> void:
	if k >= choosing.size(): return
	var c: Dictionary = choosing[k]
	if c.get("spent", false): return
	choosing = []
	for o in opts: o.visible = false
	if c.has("action"): action = c.action
	var add: Array = [] if c.get("silent", false) else [{"who": "tu", "text": c.text}]
	add.append_array(c.get("reply", []))
	for j in add.size(): lines.insert(i + 1 + j, add[j])
	advance(true)

func close() -> void:
	is_open = false; visible = false
	Audio.duck(false)
	var cb := done; done = Callable()
	closed.emit(action)
	if cb.is_valid(): cb.call(action) if cb.get_argument_count() > 0 else cb.call()
	if not is_open and not pending.is_empty():
		var nx: Array = pending.pop_front()
		say(nx[0], nx[1])

func _gui_input(e: InputEvent) -> void:
	if Kit.emulated(e): accept_event(); return
	if (e is InputEventScreenTouch and not e.pressed) or (e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		if choosing.is_empty(): advance()
		elif choosing.size() == 1: choose(0)   # una sola scelta: un tocco ovunque la conferma, nessuno resta bloccato
		accept_event()

func _unhandled_input(e: InputEvent) -> void:
	if not is_open: return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_SPACE, KEY_ENTER, KEY_E]: advance(); get_viewport().set_input_as_handled()
		elif e.keycode == KEY_1: choose(0); get_viewport().set_input_as_handled()
		elif e.keycode == KEY_2: choose(1); get_viewport().set_input_as_handled()
		elif e.keycode == KEY_3: choose(2); get_viewport().set_input_as_handled()
		elif e.keycode == KEY_4: choose(3); get_viewport().set_input_as_handled()
		elif e.keycode == KEY_5: choose(4); get_viewport().set_input_as_handled()
		elif e.keycode == KEY_6: choose(5); get_viewport().set_input_as_handled()
		elif e.keycode == KEY_7: choose(6); get_viewport().set_input_as_handled()
