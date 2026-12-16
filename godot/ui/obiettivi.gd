class_name Obiettivi
extends Control
# Pannello degli obiettivi (Grafica, ui/obiettivi e stile.json -> obiettivi): in alto a sinistra sotto la lanterna,
# fondo a 9 fette che si stringe al testo. Un principale (titolo e riga d'aiuto) e al massimo due secondari.
# Un clic lo riduce ai soli titoli. Quando cambia: il vecchio si barra, poi entra il nuovo con "NUOVO OBIETTIVO".

var rows: Array = []        # [{title, help, main}]
var collapsed := false
var bg: NinePatchRect
var box: Control
var badge: Label
var t := 0.0
var badge_t := 0.0
const W := 340.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bg = NinePatchRect.new(); bg.texture = Game.tex("ui/obiettivi/pannello"); bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for m in ["patch_margin_left", "patch_margin_right", "patch_margin_top", "patch_margin_bottom"]: bg.set(m, 14)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(bg)
	box = Control.new(); box.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(box)
	badge = Kit.text("NUOVO OBIETTIVO", 10, Color("a8842e"), Game.cinzel); badge.modulate.a = 0.0; add_child(badge)
	visible = false

func _gui_input(e: InputEvent) -> void:
	if Kit.emulated(e): return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		collapsed = not collapsed; _build(); accept_event()

# title: testo dell'obiettivo; "A · B" sono due obiettivi in parallelo (il primo è il principale)
func set_goal(title: String, help: String, help2 := "") -> void:
	var nr: Array = []
	if title != "":
		var parts := title.split(" · ")
		if parts.size() == 2 and not parts[1].strip_edges().left(1).is_valid_int():
			nr = [{"title": parts[0], "help": help, "main": true}, {"title": parts[1], "help": help2, "main": false}]
		else:
			nr = [{"title": title, "help": help, "main": true}]
	var same := nr.size() == rows.size()
	if same:
		for i in nr.size(): if nr[i].title != rows[i].title: same = false
	if same:
		rows = nr; _build(); return
	var gone: Array = []
	for r in rows:
		var still := false
		for q in nr: if q.title == r.title: still = true
		if not still: gone.append(r.title)
	if not gone.is_empty() and visible:
		_strike(gone)
		await get_tree().create_timer(1.3).timeout
	rows = nr
	_build()
	if not nr.is_empty():
		badge_t = 2.0
		box.position.x -= Kit.u(12); box.modulate.a = 0.0
		var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(box, "position:x", box.position.x + Kit.u(12), 0.25); tw.parallel().tween_property(box, "modulate:a", 1.0, 0.25)

# il titolo compiuto si barra con una linea d'oro da sinistra a destra
func _strike(titles: Array) -> void:
	Audio.sfx("sfx_rintocco")
	for c in box.get_children():
		if c is Label and c.has_meta("title") and String(c.get_meta("title")) in titles:
			var ln := ColorRect.new(); ln.color = Kit.GOLD; ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var w: float = c.get_theme_font("font").get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
			ln.position = c.position + Vector2(0, c.size.y / 2.0); ln.size = Vector2(0, maxf(1.0, Kit.u(1))); box.add_child(ln)
			create_tween().tween_property(ln, "size:x", w, 0.25)

func _build() -> void:
	for c in box.get_children(): c.queue_free()
	visible = not rows.is_empty()
	if rows.is_empty(): return
	var y := 12.0
	var maxw := 0.0
	var first := true
	for r in rows:
		var main: bool = r.main
		if not first:
			var sep := ColorRect.new(); sep.color = Color("685230"); sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sep.position = Kit.uv(14, y + 7); sep.size = Kit.uv(W - 30, 1); box.add_child(sep); y += 16
		first = false
		var ic := TextureRect.new(); ic.texture = Game.tex("ui/obiettivi/icona_" + ("principale" if main else "secondario"))
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; ic.mouse_filter = Control.MOUSE_FILTER_IGNORE; box.add_child(ic)
		var tl := Kit.text(r.title, 19 if main else 14, Kit.GOLD if main else Kit.BRASS, Game.cinzel if main else Game.cinzel6)
		tl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6)); tl.add_theme_constant_override("shadow_offset_y", 1)
		tl.set_meta("title", r.title); tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var th := Kit.pt(26 if main else 19)
		Kit.place(ic, 14 if main else 17, y + (th - (18 if main else 12)) / 2.0)
		ic.size = Vector2(18, 18) if main else Vector2(12, 12)
		Kit.put(tl, 38, y, W - 52, th); box.add_child(tl)
		var tw: float = Game.cinzel.get_string_size(r.title, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.fs(19 if main else 14)).x / Kit.s()
		maxw = maxf(maxw, 38 + tw + 16)
		y += th
		if not collapsed and String(r.help) != "":
			var hl := Kit.text(r.help, 15 if main else 13, Color(Kit.TEXT, 0.85 if main else 0.7), Game.serif_i)
			hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var hh := Kit.pt(20 if main else 18)
			var hw: float = Game.serif_i.get_string_size(r.help, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.fs(15 if main else 13)).x / Kit.s()
			var lines := maxi(1, int(ceil(hw / (W - 52))))
			Kit.put(hl, 38, y, W - 52, hh * lines); box.add_child(hl)
			maxw = maxf(maxw, 38 + minf(hw, W - 52) + 16)
			y += hh * lines
		if main: y += 4
	y += 12
	var w := clampf(maxw, 180, W)
	bg.scale = Vector2.ONE * Kit.s(); bg.position = Vector2.ZERO; bg.size = Vector2(w, y)
	size = Kit.uv(w, y)
	box.position = Vector2.ZERO; box.modulate.a = 1.0
	badge.position = Kit.uv(14, -Kit.pt(14)); badge.size = Kit.uv(200, Kit.pt(14))

func _process(dt: float) -> void:
	t += dt
	if badge_t > 0.0:
		badge_t -= dt
		badge.modulate.a = clampf(minf(badge_t * 3.0, (2.0 - badge_t) * 6.0), 0.0, 1.0)
	else: badge.modulate.a = 0.0
