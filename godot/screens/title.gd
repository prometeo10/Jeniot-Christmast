extends Control
# Titolo: Continua, Nuova partita, scelta dello slot.

var slots_box: VBoxContainer
var main_box: VBoxContainer
var armed := -1
var star_glow: TextureRect
var tt := 0.0

func _process(dt: float) -> void:
	tt += dt
	if star_glow: star_glow.modulate.a = 0.75 + 0.25 * sin(tt * 1.6)

# ingrandimento intero in pixel fisici: ogni pixel della Stella diventa un quadrato di m*n pixel
func _scaled(img: Image, m: int) -> Texture2D:
	var c := img.duplicate(); c.resize(img.get_width() * m, img.get_height() * m, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(c)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Snow.new())
	var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18); add_child(v)
	Kit.measure(get_viewport())
	# la Stella col suo Scrigno nel cuore, acceso (non più un buco nero), a scala intera
	var img: Image = Game.tex("stella_caduta").get_image(); img.decompress()
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and c.get_luminance() < 0.12: img.set_pixel(x, y, Kit.GOLD_HI if (x + y) % 3 else Kit.GOLD)
	star_glow = TextureRect.new()
	var gt := GradientTexture2D.new(); gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1, 0.5)
	var gr := Gradient.new(); gr.set_color(0, Color(Kit.GOLD, 0.35)); gr.set_color(1, Color(Kit.GOLD, 0.0)); gt.gradient = gr
	star_glow.texture = gt; star_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; star_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var star := TextureRect.new(); star.texture = ImageTexture.create_from_image(img); star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	star.custom_minimum_size = Kit.uv(40 * 3, 36 * 3); star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; star.stretch_mode = TextureRect.STRETCH_SCALE
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder := CenterContainer.new(); holder.add_child(star); v.add_child(holder)
	star.add_child(star_glow); star.move_child(star_glow, 0); star_glow.show_behind_parent = true
	star_glow.size = Kit.uv(40 * 3, 36 * 3) * 2.2; star_glow.position = -Kit.uv(40 * 3, 36 * 3) * 0.6
	var tl := Kit.text("Missione Vigilia", 30, Kit.GOLD, Game.cinzel, HORIZONTAL_ALIGNMENT_CENTER)
	tl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7)); tl.add_theme_constant_override("shadow_offset_y", 2); v.add_child(tl)
	var sub := Kit.text("Un viaggio dalla Cittadella alla Forgia, prima di mezzanotte.", 16, Kit.BRASS, Game.serif_i, HORIZONTAL_ALIGNMENT_CENTER)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(sub)
	var sp := Control.new(); sp.custom_minimum_size.y = 40; v.add_child(sp)
	main_box = VBoxContainer.new(); main_box.alignment = BoxContainer.ALIGNMENT_CENTER; main_box.add_theme_constant_override("separation", 14); v.add_child(main_box)
	slots_box = VBoxContainer.new(); slots_box.alignment = BoxContainer.ALIGNMENT_CENTER; slots_box.add_theme_constant_override("separation", 12); slots_box.visible = false; v.add_child(slots_box)
	var last := int(Game.settings.get("last_slot", -1))
	if last >= 0 and not Run.slot_data(last).is_empty():
		var d := Run.slot_data(last)
		main_box.add_child(_center(Game.button("Continua · Canto %s" % _roman(int(d.get("chapter", 1))), func(): _resume(last), 340)))
	main_box.add_child(_center(Game.button("Nuova partita", _show_slots, 340, 62, 22, last >= 0)))

func _center(c: Control) -> CenterContainer:
	var cc := CenterContainer.new(); cc.add_child(c); return cc

func _roman(n: int) -> String: return ["I", "II", "III", "IV", "V"][clamp(n - 1, 0, 4)]

# Nuova partita porta dritto alla caduta nel primo slot libero; la scelta dello slot
# compare solo quando sono tutti occupati
func _show_slots() -> void:
	for i in Run.SLOTS:
		if Run.slot_data(i).is_empty(): Game.go("res://screens/apertura.gd", {"slot": i}); return
	main_box.visible = false; slots_box.visible = true; _fill_slots()

func _fill_slots() -> void:
	for c in slots_box.get_children(): c.queue_free()
	slots_box.add_child(Game.label("Gli slot sono pieni: quale viaggio sovrascrivo?", 16, Game.MUTED, Game.inter_i))
	for i in Run.SLOTS:
		var d := Run.slot_data(i)
		var t := "Slot %d · vuoto" % (i + 1)
		if not d.is_empty(): t = "Slot %d · Canto %s, livello %d" % [i + 1, _roman(int(d.get("chapter", 1))), Party.level_for(int(d.get("xp", 0)))]
		if armed == i: t = "Clicca di nuovo per sovrascrivere"
		slots_box.add_child(_center(Game.button(t, func(): _pick(i), 360, 58, 15, d.is_empty() == false and armed != i)))
	slots_box.add_child(_center(Game.button("Indietro", func(): slots_box.visible = false; main_box.visible = true; armed = -1, 200, 50, 16, true)))

func _pick(i: int) -> void:
	if not Run.slot_data(i).is_empty() and armed != i:
		armed = i; _fill_slots(); return
	Game.go("res://screens/apertura.gd", {"slot": i})

func _resume(i: int) -> void:
	if Run.load_slot(i): Game.go("res://screens/canto1.gd")
