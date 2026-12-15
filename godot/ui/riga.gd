class_name Riga
extends Control
# "Riga uno.", "Riga due.": la festa si abbassa, oltre la pianura si accendono n luci
# e accanto all'ultima compare il testo, una lettera alla volta, con un tasto lontano. Quattro secondi, nessun tocco.

signal finished

const WORDS := ["uno", "due", "tre", "quattro", "cinque"]
var n := 1
var lbl: Label
var lights: Array[ColorRect] = []
var t := 0.0
var text := ""

func _init(count: int) -> void:
	n = clampi(count, 1, 5)
	text = "Riga %s." % WORDS[n - 1]
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # nessun tocco passa al gioco mentre scorre

func _ready() -> void:
	var sky := TextureRect.new(); sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var gt := GradientTexture2D.new(); var gr := Gradient.new()
	gr.set_color(0, Color("05080f")); gr.set_color(1, Color("101a30"))
	gt.gradient = gr; gt.fill_from = Vector2(0, 0.2); gt.fill_to = Vector2(0, 0.62)
	sky.texture = gt; sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; sky.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(sky)
	var plain := ColorRect.new(); plain.color = Color("04060b"); plain.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(plain)
	plain.anchor_left = 0; plain.anchor_right = 1; plain.anchor_top = 0.62; plain.anchor_bottom = 1
	for k in n:
		var d := ColorRect.new(); d.color = Color("ffd98a"); d.size = Vector2(4, 4); d.modulate.a = 1.0 if k < n - 1 else 0.0
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(d); lights.append(d)
	lbl = Game.label("", 15, Color("e8c872"), Game.inter_i, HORIZONTAL_ALIGNMENT_LEFT); add_child(lbl)
	modulate.a = 0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.6)

func _process(dt: float) -> void:
	t += dt
	var horizon := size.y * 0.62
	for k in lights.size():
		# le luci già accese restano dove erano; la nuova è più lontana, verso destra
		lights[k].position = Vector2(size.x * (0.42 + 0.06 * k), horizon - 6).round()
	var last := lights[-1]
	if t > 1.0: last.modulate.a = minf(1.0, (t - 1.0) * 2.0) * (0.85 + 0.15 * sin(t * 9.0))
	lbl.position = last.position + Vector2(12, -9)
	var shown := clampi(int((t - 1.6) * 6.0), 0, text.length())
	if shown > lbl.text.length():
		Audio.sfx("sfx_tocco")   # in attesa del tasto di macchina da scrivere dal sonoro
		lbl.text = text.substr(0, shown)
	if t > 4.6 and not is_queued_for_deletion():
		set_process(false)
		var tw := create_tween(); tw.tween_property(self, "modulate:a", 0.0, 0.6)
		tw.tween_callback(func(): finished.emit(); queue_free())
