class_name Snow
extends Control
# Neve lenta e un cielo notturno: lo sfondo dei menu.
var flakes: Array = []

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 90: flakes.append([randf(), randf(), 0.5 + randf() * 1.5, randf() * 6.0])

func _process(dt: float) -> void:
	for f in flakes:
		f[1] += dt * 0.02 * f[2]
		if f[1] > 1.0: f[1] = 0.0; f[0] = randf()
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("070d1a"))
	var t := Time.get_ticks_msec() / 1000.0
	for f in flakes:
		var x: float = f[0] * size.x + sin(t * 0.6 + f[3]) * 12.0
		draw_rect(Rect2(Vector2(x, f[1] * size.y).floor(), Vector2(2, 2) * (1 if f[2] < 1.4 else 2)), Color(1, 1, 1, 0.25 + f[2] * 0.25))
