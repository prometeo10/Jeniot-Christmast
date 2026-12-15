extends Control
# Titolo: Continua, Nuova partita, scelta dello slot.

var slots_box: VBoxContainer
var main_box: VBoxContainer
var armed := -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Snow.new())
	var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18); add_child(v)
	var star := TextureRect.new(); star.texture = Game.tex("stella_caduta"); star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	star.custom_minimum_size = Vector2(160, 144); star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.add_child(star)
	v.add_child(Game.title("Missione Vigilia", 46))
	v.add_child(Game.label("Un viaggio dalla Cittadella alla Forgia, prima di mezzanotte.", 16, Game.MUTED, Game.inter_i))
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
		if Run.slot_data(i).is_empty(): Game.go("res://screens/caduta.gd", {"slot": i}); return
	main_box.visible = false; slots_box.visible = true; _fill_slots()

func _fill_slots() -> void:
	for c in slots_box.get_children(): c.queue_free()
	slots_box.add_child(Game.label("Gli slot sono pieni: quale viaggio sovrascrivo?", 16, Game.MUTED, Game.inter_i))
	for i in Run.SLOTS:
		var d := Run.slot_data(i)
		var t := "Slot %d · vuoto" % (i + 1)
		if not d.is_empty(): t = "Slot %d · Canto %s, livello %d" % [i + 1, _roman(int(d.get("chapter", 1))), Party.level_for(int(d.get("xp", 0)))]
		if armed == i: t = "Tocca di nuovo per sovrascrivere"
		slots_box.add_child(_center(Game.button(t, func(): _pick(i), 360, 58, 15, d.is_empty() == false and armed != i)))
	slots_box.add_child(_center(Game.button("Indietro", func(): slots_box.visible = false; main_box.visible = true; armed = -1, 200, 50, 16, true)))

func _pick(i: int) -> void:
	if not Run.slot_data(i).is_empty() and armed != i:
		armed = i; _fill_slots(); return
	Game.go("res://screens/caduta.gd", {"slot": i})

func _resume(i: int) -> void:
	if Run.load_slot(i): Game.go("res://screens/canto1.gd")
