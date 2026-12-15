extends Control
# "Chi sei, stasera?": l'Apprendista, lui o lei. È l'unica scelta iniziale.

var slot := 0

func setup(d: Dictionary) -> void: slot = d.get("slot", 0)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Snow.new())
	var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 26); add_child(v)
	v.add_child(Game.title("Chi sei, stasera?", 32))
	v.add_child(Game.label("L'Apprendista della Compagnia della Lanterna. Primo giorno.", 15, Game.MUTED, Game.inter_i))
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 30); v.add_child(row)
	for opt in [["m", "Lui", "apprendista_lui"], ["f", "Lei", "apprendista_lei"]]:
		var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 12)
		var b := Button.new(); b.custom_minimum_size = Vector2(180, 240)
		b.add_theme_stylebox_override("normal", Game.panel_style(0.5, 0.4)); b.add_theme_stylebox_override("hover", Game.panel_style(0.8, 1.0))
		b.add_theme_stylebox_override("pressed", Game.panel_style(0.8, 1.0)); b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var pic := TextureRect.new(); pic.texture = Game.tex(opt[2]); pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); pic.offset_left = 20; pic.offset_right = -20; pic.offset_top = 20; pic.offset_bottom = -20
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(pic)
		b.pressed.connect(func(): _go(opt[0]))
		col.add_child(b); col.add_child(Game.title(opt[1], 22))
		row.add_child(col)

func _go(look: String) -> void:
	Run.new_game(slot, look)
	Game.go("res://screens/canto1.gd")

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		if e.keycode == KEY_LEFT: _go("m")
		elif e.keycode == KEY_RIGHT: _go("f")
