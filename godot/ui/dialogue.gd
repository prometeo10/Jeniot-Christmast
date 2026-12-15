class_name DialogueBox
extends Control
# Riquadro di dialogo. say(lines, done): ogni riga è {who, text} oppure {choices: [{text, action, reply}]}.
# who vuoto = voce narrante, in corsivo. Tocca o premi Spazio per andare avanti.
# Le scelte (fino a tre) compaiono sotto l'ultima battuta, sulla stessa schermata.
# Una scelta con "silent": true è il «resta in silenzio»: l'Apprendista non dice niente.

signal closed(action: String)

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

var shade: ColorRect
var box: Panel
var name_lbl: Label
var body: Label
var pic: TextureRect
var hint: Label
var opts: Array = []

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	shade = ColorRect.new(); shade.color = Color(0, 0, 0, 0.35); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(shade)
	pic = TextureRect.new(); pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(pic)
	box = Panel.new(); box.add_theme_stylebox_override("panel", Game.panel_style(0.9, 0.7)); box.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(box)
	name_lbl = Game.label("", 17, Game.GOLD, Game.cinzel, HORIZONTAL_ALIGNMENT_LEFT); box.add_child(name_lbl)
	body = Game.label("", 21, Game.TEXT, Game.inter, HORIZONTAL_ALIGNMENT_LEFT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; body.add_theme_constant_override("line_spacing", 6); box.add_child(body)
	hint = Game.label("▾", 18, Game.GOLD); box.add_child(hint)
	for k in 3:
		var b := Game.button("", choose.bind(k), 400, 48, 18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", Game.inter)
		b.add_theme_color_override("font_color", Game.TEXT)
		b.visible = false; box.add_child(b); opts.append(b)
	resized.connect(_layout)

func _layout() -> void:
	var w: float = min(size.x - 40, 760)
	var n := choosing.size()
	var h := 230.0 if n == 0 else 150.0 + n * 56.0
	box.size = Vector2(w, h); box.position = Vector2((size.x - w) / 2, size.y - 30 - h)
	name_lbl.position = Vector2(24, 18); name_lbl.size = Vector2(w - 48, 28)
	body.position = Vector2(24, 54); body.size = Vector2(w - 48, 160 if n == 0 else 80)
	hint.position = Vector2(w - 40, h - 34); hint.size = Vector2(20, 20)
	for k in 3:
		opts[k].position = Vector2(24, 140 + k * 56); opts[k].size = Vector2(w - 48, 48)
	pic.size = Vector2(192, 256)
	pic.position.y = box.position.y - 250

func say(l: Array, cb := Callable()) -> void:
	lines = l.duplicate(true); i = -1; action = ""; done = cb; is_open = true; visible = true
	opened_at = Time.get_ticks_msec()
	Audio.duck(true)
	pic.modulate.a = 0
	_layout()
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
	var who: String = line.get("who", "")
	full = line.text
	body.text = full; body.visible_characters = 0; shown = 0.0; typing = true
	hint.visible = true
	if who == "":
		name_lbl.visible = false
		body.add_theme_font_override("font", Game.inter_i); body.add_theme_color_override("font_color", Color("b9c4d4"))
		pic.modulate.a = 0
	else:
		name_lbl.visible = true; name_lbl.text = Game.speaker_name(who).to_upper()
		body.add_theme_font_override("font", Game.inter); body.add_theme_color_override("font_color", Game.TEXT)
		var t := Game.portrait(who)
		pic.texture = t; pic.flip_h = who != "tu"
		pic.position.x = box.position.x + 20 if who == "tu" else box.position.x + box.size.x - 212
		if t: create_tween().tween_property(pic, "modulate:a", 1.0, 0.2)

func _process(dt: float) -> void:
	if typing:
		shown += dt * 50.0
		body.visible_characters = int(shown)
		if shown >= full.length(): typing = false; body.visible_characters = -1

func ask(ch: Array) -> void:
	choosing = ch
	if i == 0: name_lbl.visible = true; name_lbl.text = "TU"; body.text = ""; pic.modulate.a = 0
	typing = false; body.visible_characters = -1; hint.visible = false
	_layout()
	for k in 3:
		opts[k].visible = k < ch.size()
		if k < ch.size(): opts[k].text = "%d.  %s" % [k + 1, ch[k].text]

func choose(k: int) -> void:
	if k >= choosing.size(): return
	var c: Dictionary = choosing[k]
	choosing = []
	for o in opts: o.visible = false
	if c.has("action"): action = c.action
	_layout()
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
