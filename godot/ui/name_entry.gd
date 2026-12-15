class_name NameEntry
extends Control
# "Domanda. Come ti chiami?": un campo di testo con la tastiera del telefono o dell'iPad.
# Il nome è facoltativo: Salta (o Conferma a campo vuoto) lascia "l'Apprendista". Si cambia poi dal Diario.

signal done(name: String)

var field: LineEdit

func _init(question := "Come ti chiami?") -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new(); bg.color = Color(Game.INK, 0.8); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); v.position.y = 150
	v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", 18)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH; add_child(v)
	v.add_child(Game.title(question, 24))
	field = LineEdit.new()
	field.custom_minimum_size = Vector2(380, 60)
	field.max_length = 18
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.placeholder_text = "il tuo nome"
	field.virtual_keyboard_enabled = true
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	field.add_theme_font_override("font", Game.cinzel6)
	field.add_theme_font_size_override("font_size", 24)
	field.add_theme_color_override("font_color", Game.GOLD)
	field.add_theme_color_override("font_placeholder_color", Color(Game.MUTED, 0.6))
	field.add_theme_color_override("caret_color", Game.GOLD)
	field.add_theme_stylebox_override("normal", Game.panel_style(0.9, 0.6))
	field.add_theme_stylebox_override("focus", Game.panel_style(0.9, 1.0))
	field.text_submitted.connect(func(_t): _confirm())
	var cc := CenterContainer.new(); cc.add_child(field); v.add_child(cc)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 14)
	row.add_child(Game.button("Salta", _skip, 150, 54, 18, true))
	row.add_child(Game.button("Conferma", _confirm, 200, 54, 18))
	v.add_child(row)

func _ready() -> void:
	field.text = str(Run.s.get("name", ""))
	field.grab_focus.call_deferred()

func _skip() -> void:
	field.text = ""
	_confirm()

func _confirm() -> void:
	var nm := field.text.strip_edges()
	Run.s["name"] = nm
	DisplayServer.virtual_keyboard_hide()
	done.emit(nm)
	queue_free()
