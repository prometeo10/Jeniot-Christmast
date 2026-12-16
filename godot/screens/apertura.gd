extends Control
# L'apertura del gioco (F1 + F7, Marco 16/12): una scena non giocabile, tutta in primi piani.
# (a) cartiglio «Vigilia, 17:59»; (b) la Stella brilla, sfarfalla, si spegne e cade, mentre la folla non alza
# gli occhi; lo Scrigno rotola fra la folla e si ferma davanti all'Apprendista; (c) «Chi sei, stasera?», lui o lei;
# (d) l'Apprendista raccoglie lo Scrigno e arriva il Lanternaio (copione v15, dialoghi/intro-canto-1-motore.md): lo affida all'Apprendista, poi un menu
# di domande; la lanterna resta sua, lo Scrigno si illumina da dentro con la luce della Stella in campo e controcampo,
# con le inquadrature sulle Tre Torri e il loro nome nel cartiglio; Riga uno; (e) il Canto I, sulla Terrazza.
# Si va avanti con un tocco (o Spazio). «Salta» prima della scelta porta solo alla scelta; nella scena del Lanternaio porta al gioco (con «Saltate pure»).
# I primi piani sono della Grafica (assets/intro/): ogni inquadratura in tre formati, 16:9, telefono in verticale
# e quadrato; si prende quello più vicino alla forma dello schermo e lo si ingrandisce a scala intera finché copre.
# Musica: momento_stella (20 s: brilla fino a 6,7, tremola fino a 10, si spegne verso 12, cade 13,3-16,7),
# momento_scelta_eroe in attesa della scelta, momento_lanternaio (poi la sua coda) per la scena del Lanternaio.

const CARD_1 := "Vigilia, 17:59. Nella Cittadella delle Tre Torri tutti corrono."

var slot := 0
var phase := "storia"     # storia, stella, storia2, scelta, scrigno, lanternaio, via
var t := 0.0              # tempo della fase
var bg: ColorRect
var shot_r: TextureRect   # il primo piano a pieno schermo
var stage: Control        # cartigli, scelta, didascalie
var bars: Array = []      # le bande nere della scena del Lanternaio
var tower: Cartiglio      # il cartiglio col nome della torre
var skip_btn: Button
var shot := ""
var dlg: DialogueBox
var look := "m"
var skipped := false

func setup(d: Dictionary) -> void: slot = int(d.get("slot", 0))

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Kit.measure(get_viewport())
	bg = ColorRect.new(); bg.color = Color("05080f"); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(bg)
	shot_r = TextureRect.new(); shot_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shot_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; shot_r.stretch_mode = TextureRect.STRETCH_SCALE
	shot_r.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(shot_r)
	add_child(Snow.new()); move_child(shot_r, -1)   # Snow disegna anche il cielo: il primo piano va sopra
	for k in 2:
		var b := ColorRect.new(); b.color = Color.BLACK; b.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.visible = false
		add_child(b); bars.append(b)
	stage = Control.new(); stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); stage.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(stage)
	tower = Cartiglio.new(); add_child(tower)
	dlg = DialogueBox.new(); add_child(dlg)
	dlg.spoke.connect(_on_line)
	skip_btn = Kit.button("Salta", skip, 110, 44, 15); add_child(skip_btn)
	get_viewport().size_changed.connect(_layout)
	_layout()
	Audio.music("momento_scelta_eroe")   # l'attesa mentre si legge il primo cartiglio
	show_card(CARD_1, true)

func _layout() -> void:
	Kit.measure(get_viewport())
	skip_btn.position = Kit.uv(Kit.W() - Kit.safe[2] - 16 - 110, Kit.safe[1] + 12)
	_fit_shot()
	var vp := Kit.uv(Kit.W(), Kit.H())
	var bh := floorf(vp.y * 0.09)
	bars[0].position = Vector2.ZERO; bars[0].size = Vector2(vp.x, bh)
	bars[1].position = Vector2(0, vp.y - bh); bars[1].size = Vector2(vp.x, bh)

# ------------------------------------------------------------------ i primi piani
# il formato più vicino alla forma dello schermo: 16:9, telefono in verticale o quadrato
func _format() -> String:
	var vp := Kit.uv(Kit.W(), Kit.H())
	var a := vp.x / maxf(1.0, vp.y)
	if a >= 1.4: return "169"
	if a <= 0.75: return "tel"
	return "320"

func set_shot(s: String, fade := true) -> void:
	if s == shot: return
	shot = s
	if s == "":
		shot_r.texture = null; bg.color = Color("05080f"); return
	var tx := Game.tex("intro/%s_%s" % [s, _format()])
	if tx == null: tx = Game.tex("intro/%s_169" % s)
	shot_r.texture = tx
	_fit_shot()
	if fade:
		shot_r.modulate.a = 0.0
		create_tween().tween_property(shot_r, "modulate:a", 1.0, 0.25)
	else: shot_r.modulate.a = 1.0

# scala intera, mai pixel stirati (regola della Grafica): se ingrandendo di un passo si taglia poco (fino al 12%
# per lato) si copre tutto lo schermo, altrimenti si sta dentro e le bande prendono il colore del cielo del disegno
func _fit_shot() -> void:
	if shot_r == null or shot_r.texture == null: return
	var vp := Kit.uv(Kit.W(), Kit.H())
	var tw := float(shot_r.texture.get_width()); var th := float(shot_r.texture.get_height())
	var k := maxf(1.0, floorf(minf(vp.x / tw, vp.y / th)))
	if tw * (k + 1.0) <= vp.x * 1.24 and th * (k + 1.0) <= vp.y * 1.24: k += 1.0
	shot_r.size = Vector2(tw, th) * k
	shot_r.position = ((vp - shot_r.size) / 2.0).floor()
	var img := shot_r.texture.get_image()
	if img:
		if img.is_compressed(): img.decompress()
		bg.color = img.get_pixel(0, 0)

# ------------------------------------------------------------------ cartigli di storia
func show_card(text: String, hint: bool) -> void:
	clear_stage()
	var W := Kit.W(); var H := Kit.H()
	var w := minf(Kit.pt(720), W - 32.0)
	var l := Kit.text(text, 28, Kit.TEXT, Game.serif_i, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stage.add_child(l)
	l.size = Kit.uv(w - 64, 10)
	var lines := maxi(1, l.get_line_count())
	var h := 56.0 + Kit.pt(40) * lines
	var x := floorf((W - w) / 2.0); var y := floorf((H - h) / 2.0)
	var panel := Kit.nine("pannello_brunito"); stage.add_child(panel); stage.move_child(panel, 0)
	Kit.place(panel, x, y, w, h)
	Kit.put(l, x + 32, y + 28, w - 64, h - 56)
	if hint:
		var hl := Kit.text("clicca per andare avanti", 16, Kit.HINT, Game.serif_i, HORIZONTAL_ALIGNMENT_CENTER)
		stage.add_child(hl); Kit.put(hl, x, y + h + 14, w, Kit.pt(18))
	stage.modulate.a = 0.0; create_tween().tween_property(stage, "modulate:a", 1.0, 0.4)
	t = 0.0

func clear_stage() -> void:
	for c in stage.get_children(): c.queue_free()

func caption(text: String) -> void:
	clear_stage()
	var W := Kit.W(); var H := Kit.H()
	var l := Kit.text(text, 26, Kit.TEXT, Game.serif_i, HORIZONTAL_ALIGNMENT_CENTER); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_outline_color", Color("05080f")); l.add_theme_constant_override("outline_size", 6)
	stage.add_child(l); Kit.put(l, 24, H - Kit.pt(120) - Kit.safe[3], W - 48, Kit.pt(80))
	l.modulate.a = 0.0; create_tween().tween_property(l, "modulate:a", 1.0, 0.4)

var last_tap := 0
func next() -> void:
	# un tocco arriva anche come clic emulato: uno solo ogni 300 ms
	if Time.get_ticks_msec() - last_tap < 300: return
	last_tap = Time.get_ticks_msec()
	match phase:
		"storia": start_star()
		"stella":
			# un tocco durante la Stella salta alla caduta, senza perdere la scena intera
			if t < 13.3: t = 13.3; Audio.music("momento_stella", false, 13.3)
			else: after_star()
		"storia2": to_choice()
		"rotola": to_scrigno()
		"scrigno": start_lanternaio()

# ------------------------------------------------------------------ (b) la Stella, in primi piani
var waiting_audio := false
func start_star() -> void:
	clear_stage()
	# il montaggio va a tempo di musica: se il primo pacchetto audio non è ancora arrivato, lo si aspetta (al massimo 6 s)
	if not Audio.ready_for("momento_stella") and not waiting_audio:
		waiting_audio = true
		var t0 := Time.get_ticks_msec()
		while not Audio.ready_for("momento_stella") and Time.get_ticks_msec() - t0 < 6000:
			await get_tree().create_timer(0.2).timeout
	if phase != "storia": return
	phase = "stella"; t = 0.0
	Audio.music_once("momento_stella")

func after_star() -> void:
	if phase != "stella": return
	phase = "storia2"
	to_choice()   # niente più cartiglio delle mani piene (Marco, 16/12 16:54)

func _process(dt: float) -> void:
	t += dt
	if phase == "scrigno": shot_r.modulate = Color.WHITE * (1.0 + 0.22 * maxf(0.0, sin(t * 3.2))); shot_r.modulate.a = 1.0
	if phase == "stella":
		# montaggio sui tempi della musica (sequenza della Grafica, leggimi.json intro_primi_piani):
		# la Stella brilla, sfarfalla, la luce si stringe al centro, il guscio vuoto cade e incrina il vetro,
		# Terrazza in festa, la Stella sfarfalla e si spegne, il guscio cade, lo Scrigno fra le schegge, poi rotola fra la folla
		# racconto in 6 quadri (storia, approvato da Marco 16/12 12:09; leggimi.json intro_primi_piani_2026_12_16)
		if t < 4.0: set_shot("a1_terrazza_festa")
		elif t < 8.0: set_shot("01_stella_accesa")
		elif t < 10.3: set_shot("01_stella_sfarfalla" if int(t * 2.4) % 2 == 0 else "01_stella_accesa")
		elif t < 12.4: set_shot("01_stella_raccoglie")
		elif t < 13.3: set_shot("01_stella_spenta")
		elif t < 15.0: set_shot("02_caduta_0")
		elif t < 16.7:
			if shot != "02_caduta_1": Audio.sfx("sfx_tocco")
			set_shot("02_caduta_1")
		elif t < 18.7: set_shot("04_scrigno")
		else: after_star()
	elif phase == "rotola":
		# lo Scrigno rotola fra i piedi di chi corre e si ferma davanti all'Apprendista (Grafica, scrigno_fra_i_piedi)
		if t < 2.4: set_shot("a7_piedi_%d" % (int(t / 0.6) % 2), false)
		elif t < 3.6: set_shot("a8_si_ferma_" + me_lk())
		else: to_scrigno()
	elif phase == "storia2" and t > 4.0: to_choice()

# ------------------------------------------------------------------ (c) lui o lei
func to_choice() -> void:
	if phase in ["scelta", "rotola", "scrigno", "lanternaio", "via"]: return
	phase = "scelta"
	set_shot("")
	Audio.music("momento_scelta_eroe")
	clear_stage()
	var W := Kit.W(); var H := Kit.H()
	var title := Kit.text("Chi sei, stasera?", 30, Kit.GOLD, Game.cinzel, HORIZONTAL_ALIGNMENT_CENTER)
	stage.add_child(title)
	var k := clampi(int(floor(minf(W / 2.0 - 40.0, H * 0.45) / 64.0)), 1, 4)
	var cw := 64.0 * k + 32.0; var ch := 64.0 * k + Kit.pt(52) + 24.0
	var gap := 32.0
	var y0 := floorf((H - ch) / 2.0 + Kit.pt(20))
	Kit.put(title, 0, y0 - Kit.pt(64), W, Kit.pt(44))
	var x0 := floorf((W - cw * 2 - gap) / 2.0)
	for i in 2:
		var opt: Array = [["m", "apprendista_lui", "Lui"], ["f", "apprendista_lei", "Lei"]][i]
		var b := Kit.button(opt[2], pick.bind(opt[0]), cw, ch, 20)
		b.name = "scelta_" + opt[0]
		stage.add_child(b); b.position = Kit.uv(x0 + i * (cw + gap), y0)
		var lbl: Label = b.get_node("lbl"); lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		lbl.position = Kit.uv(0, ch - Kit.pt(48)); lbl.size = Kit.uv(cw, Kit.pt(40))
		var at := AtlasTexture.new(); at.atlas = Game.tex("ui/ritratti/%s_64" % opt[1]); at.region = Rect2(0, 0, 64, 64)
		var p := TextureRect.new(); p.texture = at; p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; p.stretch_mode = TextureRect.STRETCH_SCALE; p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(p); Kit.place(p, 16, 14, 64 * k, 64 * k)
	stage.modulate.a = 0.0; create_tween().tween_property(stage, "modulate:a", 1.0, 0.4)

func pick(lk: String) -> void:
	if phase != "scelta": return
	look = lk
	Run.new_game(slot, look)
	Run.s["luce"] = 4; Run.s["fiamma"] = 2
	Run.save()
	Audio.sfx("sfx_rintocco")
	clear_stage()
	if skipped: return go()
	# (d) lo Scrigno rotola fra i piedi e si ferma davanti all'Apprendista, che lo raccoglie col clic
	phase = "rotola"; t = 0.0

func me_lk() -> String: return "lei" if look == "f" else "lui"

func to_scrigno() -> void:
	if phase != "rotola": return
	phase = "scrigno"; t = 0.0
	set_shot("a9_raccoglie_%s_0" % me_lk())
	# lo Scrigno pulsa finché non lo clicchi (niente didascalia)

# ------------------------------------------------------------------ (d) il Lanternaio, campo e controcampo
func g(m: String, f: String) -> String: return f if look == "f" else m
func L(text: String, s := "06_lanternaio", extra := {}) -> Dictionary:
	var d := {"who": "lanternaio", "text": text, "shot": s}; d.merge(extra); return d

# La scena del Lanternaio (copione v14, approvato da Marco alle 8:31): un'apertura fissa in cui il Lanternaio
# affida lo Scrigno, poi un menu di domande. Quelle già fatte si spengono; quando la domanda necessaria è fatta
# compare «Vado.» che porta alla chiusa (Riga uno in mezzo). Ogni risposta ha la sua inquadratura.
const NEEDED := ["portone"]   # ritmo: una sola domanda obbligatoria (Marco via Engagement, 16/12 12:17)
var asked: Array = []

func me() -> String: return "05_apprendista_" + ("lei" if look == "f" else "lui")

func opening() -> Array:
	return [
		L("Si è spenta di nuovo la Stella. Ogni Vigilia la stessa storia."),
		L("Io ho troppo da fare. Ci pensi tu? Grazie, sapevo di poter contare su di te."),
		# il gesto: lui ti chiude le mani sullo Scrigno, che si illumina da dentro
		L("Lo Scrigno della Vigilia. Ricorda ogni viaggio: dove vai, quanto corri, come freni.", me(), {"sfx": "sfx_fuoco_oro"}),
		L("Quando la Stella si è spenta, la sua luce è finita qui dentro.", me()),
		# la spia pulsa una volta
		L("Non lo affidiamo a nessuno. Nemmeno ai regnanti. Anzi, a loro soprattutto no.", "04_scrigno"),
		L("Stanotte lo affido a te."),
		L("Alla Forgia di Pero, entro mezzanotte. Cinque terre. Facile. Io ne avrei messe sei."),   # 5b (Dialoghi, 16/12)
	]

func questions() -> Array:
	return [
		{"id": "guadagno", "text": "E io cosa ci guadagno?", "reply": [
			L("Fai un bel viaggio e alla fine ti dà un premio. Quale, non l'ha mai detto nessuno.", "04_scrigno"),
			L("I regnanti il premio lo prendono a ogni viaggio. Anche da fermi.")]},
		{"id": "dove", "text": "Dove devo portarlo?", "reply": [
			L("La prima è questa, la terra dei Banditori. Qui vince chi grida più forte.", "07_torre_curvo", {"tower": ["Il Curvo", "la torre di chi parla"]})]},
		# un concetto per volta: uscita, portone, macchina davanti, a cosa serve, perché è chiuso, cosa fare (copione v18, §1)
		{"id": "portone", "text": "Da dove si esce?", "reply": [
			L("Per andare a Pero si esce da quel portone. Ma davanti c'è la macchina di Toppa.", "14_portone_congegno"),
			L("Serve a riaccendere la Stella qui. Finché non la finisce, il portone resta chiuso.", "14_portone_congegno"),
			L("Io ho i miei dubbi. Ma il portone lo apre solo lui.", "08_toppa_portone")]},   # v19 §0.1
		{"id": "perche", "text": "Perché proprio io?", "reply": [
			L("Perché qui nessuno sta a guardare le cose piccole ma importanti.")]},   # Marco, 16:56
	]

func closing() -> Array:
	return [L("Toppa da solo non ce la fa. In cima al Curvo c'è Ser Grazio: cercalo.", "07_torre_curvo", {"tower": ["Il Curvo", "Ser Grazio, in cima"]}),
		L("Corregge le virgole del regno. Anche le tue. Ma è il migliore che ho.", "07_torre_curvo"),
		L("Gira, guarda, chiedi. Qui nessuno ascolta: se lo fai tu, sembrerai un genio.", "09_piazza_alto")]
func closing_2() -> Array:
	return [L("Io salgo sulla Vedetta, a guardare quella luce. Se ti servo, sono lassù.")]

func start_lanternaio() -> void:
	if phase != "scrigno": return
	phase = "lanternaio"
	shot_r.modulate = Color.WHITE
	set_shot("a9_raccoglie_%s_1" % me_lk(), false)   # lo afferra e la luce sale
	Audio.sfx("sfx_raccolta")
	var fl := ColorRect.new(); fl.color = Color(1.0, 0.86, 0.5, 0.55); fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(fl)
	var ft := create_tween(); ft.tween_property(fl, "modulate:a", 0.0, 0.45); ft.tween_callback(fl.queue_free)
	clear_stage()
	for b in bars: b.visible = true
	await get_tree().create_timer(1.2).timeout
	if phase != "lanternaio": return
	Audio.music_once("momento_lanternaio")
	Audio.sfx("motivo_lanternaio")
	set_shot("06_lanternaio")
	dlg.say(opening(), menu)

func menu() -> void:
	if phase != "lanternaio": return
	set_shot("06_lanternaio"); tower.hide_name()
	var ch := []
	var ready := true
	for id in NEEDED: if not id in asked: ready = false
	# «Vado.» in cima alla lista, appena c'è (QA P1-1)
	if ready: ch.append({"text": "Vado.", "action": "vado", "reply": closing()})
	for q in questions():
		ch.append({"text": q.text, "action": q.id, "reply": q.reply, "spent": q.id in asked})
	dlg.say([{"choices": ch}], answered)

func answered(action: String) -> void:
	if phase != "lanternaio": return
	if action == "vado":
		# Capitolo I (al posto di Riga uno, Marco 16:58; titoli in attesa del suo ok), poi l'ultima battuta e si parte
		var r := Capitolo.new("I", "La Cittadella delle Tre Torri", "Vigilia, ore diciotto."); add_child(r); move_child(skip_btn, -1)
		r.finished.connect(func():
			r.queue_free(); set_shot("06_lanternaio"); tower.hide_name()
			dlg.say(closing_2(), go))
		return
	if not action in asked: asked.append(action)
	menu()

func _on_line(_who: String, _text: String) -> void:
	if dlg.i < 0 or dlg.i >= dlg.lines.size(): return
	var line: Dictionary = dlg.lines[dlg.i]
	if line.has("shot"): set_shot(line.shot)
	if line.has("sfx"): Audio.sfx(line.sfx)
	if line.has("then"):
		# stacco dentro la battuta: prima le gambe e il portone, poi il volto
		var k := dlg.i
		get_tree().create_timer(float(line.then[1])).timeout.connect(func():
			if is_instance_valid(dlg) and dlg.is_open and dlg.i == k: set_shot(String(line.then[0])))
	if line.has("tower"): show_tower(line.tower[0], line.tower[1])
	else: tower.hide_name()

# il nome della torre nel cartiglio della Grafica, sotto la banda nera in alto
func show_tower(title: String, sub: String) -> void:
	tower.show_name(title, sub, 0.0, floorf(Kit.H() * 0.09 + Kit.safe[1] + Kit.pt(12)))

# ------------------------------------------------------------------ (e) al gioco
func skip() -> void:
	match phase:
		"storia", "stella", "storia2":
			# solo fino alla scelta: la scena del Lanternaio spiega dove andare (decisione del producer, 16/12)
			to_choice()
		"rotola", "scrigno", "lanternaio":
			skipped = true; go()

func go() -> void:
	if phase == "via": return
	phase = "via"
	skip_btn.visible = false
	var tw := create_tween(); tw.tween_property(self, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func(): Game.go("res://screens/canto1.gd", {"apertura": true, "saltata": skipped}))

# ------------------------------------------------------------------ comandi
func _gui_input(e: InputEvent) -> void:
	if phase in ["scelta", "lanternaio", "via"]: return
	if Kit.emulated(e): accept_event(); return
	if (e is InputEventScreenTouch and not e.pressed) or (e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		next(); accept_event()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if phase == "scelta":
			if e.keycode == KEY_LEFT or e.keycode == KEY_1: pick("m")
			elif e.keycode == KEY_RIGHT or e.keycode == KEY_2: pick("f")
		elif phase == "lanternaio": return
		elif e.keycode in [KEY_SPACE, KEY_ENTER]: next()
		elif e.keycode == KEY_ESCAPE: skip()
