class_name DialogueBox
extends Control
# Riquadro di dialogo. say(lines, done): ogni riga è {who, text} oppure {choices: [{text, action, reply}]}.
# who vuoto = voce narrante, in corsivo e senza medaglione. Tocca ovunque o premi Spazio per andare avanti.
# Le scelte (fino a tre) compaiono sopra il riquadro, allineate a destra, come tasti del kit.
# Una scelta con "silent": true è il «resta in silenzio»: l'Apprendista non dice niente.
#
# Disegno (stile.json, voce dialogo): pannello brunito 560x112 a 14 pt dal fondo dell'area sicura,
# medaglione 80x80 che sporge di 30 a sinistra e 34 sopra, targhetta col nome, testo EB Garamond 15 pt,
# freccia d'oro che pulsa quando la battuta è finita.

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

var shade: ColorRect
var box: NinePatchRect
var medal: TextureRect
var medal_pic: TextureRect     # per chi non ha un medaglione disegnato: lo sprite dentro la cornice
var plate: NinePatchRect
var name_lbl: Label
var body: Label
var arrow: TextureRect
var opts: Array = []
var bx := 0.0; var by := 0.0; var bw := 560.0; var bh := 112.0

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	shade = ColorRect.new(); shade.color = Color(0, 0, 0, 0.3); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(shade)
	box = Kit.nine("pannello_brunito"); add_child(box)
	medal_pic = TextureRect.new(); medal_pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; medal_pic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	medal_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(medal_pic)
	medal = Kit.sheet("medaglioni/lanternaio", 2); add_child(medal)
	plate = Kit.nine("targhetta", 8); add_child(plate)
	name_lbl = Kit.text("", 12, Kit.TEXT, Game.cinzel, HORIZONTAL_ALIGNMENT_CENTER); name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; add_child(name_lbl)
	body = Kit.text("", 15, Kit.TEXT, Game.serif)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; add_child(body)
	arrow = TextureRect.new(); arrow.texture = Kit.arrow_tex(); arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(arrow)
	for k in 3:
		var b := Kit.button("", choose.bind(k), 150, 34, 14)
		b.visible = false; add_child(b); opts.append(b)
	resized.connect(_layout)

func _layout() -> void:
	Kit.measure(get_viewport()); Kit.refont(self)
	var W := Kit.W(); var H := Kit.H()
	var sl: float = Kit.safe[0]; var sr: float = Kit.safe[2]; var sb: float = Kit.safe[3]
	var narr := who == ""
	# il medaglione sporge di 30 a sinistra: lasciamo spazio
	bw = minf(560.0, W - sl - sr - 24.0 - (0.0 if narr else 30.0))
	var tx := 22.0 if narr else 60.0
	var tw := bw - tx - 22.0
	# l'altezza cresce se il testo non sta in tre righe
	body.text = full
	body.size = Kit.uv(tw, 10)
	var lines_n := maxi(1, body.get_line_count())
	var line_h := Kit.pt(21.0)
	bh = maxf(112.0, 22.0 + lines_n * line_h + 24.0)
	bx = floorf((W - bw) / 2.0 + (0.0 if narr else 15.0))
	by = floorf(H - sb - 14.0 - bh)
	Kit.place(box, bx, by, bw, bh)
	body.add_theme_constant_override("line_spacing", int(maxf(0.0, Kit.u(line_h) - Game.serif.get_height(Kit.fs(15)))))
	Kit.put(body, bx + tx, by + 20, tw, bh - 30)
	Kit.place(medal, bx - 30, by - 34, 80, 80)
	Kit.place(medal_pic, bx - 30, by - 34, 80, 80)
	Kit.place(plate, bx + 58, by - 12, 180, 20)
	Kit.put(name_lbl, bx + 62, by - 12, 172, 20)
	Kit.place(arrow, bx + bw - 26, by + bh - 18, 9, 6)
	# le scelte: sopra il riquadro, a destra, una sotto l'altra
	var y := by - 8.0
	for k in range(choosing.size() - 1, -1, -1):
		var b: Button = opts[k]
		var lbl: Label = b.get_node("lbl")
		var font: Font = Game.cinzel
		var wtxt := font.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.fs(14)).x / Kit.s()
		var w := clampf(ceilf(wtxt) + 32.0, 150.0, minf(380.0, bw))
		var h := 34.0 if wtxt + 32.0 <= w else 50.0
		y -= h
		Kit.resize_button(b, w, h)
		b.position = Kit.uv(bx + bw - w, y)
		y -= 8.0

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
	arrow.visible = false
	_show_speaker()
	_layout()
	spoke.emit(who, full)

func _show_speaker() -> void:
	var narr := who == ""
	plate.visible = not narr; name_lbl.visible = not narr
	medal.visible = false; medal_pic.visible = false
	if narr:
		body.add_theme_font_override("font", Game.serif_i); body.add_theme_color_override("font_color", Kit.BRASS)
		return
	body.add_theme_font_override("font", Game.serif); body.add_theme_color_override("font_color", Kit.TEXT)
	name_lbl.text = (Run.s.get("name", "") if who == "tu" and Run.s.get("name", "") != "" else ("Tu" if who == "tu" else Game.speaker_name(who)))
	var m := Kit.medal_name(who)
	if m != "" and Game.tex("ui/medaglioni/" + m):
		var at: AtlasTexture = medal.texture
		at.atlas = Game.tex("ui/medaglioni/" + m); medal.set_meta("fw", 80)
		Kit.frame(medal, 0); medal.visible = true
	else:
		# nessun medaglione disegnato: lo sprite del personaggio dentro la cornice
		var p := Game.portrait(who)
		var img := Image.create(80, 80, false, Image.FORMAT_RGBA8)
		if p:
			var src := p.get_image(); src.decompress()
			var sc := 2 if src.get_height() <= 32 else 1
			if sc > 1: src.resize(src.get_width() * sc, src.get_height() * sc, Image.INTERPOLATE_NEAREST)
			var bg := Image.create(80, 80, false, Image.FORMAT_RGBA8); bg.fill(Color("1a2a48"))
			for yy in 80:
				for xx in 80:
					if Vector2(xx - 39.5, yy - 39.5).length() > 34: bg.set_pixel(xx, yy, Color(0, 0, 0, 0))
			img.blend_rect(bg, Rect2i(0, 0, 80, 80), Vector2i.ZERO)
			var ox := (80 - src.get_width()) / 2
			var oy := 74 - src.get_height()
			for yy in src.get_height():
				for xx in src.get_width():
					var c := src.get_pixel(xx, yy)
					var px := ox + xx; var py := oy + yy
					if c.a > 0.5 and px >= 0 and py >= 0 and px < 80 and py < 80 and Vector2(px - 39.5, py - 39.5).length() <= 34:
						img.set_pixel(px, py, c)
		var fr := Game.tex("ui/medaglione_cornice")
		if fr:
			var fi := fr.get_image(); fi.decompress(); img.blend_rect(fi, Rect2i(0, 0, 80, 80), Vector2i.ZERO)
		medal_pic.texture = ImageTexture.create_from_image(img)
		medal_pic.visible = true

func _process(dt: float) -> void:
	t += dt
	if typing:
		shown += dt * 45.0
		body.visible_characters = int(shown)
		if shown >= full.length(): typing = false; body.visible_characters = -1
	if medal.visible: Kit.frame(medal, (int(t * 6) % 2) if typing else 0)
	arrow.visible = is_open and not typing and choosing.is_empty()
	if arrow.visible:
		arrow.modulate.a = 0.6 + 0.4 * sin(t * 5.0)
		arrow.position.y = Kit.u(by + bh - 18 + roundf(sin(t * 5.0) * 1.5))

func ask(ch: Array) -> void:
	choosing = ch
	typing = false; body.visible_characters = -1
	if i == 0 or full == "":
		who = "tu"; full = ""; _show_speaker()
	for k in 3:
		opts[k].visible = k < ch.size()
		if k < ch.size(): Kit.set_button_text(opts[k], ch[k].text)
	_layout()

func choose(k: int) -> void:
	if k >= choosing.size(): return
	var c: Dictionary = choosing[k]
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
	if (e is InputEventScreenTouch and not e.pressed) or (e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		if choosing.is_empty(): advance()
		accept_event()

func _unhandled_input(e: InputEvent) -> void:
	if not is_open: return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_SPACE, KEY_ENTER, KEY_E]: advance(); get_viewport().set_input_as_handled()
		elif e.keycode == KEY_1: choose(0); get_viewport().set_input_as_handled()
		elif e.keycode == KEY_2: choose(1); get_viewport().set_input_as_handled()
		elif e.keycode == KEY_3: choose(2); get_viewport().set_input_as_handled()
