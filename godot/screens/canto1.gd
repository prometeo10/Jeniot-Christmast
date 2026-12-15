extends Control
# Canto I, il Regno dei Banditori. Esplorazione della Cittadella: copione del Canto I di meccaniche.md.
# Il mondo è World (diorama pixel perfect); qui stanno movimento, missioni, interfaccia e salvataggi.

const L := Cittadella.DATA
const SPEED := 3.4
const CHASER_SPEED := 2.7
const REACH := 1.35
const MINUTE := 10.0          # secondi reali per un minuto della Vigilia: 18:00 → 19:00 in dieci minuti
const N := ""

var world: World
var hero: Sprite3D
var hero_row := 0
var hero_walk := 0.0
var halo: Sprite3D
var followers: Array = []
var trail: Array = []
var lanternaio: Sprite3D
var banditori: Array = []
var gates: Array = []
var grazio: Sprite3D
var signora: Sprite3D
var toppa: Sprite3D
var procession: Array = []
var tavola: Sprite3D
var carillon: Sprite3D
var minimo: Sprite3D
var targets: Array = []

var inv := {}
var talked := {}
var flags := {}
var clock_t := 0.0
var chasing := false
var frozen := 0.0
var bowing := false
var bow_t := 99.0
var ring_progress := 0.0
var zone_id := ""
var leaving := false
var puzzle_open := false
var t := 0.0
var fly_t := 0.0
var move := Vector2.ZERO
var touch_id := -1
var touch_from := Vector2.ZERO

# interfaccia
var hud: Control
var area_lbl: Label
var clock_lbl: Label
var objective: Label
var slots: Array = []
var gift_icon: TextureRect
var prompt: Label
var act_btn: Button
var party_bar: HBoxContainer
var party_hint: Label
var toast_box: PanelContainer
var joy_base: Panel
var dlg: DialogueBox
var diary: Diary

func at(c: Array) -> Vector3: return Vector3(c[0] + 0.5, 0, c[1] + 0.5)
func n(text: String) -> Dictionary: return {"who": "", "text": text}
func w(who: String, text: String) -> Dictionary: return {"who": who, "text": text}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # i tocchi sul mondo arrivano al joystick
	Run.s.chapter = 1
	var here: Dictionary = Run.s.get("here", {})
	if here.get("canto", 0) == 1:
		for k in here.get("inv", []): inv[k] = true
		for k in here.get("talked", []): talked[k] = true
		for k in here.get("flags", []): flags[k] = true
		clock_t = float(here.get("clock", 0))
	world = World.new(L)
	add_child(world)
	populate(here)
	build_hud()
	bubbles = Bubbles.new(world); add_child(bubbles)
	dlg = DialogueBox.new(); add_child(dlg)
	diary = Diary.new(); add_child(diary)
	diary.closed.connect(refresh_party)
	diary.quit.connect(func(): leaving = true; Game.go("res://screens/title.gd"))
	save()
	# prove: ?at=x,z mette l'Apprendista in un punto, ?salta salta l'apertura
	var q := str(JavaScriptBridge.eval("location.search")) if OS.has_feature("web") else ""
	var m := RegEx.create_from_string("at=([0-9.]+),([0-9.]+)").search(q)
	if m: hero.position = Vector3(float(m.get_string(1)), 0, float(m.get_string(2))); world.cam_look = hero.position
	if q.contains("banco"): _test_api()
	if q.contains("salta"): talked["intro"] = true; flags["piazza"] = true; chasing = false; return
	if here.get("canto", 0) == 1: toast("Partita ripresa")
	else: later(0.8, intro)

# ------------------------------------------------------------------ popolare
func populate(here: Dictionary) -> void:
	var look := "apprendista_lei" if Run.s.look == "f" else "apprendista_lui"
	var start := at(L.start)
	if here.get("canto", 0) == 1 and here.has("pos"): start = Vector3(here.pos[0], 0, here.pos[1])
	hero = world.figure(look + "_sheet", start, 1.0, Vector2i(6, 3))
	world.add_ghost(hero)
	halo = world.glow(start + Vector3(0, 0.5, 0), Color("ffb45a"), 1.2, 0.5)
	world.cam_look = start
	sync_followers()
	world.figure("stella_caduta", Vector3(10.5, 0, 3.4))
	world.glow(Vector3(10.5, 0.5, 3.5), Color("ffd23f"), 1.4)
	lanternaio = world.person("lanternaio", at(L.lanternaio.exit if flags.has("lanternaio_porta") else L.lanternaio.at))
	var on_piazza := flags.has("piazza")
	banditori = [
		{"id": "banditore_magenta", "s": world.person("banditore_magenta", at(L.banditori.magenta) if on_piazza else at([8, 1])), "home": at(L.banditori.magenta),
			"talk": ["Senza di lui gli stendardi non si srotolano. Ma non dirglielo."]},
		{"id": "banditore_rosso", "s": world.person("banditore_rosso", at(L.banditori.rosso) if on_piazza else at([13, 1])), "home": at(L.banditori.rosso),
			"talk": ["(sussurra) Ho finito la voce alle cinque. Il proclama delle sei l'ha fatto il congegno."]},
	]
	for g in L.chase.gates:
		gates.append({"c": g[0], "r": g[1], "s": world.figure("stendardo_cancello", at(g), 2.0)})
	if not "grazio" in Run.party: grazio = world.person("ser_grazio", at(L.grazio))
	var sp := at(L.signora.at)
	world.figure("balcone_alto", sp + Vector3(0, 2.2, 0.1), 2.0)
	signora = world.person("signora_dei_prodigi", sp + Vector3(0, L.signora.elevation, 0), false)
	world.glow(sp + Vector3(0, 3.4, 0), Color("ffd9a0"), 2.0, 0.35)
	toppa = world.person("mastro_toppa_sotto", at(L.toppa) - Vector3(0, 0, 0.1), false)
	var sib := world.figure("sibilla_voce_della_piazza", Vector3(10.5, 0, 22.6), 2.0)
	world.glow(Vector3(10.5, 2.2, 22.4), Color("ffd9a0"), 3.0, 0.4)
	procession.append(world.figure("carro_senza_rotelle" if inv.has("rotelle") else "carro_processione", Vector3.ZERO, 2.0))
	for i in 4: procession.append(world.person("portatore_processione", Vector3.ZERO, false))
	world.figure("registro_delle_notti", at(L.heart.at) - Vector3(0, 0, 0.3), 2.0)
	world.figure("progetto_centrale", at([4, 17]) + Vector3(0, 0, 0.2), 2.0)
	if not inv.has("tavola_di_legno"): tavola = world.figure("tavola_di_legno", at(L.tavola) + Vector3(0, 0, 0.2))
	if not flags.has("carillon"): carillon = world.figure("carillon_sotto_telo", at(L.carillon))
	if int(Run.s.get("minimo_at", 0)) == 1 and not flags.has("minimo"): minimo = world.person("minimo", at(L.minimo))
	make_targets(sib)

func sync_followers() -> void:
	for f in followers: world.remove(f)
	followers = []
	for id in Run.party:
		if id == "tu": continue
		followers.append(world.person(Party.HEROES[id].sprite, hero.position))

# tutto ciò con cui si può interagire
func make_targets(sib: Sprite3D) -> void:
	var add := func(o: Dictionary): targets.append(o)
	add.call({"id": "lanternaio", "fig": lanternaio, "label": "Parla", "act": talk_lanternaio})
	for b in banditori: add.call({"id": b.id, "fig": b.s, "label": "Parla", "on": func(): return flags.has("piazza"), "act": talk_banditore.bind(b)})
	for s in L.signs: add.call({"id": s.id, "pos": at(s.at) + Vector3(0, 0, 0.6 if s.id == "stella" else 0.0), "label": "Guarda", "act": sign.bind(s)})
	add.call({"id": "edizione_buio", "pos": at([9, 9]), "label": "Leggi", "on": func(): return not talked.has("edizione_buio"),
		"act": func(): trace("edizione_buio", [n("Sul balcone del Dritto, lo stendardo nuovo di zecca."), w("banditore_magenta", "Edizione Buio! La Vigilia come non l'avete mai vista!"), n("Nessuno vuole riaccendere la Stella. Spenta funziona meglio.")])})
	add.call({"id": "sibilla", "pos": Vector3(10.5, 0, 23.1), "reach": 1.2, "label": "Ascolta", "act": talk_sibilla})
	add.call({"id": "toppa", "pos": Vector3(10.5, 0, 25.6), "reach": 1.4, "priority": true, "label": "Parla", "act": talk_toppa})
	add.call({"id": "grazio", "pos": at(L.grazio), "label": "Parla", "on": func(): return grazio != null, "act": talk_grazio})
	add.call({"id": "banco", "pos": Vector3(19.5, 0, 4.0), "label": "Incidi", "on": func(): return "grazio" in Run.party and not inv.has("nome_inciso"), "act": incidi})
	add.call({"id": "registro", "pos": at(L.heart.at), "label": func(): return "Leggi" if lens() else "Guarda", "act": registro})
	add.call({"id": "tavola", "pos": at(L.tavola) + Vector3(0, 0, 0.2), "label": func(): return "Raccogli" if lens() else "Guarda", "on": func(): return not inv.has("tavola_di_legno"), "act": take_tavola})
	add.call({"id": "carillon", "pos": at(L.carillon), "label": "Guarda", "on": func(): return not flags.has("carillon"), "act": take_carillon})
	add.call({"id": "signora", "pos": at(L.signora.talk_from), "reach": 1.3, "priority": true, "label": func(): return "Dona" if flags.has("carillon") and not flags.has("carillon_dato") else "Parla",
		"on": func(): return flags.has("piazza"), "act": talk_signora})
	add.call({"id": "carro", "fig": procession[0], "reach": 1.8, "priority": true, "label": "Prendi",
		"on": func(): return not inv.has("rotelle") and bowing and bow_t <= L.procession.grab, "act": take_rotelle})
	add.call({"id": "minimo", "fig": minimo, "label": "Parla", "on": func(): return minimo != null, "act": talk_minimo})

func lens() -> bool: return Run.active == "grazio"

func where(tg: Dictionary) -> Vector3:
	var f = tg.get("fig")
	if f != null and is_instance_valid(f): return f.position
	return tg.get("pos", Vector3(-99, 0, -99))

# ------------------------------------------------------------------ copione
func intro() -> void:
	if talked.has("intro"): return
	var t0 := Time.get_ticks_msec()
	# la caduta, la presa e Riga uno li racconta già l'apertura a freddo (screens/caduta.gd)
	say([w("lanternaio", "Il primo giorno. Bel tempismo."),
		w("lanternaio", "Quello è lo Scrigno della Vigilia: ricorda ogni viaggio. Stanotte nessuno gliene ha dato uno da ricordare, e la Stella si è spenta."),
		w("lanternaio", "Va portato alla Forgia di Pero prima di mezzanotte. Cinque Canti, uno per ora. Io racconto, tu cammini."),
		w("lanternaio", "I tuoi compagni li ritroverai lungo la strada. Uno per Canto, più o meno.")], func():
		talked["intro"] = true
		Run.note("Come si arriva a Pero: cinque Canti, uno per ora, dalla Cittadella alla Forgia. Prima di mezzanotte.")
		var after := [w("banditore_magenta", "Eccola! Edizione Buio! La Vigilia come non l'avete mai vista!"),
			w("banditore_rosso", "Lo Scrigno! Ci serve per la foto ufficiale!"),
			n("Giù per le scale del Dritto. Gli stendardi si srotolano a tempo: passa quando si alzano.")]
		if Time.get_ticks_msec() - t0 < 9000: after.push_front(w("lanternaio", "Va bene. Saltate pure. Non è che ci ho messo una vita."))
		say(after, func(): chasing = true; set_objective("Scendi le scale del Dritto fino alla piazza")))

func enter_piazza() -> void:
	flags["piazza"] = true
	chasing = false
	for b in banditori: b["walk_home"] = true
	world.swap(signora, "signora_mano_alzata")
	say([n("La piazza. Sibilla, enorme e gentile, parla a chi si ferma. Nessuno si ferma."),
		n("Sul balcone più alto, la Signora dei Prodigi alza la mano. La piazza si zittisce."),
		w("signora", "Riaccendiamola qui, stasera, e più grande di prima."),
		n("Applausi. Poi, da sotto il Congegno che sigilla il portone, parte subito un martelletto."),
		w("toppa", "Un attimo. Ci sono.")], func():
		world.swap(signora, "signora_dei_prodigi")
		set_objective(objective_text()); save())

func objective_text() -> String:
	var tr := traces()
	if tr < 3: return "Capisci chi ha chiuso la Cittadella · tracce %d/3" % tr
	if not "grazio" in Run.party: return "Sali al Curvo: nella Sala della Lanterna c'è qualcuno"
	if not flags.has("dono"): return "Prepara un dono per Mastro Toppa · %d/3" % inv.size()
	return "Il dono è pronto. Torna da Mastro Toppa"

func traces() -> int:
	var c := 0
	for k in ["edizione_buio", "giro_processione", "congegno"]: if talked.has(k): c += 1
	return c

func trace(id: String, lines: Array) -> void:
	if talked.has(id): say(lines); return
	talked[id] = true
	say(lines, func():
		gain_xp(Party.XP.trace, "traccia chiave")
		Run.note(L.traces[id])
		if traces() == 3:
			Run.note(L.truth)
			later(0.5, func(): toast("La verità del Canto", L.truth))
		set_objective(objective_text()); save())

func talk_lanternaio() -> void:
	if "grazio" in Run.party: say([w("lanternaio", "Il portone lo apre solo chi l'ha chiuso. E lui non lo sa ancora.")])
	elif flags.has("piazza"): say([w("lanternaio", "In cima al Curvo c'è la Sala della Lanterna. L'unico posto ordinato della Cittadella. Qualcuno non è sceso.")])
	else: say([w("lanternaio", "Giù. Le scale sono di là. Io vi raggiungo: ho un mantello da proteggere.")])

func talk_banditore(b: Dictionary) -> void:
	var first := not talked.has(b.id)
	talked[b.id] = true
	var lines := []
	for x in b.talk: lines.append(w(b.id, x))
	say(lines, func(): if first: gain_xp(Party.XP.talk, "ascolto"))

func sign(s: Dictionary) -> void:
	var first := not talked.has(s.id)
	talked[s.id] = true
	var lines := []
	for x in s.talk: lines.append(n(x))
	say(lines, func(): if first: gain_xp(Party.XP.sign, "sguardo"); Run.note(" ".join(s.talk)))

func talk_sibilla() -> void:
	var first := not talked.has("sibilla")
	talked["sibilla"] = true
	var line := "Chi corre vede le insegne. Chi cammina vede le persone." if Run.s.look == "f" else "Ogni strada ha due direzioni. Quasi nessuno guarda la seconda."
	var lines := [w("sibilla", line)]
	lines.append(w("grazio", "Kerning discutibile. Ma ha ragione.") if "grazio" in Run.party else n("Le Processioni le passano davanti, si inchinano e tirano dritto."))
	say(lines, func(): if first: gain_xp(5, "ascolto"); Run.note("Sibilla: «%s»" % line))

func talk_toppa() -> void:
	var lead := [w("grazio", "Tre piani. Per una lanterna.")] if Run.active == "grazio" else []
	if not talked.has("congegno"):
		var l := [n("Il Congegno è alto tre piani e sigilla il portone. Da sotto spuntano due gambe. Un mazzo di chiavi tintinna.")]
		l.append_array(lead)
		l.append_array([w("toppa", "Un attimo. Ci sono."),
			{"choices": [{"text": "Ti serve una mano?", "reply": [w("toppa", "Come la vedi?"), n("Non aspetta la risposta.")]},
				{"text": "Basterebbe aprire il portone.", "reply": [w("toppa", "Aprirlo? Me lo costruisco.")]}]},
			w("toppa", "Lei l'ha chiesta qui. Da qui la riaccendo. Me la costruisco.")])
		trace("congegno", l); return
	var l2 := lead.duplicate()
	l2.append_array([w("toppa", "Il Congegno lo sto finendo io. Se vuoi aiutare, guarda la folla: è lei che lo inceppa."),
		{"choices": [{"text": "Ci provo.", "action": "puzzle", "reply": [w("toppa", "Ci sono.")]},
			{"text": "Non ancora.", "reply": [w("toppa", "Un attimo, allora.")]}]}])
	say(l2, func(a): if a == "puzzle": start_puzzle())

func talk_grazio() -> void:
	if flags.has("puzzle_seen"):
		say([w("grazio", "Guarda le lettere, non gli stendardi.")], banners); return
	flags["puzzle_seen"] = true
	say([n("La Sala della Lanterna. L'unico posto ordinato e silenzioso della Cittadella."),
		w("grazio", "Non scendo per quelle scale. Non con quegli stendardi."),
		w("grazio", "Da questa finestra se ne vedono cinque. Uno ha una lettera fuori posto. Di un pixel."),
		w("grazio", "Trovalo, e vengo con te.")], func(): gain_xp(Party.XP.talk, "ascolto"); banners())

# l'enigma dei cinque stendardi: si guardano da vicino e se ne tocca uno
func banners() -> void:
	puzzle_open = true
	var ov := ColorRect.new(); ov.color = Color(Game.INK, 0.94); ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(ov)
	var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 22); ov.add_child(v)
	v.add_child(Game.title("Cinque stendardi", 22))
	var hint := Game.label("Uno ha una lettera fuori posto. Toccalo.", 15, Color("cfd8e3"), Game.inter_i); v.add_child(hint)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 10); v.add_child(row)
	var order := [0, 1, 2, 3, 4]; order.shuffle()
	for idx in order:
		var b := TextureButton.new(); b.texture_normal = Game.tex(L.banners.names[idx]); b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.ignore_texture_size = true; b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED; b.custom_minimum_size = Vector2(80, 176)
		if idx == L.banners.wrong: _banner_ok = func(): ov.queue_free(); puzzle_open = false; grazio_joins()
		b.pressed.connect(func():
			if idx == L.banners.wrong:
				ov.queue_free(); puzzle_open = false; grazio_joins()
			else:
				hint.text = L.banners.wrong_pick; hint.add_theme_color_override("font_color", Game.GOLD)
				var tw := create_tween(); tw.tween_property(b, "position:x", b.position.x + 6, 0.05); tw.tween_property(b, "position:x", b.position.x, 0.05))
		row.add_child(b)
	var cc := CenterContainer.new(); cc.add_child(Game.button("Più tardi", func(): ov.queue_free(); puzzle_open = false, 200, 48, 16, true)); v.add_child(cc)

func grazio_joins() -> void:
	say([w("grazio", L.banners.right_pick), w("grazio", "Andiamo. Ma le scale le scelgo io.")], func():
		Run.recruit("grazio")
		world.remove(grazio); grazio = null
		sync_followers()
		gain_xp(Party.XP.recruit, "")
		flags["lanternaio_porta"] = true
		lanternaio.position = at(L.lanternaio.exit)
		toast("Ser Grazio si unisce", "Ti insegna Guarda meglio: tocca il suo ritratto in basso, o premi Q, per vedere quello che gli altri non vedono.")
		refresh_party(); set_objective(objective_text()); save())

func registro() -> void:
	if not lens():
		say([n("Un registro chiuso, la grafia minuscola."), n("Ser Grazio leggerebbe anche questo. Passagli la guida." if "grazio" in Run.party else "Servirebbe un occhio più allenato del tuo.")]); return
	var first := not flags.has("cuore")
	flags["cuore"] = true
	var lines := []
	for x in L.heart.talk: lines.append(n(x))
	lines.append(w("grazio", "Ogni riga è una notte. Nessuna è firmata."))
	say(lines, func():
		if not first: return
		gain_xp(Party.XP.heart, "prova del cuore")
		Run.note("Il registro delle notti: «Ore 3:12, stendardo del Dritto, aggiustato.» «Ore 2:40, fuochi della piazza, aggiustati.» «Ore 4:05, quello per lei. Quasi.»")
		toast("La prova del cuore", "Ogni notte, da solo, aggiusta quello che la Cittadella rompe.")
		save())

func take_tavola() -> void:
	if not lens(): say([n("Una pila di progetti. Centrali, congegni, una candela con tre motori.")]); return
	say([n("Sotto la pila di progetti, una tavola di legno: dritta, liscia, senza una sbavatura."), w("grazio", "Questa è fatta bene. Non è sua.")], func():
		world.remove(tavola); tavola = null; take("tavola_di_legno", "La tavola di legno"))

func take_rotelle() -> void:
	procession[0].texture = Game.tex("carro_senza_rotelle")
	take("rotelle", "Le rotelle")
	later(0.3, func(): say([n("Il carro riparte con un sobbalzo. Nessuno se ne accorge: il corteo non guarda mai in basso.")]))

func incidi() -> void:
	if not inv.has("tavola_di_legno"):
		say([w("grazio", "Per incidere un nome serve una tavola. Nel laboratorio dello Storto ne ho vista una, sotto una pila di progetti.")]); return
	say([n("Ser Grazio prende il bulino. Misura due volte, incide una."), w("grazio", "La spaziatura, almeno, sarà giusta.")], func(): take("nome_inciso", "Il nome inciso"))

func take(id: String, name: String) -> void:
	inv[id] = true
	gain_xp(Party.XP.item, "")
	Run.note(name + ".")
	refresh_slots()
	if inv.has("tavola_di_legno") and inv.has("rotelle") and inv.has("nome_inciso") and not flags.has("dono"):
		flags["dono"] = true
		later(0.9, func():
			gain_xp(Party.XP.gift, "il dono")
			refresh_slots()
			toast("Un carrello da meccanico", "Tavola, rotelle e un nome inciso. Per qualcuno che lavora sempre da sotto.")
			Run.note("Il dono per Mastro Toppa: un carrello da meccanico, con il suo nome.")
			set_objective(objective_text()); save())
	else: toast(name)
	set_objective(objective_text()); save()

func take_carillon() -> void:
	if not flags.has("cuore"): say([n("Qualcosa sotto un telo. Non è tuo, e non sai ancora di chi sia.")]); return
	flags["carillon"] = true
	world.remove(carillon); carillon = null
	say([n("«Ore 4:05, quello per lei. Quasi.» Sotto il telo, un carillon. Finito.")], func(): toast("Il carillon", "Portalo a chi l'ha ispirato."); save())

func talk_signora() -> void:
	if flags.has("carillon") and not flags.has("carillon_dato"):
		flags["carillon_dato"] = true
		say([n("La Signora dei Prodigi apre il carillon. La musica parte, piccola, esatta."), n("Il suo sorriso, per una volta, non è di circostanza."),
			w("signora", "Questo non l'ho chiesto."), n("Da sotto la macchina:"), w("toppa", "Appunto.")], func():
			gain_xp(20, "dono nascosto")
			Run.note("Il carillon finito, dato alla Signora dei Prodigi. «Questo non l'ho chiesto.» «Appunto.»")
			Run.s.albo["carillon"] = true; save())
		return
	say([w("signora", "Lo tengo io. Non ditelo a nessuno." if flags.has("carillon_dato") else "Più grande di prima. Si può sempre.")])

func talk_minimo() -> void:
	flags["minimo"] = true
	say([n("Sui gradini dell'archivio, l'unico posto silenzioso della Cittadella, è seduto un uomo anziano con una mezza luna di carta."),
		w("minimo", "Forse sbaglio, ma... è più semplice di così."), n("Una piccola luce ti si posa sulla lanterna.")], func():
		gain_xp(50, "un incontro")
		Run.s.minimo_light = 1
		Game.settings.minimo = true; Game.save_settings()
		Run.note("Hai incontrato qualcuno.")
		world.remove(minimo); minimo = null
		toast("Una luce protettiva", "Nel puzzle di questo Canto, il primo errore non conta.")
		save())

func start_puzzle() -> void:
	# La Folla della Vigilia (puzzle/canto1/v2) arriva qui. Per ora si chiude il Canto con il dono.
	if leaving: return
	save()
	say([n("La Folla della Vigilia, il puzzle di Mastro Toppa, è in costruzione."), w("lanternaio", "Per stasera facciamo finta che sia andata bene.")], end_canto)

func end_canto() -> void:
	var full := flags.has("dono")
	var lines := []
	if full:
		lines = [n("Gli porgi un carrello da meccanico. Sul bordo, inciso a mano, c'è il suo nome."), n("Lui lo gira, lo guarda. Ci si sdraia e scivola sotto il Congegno."),
			w("toppa", "Comodo.")]
		if flags.has("cuore"): lines.append_array([n("Da sotto la macchina, dopo un lungo silenzio:"), w("toppa", "Però la mia faceva anche il caffè.")])
		lines.append(n("La serratura del portone scatta."))
	else:
		lines = [n("Mastro Toppa si rimette sotto il Congegno senza dire niente. Il portone, però, si apre.")]
	lines.append_array([n("Lo Scrigno si scalda e proietta una sola vignetta: Mastro Toppa sotto il Congegno. Lo Scrigno ricorda."),
		w("banditore_magenta", "Viaggio a Pero. Edizione limitata."),
		w("lanternaio", "Oltre la Cittadella c'è il Vallo. Lì non si passa per forza: si passa per fiducia."),
		n("Lontanissima, la voce: «Riga due.»")])
	say(lines, func():
		Run.s.chapter = 2; Run.s.here = {}; Run.save()
		leaving = true
		Game.go("res://screens/title.gd"))

func time_up() -> void:
	if flags.has("tempo"): return
	flags["tempo"] = true
	say([w("lanternaio", "Va bene. Ci penso io."), n("Il Lanternaio ti accompagna davanti al Congegno, con quello che hai.")], start_puzzle)

# ------------------------------------------------------------------ stato
func save() -> void:
	var p := hero.position
	Run.s.here = {"canto": 1, "pos": [snappedf(p.x, 0.01), snappedf(p.z, 0.01)], "inv": inv.keys(), "talked": talked.keys(), "flags": flags.keys(), "clock": int(clock_t)}
	Run.save()

func say(lines: Array, cb := Callable()) -> void: dlg.say(lines, cb)

func busy() -> bool: return leaving or dlg.is_open or diary.is_open or puzzle_open

func gain_xp(amount: int, why: String) -> void:
	var lv := Run.add_xp(amount)
	Audio.sfx("sfx_raccolta", true)
	var p := world.to_ui(hero.position + Vector3(0, 1.6, 0))
	var l := Game.label("+%d%s" % [amount, (" · " + why) if why != "" else ""], 13, Game.GOLD); l.position = p - Vector2(80, 0); l.size.x = 160
	hud.add_child(l)
	var tw := create_tween(); tw.tween_property(l, "position:y", p.y - 40, 1.4); tw.parallel().tween_property(l, "modulate:a", 0.0, 1.4); tw.tween_callback(l.queue_free)
	if lv > 0: later(0.7, func(): toast("Livello %d" % lv, "La Compagnia cresce."))

# ------------------------------------------------------------------ interfaccia
func build_hud() -> void:
	hud = Control.new(); hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(hud)
	var bar := TextureRect.new()
	var gt := GradientTexture2D.new(); var gr := Gradient.new(); gr.set_color(0, Color(Game.INK, 0.85)); gr.set_color(1, Color(Game.INK, 0.0)); gt.gradient = gr
	gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1); bar.texture = gt; bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE); bar.offset_bottom = 150; bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(bar)
	area_lbl = Game.title("Canto I", 17); area_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	area_lbl.offset_left = 84; area_lbl.offset_right = -140; area_lbl.offset_top = 20; area_lbl.offset_bottom = 44   # fra l'orologio e il Diario
	area_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; area_lbl.clip_text = true; hud.add_child(area_lbl)
	clock_lbl = Game.label("18:00", 17, Game.MUTED, Game.inter6, HORIZONTAL_ALIGNMENT_LEFT); clock_lbl.position = Vector2(20, 20); hud.add_child(clock_lbl)
	objective = Game.label("", 16, Color("cfd8e3"), Game.inter_i); objective.set_anchors_preset(Control.PRESET_TOP_WIDE); objective.position.y = 54
	objective.offset_left = 20; objective.offset_right = -20
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; hud.add_child(objective)
	var srow := HBoxContainer.new(); srow.set_anchors_preset(Control.PRESET_CENTER_TOP); srow.position.y = 96; srow.add_theme_constant_override("separation", 10)
	srow.alignment = BoxContainer.ALIGNMENT_CENTER; srow.grow_horizontal = Control.GROW_DIRECTION_BOTH; hud.add_child(srow)
	for id in ["tavola_di_legno", "rotelle", "bulino_nome", "carrello_con_nome"]:
		var p := Panel.new(); p.custom_minimum_size = Vector2(56, 56); p.visible = false; p.add_theme_stylebox_override("panel", Game.panel_style(0.4, 0.4))
		var ic := TextureRect.new(); ic.texture = Game.tex(id); ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ic.offset_left = 4; ic.offset_top = 4; ic.offset_right = -4; ic.offset_bottom = -4; p.add_child(ic)
		srow.add_child(p); slots.append([id, p, ic])
	var dbtn := Game.button("Diario", open_diary, 112, 48, 16); dbtn.set_anchors_preset(Control.PRESET_TOP_RIGHT); dbtn.position = Vector2(-128, 12); hud.add_child(dbtn)
	prompt = Game.title("", 16); prompt.visible = false; prompt.size = Vector2(160, 24); hud.add_child(prompt)
	act_btn = Game.button("PARLA", interact, 112, 112, 16)
	for st in ["normal", "hover", "pressed"]:
		var sb := Game.panel_style(0.75, 1.0, 56); sb.set_border_width_all(2); act_btn.add_theme_stylebox_override(st, sb)
	act_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); act_btn.position = Vector2(-140, -230); act_btn.visible = false; hud.add_child(act_btn)
	party_bar = HBoxContainer.new(); party_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); party_bar.position = Vector2(20, -100)
	party_bar.add_theme_constant_override("separation", 12); hud.add_child(party_bar)
	party_hint = Game.label("", 13, Color("cfd8e3"), Game.inter6, HORIZONTAL_ALIGNMENT_LEFT); party_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	party_hint.position = Vector2(20, -124); hud.add_child(party_hint)
	joy_base = Panel.new(); var jb := StyleBoxFlat.new(); jb.bg_color = Color(1, 1, 1, 0.06); jb.border_color = Color(1, 1, 1, 0.25); jb.set_border_width_all(1); jb.set_corner_radius_all(54)
	joy_base.add_theme_stylebox_override("panel", jb); joy_base.size = Vector2(108, 108); joy_base.visible = false; joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(joy_base)
	# suggerimento del joystick: un cerchio fantasma con il dito che trascina, finché non ci si muove la prima volta
	move_hint = Control.new(); move_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	move_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); move_hint.position = Vector2(-54, -250); move_hint.size = Vector2(108, 150)
	var ring := Panel.new(); var rs := StyleBoxFlat.new(); rs.bg_color = Color(1, 1, 1, 0.05); rs.border_color = Color(Game.GOLD, 0.5)
	rs.set_border_width_all(2); rs.set_corner_radius_all(54); ring.add_theme_stylebox_override("panel", rs); ring.size = Vector2(108, 108)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE; move_hint.add_child(ring)
	hint_dot = Panel.new(); var ds := StyleBoxFlat.new(); ds.bg_color = Color(Game.GOLD, 0.85); ds.set_corner_radius_all(14)
	hint_dot.add_theme_stylebox_override("panel", ds); hint_dot.size = Vector2(28, 28); hint_dot.position = Vector2(40, 40)
	hint_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE; move_hint.add_child(hint_dot)
	var hl := Game.label("Trascina il dito per camminare" if DisplayServer.is_touchscreen_available() else "Frecce per camminare · Spazio per agire", 15, Game.TEXT, Game.inter6)
	hl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8)); hl.add_theme_constant_override("shadow_offset_y", 2)
	hl.position = Vector2(-146, 118); hl.size = Vector2(400, 24); move_hint.add_child(hl)
	move_hint.visible = false; hud.add_child(move_hint)
	refresh_slots(); refresh_party()
	set_objective(objective_text() if flags.has("piazza") else ("Scendi le scale del Dritto fino alla piazza" if talked.has("intro") else ""))

func refresh_slots() -> void:
	var done := flags.has("dono")
	for s in slots:
		var have: bool = inv.has({"bulino_nome": "nome_inciso"}.get(s[0], s[0]))
		if s[0] == "carrello_con_nome": have = done
		s[2].modulate.a = 1.0 if have and (not done or s[0] == "carrello_con_nome") else (0.3 if have else 0.12)
		s[1].add_theme_stylebox_override("panel", Game.panel_style(0.4, 1.0 if have else 0.4))
		s[1].visible = have   # gli slot compaiono solo quando c'è qualcosa dentro

func set_objective(s: String) -> void:
	objective.text = s
	objective.modulate.a = 0.0; create_tween().tween_property(objective, "modulate:a", 1.0, 0.5)

func refresh_party() -> void:
	for c in party_bar.get_children(): c.queue_free()
	party_hint.text = ""
	if Run.party.size() < 2: return
	for id in Run.party:
		var lead: bool = id == Run.active
		var b := Button.new(); b.custom_minimum_size = Vector2(60, 60)
		for st in ["normal", "hover", "pressed"]:
			var sb := Game.panel_style(0.8, 1.0 if lead else 0.35, 30); sb.set_border_width_all(3 if lead else 1); b.add_theme_stylebox_override(st, sb)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var pic := TextureRect.new(); pic.texture = Game.portrait(id); pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); pic.offset_left = 8; pic.offset_top = 6; pic.offset_right = -8; pic.offset_bottom = -6
		pic.modulate.a = 1.0 if lead else 0.6; pic.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(pic)
		b.pressed.connect(lead_with.bind(id))
		party_bar.add_child(b)
	var h: Dictionary = Party.HEROES[Run.active]
	party_hint.text = ("TECNICA: LANTERNA" if Run.active == "tu" else "TECNICA DI %s · %s" % [h.short.to_upper(), h.field.name.to_upper()])

func lead_with(id: String) -> void:
	if busy() or id == Run.active: return
	Run.set_active(id); refresh_party()
	if id == "grazio" and not flags.has("lens_tip"):
		flags["lens_tip"] = true
		toast("Guarda meglio", "Con Ser Grazio alla guida si leggono le scritte minuscole e si trovano le cose nascoste.")

func open_diary() -> void:
	if busy(): return
	save(); diary.show_diary()

func toast(head: String, sub := "") -> void:
	if toast_box: toast_box.queue_free()
	var pc := PanelContainer.new(); pc.add_theme_stylebox_override("panel", Game.panel_style(0.88, 0.6))
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 6); pc.add_child(v)
	var m := MarginContainer.new(); for side in ["left", "right", "top", "bottom"]: m.add_theme_constant_override("margin_" + side, 16)
	v.add_child(Game.title(head, 16))
	if sub != "":
		var s := Game.label(sub, 13, Color("cfd8e3"), Game.inter_i); s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; s.custom_minimum_size.x = 420; v.add_child(s)
	pc.custom_minimum_size.x = 460
	hud.add_child(pc)
	pc.position = Vector2((size.x - 460) / 2, 190)
	toast_box = pc
	pc.modulate.a = 0
	var tw := create_tween(); tw.tween_property(pc, "modulate:a", 1.0, 0.25); tw.tween_interval(3.2 if sub != "" else 1.8)
	tw.tween_property(pc, "modulate:a", 0.0, 0.4); tw.tween_callback(func(): if is_instance_valid(pc): pc.queue_free())

# ------------------------------------------------------------------ ciclo
func _process(dt: float) -> void:
	t += dt
	var b := busy()
	var v := move
	var kv := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if kv.length() > 0.1: v = kv
	if b or frozen > 0: v = Vector2.ZERO
	if frozen > 0: frozen -= dt
	var p := hero.position
	var nx := p.x + v.x * SPEED * dt; var nz := p.z + v.y * SPEED * dt
	if not blocked(nx, p.z): p.x = nx
	if not blocked(p.x, nz): p.z = nz
	hero.position = p
	halo.position = p + Vector3(0, 0.5, 0)
	# fogli dell'Apprendista: righe giù, su, lato (a sinistra si specchia); colonne 0-1 respiro, 2-5 passo
	var moving := v.length() > 0.05
	if moving: has_moved = true
	move_hint.visible = not has_moved and not b and talked.has("intro")
	if move_hint.visible: hint_dot.position = Vector2(40 + sin(t * 2.2) * 26, 40 + cos(t * 2.2) * 10)
	if moving:
		if absf(v.x) > absf(v.y): hero_row = 2; hero.flip_h = v.x < 0
		else: hero_row = 0 if v.y > 0 else 1; hero.flip_h = false
		hero_walk += dt
		hero.frame = hero_row * 6 + 2 + int(hero_walk * 8) % 4
	else:
		hero_walk = 0; hero.frame = hero_row * 6 + int(t * 2) % 2
	# la Compagnia segue sulla scia
	if trail.is_empty() or Vector2(trail[0].x - p.x, trail[0].z - p.z).length() > 0.08:
		trail.push_front(p)
		if trail.size() > 400: trail.pop_back()
	for i in followers.size():
		var idx: int = min(trail.size() - 1, (i + 1) * 12)
		if idx >= 0:
			var q: Vector3 = trail[idx]
			if idx > 0: followers[i].flip_h = trail[idx - 1].x < q.x
			followers[i].position = q
	if not b:
		autosave_t += dt
		if autosave_t > 8.0: autosave_t = 0.0; save()
		clock_t += dt
		if clock_t >= 60 * MINUTE: time_up()
	var mins: int = min(60, int(clock_t / MINUTE))
	clock_lbl.text = "19:00" if mins >= 60 else "18:%02d" % mins
	update_zone()
	update_chase(dt, b)
	update_procession(dt, b)
	world.tick(dt, p)
	update_prompt()

func blocked(x: float, z: float) -> bool:
	for o in [Vector2(-0.26, -0.12), Vector2(0.26, -0.12), Vector2(-0.26, 0.22), Vector2(0.26, 0.22)]:
		var c := int(floor(x + o.x)); var r := int(floor(z + o.y))
		if world.is_solid(c, r) or gate_at(c, r): return true
	return false

func gate_down() -> bool: return chasing and fmod(t, L.chase.cycle) < L.chase.down

func gate_at(c: int, r: int) -> bool:
	if not gate_down(): return false
	for g in gates:
		if g.c == c and g.r == r: return true
	return false

func update_zone() -> void:
	var p := hero.position
	var z := world.zone_at(int(p.x), int(p.z))
	if not z.is_empty() and z.id != zone_id:
		zone_id = z.id; area_lbl.text = String(z.name).to_upper()
		area_lbl.modulate.a = 0; create_tween().tween_property(area_lbl, "modulate:a", 1.0, 0.6)
	var light: String = z.get("light", "")
	if z.get("id", "") == "sala" and "grazio" in Run.party: light = "silenzio"
	if light != "": world.set_light(light)
	# musica: lo stato della zona; nel Dritto, durante l'inseguimento, il suo brano a tempo con i varchi
	if chasing and z.get("id", "") == "dritto": Audio.music("momento_inseguimento", false, fmod(t, 16.0))   # in fase con i varchi (4 cicli da 4 s)
	elif light != "": Audio.music("stato_" + light)
	if z.get("id", "") == "piazza" and p.z > 16.5 and not flags.has("piazza") and talked.has("intro") and not busy(): enter_piazza()

func update_chase(dt: float, b: bool) -> void:
	var down := gate_down()
	for g in gates:
		g.s.visible = not flags.has("piazza")
		var target := 1.0 if down else 0.15
		g.s.scale.y = lerpf(g.s.scale.y, target, min(1.0, dt * 10))
	var p := hero.position
	if chasing and down and not b and frozen <= 0 and gate_at(int(floor(p.x)), int(floor(p.z))): caught()
	for i in banditori.size():
		var bd: Dictionary = banditori[i]
		var s: Sprite3D = bd.s
		var tg: Vector3
		if chasing and not b and frozen <= 0:
			var lag: int = 40 + i * 14
			if trail.size() <= lag: continue   # finché l'Apprendista non ha preso il largo, aspettano
			var idx: int = lag
			tg = trail[idx]
		elif bd.get("walk_home", false): tg = bd.home
		else: continue
		var d := Vector2(tg.x - s.position.x, tg.z - s.position.z)
		if d.length() > 0.05:
			var step: float = min(d.length(), CHASER_SPEED * dt * (1.4 if bd.get("walk_home", false) else 1.0))
			s.position += Vector3(d.x, 0, d.y).normalized() * step
			s.flip_h = d.x < 0
		elif bd.get("walk_home", false): bd["walk_home"] = false
		if chasing and not b and frozen <= 0 and Vector2(p.x - s.position.x, p.z - s.position.z).length() < 0.55: caught()
	# proclami che volano
	if chasing and not b and zone_id == "dritto":
		fly_t -= dt
		if fly_t <= 0:
			fly_t = 1.4 + randf()
			var sp := world.to_ui(p + Vector3((randf() - 0.5) * 4, 1.5, -1.5))
			var l := Game.title(L.chase.flying.pick_random(), 15, Color("ff5ab4")); l.position = sp - Vector2(100, 0); l.size.x = 200
			l.rotation = (randf() - 0.5) * 0.3; hud.add_child(l)
			var tw := create_tween(); tw.tween_property(l, "position:y", sp.y - 70, 1.3); tw.tween_property(l, "modulate:a", 0.0, 0.3); tw.tween_callback(l.queue_free)

func caught() -> void:
	frozen = L.chase.penalty
	Audio.sfx("momento_inseguimento_proclama")
	toast("Un proclama intero", "Devi ascoltare un proclama intero. «%s»" % ["Solo per stanotte! E per le prossime tre settimane!", "Ultimi posti! Ce ne sono ancora quarantadue!", "Edizione Buio! Ora anche in formato tascabile!"].pick_random())
	for i in banditori.size():
		var idx: int = min(trail.size() - 1, 70 + i * 14)
		if idx >= 0: banditori[i].s.position = trail[idx]
	var p := hero.position
	for g in gates:
		if g.c == int(floor(p.x)) and g.r == int(floor(p.z)):
			for q in trail:
				var free := true
				for g2 in gates: if g2.c == int(floor(q.x)) and g2.r == int(floor(q.z)): free = false
				if free: hero.position = q; break

func update_procession(dt: float, b: bool) -> void:
	var P: Dictionary = L.procession
	var vel: float = P.length / (P.lap - P.bow)
	var ph := fmod(t, P.lap); var d := 0.0
	bowing = false; bow_t = 99.0
	if ph < P.bow_at: d = P.bow_dist - (P.bow_at - ph) * vel
	elif ph < P.bow_at + P.bow: d = P.bow_dist; bowing = true; bow_t = ph - P.bow_at
	else: d = P.bow_dist + (ph - P.bow_at - P.bow) * vel
	for i in procession.size():
		var dd := fposmod(d - i * 1.15, P.length)
		var pos := Vector2.ZERO; var dir := 0.0
		for k in 4:
			var a := Vector2(P.ring[k][0], P.ring[k][1]); var bb := Vector2(P.ring[(k + 1) % 4][0], P.ring[(k + 1) % 4][1])
			var seg := a.distance_to(bb)
			if dd <= seg: pos = a.lerp(bb, dd / seg); dir = signf(bb.x - a.x); break
			dd -= seg
		procession[i].position = Vector3(pos.x, 0, pos.y)
		if dir != 0: procession[i].flip_h = dir < 0
		procession[i].rotation.z = 0.2 if bowing and i > 0 else 0.0
	# il giro della Processione: seguirla per un giro intero
	if not talked.has("giro_processione") and not b and flags.has("piazza"):
		var cart: Vector3 = procession[0].position; var hp := hero.position
		if Vector2(cart.x - hp.x, cart.z - hp.z).length() < 2.6:
			ring_progress += 0.0 if bowing else vel * dt
			if not flags.has("ring_tip"):
				flags["ring_tip"] = true; toast("La Processione", "Seguila per un giro intero. A ogni giro si ferma un attimo davanti a Sibilla.")
		if ring_progress >= P.length:
			trace("giro_processione", [n("Un giro intero. Il corteo torna esattamente dove era partito."), n("(i tamburini, senza smettere) Un altro giro? Sempre.")])

func nearest() -> Dictionary:
	var p := hero.position; var best := {}; var bd := INF
	for tg in targets:
		var on = tg.get("on")
		if on is Callable and not on.call(): continue
		var q := where(tg)
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		var score := d - (2.0 if tg.get("priority", false) else 0.0)
		if d < tg.get("reach", REACH) and score < bd: bd = score; best = tg
	return best

func update_prompt() -> void:
	var tg: Dictionary = {} if busy() else nearest()
	act_btn.visible = not tg.is_empty()
	prompt.visible = not tg.is_empty()
	if tg.is_empty():
		if not busy() and not talked.has("giro_processione") and ring_progress > 0.5 and zone_id == "piazza":
			prompt.visible = true; prompt.text = "IL GIRO %d%%" % int(ring_progress / L.procession.length * 100)
			prompt.position = world.to_ui(procession[0].position + Vector3(0, 1.8, 0)) - Vector2(80, 0)
		return
	var lb = tg.label
	var label: String = lb.call() if lb is Callable else lb
	prompt.text = label.to_upper(); act_btn.text = label.to_upper()
	var top := 1.6
	if tg.id == "signora": top = 4.2
	elif tg.id == "sibilla": top = 0.6
	var q := where(tg)
	if tg.id == "signora": q = at(L.signora.at)
	prompt.position = world.to_ui(q + Vector3(0, top, 0)) - Vector2(80, 0)

func interact() -> void:
	if busy() or frozen > 0: return
	var tg := nearest()
	if not tg.is_empty(): tg.act.call()

# ------------------------------------------------------------------ comandi
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE, KEY_ENTER, KEY_E: interact()
			KEY_Q:
				if Run.party.size() > 1 and not busy():
					var pp: Array = Run.party; lead_with(pp[(pp.find(Run.active) + 1) % pp.size()])
			KEY_I, KEY_TAB, KEY_ESCAPE: open_diary()
	if e is InputEventScreenTouch:
		if e.pressed and touch_id == -1 and not busy():
			touch_id = e.index; touch_from = e.position
			joy_base.position = e.position - joy_base.size / 2; joy_base.visible = true
		elif not e.pressed and e.index == touch_id:
			touch_id = -1; move = Vector2.ZERO; joy_base.visible = false
	elif e is InputEventScreenDrag and e.index == touch_id:
		var d: Vector2 = e.position - touch_from
		move = d.normalized() * min(1.0, d.length() / 54.0) if d.length() > 8 else Vector2.ZERO

# ------------------------------------------------------------------ banco di prova (solo con ?banco)
var _js_cb
var move_hint: Control
var hint_dot: Panel
var has_moved := false
var bubbles: Bubbles
var autosave_t := 0.0
var _banner_ok: Callable
func _test_api() -> void:
	_js_cb = JavaScriptBridge.create_callback(_test_cmd)
	JavaScriptBridge.get_interface("window").gtest = _js_cb

func _test_cmd(args: Array) -> void:
	var c := str(args[0]).split(" ")
	match c[0]:
		"at": hero.position = Vector3(float(c[1]), 0, float(c[2])); world.cam_look = hero.position
		"act": interact()
		"pick": dlg.choose(int(c[1]))
		"next": dlg.advance()
		"banner": if _banner_ok.is_valid(): _banner_ok.call()
		"clock": clock_t = float(c[1]) * MINUTE
		"riga": add_child(Riga.new(int(c[1])))
		"nome": add_child(NameEntry.new("Domanda. Come ti chiami?"))
		"fumetto":
			var who := c[1]
			var spr: Node3D = lanternaio if who == "lanternaio" else (banditori[0].s if who == "magenta" else hero)
			bubbles.pop(spr, " ".join(c.slice(2)), who)
	var ts := []
	for tg in targets:
		var on = tg.get("on")
		if on is Callable and not on.call(): continue
		var w := where(tg); ts.append([tg.id, snappedf(w.x, 0.1), snappedf(w.z, 0.1)])
	var st := {"talked": talked.keys(), "flags": flags.keys(), "inv": inv.keys(), "party": Run.party, "busy": busy(),
		"zone": zone_id, "pos": [snappedf(hero.position.x, 0.1), snappedf(hero.position.z, 0.1)], "near": nearest().get("id", ""), "targets": ts,
		"chapter": Run.s.chapter, "xp": Run.s.xp, "here": Run.s.here, "choosing": dlg.is_open and not dlg.choosing.is_empty(), "puzzle": puzzle_open,
		"dlg": dlg.is_open, "clock": clock_lbl.text, "objective": objective.text}
	JavaScriptBridge.get_interface("window").gstate = JSON.stringify(st)

# attesa legata allo schermo: se si esce dal Canto, l'attesa sparisce con lui
func later(sec: float, cb: Callable) -> void:
	var tm := Timer.new(); tm.one_shot = true; tm.wait_time = sec; add_child(tm)
	tm.timeout.connect(func(): tm.queue_free(); cb.call())
	tm.start()

func _notification(what: int) -> void:
	# il browser può chiudere la scheda in qualsiasi momento: si salva quando la pagina perde il fuoco
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED] and hero and not leaving: save()
