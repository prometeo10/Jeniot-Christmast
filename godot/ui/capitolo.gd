class_name Capitolo
extends Control
# Il frontespizio del capitolo (Grafica, capitolo/): fondo senza testo, il cammino si accende (0 -> 1 in 0,8 s),
# il testo lo scrive il motore. Sostituisce Riga uno e Riga due. Circa 4,5 secondi; un clic lo chiude dopo 1,5.

signal finished

var num := "I"
var title := ""
var sub := ""
var prefix := "capitolo"
var t := 0.0
var done := false
var f1: TextureRect

func _init(n: String, ttl: String, st: String, pre := "capitolo") -> void:
	num = n; title = ttl; sub = st; prefix = pre
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _bg(i: int) -> TextureRect:
	var vp := get_viewport()
	var phys_h: float = vp.get_visible_rect().size.y * vp.get_final_transform().get_scale().y
	var r := TextureRect.new(); r.texture = Game.tex("capitolo/%s_fondo_%d_%d" % [prefix, i, 1920 if phys_h >= 1000 else 1280])
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r); return r

func _txt(s: String, font: Font, ratio: float, col: Color, cy: float, spacing := 0) -> void:
	var l := Label.new(); l.text = s
	l.add_theme_font_override("font", font); l.add_theme_font_size_override("font_size", int(size.y * ratio))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75)); l.add_theme_constant_override("shadow_offset_y", maxi(1, int(size.y / 360.0)))
	if spacing != 0:
		var fv := FontVariation.new(); fv.base_font = font; fv.spacing_glyph = int(size.y * ratio * spacing / 64.0); l.add_theme_font_override("font", fv)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = Vector2(0, size.y * cy - size.y * ratio); l.size = Vector2(size.x, size.y * ratio * 2.0)
	add_child(l)

func _ready() -> void:
	size = get_viewport().get_visible_rect().size
	var bk := ColorRect.new(); bk.color = Color("05080f"); bk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bk.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(bk)
	_bg(0); f1 = _bg(1); f1.modulate.a = 0.0
	# misure della prova della Grafica (capitolo/prova/capitolo_I_1920.png), in proporzione all'altezza
	_txt("CAPITOLO  " + num, Game.cinzel, 0.089, Color("e8c872"), 0.157, 14)
	_txt(title, Game.serif_i, 0.074, Color("eee4cc"), 0.32)
	_txt(sub, Game.serif_i, 0.039, Color("a89878"), 0.39)
	modulate.a = 0.0
	var tw := create_tween(); tw.tween_property(self, "modulate:a", 1.0, 0.6)
	tw.tween_interval(0.4); tw.tween_property(f1, "modulate:a", 1.0, 0.8)

func _process(dt: float) -> void:
	t += dt
	if t > 4.6: _end()

func _gui_input(e: InputEvent) -> void:
	if Kit.emulated(e): return
	if e is InputEventMouseButton and not e.pressed and t > 1.5: _end()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and t > 1.5 and e.keycode in [KEY_SPACE, KEY_ENTER, KEY_E, KEY_ESCAPE]:
		get_viewport().set_input_as_handled(); _end()

func _end() -> void:
	if done: return
	done = true
	var tw := create_tween(); tw.tween_property(self, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func(): finished.emit(); queue_free())
