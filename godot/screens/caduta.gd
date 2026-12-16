extends Control
# Apertura a freddo: la caduta della Stella (cittadella/caduta/caduta.json v2, 30 secondi).
# Sui rintocchi si sceglie chi si è, lui o lei; poi si corre sotto l'ombra della Stella,
# raccogliendo frammenti d'oro e schivando schegge, il riflesso e i Banditori con lo stendardo.
# A 27 s l'anello d'oro si stringe: tocco (o Spazio) quando tocca la Stella. Non si perde mai:
# frammenti + presa = luce iniziale della Lanterna. Poi il titolo, Riga uno e il Canto I.
#
# L'arena è 270x480 pixel e si disegna in una SubViewport a ingrandimento intero (pixel perfetti).

const W := 270
const H := 480
const AREA := Rect2(8, 186, 254, 246)     # dove può camminare l'Apprendista
const SPEED := 120.0
const SCORE := {"perfetta": 5, "buona": 2, "mancata": 0}
const PRESA := {"perfetta": "Presa perfetta. Il vetro si incrina appena: dentro, lo Scrigno.",
	"buona": "Presa. Il vetro si incrina: dentro, lo Scrigno.",
	"mancata": "La Stella rimbalza due volte e rotola ai suoi piedi."}
const LINES := {"perfetta": "Primo giorno, e già prendi al volo. Non abituarti.",
	"buona": "Presa. Con stile discutibile, ma presa.",
	"mancata": "Non l'hai presa. In compenso non l'hai rotta."}

var box: SubViewportContainer
var view: SubViewport
var arena: Node2D
var k := 1
var ui_scale := 1.0

var phase := "scelta"     # scelta, corsa, titolo
var t := 0.0
var look := "m"
var rnd := RandomNumberGenerator.new()
var px := 135.0
var py := 400.0
var stun := 0.0
var walk := 0.0
var row := 0
var flip := false
var shards: Array = []     # [x, y, t0, hit]
var frags: Array = []      # [x, y, t0, alive]
var banners: Array = []    # [gap, y, t0, hit]
var next_shard := 2.5
var next_frag := 2.0
var next_banner := 22.0
var cop := Vector2(-80, 250)
var got := 0
var outcome := ""
var tapped := false
var move := Vector2.ZERO
var touch_id := -1
var touch_at := Vector2.ZERO
var caught_at := -10.0
var said := {}
var tex := {}

var ui: Control
var counter: Label
var quinte: Array[TextureRect] = []
var choice_box: Control
var choice_dim: ColorRect

var slot := 0
func setup(d: Dictionary) -> void: slot = int(d.get("slot", 0))

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new(); bg.color = Game.INK; bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(bg)
	rnd.seed = 4
	for n in ["arena_terrazza", "apprendista_lui_inciampo", "apprendista_lei_inciampo", "apprendista_lui_presa", "apprendista_lei_presa",
			"banditori_stendardo", "banditori_stendardo_alzato", "flash_foto", "frammento_1", "frammento_2", "hud_lanterna", "riflesso",
			"scheggia", "scheggia_avviso", "scheggia_impatto", "stella_accesa", "stella_cade_1", "stella_cade_2", "stella_cade_3",
			"stella_cade_4", "stendardo_cade_rosso"]:
		tex[n] = Game.tex("caduta/" + n)
	for n in ["apprendista_lui_sheet", "apprendista_lei_sheet", "apprendista_lui", "apprendista_lei", "scrigno_spia1"]:
		tex[n] = Game.tex(n)
	# quinte ai lati (Storto a sinistra, Curvo a destra), visibili sugli schermi larghi
	for n in ["quinta_sx", "quinta_dx"]:
		var q := TextureRect.new(); q.texture = Game.tex("caduta/" + n); q.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; q.stretch_mode = TextureRect.STRETCH_SCALE; q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(q); quinte.append(q)
	box = SubViewportContainer.new(); box.stretch = true; box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(box)
	view = SubViewport.new(); view.transparent_bg = false; box.add_child(view)
	arena = Node2D.new(); arena.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; view.add_child(arena)
	arena.draw.connect(_draw_arena)
	ui = Control.new(); ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(ui)
	counter = Game.label("", 15, Game.GOLD, Game.cinzel6, HORIZONTAL_ALIGNMENT_LEFT); ui.add_child(counter)
	get_viewport().size_changed.connect(fit)
	fit()
	show_choice()

# ingrandimento intero dell'arena, centrata; l'interfaccia resta nitida sopra
func fit() -> void:
	var vp := get_viewport()
	var sc: float = vp.get_final_transform().get_scale().x
	var phys := Vector2(vp.get_visible_rect().size) * sc
	k = maxi(1, int(floor(minf(phys.x / W, phys.y / H))))
	box.stretch_shrink = k
	box.scale = Vector2.ONE / sc
	box.size = Vector2(W, H) * k
	box.position = ((phys - box.size) / 2.0).floor() / sc
	ui_scale = k / sc
	counter.position = to_ui(Vector2(22, 9))
	place_quinte()

# parallasse lenta: le quinte scivolano di qualche pixel quando l'Apprendista si sposta
func place_quinte() -> void:
	if quinte.is_empty(): return
	var off := roundf((px - 135.0) * -0.04) * ui_scale
	for i in 2:
		var q := quinte[i]
		q.size = Vector2(400, 480) * ui_scale
		q.position = Vector2(box.position.x - q.size.x + off if i == 0 else box.position.x + W * ui_scale + off, box.position.y)

func to_ui(p: Vector2) -> Vector2:
	return box.position + p * ui_scale

func from_ui(p: Vector2) -> Vector2:
	return (p - box.position) / ui_scale

# ------------------------------------------------------------------ la scelta, sui rintocchi
func show_choice() -> void:
	var dim := ColorRect.new(); dim.color = Color(Game.INK, 0.6); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); dim.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(dim)
	choice_box = VBoxContainer.new(); var v := choice_box as VBoxContainer
	choice_dim = dim
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 20); add_child(v)
	v.add_child(Game.label("Cittadella delle Tre Torri. 17:59.", 15, Game.MUTED, Game.inter_i))
	v.add_child(Game.title("Chi sei, stasera?", 30))
	var hb := HBoxContainer.new(); hb.alignment = BoxContainer.ALIGNMENT_CENTER; hb.add_theme_constant_override("separation", 26); v.add_child(hb)
	for opt in [["m", "apprendista_lui", "Lui"], ["f", "apprendista_lei", "Lei"]]:
		var b := Button.new(); b.custom_minimum_size = Vector2(150, 210); b.flat = true
		b.add_theme_stylebox_override("normal", Game.panel_style(0.7, 0.5)); b.add_theme_stylebox_override("hover", Game.panel_style(0.8, 1.0))
		b.add_theme_stylebox_override("pressed", Game.panel_style(0.9, 1.0)); b.add_theme_stylebox_override("focus", Game.panel_style(0.7, 0.5))
		var pic := TextureRect.new(); pic.texture = tex[opt[1]]; pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); pic.offset_left = 27; pic.offset_right = -27; pic.offset_top = 16; pic.offset_bottom = -50
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(pic)
		var l := Game.title(opt[2], 18); l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); l.offset_top = -42; l.offset_bottom = -12; b.add_child(l)
		b.pressed.connect(start_run.bind(opt[0]))
		hb.add_child(b)
	v.add_child(Game.label("Un tocco e si corre.", 13, Game.MUTED, Game.inter_i))
	# i rintocchi delle sei, mentre si sceglie
	for i in 6:
		get_tree().create_timer(0.4 + i * 1.1).timeout.connect(func(): if phase == "scelta" and is_inside_tree(): Audio.sfx("sfx_rintocco"))

func start_run(l: String) -> void:
	if phase != "scelta": return
	look = l
	var tw := create_tween(); tw.tween_property(choice_box, "modulate:a", 0.0, 0.3); tw.parallel().tween_property(choice_dim, "modulate:a", 0.0, 0.3)
	tw.tween_callback(choice_box.queue_free); tw.tween_callback(choice_dim.queue_free)
	phase = "corsa"; t = 0.0
	Audio.music_once("momento_caduta")
	ui_text("18:00", Vector2(135, 140), 1.2, 26, Color("fff4d0"), Game.cinzel)

# ------------------------------------------------------------------ l'ombra vera della Stella
func shadow(tt: float) -> Vector3:   # x, y, raggio; raggio 0 = nessuna ombra
	if tt < 1.5: return Vector3.ZERO
	if tt < 7.5: var q := minf(1, (tt - 1.5) / 6); return Vector3(135 + (70 - 135) * q, 300, 26)
	if tt < 9.2: var q := minf(1, (tt - 8) / 1.2); return Vector3(70 + 130 * q, 300 + 30 * q, 24)
	if tt < 22: return Vector3(200 - 60 * minf(1, maxf(0, (tt - 15) / 7)), 330, 20)
	return Vector3(140, 345, 14)

func lifted() -> bool: return t >= 15 and t < 22 and fmod(t - 15, 2.0) < 0.7

func _process(dt: float) -> void:
	if phase != "corsa": return
	# rallenty mentre l'anello si stringe
	var step := dt * (0.5 if t >= 27 and t < 28.6 else 1.0)
	t += step
	var sh := shadow(t)
	# nascono schegge, frammenti e stendardi
	if t >= 2.5 and t < 27 and t >= next_shard:
		var sx := rnd.randi_range(20, 250); var sy := rnd.randi_range(200, 420)
		if sh.z > 0 and absf(sx - sh.x) < 20: sx = (sx + 90) % 230 + 20
		shards.append([sx, sy, t, false]); next_shard += 0.7 if t < 22 else 0.5
	if t >= 2 and t < 27 and t >= next_frag:
		frags.append([rnd.randi_range(20, 250), rnd.randi_range(200, 420), t, true]); next_frag += 1.6
	if t >= 22 and t < 27 and t >= next_banner:
		banners.append([rnd.randi_range(30, 170), rnd.randi_range(240, 420), t, false]); next_banner += 1.4
	# movimento
	var v := move
	var kv := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if kv.length() > 0.1: v = kv
	if touch_id != -1 and t < 27:
		var target := from_ui(touch_at)
		var d := target - Vector2(px, py - 10)
		v = d.normalized() if d.length() > 4 else Vector2.ZERO
	if stun > 0: stun -= step; v = Vector2.ZERO
	px = clampf(px + v.x * SPEED * step, AREA.position.x, AREA.end.x)
	py = clampf(py + v.y * SPEED * step, AREA.position.y, AREA.end.y)
	if v.length() > 0.05:
		walk += step
		if absf(v.x) > absf(v.y): row = 2; flip = v.x < 0
		else: row = 0 if v.y > 0 else 1; flip = false
	else: walk = 0
	# frammenti presi
	for q in frags:
		if q[3] and t - q[2] > 0 and t - q[2] < 3 and Vector2(q[0] - px, q[1] - (py - 10)).length() < 14:
			q[3] = false; got += 1; Audio.sfx("sfx_frammento", true)
	# schegge: quando toccano terra, chi è sotto inciampa
	for s in shards:
		var a: float = t - s[2]
		if a >= 0.95 and a < 1.2 and not s[3]:
			s[3] = true; Audio.sfx("sfx_scheggia", true)
			if absf(s[0] - px) < 10 and absf(s[1] - py) < 10 and stun <= 0: stun = 0.4
	# stendardi che cadono nel finale: si passa solo dal varco
	for b in banners:
		var a: float = t - b[2]
		if a >= 1.0 and not b[3]:
			b[3] = true
			if absf(py - b[1]) < 8 and (px < b[0] or px > b[0] + 70) and stun <= 0: stun = 0.4
	# i Banditori con lo stendardo teso: si passa sotto quando lo alzano
	if t >= 15 and t < 22.5:
		var d := Vector2(px - (cop.x + 55), py - (cop.y + 20))
		if d.length() > 1: cop += d.normalized() * minf(d.length(), 45.0 * step)
		if not lifted() and absf(px - (cop.x + 55)) < 38 and absf(py - (cop.y + 28)) < 12 and stun <= 0:
			stun = 1.0; py = minf(AREA.end.y, py + 40); caught_at = t
			Audio.sfx("sfx_foto")
			ui_text("Foto! Sorridi!", Vector2(px, py - 46), 0.9, 14, Color("fff4d0"))
			if not said.has("flash"): said["flash"] = true; ui_text("Edizione Buio! In anteprima esclusiva!", Vector2(135, 200), 1.6, 14, Color("e8c872"), Game.inter_i)
	# battute a tempo
	if t >= 8 and not said.has("ooh"): said["ooh"] = true; ui_text("Ooh!", Vector2(135, 200), 1.6, 18, Color("fff4d0"))
	if t >= 9 and not said.has("ombre"): said["ombre"] = true; ui_text("Due ombre?", Vector2(135, 186), 1.5, 15, Color("9fc4e8"), Game.inter_i)
	if t >= 27 and not said.has("anello"): said["anello"] = true; ui_text("Tocca quando l'anello stringe la Stella", Vector2(135, 186), 1.6, 14, Game.GOLD, Game.inter_i)
	# l'anello: la presa si decide qui
	if t >= 27 and t < 29 and outcome == "" and tapped:
		var rad := ring_radius()
		var inside := sh.z > 0 and absf(px - sh.x) < maxf(sh.z, 14) and absf(py - 6 - sh.y) < 12
		outcome = "mancata" if not inside else ("perfetta" if rad >= 11 and rad <= 15 else ("buona" if rad >= 16 and rad <= 22 else "mancata"))
	tapped = false
	if t >= 29 and outcome == "":
		var inside := sh.z > 0 and absf(px - sh.x) < maxf(sh.z, 14) and absf(py - 6 - sh.y) < 12
		outcome = "buona" if inside else "mancata"
	if t >= 29 and not said.has("presa"):
		said["presa"] = true
		Audio.sfx("sfx_presa_" + outcome)
		if outcome == "perfetta": ui_text("Perfetta!", Vector2(px, py - 58), 1.0, 16, Game.GOLD, Game.cinzel)
	if t >= 30: finish()
	counter.text = "%d/15" % got
	place_quinte()
	arena.queue_redraw()

func ring_radius() -> float: return 40.0 - 32.0 * minf(1.0, (t - 27.0) / 1.6)

# ------------------------------------------------------------------ disegno dell'arena (pixel)
func _draw_arena() -> void:
	var a := arena
	a.draw_texture(tex.arena_terrazza, Vector2.ZERO)
	if phase == "scelta": return
	if t < 22:
		for b in [[78, 60, Color("c8283c")], [108, 70, Color("16161d")], [160, 62, Color("c8286e")], [188, 74, Color("c8283c")]]:
			a.draw_rect(Rect2(b[0] - 6, b[1], 13, 41), b[2])
			a.draw_line(Vector2(b[0] - 6, b[1]), Vector2(b[0] + 7, b[1]), Game.GOLD)
			for yy in range(b[1] + 8, b[1] + 34, 8): a.draw_line(Vector2(b[0] - 3, yy), Vector2(b[0] + 4, yy), Game.GOLD)
	var sh := shadow(t)
	if sh.z > 0:
		var r := sh.z; var pul := int(2 * absf(sin(t * 6)))
		_ellipse(Vector2(sh.x, sh.y), r, r / 2, Color(0.02, 0.03, 0.06, 0.55), true)
		_ellipse(Vector2(sh.x, sh.y), r + pul, r / 2 + pul / 2.0, Color(Game.GOLD, 0.86), false)
	if t >= 9 and t < 15:   # il riflesso: ombra falsa, a specchio, senza anello d'oro
		var al := 1.0 if t < 14.4 else (15 - t) / 0.6
		a.draw_texture(tex.riflesso, Vector2(int(W - sh.x) - 32, int(sh.y) - 16), Color(1, 1, 1, al))
	for q in frags:
		var ag: float = t - q[2]
		if q[3] and ag > 0 and ag < 3 and not (ag > 2.4 and int(t * 10) % 2):
			a.draw_texture(tex["frammento_%d" % (1 + int(t * 10) % 2)], Vector2(q[0] - 4, q[1] - 14))
	for s in shards:
		var ag: float = t - s[2]
		if ag < 0.6:
			if int(ag * 10) % 2 == 0: a.draw_texture(tex.scheggia_avviso, Vector2(s[0] - 5, s[1] - 3))
		elif ag < 0.95: a.draw_texture(tex.scheggia, Vector2(s[0] - 4, int(s[1] - 120 * (1 - (ag - 0.6) / 0.35)) - 14))
		elif ag < 1.2: a.draw_texture(tex.scheggia_impatto, Vector2(s[0] - 8, s[1] - 5))
	for b in banners:
		var ag: float = t - b[2]
		if ag < 0.7:
			var c := Color(Game.GOLD, 0.67) if int(ag * 10) % 2 else Color(0.78, 0.16, 0.24, 0.47)
			for seg in [[8, b[0]], [b[0] + 70, 262]]: a.draw_rect(Rect2(seg[0], b[1] - 4, seg[1] - seg[0], 8), c, false)
		elif ag < 1.6:
			var q := minf(1, (ag - 0.7) / 0.3)
			for x0 in range(8, b[0] - 40, 56) + range(b[0] + 70, 222, 56): a.draw_texture(tex.stendardo_cade_rosso, Vector2(x0, int(b[1] - 80 * (1 - q)) - 7))
	if t >= 15 and t < 22.5:
		a.draw_texture(tex.banditori_stendardo_alzato if lifted() else tex.banditori_stendardo, cop.floor())
	if t - caught_at < 0.6: a.draw_texture(tex.flash_foto, Vector2(int(px) - 20, int(py) - 40))
	# la Stella: accesa sui rintocchi, poi cade sopra la sua ombra
	if t < 1.2:
		a.draw_texture(tex.stella_accesa if (t < 0.6 or int(t * 20) % 2) else tex.stella_cade_1, Vector2(119, 3))
	elif sh.z > 0 and t < 29:
		var hgt := maxf(0, 1 - (t - 1.2) / 27.8); var sy := int(sh.y - 30 - hgt * 360)
		var fr := 1 + int(t * 10) % 4
		if sy > -30: a.draw_texture(tex["stella_cade_%d" % fr], Vector2(int(sh.x) - 16, sy))
		if t >= 9 and t < 15: a.draw_texture_rect(tex["stella_cade_%d" % (1 + (fr + 1) % 4)], Rect2(int(W - sh.x) - 12, sy + 40, 24, 24), false)
	if t >= 27 and t < 29 and sh.z > 0:
		var rad := ring_radius()
		a.draw_arc(Vector2(sh.x, sh.y - 14), rad, 0, TAU, 48, Game.GOLD, 2.0)
	# l'Apprendista
	var inside := sh.z > 0 and absf(px - sh.x) < maxf(sh.z, 14) and absf(py - 6 - sh.y) < 12
	var base := "apprendista_lei" if look == "f" else "apprendista_lui"
	if t >= 27 and inside: a.draw_texture(tex[base + "_presa"], Vector2(int(px) - 12, int(py) - 30))
	elif stun > 0: a.draw_texture(tex[base + "_inciampo"], Vector2(int(px) - 12, int(py) - 30))
	else:
		var sheet: Texture2D = tex[base + "_sheet"]
		var col := (2 + int(walk * 8) % 4) if walk > 0 else int(t * 2) % 2
		var dst := Rect2(int(px) - 12, int(py) - 30, 24, 32)
		if flip: dst = Rect2(int(px) + 12, int(py) - 30, -24, 32)
		a.draw_texture_rect_region(sheet, dst, Rect2(col * 24, row * 32, 24, 32))
	if t >= 29 and outcome != "mancata": a.draw_texture(tex.stella_cade_1, Vector2(int(px) - 16, int(py) - 50))
	a.draw_texture(tex.hud_lanterna, Vector2(8, 8))

func _ellipse(c: Vector2, rx: float, ry: float, col: Color, filled: bool) -> void:
	var pts := PackedVector2Array()
	for i in (32 if filled else 33): pts.append(c + Vector2(cos(i * TAU / 32) * rx, sin(i * TAU / 32) * ry))
	if filled: arena.draw_colored_polygon(pts, col)
	else: arena.draw_polyline(pts, col, 1.0)

# scritte nitide sopra l'arena, che svaniscono da sole
func ui_text(text: String, at: Vector2, secs: float, size_px: int, col: Color, font: Font = null) -> void:
	var l := Game.label(text, size_px, col, font if font else Game.inter6)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8)); l.add_theme_constant_override("shadow_offset_y", 2)
	ui.add_child(l)
	l.reset_size()
	l.position = (to_ui(at) - l.size / 2).round()
	var tw := l.create_tween(); tw.tween_interval(secs); tw.tween_property(l, "modulate:a", 0.0, 0.3); tw.tween_callback(l.queue_free)

# ------------------------------------------------------------------ fine: luce, titolo, Riga uno
func finish() -> void:
	phase = "titolo"
	var luce: int = got + int(SCORE.get(outcome, 0))
	Run.new_game(slot, look)
	Run.s["luce"] = luce
	Run.s["fiamma"] = 1 + luce / 4
	Run.s["presa"] = outcome
	Run.save()
	var ov := ColorRect.new(); ov.color = Color(Game.INK, 0.0); ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(ov)
	var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 16); v.modulate.a = 0; add_child(v)
	var pic := TextureRect.new(); pic.texture = tex.scrigno_spia1; pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.custom_minimum_size = Vector2(144, 108); pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.add_child(pic)
	v.add_child(Game.label(PRESA[outcome], 15, Color("cfd8e3"), Game.inter_i))
	v.add_child(Game.title("Missione Vigilia", 44))
	var lt := Game.label("Luce raccolta: %d  ·  la Lanterna parte con %d tacche" % [luce, Run.s.fiamma], 14, Game.MUTED, Game.inter)
	v.add_child(lt)
	var tw := create_tween()
	tw.tween_property(ov, "color:a", 0.75, 0.8)
	tw.parallel().tween_property(v, "modulate:a", 1.0, 1.0)
	tw.tween_interval(3.2)
	tw.tween_property(v, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func():
		var r := Riga.new(1); add_child(r)
		r.finished.connect(func(): Game.go("res://screens/canto1.gd", {"dalla_caduta": true, "presa": outcome})))

# ------------------------------------------------------------------ comandi
func _input(e: InputEvent) -> void:
	if phase == "scelta" and e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_LEFT: start_run("m")
		elif e.keycode == KEY_RIGHT: start_run("f")
	if phase != "corsa": return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER, KEY_E]:
		tapped = true
	if e is InputEventScreenTouch:
		if e.pressed:
			if t >= 27: tapped = true
			elif touch_id == -1: touch_id = e.index; touch_at = e.position
		elif e.index == touch_id: touch_id = -1
	elif e is InputEventScreenDrag and e.index == touch_id:
		touch_at = e.position
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		if e.pressed:
			if t >= 27: tapped = true
			else: touch_id = 99; touch_at = e.position
		else: touch_id = -1
	elif e is InputEventMouseMotion and touch_id == 99:
		touch_at = e.position

# ------------------------------------------------------------------ banco di prova (solo con ?banco)
var _js_cb
func _enter_tree() -> void:
	if OS.has_feature("web") and str(JavaScriptBridge.eval("location.search")).contains("banco"):
		_js_cb = JavaScriptBridge.create_callback(func(_a):
			var sh := shadow(t)
			JavaScriptBridge.get_interface("window").gcad = JSON.stringify({"phase": phase, "t": snappedf(t, 0.01), "px": px, "py": py,
				"sx": sh.x, "sy": sh.y, "got": got, "outcome": outcome, "ring": ring_radius() if t >= 27 else 0.0, "inside": absf(px - sh.x) < maxf(sh.z, 14) and absf(py - 6 - sh.y) < 12, "tapped": tapped,
				"frags": frags.filter(func(q): return q[3] and t - q[2] > 0 and t - q[2] < 3).map(func(q): return [q[0], q[1]])}))
		JavaScriptBridge.get_interface("window").gcadtest = _js_cb
