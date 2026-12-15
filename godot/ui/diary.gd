class_name Diary
extends Control
# Il Diario: livello, Compagnia (tocca per scegliere chi guida), ultime pagine, salvataggio.

signal closed
signal quit

var is_open := false
var card: Panel
var content: VBoxContainer

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var bg := ColorRect.new(); bg.color = Color(Game.INK, 0.86); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)
	card = Panel.new(); card.add_theme_stylebox_override("panel", Game.panel_style(0.95, 0.6)); add_child(card)
	content = VBoxContainer.new(); content.add_theme_constant_override("separation", 10); card.add_child(content)
	resized.connect(_layout)

func _layout() -> void:
	var w: float = min(size.x - 40, 620)
	card.size = Vector2(w, size.y - 120); card.position = Vector2((size.x - w) / 2, 60)
	content.position = Vector2(28, 24); content.size = Vector2(w - 56, card.size.y - 48)

func show_diary() -> void:
	is_open = true; visible = true
	_layout(); rebuild()

func hide_diary() -> void:
	is_open = false; visible = false
	closed.emit()

func rebuild() -> void:
	for c in content.get_children(): c.queue_free()
	content.add_child(Game.title("Diario", 28))
	var lv := Run.level(); var xp := int(Run.s.xp)
	content.add_child(Game.label("Livello %d · %d esperienza · prossimo a %d" % [lv, xp, Party.next_at(xp)], 15, Game.MUTED))
	content.add_child(_sep("La Compagnia"))
	for id in Run.party:
		var h: Dictionary = Party.HEROES[id]
		var b := Game.button("%s   ·   %s%s" % [h.short, h.field.name, "   ·   IN USO" if id == Run.active else ""], _pick.bind(id), 400, 50, 16, id != Run.active)
		content.add_child(b)
	content.add_child(_sep("Le ultime pagine"))
	var j: Array = Run.s.journal
	for k in range(max(0, j.size() - 5), j.size()):
		var l := Game.label(j[k].text, 14, Game.TEXT, Game.inter_i, HORIZONTAL_ALIGNMENT_LEFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = card.size.x - 56
		content.add_child(l)
	if j.is_empty(): content.add_child(Game.label("Ancora nessuna pagina.", 14, Game.MUTED, Game.inter_i))
	var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; content.add_child(sp)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 12)
	row.add_child(Game.button("Riprendi", hide_diary, 170, 54, 18))
	row.add_child(Game.button("Salva ed esci", func(): Run.save(); is_open = false; quit.emit(), 210, 54, 18, true))
	content.add_child(row)

func _sep(t: String) -> Label:
	var l := Game.title(t.to_upper(), 14); l.add_theme_constant_override("shadow_offset_y", 0); return l

func _pick(id: String) -> void:
	Run.set_active(id); rebuild()

func _unhandled_input(e: InputEvent) -> void:
	if is_open and e is InputEventKey and e.pressed and e.keycode in [KEY_ESCAPE, KEY_I, KEY_TAB]:
		hide_diary(); get_viewport().set_input_as_handled()
