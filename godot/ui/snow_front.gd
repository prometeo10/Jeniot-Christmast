class_name SnowFront
extends Control
# Il secondo piano di neve, DAVANTI alla camera (Grafica, atmosfera.json): 12-18 fiocchi grandi,
# a 2x dei pixel del mondo, che scendono a 40-70 px/s con una leggera deriva. Si aggiunge alla neve del mondo.

var world: World
var flakes: Array = []
var tex: Texture2D

func _init(w: World) -> void:
	world = w
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex = Game.tex("neve_davanti")
	for i in 15: flakes.append(_new(randf()))

func _new(y: float) -> Dictionary:
	return {"x": randf(), "y": y, "v": randf_range(40.0, 70.0), "k": randi() % 3, "ph": randf() * TAU, "a": randf_range(0.5, 0.9)}

func _process(dt: float) -> void:
	if not visible: return
	var px := px_size()
	var h := size.y / px   # altezza dello schermo in pixel del mondo
	for f in flakes:
		f.y += f.v * dt / maxf(1.0, h)
		if f.y > 1.08: f.merge(_new(-0.08), true)
	queue_redraw()

func px_size() -> float:
	return 2.0 * float(world.k) * world.scale.x   # unità dell'interfaccia per pixel del fiocco

func _draw() -> void:
	if tex == null: return
	var px := px_size()
	var t := Time.get_ticks_msec() / 1000.0
	for f in flakes:
		var p := Vector2(f.x * size.x + sin(t * 0.9 + f.ph) * 6.0 * px, f.y * size.y)
		draw_texture_rect_region(tex, Rect2((p / px).floor() * px, Vector2(16, 16) * px), Rect2(f.k * 16, 0, 16, 16), Color(1, 1, 1, f.a))
