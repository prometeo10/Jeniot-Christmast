class_name Cartiglio
extends Control
# Il cartiglio dei luoghi (F6, Marco 16/12; La Grafica: ui/dialogo/cartiglio.png, leggimi.json F6_cartiglio_luoghi).
# 3-slice orizzontale con estremi di 28 px, a 2 pt per pixel. Il nome in Cinzel 24 pt (18 sul telefono) marrone
# #46301a dentro il cartiglio, sotto il sottotitolo in EB Garamond corsivo avorio col contorno scuro.
# show_name(titolo, sottotitolo, durata): compare con una dissolvenza; durata 0 = resta finché non si chiama hide_name().

var tw: Tween

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0

# top: distanza dall'alto in pixel disegnati (Kit)
func show_name(title: String, sub: String, secs := 2.5, top := -1.0) -> void:
	for c in get_children(): c.queue_free()
	Kit.measure(get_viewport())
	var P := Kit.pt(1.0); var a := 2.0
	var phone := minf(Kit.W(), Kit.H()) < Kit.pt(600)
	var fs := 18 if phone else 24
	var tl := Kit.text(title.to_upper(), fs, Color("46301a"), Game.cinzel, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(tl)
	var tw_u := tl.get_minimum_size().x / Kit.s()
	var w_px := maxf(96.0, ceilf(tw_u / (P * a)) + 72.0)
	var w := w_px * P * a; var h := 40.0 * P * a
	var x := floorf((Kit.W() - w) / 2.0)
	var y := floorf(Kit.safe[1] + Kit.pt(120)) if top < 0 else top
	var np := NinePatchRect.new(); np.texture = Game.tex("ui/dialogo/cartiglio"); np.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	np.patch_margin_left = 28; np.patch_margin_right = 28; np.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(np); move_child(np, 0)
	np.scale = Vector2.ONE * Kit.s() * P * a; np.position = Kit.uv(x, y); np.size = Vector2(w_px, 40)
	Kit.put(tl, x, y + (h - Kit.pt(fs + 10)) / 2.0, w, Kit.pt(fs + 10))
	if sub != "":
		var sl := Kit.text(sub, 16 if phone else 18, Kit.TEXT, Game.serif_i, HORIZONTAL_ALIGNMENT_CENTER)
		sl.add_theme_color_override("font_outline_color", Color("05080f")); sl.add_theme_constant_override("outline_size", 8)
		add_child(sl); Kit.put(sl, 0, y + h + 4.0 * P, Kit.W(), Kit.pt(28))
	if tw: tw.kill()
	tw = create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.3)
	if secs > 0: tw.tween_interval(secs); tw.tween_property(self, "modulate:a", 0.0, 0.6)

func hide_name() -> void:
	if tw: tw.kill()
	modulate.a = 0.0
