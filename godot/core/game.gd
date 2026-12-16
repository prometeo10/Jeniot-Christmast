extends Node
# Regia del gioco: cambio di schermo con dissolvenza, caratteri, stili e piccoli aiuti per l'interfaccia.
# L'interfaccia è disegnata su una base 540x960 (si allarga sugli schermi larghi); il mondo dei Canti
# ha una tela sua, a pixel interi (vedi PixelView).

const GOLD := Color("e8c872")
const INK := Color("05080f")
const TEXT := Color("e8edf4")
const MUTED := Color("9aa8b8")

var cinzel: FontFile
var cinzel6: FontFile
var inter: FontFile
var inter_i: FontFile
var inter6: FontFile
var serif: FontFile
var serif_i: FontFile
var settings := {"muted": false, "last_slot": -1, "minimo": false}
var current: Node
var fader: ColorRect
var layer: CanvasLayer
var busy := false

func _ready() -> void:
	# nessun tasto tiene il focus: altrimenti dopo un clic sul Diario ogni Spazio o Invio lo riapre
	get_tree().node_added.connect(func(n: Node): if n is BaseButton:
		(n as BaseButton).focus_mode = Control.FOCUS_NONE
		(n as BaseButton).mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND)
	set_cursors.call_deferred()
	if OS.has_feature("web") and String(JavaScriptBridge.eval("location.search", true)).contains("fps"): add_fps_counter.call_deferred()
	cinzel = load("res://fonts/cinzel-latin-700-normal.woff2")
	cinzel6 = load("res://fonts/cinzel-latin-600-normal.woff2")
	inter = load("res://fonts/inter-latin-400-normal.woff2")
	inter_i = load("res://fonts/inter-latin-400-italic.woff2")
	inter6 = load("res://fonts/inter-latin-600-normal.woff2")
	serif = load("res://fonts/eb-garamond-latin-400-normal.woff2")
	serif_i = load("res://fonts/eb-garamond-latin-400-italic.woff2")
	if FileAccess.file_exists("user://settings.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("user://settings.json"))
		if d is Dictionary: settings.merge(d, true)
	layer = CanvasLayer.new(); layer.layer = 100; add_child(layer)
	fader = ColorRect.new(); fader.color = INK; fader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fader.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.add_child(fader)

func save_settings() -> void:
	var f := FileAccess.open("user://settings.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(settings)); f.close()

func start() -> void:
	var q := ""
	if OS.has_feature("web"): q = str(JavaScriptBridge.eval("location.search"))
	var args := OS.get_cmdline_user_args()
	if "selftest" in args:
		for f in ["res://core/world.gd", "res://ui/dialogue.gd", "res://ui/diary.gd", "res://screens/title.gd", "res://screens/apertura.gd", "res://screens/canto1.gd", "res://ui/bubbles.gd", "res://ui/riga.gd", "res://ui/name_entry.gd", "res://core/audio.gd",
				"res://ui/gesto.gd", "res://ui/folla.gd", "res://core/folla_sim.gd", "res://core/levels/pianta.gd", "res://ui/kit.gd", "res://core/ritratti.gd"]:
			print("carico ", f, " -> ", load(f) != null)
		get_tree().quit(); return
	if "follatest" in args:
		# il gioco deve dare gli stessi risultati di simulatore.py: stessi piani, stessi salvati, stessi passi
		var lv: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/folla_livelli.json")).livelli
		var plans := {"l1": [0, [[7, 4, "taglia"], [11, 4, "scava"], [14, 8, "blocca"]], "9 3 52"],
			"l1b": [1, [[5, 5, "scala"]], "5 1 36"],
			"l2low": [2, [[7, 4, "taglia"], [11, 7, "scava"], [8, 10, "blocca"]], "19 3 94"],
			"l2high": [2, [[7, 4, "taglia"], [10, 4, "scala"], [21, 1, "scava"]], "20 3 84"],
			"l3high": [3, [[7, 4, "taglia", 36], [12, 4, "scala"], [21, 1, "scava", 44]], "20 3 84"],
			"l3low": [3, [[7, 4, "taglia"], [11, 7, "scava"], [8, 10, "blocca"]], "1 3 299"]}
		for k in plans:
			var r := FollaSim.run_plan(lv[plans[k][0]], true, plans[k][1])
			var got := "%d %d %d" % r
			print("folla ", k, ": ", got, "  atteso ", plans[k][2], "  ", "OK" if got == plans[k][2] else "DIVERSO")
		get_tree().quit(); return
	if q.contains("prova"): go("res://screens/prova_cittadella.gd")
	elif q.contains("apertura") or q.contains("caduta") or "apertura" in args: go("res://screens/apertura.gd")
	elif q.contains("canto1") or "canto1" in args:
		Run.new_game(0, "m"); go("res://screens/canto1.gd")
	else: go("res://screens/title.gd")

# cambio di schermo: dissolvenza al nero, nuovo schermo, dissolvenza in apertura
func go(path: String, data := {}) -> void:
	if busy: return
	busy = true
	var tw := create_tween()
	tw.tween_property(fader, "modulate:a", 1.0, 0.35 if current else 0.0)
	await tw.finished
	if current: current.queue_free()
	var scr = load(path).new()
	if scr.has_method("setup"): scr.setup(data)
	current = scr
	get_tree().root.add_child(scr)
	var tw2 := create_tween()
	tw2.tween_property(fader, "modulate:a", 0.0, 0.5)
	busy = false

# ------------------------------------------------------------------ aiuti per l'interfaccia
func label(text: String, size: int, color := TEXT, font: Font = null, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font if font else inter)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func title(text: String, size: int, color := GOLD) -> Label:
	var l := label(text, size, color, cinzel)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l

func panel_style(alpha := 0.88, border := 0.7, radius := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(INK, alpha)
	sb.border_color = Color(GOLD, border)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	return sb

func button(text: String, cb: Callable, w := 300.0, h := 62.0, size := 22, muted := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_override("font", cinzel)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", MUTED if muted else GOLD)
	b.add_theme_color_override("font_hover_color", TEXT)
	b.add_theme_color_override("font_pressed_color", TEXT)
	var n := panel_style(0.6, 0.35 if muted else 0.8)
	var hv := panel_style(0.8, 1.0)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(cb)
	return b

func tex(name: String) -> Texture2D:
	var p := "res://assets/%s.png" % name
	return load(p) if ResourceLoader.exists(p) else null

# ritratto grande di chi parla: lo sprite ingrandito a pixel interi
func portrait(id: String) -> Texture2D:
	var name := ""
	match id:
		"tu": name = "apprendista_lei" if Run.s.get("look", "m") == "f" else "apprendista_lui"
		_: name = SPEAKERS.get(id, ["", ""])[1]
	return tex(name) if name != "" else null

const SPEAKERS := {
	"tu": ["Tu", "apprendista_lui"],
	"lanternaio": ["Il Lanternaio", "lanternaio"],
	"grazio": ["Ser Grazio", "ser_grazio"],
	"solo": ["Solo", "solo"],
	"minimo": ["Minimo", "minimo"],
	"toppa": ["Mastro Toppa", "mastro_toppa"],
	"signora": ["La Signora dei Prodigi", "signora_dei_prodigi"],
	"sibilla": ["Sibilla, la Voce della Piazza", "ritratto_sibilla"],
	"banditore": ["Banditore", "banditore"],
	"banditore_magenta": ["Banditore", "banditore"],
	"banditore_rosso": ["Banditore", "banditore"],
	"quadra": ["Quadra", "quadra_bonus"],
	"banditrice": ["La Banditrice del Curvo", "banditrice_del_curvo"],
	"timido": ["Un passante", ""],
	"portatore": ["Un portatore", "portatore_processione"],
}

func speaker_name(id: String) -> String:
	return SPEAKERS.get(id, ["", ""])[0]

# cursori della Grafica (ui/pc): freccia d'oro sempre, mano sui tasti, losanga su chi o cosa si può usare.
# A 1920x1080 e oltre si usano quelli da 48.
const CURSORS := {"freccia": [Input.CURSOR_ARROW, Vector2(0, 0)], "mano": [Input.CURSOR_POINTING_HAND, Vector2(10, 0)], "losanga": [Input.CURSOR_CROSS, Vector2(14, 14)]}
func set_cursors() -> void:
	var big := DisplayServer.window_get_size().y >= 1000
	for k in CURSORS:
		var t: Texture2D = load("res://assets/ui/pc/cursore_%s_%d.png" % [k, 48 if big else 32])
		if t == null: continue
		Input.set_custom_mouse_cursor(t, CURSORS[k][0], CURSORS[k][1] * (1.5 if big else 1.0))



# ?fps: contatore dei fotogrammi in alto a destra (prove di fluidità)
func add_fps_counter() -> void:
	var cl := CanvasLayer.new(); cl.layer = 100; get_tree().root.add_child(cl)
	var l := Label.new(); l.add_theme_color_override("font_color", Color("e8c872")); l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_shadow_color", Color.BLACK); l.add_theme_constant_override("shadow_offset_y", 1)
	l.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); l.offset_left = -110; l.offset_top = 90; l.offset_right = -12
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; cl.add_child(l)
	var tm := Timer.new(); tm.wait_time = 0.5; tm.autostart = true; cl.add_child(tm)
	tm.timeout.connect(func(): l.text = "%d fps" % Engine.get_frames_per_second())
