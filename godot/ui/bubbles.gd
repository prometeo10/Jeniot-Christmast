class_name Bubbles
extends Control
# Fumetti: nuvolette sopra la testa di chi parla, 2,5 secondi, senza fermare il gioco.
# pop(chi, testo) segue lo sprite mentre si muove. Le battute a rotazione si chiedono a next_line().
# Il Lanternaio, per copione, parla in fumetto al massimo una volta al minuto.

const SECS := 2.5
const RATE := {"lanternaio": 60.0}

var world: World
var live := {}        # sprite -> {box, until}
var last_said := {}   # chi -> istante dell'ultimo fumetto
var turns := {}       # chiave -> indice della prossima battuta

func _init(w: World) -> void:
	world = w
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

# true se il fumetto è partito (false se chi parla deve ancora aspettare il suo turno)
signal said(who: String, text: String)

func pop(s: Node3D, text: String, who := "", secs := SECS) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if RATE.has(who) and now - float(last_said.get(who, -999.0)) < RATE[who]: return false
	last_said[who] = now
	said.emit(who, text)
	if live.has(s): live[s].box.queue_free()
	var pc := PanelContainer.new()
	var sb := Game.panel_style(0.92, 0.55, 10); sb.content_margin_left = 12; sb.content_margin_right = 12
	sb.content_margin_top = 7; sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb); pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Game.label(text, 15, Game.TEXT, Game.inter)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = min(260.0, 16.0 + text.length() * 8.0)
	pc.add_child(l); add_child(pc)
	pc.modulate.a = 0; create_tween().tween_property(pc, "modulate:a", 1.0, 0.15)
	live[s] = {"box": pc, "until": now + secs, "h": _head(s)}
	return true

# altezza della testa sopra i piedi, dallo sprite
func _head(s: Node3D) -> float:
	var sp := s as Sprite3D
	if sp == null or sp.texture == null: return 1.6
	return sp.pixel_size * sp.texture.get_height() / maxi(1, sp.vframes) + 0.2

# battute a rotazione: ogni volta la successiva, poi si ricomincia
func next_line(key: String, lines: Array) -> String:
	var k: int = turns.get(key, 0)
	turns[key] = k + 1
	return lines[k % lines.size()]

func clear() -> void:
	for s in live: live[s].box.queue_free()
	live.clear()

func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for s in live.keys():
		var b: Dictionary = live[s]
		if not is_instance_valid(s) or now > b.until:
			var box: Control = b.box
			live.erase(s)
			var tw := box.create_tween(); tw.tween_property(box, "modulate:a", 0.0, 0.2); tw.tween_callback(box.queue_free)
			continue
		var p := world.to_ui((s as Node3D).global_position + Vector3(0, b.h, 0))
		var box: Control = b.box
		box.position = (p - Vector2(box.size.x / 2, box.size.y)).round()
