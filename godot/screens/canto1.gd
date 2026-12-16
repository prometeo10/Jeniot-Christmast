extends Control
# Canto I, il Regno dei Banditori. La Cittadella delle Tre Torri sulla pianta simmetrica v3.1.
# Fanno fede: livelli/canto1/pianta.json (posizioni), meccaniche.md (ordine, tempi, gesti, D1-D6),
# dialoghi/canto-1.md (le battute). Il mondo è World; qui stanno movimento, copione, gesti, interfaccia e salvataggi.

const SPEED := 3.4
const CHASER_SPEED := 2.7
const REACH := 1.35
const MINUTE := 10.0          # secondi reali per un minuto della Vigilia: 18:00 → 19:00 in dieci minuti (D3: la fiamma non cala)

var L: Dictionary
var C: Dictionary
var world: World
var hero: Sprite3D
var hero_row := 0
var hero_walk := 0.0
var halo: Sprite3D
var followers: Array = []
var trail: Array = []
var lanternaio: Sprite3D
var banditori: Array = []
var edb: Sprite3D
var banditrice: Sprite3D
var gates: Array = []
var gate_marks: Array = []
var grazio: Sprite3D
var signora: Sprite3D
var toppa: Sprite3D
var lenti: Sprite3D
var sibilla: Sprite3D
var procession: Array = []
var tavola: Sprite3D
var carillon: Sprite3D
var minimo: Sprite3D
var timido: Sprite3D
var miccia: Sprite3D
var arms: Array = []
var circle: Sprite3D
var fallen: Sprite3D
var targets: Array = []

var inv := {}
var talked := {}
var flags := {}
var counts := {}
var clock_t := 0.0
var chasing := false
var frozen := 0.0
var bowing := false
var bow_t := 99.0
var ring_progress := 0.0
var zone_id := ""
var leaving := false
var overlay_open := false
var scripted := false
var t := 0.0
var fly_t := 0.0
var scene_t := 70.0
var sib_talk := 0.0
var move := Vector2.ZERO
var path: Array = []
var path_target: Dictionary = {}
var photo_t := -1.0
var sliding := -1.0
var short_arm := ""
var toppa_hint_t := 0.0
var music_hold := 0.0
var step_t := 0.0
var last_cell := Vector2i(-1, -1)
const STEP_MAT := {"terrazza": "pietra", "vedetta": "pietra", "sala": "pietra", "scala_storto": "pietra", "scala_curvo": "pietra", "dritto": "cotto",
	"piazza": "cotto", "laboratorio": "legno", "base_curvo": "pietra", "archivio": "legno", "deposito": "legno", "congegno": "cotto"}

# interfaccia
var hud: Control
var area_lbl: Label
var area_card: Cartiglio
var clock_lbl: Label
var objective: Label
var obj_panel: Obiettivi
var objective_help: Label   # la riga d'aiuto sotto l'obiettivo: dove andare, in parole (Marco 14:21)
var obj_arrow: Polygon2D    # la freccia d'oro verso l'obiettivo, sul bordo dello schermo o sopra il punto
var bag_btn: Button
var bag_panel: Control
var bag_lbl: Label
var scrigno_bg: NinePatchRect
var scrigno_lbl: Label
var top_bar: TextureRect
var lantern: TextureRect
var flame: TextureRect
var diary_btn: Button
var diary_icon: TextureRect
var diary_seal: TextureRect
var segno: TextureRect
var move_hint_lbl: Label
var scrigno_icon: TextureRect
var prompt: Label
var act_btn: Button
var party_bar: Control
var party_hint: Label
var toast_box: Control
var joy_base: Panel
var keys_hint: Label
var dlg: DialogueBox
var diary: Diary
var bubbles: Bubbles
var move_hint: Control
var hint_dot: Panel
var has_moved := false
var autosave_t := 0.0
var touch_id := -1
var touch_from := Vector2.ZERO
var touch_t := 0
var touch_moved := false
var notices := 0
var toast_tw: Tween
var was_moving := false
var breath_t := 1.2
var snow_front: SnowFront
# il cestino della Signora (momento di cuore, tappa 4)
var cestino: Sprite3D
var corda: Sprite3D
var cestino_mano: Sprite3D
var mano: Sprite3D
var mano_t := -1.0

func at(c: Array) -> Vector3: return Vector3(c[0] + 0.5, 0, c[1] + 0.5)
func n(text: String) -> Dictionary: return {"who": "", "text": text}
func w(who: String, text: String) -> Dictionary: return {"who": who, "text": text}
func lei() -> bool: return Run.s.get("look", "m") == "f"
func g(m: String, f: String) -> String: return f if lei() else m

var args := {}
func setup(d: Dictionary) -> void: args = d

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # i tocchi sul mondo arrivano al joystick
	L = Pianta.data(); C = L.C
	Run.s.chapter = 1
	var here: Dictionary = Run.s.get("here", {})
	if here.get("canto", 0) == 1:
		for k in here.get("inv", []): inv[k] = true
		for k in here.get("talked", []): talked[k] = true
		for k in here.get("flags", []): flags[k] = true
		counts = here.get("counts", {})
		clock_t = float(here.get("clock", 0))
	world = World.new(L)
	add_child(world)
	populate(here)
	# niente neve davanti alla camera: scenario pulito (Marco, 16/12)
	build_hud()
	bubbles = Bubbles.new(world); add_child(bubbles)
	dlg = DialogueBox.new(); add_child(dlg)
	diary = Diary.new(); add_child(diary)
	dlg.spoke.connect(heard)
	bubbles.said.connect(heard)
	diary.closed.connect(refresh_party)
	diary.quit.connect(func(): leaving = true; Game.go("res://screens/title.gd"))
	save()
	# prove: ?at=x,z mette l'Apprendista in un punto, ?salta salta l'apertura
	var q := str(JavaScriptBridge.eval("location.search")) if OS.has_feature("web") else ""
	var m := RegEx.create_from_string("at=([0-9.]+),([0-9.]+)").search(q)
	if m: hero.position = Vector3(float(m.get_string(1)), 0, float(m.get_string(2))); world.cam_look = hero.position
	if q.contains("banco"): _test_api()
	_save_on_hide()
	# prove (solo con ?banco): ?puzzle=N apre la Folla della Vigilia al livello N (0 = Prima sera, 1 = 1b, 2, 3), con Grazio in squadra
	var mp := RegEx.create_from_string("puzzle=([0-9])").search(q)
	if mp and q.contains("banco"):
		var n := int(mp.get_string(1))
		# come nel gioco vero: alla Folla si arriva sempre con Grazio e con il dono (4 livelli, 1b compreso)
		if not "grazio" in Run.party: Run.recruit("grazio")
		flags["dono"] = true
		later(0.5, func():
			start_puzzle()
			for ch in get_children(): if ch is Folla and n > 0: ch.test_cmd(["level", str(n)]))
	if q.contains("salta") or (mp and q.contains("banco")):
		talked["intro"] = true; flags["piazza"] = true; flags["marsupio"] = true; flags["leggenda"] = true; chasing = false
		place_lanternaio(); set_objective(objective_text()); refresh_bag(); return
	if here.get("canto", 0) == 1 and talked.has("intro"): toast("Partita ripresa")
	else: later(0.3, intro.bind(bool(args.get("saltata", false))))

# ------------------------------------------------------------------ popolare
func populate(here: Dictionary) -> void:
	var start := at(L.start)
	if here.get("canto", 0) == 1 and here.has("pos"): start = Vector3(here.pos[0], 0, here.pos[1])
	hero = world.figure(("apprendista_lei" if lei() else "apprendista_lui") + "_sheet", start, 1.0, Vector2i(6, 3))
	hero.texture = hero_sheet(); hero.hframes = hero_cols
	world.add_ghost(hero)
	halo = world.glow(start + Vector3(0, 0.5, 0), Color("ffb45a"), 1.2, 0.5); halo.visible = false   # F2: niente alone sull'eroe
	world.cam_look = start
	sync_followers()
	world.figure("stella_caduta", at(C.stella) + Vector3(0, 0, -0.1))
	world.glow(at(C.stella) + Vector3(0, 0.4, 0), Color("ffd23f"), 1.4)
	lanternaio = world.person("lanternaio", at(L.lanternaio.se_lo_cerchi))
	place_lanternaio()
	var on_piazza := flags.has("piazza")
	# F8 (Marco 16/12): il Banditore non c'è più nel Canto I: niente ronda, proclama, inseguimento né foto ufficiale
	banditori = []
	for gt in []:   # F8: niente cancelli del proclama sulle scale del Dritto
		gates.append({"c": gt[0], "r": gt[1], "s": world.figure("stendardo_cancello", at(gt))})
		var mk := world.glow(at(gt) + Vector3(0, 0.05, 0.3), Color("ff5ab4"), 0.9, 0.0); gate_marks.append(mk)
	# l'Edizione Buio sul blocco in mezzo al Dritto, gli stendardi della Terrazza
	edb = world.figure("stendardo_edizione_buio", Vector3(12.5, 0.35, 10.04), 2.0)
	# i cartelli (F8, Grafica 16/12): il cartellone dell'Edizione Buio sulle scale, il cartello accanto a Sibilla
	world.figure("cartellone_edizione_buio", Vector3(11.0, 0, 7.95))
	world.figure("cartello_sibilla", at([14, 21]) + Vector3(0, 0, 0.1))
	if not "grazio" in Run.party: grazio = world.person("ser_grazio", at(C.grazio))
	banditrice = world.person("banditrice_del_curvo", at(C.banditrice))
	world.figure("stendardo_vigilia", at(C.stendardo_vigilia) + Vector3(0, 0.2, -0.3))
	# lo stendardo lungo, steso sulla torre del Curvo: lo scivolo dalla Sala alla piazza
	var lungo := world.figure("stendardo_vigilia_lungo", Vector3(21.5, WALL_TOP(), 3.2))
	lungo.rotation = Vector3(-PI / 2, 0, 0); lungo.offset = Vector2(0, -176); lungo.position.z = 3.2
	# il balcone della Signora, non solido, sopra lo sbocco del Dritto
	var bp := at(L.signora.at)
	world.figure("balcone_signora_fronte", bp + Vector3(0, L.signora.elevation - 1.25, 0.4))
	signora = world.person("signora_dei_prodigi", bp + Vector3(0, L.signora.elevation - 0.2, 0.15), false)
	world.glow(bp + Vector3(0, L.signora.elevation + 0.8, 0), Color("ffd9a0"), 2.0, 0.35)
	# Mastro Toppa: le gambe spuntano dal varco del Congegno, verso la camera
	var gap := Vector3(12.5, 0, float(world.congegno_box.end.y) + 0.06)
	toppa = world.person("mastro_toppa_sotto", gap, true)   # con la sagoma: dietro il muro del portone si vede lo stesso
	lenti = world.figure("lenti_sotto_congegno", gap + Vector3(0, 0.2, 0.01), 1.0, Vector2i(2, 1))
	# il cartello di Toppa sul Congegno, lato portone (Grafica, tabella_congegno): leggibile da [12,28]
	world.figure("tabella_congegno", Vector3(12.5, 1.55, float(world.congegno_box.end.y) + 0.04))
	# Sibilla, il suo sigillo a terra, la targa
	# a 1x, piedi al centro del disco rosso del piedistallo (le impronte "fermati qui" sono già sul piano)
	sibilla = world.figure("sibilla_idle", world.plinth_center + Vector3(0, 0.01, 0), 1.0, Vector2i(2, 1))
	world.glow(world.plinth_center + Vector3(0, 1.2, 0.3), Color("ffd9a0"), 2.0, 0.3)
	procession.append(world.figure("carro_senza_rotelle" if inv.has("rotelle") else "carro_processione", Vector3.ZERO))
	for i in 4: procession.append(world.figure("portatore_cammina", Vector3.ZERO, 1.0, Vector2i(4, 1)))
	world.figure("registro_delle_notti", at(C.registro) + Vector3(0, 0, -0.2), 2.0)
	world.figure("progetto_centrale", at(C.centrale) + Vector3(0, 0, 0.1), 2.0)
	world.figure("ruolino_processioni", at(C.ruolino_processioni))
	if not inv.has("tavola_di_legno"): tavola = world.figure("tavola_di_legno", at(C.tavola) + Vector3(0, 0, 0.2))
	if not flags.has("carillon"): carillon = world.figure("carillon_sotto_telo", at(C.carillon))
	# il cestino: se la partita è stata salvata a metà, ricomincia da capo o resta in mano
	if not flags.has("cestino_preso") and not flags.has("cestino_dato"): flags.erase("cestino_cala"); flags.erase("cestino_giu")
	if flags.has("cestino_preso"): cestino_mano = world.figure("cestino_in_mano", hero.position if hero else Vector3.ZERO)
	# Minimo non è nel Canto I (Marco 16/12, 8:25): torna più avanti, prima del Doge
	if not flags.has("timido_fatto"):
		timido = world.figure("puzzle/folla_2", at(C.timido), 1.0, Vector2i(4, 9))
	miccia = world.figure("miccia", at(C.miccia))
	if int(counts.get("arms", 0)) < 2: counts["arms"] = 2
	for i in int(counts.get("arms", 0)): add_arm(i)
	make_targets()

func WALL_TOP() -> float: return World.WALL_H + 0.03

func place_lanternaio() -> void:
	# F7: la leggenda la racconta nell'apertura; poi sta sulla Vedetta fino al portone
	var p: Array = L.lanternaio.se_lo_cerchi
	if flags.has("finale"): p = L.lanternaio.al_portone_finale
	lanternaio.position = at(p)

func sync_followers() -> void:
	for f in followers: world.remove(f)
	followers = []
	for id in Run.party:
		if id == Run.active: continue
		var look: String = (("apprendista_lei" if lei() else "apprendista_lui") + "_24") if id == "tu" else Party.HEROES[id].sprite
		followers.append(world.person(look, hero.position))

# il foglio 6x3 (giù, su, lato; 2 respiro + 4 passi) di chi guida.
# Per chi non ha ancora un foglio suo lo si ricava dal respiro: stessa posa, passo a sobbalzi.
var sheets := {}
# fogli a 12 colonne della Grafica (anim_12.json): idle 4 fotogrammi a 3 fps, camminata 8 a 12 fps;
# quelli vecchi hanno 6 colonne (idle 2, camminata 4)
var hero_cols := 6
func hero_sheet() -> Texture2D:
	hero_cols = 6
	var id: String = Run.active
	var nm12: String = (("apprendista_lei" if lei() else "apprendista_lui") + "_sheet_scrigno_12") if id == "tu" else (Party.HEROES[id].sprite + "_sheet_12")
	if ResourceLoader.exists("res://assets/%s.png" % nm12): hero_cols = 12; return Game.tex(nm12)
	if id == "tu": return Game.tex(("apprendista_lei" if lei() else "apprendista_lui") + "_sheet")
	var name: String = Party.HEROES[id].sprite
	if ResourceLoader.exists("res://assets/%s_sheet.png" % name): return Game.tex(name + "_sheet")
	if sheets.has(name): return sheets[name]
	var idle := "res://assets/%s_idle.png" % name
	var src: Image = (load(idle) as Texture2D).get_image() if ResourceLoader.exists(idle) else Game.tex(name).get_image()
	src.convert(Image.FORMAT_RGBA8)
	var fw := 24; var fh := 32
	var nf := maxi(1, src.get_width() / fw)
	var out := Image.create(fw * 6, fh * 3, false, Image.FORMAT_RGBA8)
	for r in 3:
		for c in 6:
			var k: int = c % nf if c < 2 else 0
			var dy: int = 0 if c < 2 else [0, -1, 0, -1][c - 2]
			out.blit_rect(src, Rect2i(k * fw, 0, fw, fh), Vector2i(c * fw, r * fh + dy + (1 if c >= 2 else 0)))
	sheets[name] = ImageTexture.create_from_image(out)
	return sheets[name]

# cambia chi guida: il personaggio sotto il dito diventa chi si è scelto, gli altri seguono
func apply_leader() -> void:
	if hero == null: return
	hero.texture = hero_sheet(); hero.hframes = hero_cols; hero.vframes = 3
	for g in world.ghosts:
		if g[0] == hero: g[1].texture = hero.texture; g[1].hframes = hero_cols; g[1].vframes = 3; g[1].material_override.set_shader_parameter("texture_albedo", hero.texture)
	sync_followers()

# tutto ciò con cui si può interagire
func make_targets() -> void:
	var add := func(o: Dictionary): targets.append(o)
	add.call({"id": "lanternaio", "fig": lanternaio, "label": "Parla", "act": talk_lanternaio})
	for b in banditori: add.call({"id": b.id, "fig": b.s, "label": "Parla", "on": func(): return flags.has("piazza") and photo_t < 0, "act": talk_banditore.bind(b)})
	add.call({"id": "banditrice", "fig": banditrice, "label": "Parla", "act": talk_banditrice})
	add.call({"id": "stella", "pos": at(C.stella) + Vector3(0, 0, 0.6), "label": "Guarda", "act": look_at.bind("stella")})
	add.call({"id": "targa", "pos": at([12, 17]), "label": "Leggi", "act": look_at.bind("targa")})
	add.call({"id": "cartellone", "pos": Vector3(11.0, 0, 8.0), "label": "Leggi", "act": look_at.bind("cartellone")})
	add.call({"id": "tabella_congegno", "pos": Vector3(12.5, 1.2, float(world.congegno_box.end.y) + 0.3), "label": "Leggi", "reach": 2.0, "act": read_tabella})   # in alto: il clic sul cartello non ruba quello su Toppa
	add.call({"id": "cartello_sibilla", "pos": at([14, 21]) + Vector3(0, 0, 0.4), "label": "Leggi", "act": look_at.bind("cartello_sibilla")})
	add.call({"id": "stendardo_intero", "pos": Vector3(22.0, 0, 26.5), "label": "Leggi", "act": look_at.bind("stendardo_intero")})
	add.call({"id": "centrale", "pos": at(C.centrale), "label": "Guarda", "act": look_at.bind("centrale")})
	add.call({"id": "quasi", "pos": at(C.quasi), "label": "Guarda", "act": look_at.bind("quasi")})
	add.call({"id": "archivio", "pos": at(C.archivio), "label": "Guarda", "act": look_at.bind("archivio")})
	add.call({"id": "ruolino", "pos": at(C.ruolino_processioni), "label": "Leggi", "act": read_ruolino})
	add.call({"id": "sibilla", "pos": at([12, 21]), "reach": 1.2, "label": "Ascolta", "act": talk_sibilla})
	add.call({"id": "toppa", "pos": at(C.toppa), "reach": 1.5, "priority": true, "label": "Parla", "act": talk_toppa})
	add.call({"id": "grazio", "pos": at(C.grazio), "label": "Parla", "on": func(): return grazio != null, "act": talk_grazio})
	add.call({"id": "finestra", "pos": at(C.stendardi_sala) + Vector3(0, 0, 0.4), "label": "Guarda", "on": func(): return grazio != null and flags.has("grazio_sfida"), "act": banners})
	add.call({"id": "scivolo", "pos": at(L.slide.da), "reach": 1.2, "priority": true, "label": "Scivola", "on": func(): return "grazio" in Run.party and sliding < 0, "act": slide})
	add.call({"id": "registro", "pos": at(C.registro), "label": func(): return "Leggi" if lens() else "Guarda", "act": registro})
	add.call({"id": "tavola", "pos": at(C.tavola) + Vector3(0, 0, 0.2), "label": func(): return "Raccogli" if lens() else "Guarda", "on": func(): return not inv.has("tavola_di_legno"), "act": take_tavola})
	add.call({"id": "carillon", "pos": at(C.carillon), "label": "Guarda", "on": func(): return not flags.has("carillon"), "act": take_carillon})
	add.call({"id": "signora", "pos": at(L.signora.talk_from), "reach": 1.3, "priority": true,
		"label": func(): return "Dona" if flags.has("carillon") and not flags.has("carillon_dato") else "Parla",
		"on": func(): return flags.has("piazza") and photo_t < 0 and cestino == null, "act": talk_signora})   # col cestino appeso, il tocco va al cestino
	add.call({"id": "carro", "fig": procession[0], "reach": 1.8, "priority": true, "label": "Prendi",
		"on": func(): return not inv.has("rotelle") and bowing and bow_t <= grab_window() and photo_t < 0, "act": take_rotelle})
	add.call({"id": "timido", "fig": timido, "label": "Parla", "on": func(): return timido != null and not flags.has("timido_segue"), "act": talk_timido})
	add.call({"id": "cestino", "fig_fn": func(): return cestino, "label": "Prendi", "priority": true, "reach": 2.2,
		"on": func(): return cestino != null and cestino.position.y < 1.2, "act": take_cestino})
	# i bracci che Toppa monta sulla scorciatoia: si vedono, si toccano, ma tengono (Marco 16/12: "devo afferrarlo")
	add.call({"id": "braccio", "fig_fn": nearest_arm, "label": "Afferra", "reach": 0.9, "priority": true,
		"on": func(): return not arms.is_empty() and not flags.has("puzzle_fatto") and talked.has("congegno") and not flags.has("cestino_preso"), "act": grab_arm})   # prima si incontra Toppa
	add.call({"id": "miccia", "pos": at(C.miccia), "label": "Accendi", "on": func(): return flags.has("piazza"), "act": light_fuse})

func lens() -> bool: return Run.active == "grazio"
func grab_window() -> float: return L.procession.grab_long if flags.has("ruolino") else L.procession.grab

func where(tg: Dictionary) -> Vector3:
	var f = tg.get("fig")
	if tg.has("fig_fn"): f = tg.fig_fn.call()
	if f != null and is_instance_valid(f): return f.position
	return tg.get("pos", Vector3(-99, 0, -99))

# ------------------------------------------------------------------ 3. dopo l'apertura (F1/F7)
# Il Lanternaio ha già raccontato la leggenda e dato la missione nei primi piani: qui si parte, sulla Terrazza.
func intro(saltata := false) -> void:
	if talked.has("intro"): return
	talked["intro"] = true; flags["leggenda"] = true
	Run.note("Il primo giorno. Lo Scrigno della Vigilia ricorda ogni viaggio, e stanotte nessuno gliene ha dato uno da ricordare.")
	Run.note("La missione: riportare lo Scrigno a Pero entro mezzanotte. Cinque Canti: la Cittadella, il Vallo, la Fiera, la Piana della Nebbia, la Forgia di Pero.")
	gain_xp(Party.XP.talk, "la leggenda")
	place_lanternaio()
	set_objective(objective_text())
	if saltata: later(1.2, func(): bubbles.pop(lanternaio, "Va bene. Saltate pure. Non è che ci ho messo una vita.", "lanternaio"))
	# il primo passo guidato: un cerchio d'oro a terra, sparisce al primo passo
	circle = world.glow(at([12, 6]) + Vector3(0, 0.05, 0), Color("ffd23f"), 1.6, 0.8)
	chasing = false
	save()

func enter_piazza() -> void:
	flags["piazza"] = true
	chasing = false
	for b in banditori: b["walk_home"] = true
	scripted = true
	set_objective("")
	bubbles.pop(signora, "Il Prodigio dell'anno. Uno a testa.", "signora", 3.0)
	later(1.6, func():
		var gm := Gesto.new("marsupio"); overlay(gm)
		gm.done.connect(func(_r):
			flags["marsupio"] = true
			refresh_bag()
			world.swap(signora, "signora_mano_alzata")
			Audio.music_once("momento_signora"); music_hold = t + 9.0
			bubbles.pop(signora, "Riaccendiamola qui. Stasera. E più grande di prima.", "signora", 3.2)
			later(3.4, func():
				world.swap(signora, "signora_dei_prodigi")
				bubbles.pop(toppa, "Bacio le mani.", "toppa")
				later(2.4, func():
					Audio.sfx("motivo_toppa")
					bubbles.pop(toppa, "Un attimo. Ci sono.", "toppa")
					later(1.6, func():
						scripted = false
						set_objective(objective_text()); save())))))

func objective_text() -> String:
	# Marco 16/12, 8:24: dopo l'intro due obiettivi in parallelo, in qualsiasi ordine (pianta.json, «obiettivi»)
	if flags.has("cestino_preso"): return "Porta il cestino a Mastro Toppa"
	var toppa_ok := flags.has("cestino_dato") and talked.has("congegno")
	var aiuto_ok := "grazio" in Run.party
	if not toppa_ok and not aiuto_ok: return "Trova Mastro Toppa · Trova aiuto"
	if not toppa_ok: return "Trova Mastro Toppa"
	if not aiuto_ok: return "Trova aiuto: Ser Grazio, in cima al Curvo"
	if not flags.has("cuore"): return "Cosa fa Toppa di notte?"
	if not flags.has("dono"): return "Un dono per chi lavora da sotto · %d/3" % gift_parts()
	return "Aiuta la folla: torna da Mastro Toppa"

# dove porta l'obiettivo in corso: il punto per la freccia e la riga d'aiuto
func objective_goal() -> Dictionary:
	var toppa_at := {"at": at(L.cestino.porta_a), "help": "Mastro Toppa: dietro il Congegno, davanti al portone"}
	if flags.has("puzzle_fatto") or flags.has("finale"): return {}
	if flags.has("cestino_preso"): return toppa_at
	if not talked.has("congegno"): return toppa_at
	if not "grazio" in Run.party: return {"at": at(C.grazio), "help": "Ser Grazio: in cima al Curvo, a est. Si sale dalla porta d'argento"}
	if not flags.has("cestino_dato"): return {"at": at(L.cestino.cala_a), "help": "Passa sotto il balcone della Signora, in piazza"}
	if not flags.has("cuore"): return {"at": at(C.registro), "help": "Il laboratorio di Toppa, a ovest: con Grazio alla guida si legge il registro"}
	if not flags.has("dono"): return {"help": "Tavola, nome inciso, rotelle: cercali con Grazio alla guida"}
	return toppa_at

# la freccia segue la strada vera, non la linea d'aria (QA W-1): punta a una casella qualche passo avanti sul percorso
var arrow_wp := Vector3.ZERO
var arrow_wp_t := -1.0
var arrow_wp_goal := Vector3(-99, 0, -99)
func arrow_waypoint(goal: Vector3) -> Vector3:
	if t < arrow_wp_t and goal == arrow_wp_goal: return arrow_wp
	arrow_wp_t = t + 0.5; arrow_wp_goal = goal
	var a := Vector2i(int(floor(hero.position.x)), int(floor(hero.position.z)))
	var b := Vector2i(int(floor(goal.x)), int(floor(goal.z)))
	var pth := find_path(a, b)
	if pth.is_empty(): arrow_wp = goal
	else:
		# la prima casella del percorso da cui la meta non si vede più in linea retta, al massimo 6 passi avanti
		var k := mini(pth.size() - 1, 5)
		for i in range(1, mini(pth.size(), 6)):
			if not line_free(hero.position, pth[i]): k = i - 1; break
		arrow_wp = goal if k >= pth.size() - 1 else pth[maxi(k, 0)]
	return arrow_wp

func line_free(a: Vector3, b: Vector3) -> bool:
	var n := int(ceil(Vector2(b.x - a.x, b.z - a.z).length() * 3.0))
	for i in range(1, n + 1):
		var q := a.lerp(b, float(i) / float(n))
		if world.is_solid(int(floor(q.x)), int(floor(q.z))): return false
	return true

func objective_help_text() -> String: return String(objective_goal().get("help", ""))

func update_obj_arrow() -> void:
	var gl := objective_goal()
	var ht := String(gl.get("help", "")) if objective.text != "" else ""
	if objective_help.text != ht:
		objective_help.text = ht; objective_help.position.y = objective.position.y + objective.size.y + 2
		obj_panel.set_goal(objective.text, ht, HELP2)
	obj_arrow.visible = gl.has("at") and talked.has("intro") and not busy() and objective.text != ""
	if not obj_arrow.visible: return
	var gp: Vector3 = gl.at
	if Vector2(gp.x - hero.position.x, gp.z - hero.position.z).length() < 1.6: obj_arrow.visible = false; return
	gp = arrow_waypoint(gp)
	var sp := world.to_ui(gp + Vector3(0, 1.4, 0))
	var vw := Kit.W() * Kit.s(); var vh := Kit.H() * Kit.s()
	var m := Kit.u(28.0)
	var inside := Rect2(m, m * 3.0, vw - m * 2.0, vh - m * 6.0)
	var pulse := 1.0 + 0.12 * sin(t * 5.0)
	obj_arrow.scale = Vector2.ONE * Kit.u(1.6) * pulse
	if inside.has_point(sp):
		# in vista: la freccia punta giù, sopra il punto, e respira
		obj_arrow.rotation = PI / 2.0; obj_arrow.position = sp + Vector2(0, -Kit.u(10) - sin(t * 4.0) * Kit.u(4))
	else:
		var c := Vector2(vw, vh) / 2.0
		var d := (sp - c)
		if d.length() < 1.0: d = Vector2(0, 1)
		var k := minf(absf((inside.size.x / 2.0) / maxf(0.001, absf(d.x))), absf((inside.size.y / 2.0) / maxf(0.001, absf(d.y))))
		obj_arrow.position = c + d * minf(1.0, k); obj_arrow.rotation = d.angle()

func gift_parts() -> int:
	var c := 0
	for k in ["tavola_di_legno", "nome_inciso", "rotelle"]: if inv.has(k): c += 1
	return c

func traces() -> int:
	var c := 0
	for k in ["edizione_buio", "giro_processione", "congegno"]: if talked.has(k): c += 1
	return c

func trace_done(id: String, why: String) -> void:
	talked[id] = true
	gain_xp(Party.XP.trace, why)
	if traces() == 3:
		Run.note(L.truth)
		later(0.6, func(): toast("La verità del Canto", L.truth))
	set_objective(objective_text()); save()

# ------------------------------------------------------------------ 6. le tre tracce
func edizione_buio() -> void:
	# la traccia si conta da sola, passando sotto il balcone del Dritto
	bubbles.pop(edb, "Edizione Buio! La Vigilia come non l'avete mai vista!")
	Run.note("L'Edizione Buio: nessuno vuole riaccendere la Stella. Spenta vende meglio.")
	trace_done("edizione_buio", "traccia")

# ------------------------------------------------------------------ 7. Mastro Toppa
func talk_toppa() -> void:
	if flags.has("puzzle_fatto") or leaving: return   # nel finale Toppa non riapre la Folla
	if flags.has("cestino_preso"): return give_cestino(true)
	if flags.has("timido_segue"): return timido_scene()
	var lead := []
	if Run.active == "grazio" and not talked.has("grazio_congegno"):
		talked["grazio_congegno"] = true
		lead = [w("grazio", "Tre piani. Per una lanterna."), w("toppa", "Quattro, con la cantina."), w("grazio", "E nemmeno un'insegna.")]
	if not talked.has("congegno"):
		var l := [n("Dietro il Congegno, davanti al portone chiuso, sporgono due gambe. Poi due lenti spesse.")]
		l.append_array(lead)
		l.append_array([w("toppa", "Un attimo. Ci sono."),
			{"choices": [{"text": "Mi apri il portone?", "reply": [w("toppa", "Aprirlo? Me lo costruisco.")]},
				{"text": "Ti serve una mano?", "reply": [w("toppa", "Come la vedi?"), n("Non aspetta la risposta.")]},
				{"text": "(Resta in silenzio)", "silent": true, "reply": [w("toppa", "Vuoi sapere se esco. No. Però grazie di averlo chiesto.")]}]},
			w("toppa", "La Signora ha detto: riaccendiamola qui, stasera. Questo serve a quello."),
			w("toppa", "Finché non è finito, il portone resta chiuso. Per sicurezza. Bacio le mani."),
			w("toppa", "Domanda. La Stella sta in cima. E chi non ci arriva?")])
		say(l, func():
			Run.note("Il Congegno: la Signora vuole la Stella riaccesa qui, stasera. Finché non è finito, il portone resta chiuso.")
			trace_done("congegno", "traccia"))
		return
	var l2 := lead.duplicate()
	if not "grazio" in Run.party:
		l2.append(w("toppa", "Domanda. Sei salito al Curvo? Lassù c'è uno che legge le mie misure."))
	elif not flags.has("cuore") and not talked.has("toppa_ancora"):
		talked["toppa_ancora"] = true
		l2.append(w("toppa", "Ancora qui? Il portone è chiuso anche se mi guardi. Ci ho provato."))
	else: l2.append(w("toppa", bubbles.next_line("toppa", ["La serratura del portone l'ho fatta io. Vediamo se regge.",
		"Ho fatto una macchina che compila il modulo. Adesso serve un modulo per la macchina.",
		"C'è una cosa nel deposito. Non guardarla. Non è pronta."])))
	if not flags.has("dono"):
		# la Folla si apre solo dopo i sei obiettivi (meccaniche.md): prima Toppa rimanda all'obiettivo
		l2.append(w("toppa", "Domanda. Ti sembra finito? A me no. Manca un pezzo."))
		say(l2); return
	l2.append({"choices": [{"text": g("Sono pronto.", "Sono pronta."), "action": "puzzle", "reply": [w("toppa", "Ci sono.")]},
		{"text": "Non ancora.", "reply": [w("toppa", "Un attimo, allora.")]},
		{"text": "(Resta in silenzio)", "silent": true, "reply": [w("toppa", g("Non è pronto. Lo dico io per lui. Torna dopo.", "Non è pronta. Lo dico io per lei. Torna dopo."))]}]})
	say(l2, func(a): if a == "puzzle": start_puzzle())

# ------------------------------------------------------------------ 8. la Signora dei Prodigi
func talk_signora() -> void:
	if flags.has("carillon") and not flags.has("carillon_dato"): return give_carillon()
	var lines := []
	if flags.has("marsupio") and not talked.has("signora_marsupio"):
		talked["signora_marsupio"] = true; lines.append(w("signora", "Visto? Qualcuno lo mette."))
	elif flags.has("carillon_dato"): lines.append(w("signora", "Lo tengo io. Non ditelo a nessuno."))
	elif flags.has("stendardo_caduto"): flags.erase("stendardo_caduto"); lines.append(w("signora", "La gestiamo."))
	else: lines.append(w("signora", bubbles.next_line("signora", ["Più grande di prima. Si può sempre.",
		"Per domani si può? Per stasera, intendo. Per un'ora fa."])))
	var first := not talked.has("signora")
	talked["signora"] = true
	say(lines, func(): if first: gain_xp(Party.XP.talk, "ascolto"))

func give_carillon() -> void:
	# nessun narratore: lei guarda i fuochi, tu carichi il carillon, la musica parte mentre giri
	bubbles.pop(signora, "Previsto.", "signora")
	later(1.4, func():
		var gm := Gesto.new("carillon"); overlay(gm)
		gm.done.connect(func(_r):
			flags["carillon_dato"] = true; ritratto("carillon_dato")
			var lines := [w("signora", "Questo non l'ho chiesto."), w("toppa", "Appunto."), w("signora", "Questa non la gestisco.")]
			if not flags.has("puzzle_fatto"):
				flags["aiuto_signora"] = true
				lines.append(w("signora", "Rimetterà un pezzo. Lo fa sempre. Aspetta che passi."))
			say(lines, func():
				gain_xp(20, "dono nascosto")
				Run.note("Il carillon finito, dato alla Signora dei Prodigi. «Questo non l'ho chiesto.» «Appunto.»")
				Run.s.albo["carillon"] = true
				refresh_bag(); save())))

# ------------------------------------------------------------------ 9. i Banditori
func talk_banditore(b: Dictionary) -> void:
	var first := not talked.has(b.id)
	talked[b.id] = true
	var line: String = bubbles.next_line(b.id, b.talk)
	counts["banditore_parla"] = int(counts.get("banditore_parla", 0)) + 1
	if int(counts.banditore_parla) >= 3: ritratto("banditore_3")
	if line.begins_with("Non passate"): flags["aiuto_banditore"] = true
	say([w(b.id, line)], func(): if first: gain_xp(Party.XP.talk, "ascolto"))

func talk_banditrice() -> void:
	if not talked.has("banditrice"):
		say([n("Sotto l'unico stendardo con una parola sola: Vigilia."), w("banditrice", "Ti piace il mio stendardo?"),
			{"choices": [{"text": "È bellissimo.", "reply": [w("banditrice", "Lo so. Ma sentirlo da qualcuno che non è pagato fa piacere.")]},
				{"text": "Dice poco.", "reply": [w("banditrice", "Dice quello che serve. Gli altri ci aggiungono il resto, in grassetto.")]},
				{"text": "(Resta in silenzio)", "silent": true, "reply": [w("banditrice", "Hai letto e hai capito. È tutto quello che chiedo.")]}]}], func():
			talked["banditrice"] = true; gain_xp(Party.XP.talk, "una parola sola"); save())
		return
	if "grazio" in Run.party and not talked.has("banditrice_grazio"):
		talked["banditrice_grazio"] = true
		say([w("grazio", "Qui ci arrivano."), w("banditrice", "Lo so.")]); return
	say([w("banditrice", bubbles.next_line("banditrice", ["Hai letto e hai capito. È tutto quello che chiedo.",
		"Senza di lui gli stendardi non si srotolano. Ma non dirglielo."]))])

# ------------------------------------------------------------------ 10. Sibilla
func talk_sibilla() -> void:
	var first := not talked.has("sibilla")
	talked["sibilla"] = true
	sib_talk = 3.0
	counts["sibilla_parla"] = int(counts.get("sibilla_parla", 0)) + 1
	if int(counts.sibilla_parla) >= 3: ritratto("sibilla_3")
	var lines := []
	if "grazio" in Run.party and Run.active == "grazio" and not talked.has("sibilla_grazio"):
		talked["sibilla_grazio"] = true
		lines = [w("sibilla", g("Ogni strada ha due direzioni. Quasi nessuno guarda la seconda.", "Chi corre vede le insegne. Chi cammina vede le persone.")),
			w("grazio", "Kerning discutibile. Ma ha ragione.")]
	else:
		lines = [w("sibilla", bubbles.next_line("sibilla", [g("Benvenuto! Il consiglio di Sibilla: non fermatevi davanti a Sibilla.", "Benvenuta! Il consiglio di Sibilla: non fermatevi davanti a Sibilla."),
			g("Ogni strada ha due direzioni. Quasi nessuno guarda la seconda.", "Chi corre vede le insegne. Chi cammina vede le persone."),
			"Chiedimi qualsiasi cosa. Risponderò con entusiasmo a una domanda simile.",
			"Il proclama delle sei l'ha scritto il Congegno. Io ci ho messo la faccia."]))]
	say(lines, func():
		if first:
			gain_xp(5, "ascolto")
			later(0.4, func(): bubbles.pop(lanternaio, "Ha ragione. Infatti nessuno l'ascolta.", "lanternaio")))

# ------------------------------------------------------------------ 11. Ser Grazio
# Copione v4, ordine di Marco (16/12, 9:39): incontro, presentazione, menu di domande, sfida degli stendardi,
# reclutamento (dialoghi/grazio-canto-1-motore.md). Il Lanternaio qui non c'è: è sulla Vedetta.
const GRAZIO_Q := [
	["fai", "Cosa fai quassù?", "Scrivo il regno. Gli altri lo gridano.", "Ogni insegna qui l'ho disegnata io. Se nessuno lo nota, ho lavorato bene."],
	["stendardi", "Cos'hanno gli stendardi?", "Undici parole, tutte in grassetto. Quando tutto grida, non si sente niente.", "Una cosa importante per stendardo. Le altre in piccolo. Si chiama gerarchia."],
	["nome", "Perché ti chiamano Grazio?", "Per le grazie: i piedini delle lettere. Le tengono in piedi, come certa gente.", "I capi le vogliono togliere, «più moderno». Poi si chiedono perché crolla tutto."],
	["lanternaio", "Com'è lavorare col Lanternaio?", "Mi chiede «più grande». Poi «in grassetto». Poi «più grande e in grassetto».", "Il guaio è che sul resto ha ragione. Sulla tipografia, mai."],
	["toppa", "E Mastro Toppa?", "Le sue macchine sono brutte e funzionano. Le scritte dei capi, il contrario.", "Se mi chiamava prima, il Congegno aveva un'insegna. E un piano in meno."],
	["scrivere", "Come si scrive bene?", "Togli parole finché fa male. Poi togline un'altra.", "Poi lascia bianco intorno. Il bianco non costa niente: per questo i capi lo riempiono."],
]

func talk_grazio() -> void:
	if flags.has("grazio_sfida"):
		say([w("grazio", "Guarda meglio.")], banners); return
	if flags.has("grazio_visto"): return grazio_menu()
	flags["grazio_visto"] = true
	say([w("grazio", "Non scendo per quelle scale. Non con quegli stendardi."),
		w("grazio", "Ser Grazio, Maestro delle Lettere. Insegne, sigilli, stendardi: le scritte del regno.")], func():
		gain_xp(Party.XP.talk, "ascolto"); grazio_menu())

func grazio_menu() -> void:
	var ch := [{"text": "Vieni con me?", "action": "vieni", "reply": []}]
	for q in GRAZIO_Q:
		ch.append({"text": q[1], "action": q[0], "spent": talked.has("grazio_" + q[0]), "reply": [w("grazio", q[2]), w("grazio", q[3])]})
	var shown := Time.get_ticks_msec()
	counts["grazio_menu"] = shown
	later(14.0, func():
		if grazio and int(counts.get("grazio_menu", 0)) == shown and dlg.is_open and not dlg.choosing.is_empty():
			bubbles.pop(grazio, "Allora? Vieni, o devo spaziare anche l'attesa?", "grazio"))
	say([{"choices": ch}], func(a):
		counts["grazio_menu"] = 0
		if a == "vieni":
			grazio_sfida(); return
		if a != "": talked["grazio_" + a] = true
		grazio_menu())

func grazio_sfida() -> void:
	flags["grazio_sfida"] = true
	say([w("grazio", "Da qui se ne vedono cinque. Uno ha gli spazi sbagliati. Gli altri quattro anche, ma meno."),
		w("grazio", "Trovalo e vengo con te. Se non lo trovi, scendo a correggerli tutti. Ci vediamo a Pasqua.")], banners)

func banners() -> void:
	var gm := Gesto.new("stendardi"); overlay(gm)
	gm.done.connect(func(r): if r == true: grazio_joins())

func grazio_joins() -> void:
	scripted = true
	say([w("grazio", "Hai guardato."), w("grazio", g("Sei il secondo nella storia. Il primo ero io.", "Sei la seconda nella storia. La prima ero io.")),
		n("Gli porgi il foglio della Compagnia."),
		w("grazio", "Chi ti manda? Il Lanternaio. È in ritardo anche per mandare la gente."),
		n("Vede lo Scrigno nel marsupio, e il sigillo."),
		w("grazio", "Quelle le ho incise io. L'unica cosa dritta della Cittadella."),
		w("grazio", "Io non firmo. Disegno le firme degli altri: la mia verrebbe troppo bella."),
		n("Tira fuori un tipometro d'ottone e lo appoggia sul foglio. Corpo, interlinea."),
		w("grazio", "Ma vengo. Le misure tornano."), w("grazio", "Interlinea onesta. Rara."),
		w("grazio", "Il foglio però lo rifacciamo. Margini da principianti."),
		n("Guarda il marsupio. Non dice niente."),
		w("grazio", "Le scale si scendono una riga alla volta. Dal bordo, non prima.")], func():
		scripted = false
		flags.erase("grazio_sfida")
		Run.recruit("grazio"); ritratto("grazio_unito")
		Audio.sfx("motivo_grazio")
		world.remove(grazio); grazio = null
		sync_followers()
		gain_xp(Party.XP.recruit, "Ser Grazio")
		Run.note("Ser Grazio, Maestro delle Lettere, si è unito. Non firma niente, ma ha misurato il foglio: le misure tornano.")
		toast("Ser Grazio si unisce", "Ser Grazio ti insegna Guarda meglio e Una riga alla volta: clicca il suo ritratto, o premi Q.")
		later(4.2, func(): toast("Lo stendardo Vigilia", "Dalla finestra della Sala si scende in piazza scivolando. Clicca Scivola, o premi E."))
		refresh_party(); set_objective(objective_text()); save())

# ------------------------------------------------------------------ lo scivolo e la foto ufficiale
func slide() -> void:
	if busy() or sliding >= 0: return
	sliding = 0.0
	ritratto("scivolato")
	if Run.active != "tu": Run.set_active("tu"); apply_leader(); refresh_party()
	hero.texture = Game.tex(("apprendista_lei" if lei() else "apprendista_lui") + "_scivola"); hero.hframes = 2; hero.vframes = 1
	path.clear()
	Audio.sfx("sfx_scivolo")
	bubbles.pop(followers[0] if not followers.is_empty() else hero, "Con questo sì. Ci si arriva.", "grazio")
	later(1.2, func(): bubbles.pop(banditrice, "Piano con le pieghe!", "banditrice"))

func update_slide(dt: float) -> void:
	sliding += dt
	var a := at(L.slide.da); var b := at(L.slide.a)
	var top := Vector3(21.5, WALL_TOP(), 13.4)
	var u: float = minf(1.0, sliding / float(L.slide.durata_s))
	var p: Vector3
	if u < 0.8: p = a.lerp(top, u / 0.8); p.y = lerpf(0.0, WALL_TOP(), minf(1.0, u * 6.0))
	else: p = top.lerp(b, (u - 0.8) / 0.2)
	hero.position = p; hero.frame = int(sliding * 8) % 2
	for f in followers: f.position = p + Vector3(0, 0, -0.6)
	if u >= 1.0:
		sliding = -1.0
		hero.texture = hero_sheet(); hero.hframes = hero_cols; hero.vframes = 3
		hero.position = b
		trail.clear(); path.clear()

func start_photo() -> void:
	if banditori.is_empty(): return   # F8: niente foto ufficiale senza Banditore
	flags["foto"] = true
	photo_t = 0.0
	var P: Dictionary = L.photo
	banditori[0].s.position = at(L.banditore.ronda[1])   # dal capo della ronda più vicino allo scivolo
	for bd in banditori: bd["walk_home"] = false
	bubbles.pop(banditori[0].s, "La foto ufficiale!", "banditore")
	toast("La foto ufficiale", "Nasconditi nella Processione e raggiungi la porta di rame del laboratorio.")

func in_procession() -> bool:
	for p in procession:
		if Vector2(p.position.x - hero.position.x, p.position.z - hero.position.z).length() < 0.95: return true
	return false

func update_photo(dt: float, b: bool) -> void:
	if b: return
	photo_t += dt
	var hidden := in_procession()
	if hidden and int(photo_t * 10) % 40 == 0:
		bubbles.pop(procession[2], bubbles.next_line("portatori_foto", ["Tieni il passo.", "Non guardare l'obiettivo. Noi non lo guardiamo da anni.", "Chi è il nuovo? Ah, gira anche lui."]), "portatore")
	for bd in banditori:
		var s: Sprite3D = bd.s
		if photo_t < 1.0: continue
		var tg: Vector3 = hero.position if not hidden else bd.home
		var d := Vector2(tg.x - s.position.x, tg.z - s.position.z)
		if d.length() > 0.05:
			s.position += Vector3(d.x, 0, d.y).normalized() * minf(d.length(), SPEED * 1.2 * dt); s.flip_h = d.x < 0
		if not hidden and Vector2(hero.position.x - s.position.x, hero.position.z - s.position.z).length() < 0.6:
			return photo_caught()
	var lab: Array = L.doors.laboratorio.at
	if hero.position.x < lab[0] + 1.0 and absf(hero.position.z - (lab[1] + 0.5)) < 1.6:
		end_photo(false)

func photo_caught() -> void:
	photo_t = -1.0
	frozen = 5.0
	Run.s.albo["foto"] = "presa"
	var gm := Gesto.new("foto"); add_child(gm)
	gm.done.connect(func(_r): end_photo(true))

func end_photo(caught: bool) -> void:
	photo_t = -1.0
	for bd in banditori: bd["walk_home"] = true
	if caught:
		Run.note(g("Foto ufficiale dell'Edizione Buio. Ci sei anche tu, venuto malissimo.", "Foto ufficiale dell'Edizione Buio. Ci sei anche tu, venuta malissimo."))
	else:
		Run.s.albo["foto"] = "sfuggita"
		Run.note("Foto ufficiale dell'Edizione Buio. In fondo, un portatore che ti somiglia.")
		gain_xp(10, "sfuggito" if not lei() else "sfuggita")
	save()

# ------------------------------------------------------------------ 12. il laboratorio
# con Grazio in squadra, le cose da leggere gli passano la guida da sole (collaudo Level Design, 16/12)
func lens_auto() -> void:
	if not lens() and "grazio" in Run.party:
		Run.set_active("grazio"); refresh_party(); apply_leader()
		toast("Guida Ser Grazio", "Le scritte minuscole le legge lui.")

func registro() -> void:
	lens_auto()
	if not lens():
		say([n("Un registro chiuso, la grafia minuscola."), n("Ser Grazio leggerebbe anche questo. Passagli la guida: clicca il suo ritratto, o premi Q." if "grazio" in Run.party else "Servirebbe un occhio più allenato del tuo.")]); return
	if flags.has("cuore"):
		say([n("«Ore 4:05, quello per lei. Quasi.»"), w("grazio", "«Quello per lei. Quasi.» Alle quattro e cinque. Sta nel deposito, accanto al Congegno.")]); return
	var gm := Gesto.new("lente", {"lines": ["«Ore 3:12, stendardo del Dritto, aggiustato.»", "«Ore 2:40, fuochi della piazza, aggiustati.»", "«Ore 4:05, quello per lei. Quasi.»"]})
	overlay(gm)
	gm.done.connect(func(_r):
		flags["cuore"] = true; ritratto("cuore")
		# in piazza il martelletto si ferma: si sente
		Audio.sfx("sfx_martelletto_si_ferma")
		Audio.music("stato_silenzio"); music_hold = t + 6.0
		say([n("In fondo a ogni pagina, il disegno di due gambe sotto una macchina."), w("grazio", "Ogni riga è una notte. Nessuna è firmata."),
			w("grazio", "«Quello per lei. Quasi.» Alle quattro e cinque. Sta nel deposito, accanto al Congegno.")], func():
			gain_xp(Party.XP.heart, "prova del cuore")
			Run.note("Il registro delle notti: «Ore 3:12, stendardo del Dritto, aggiustato.» «Ore 2:40, fuochi della piazza, aggiustati.» «Ore 4:05, quello per lei. Quasi.»")
			toast("La prova del cuore", "Ogni notte, da solo, aggiusta quello che la Cittadella rompe.")
			set_objective(objective_text()); save()))

func take_tavola() -> void:
	lens_auto()
	if not lens(): say([n("Una pila di progetti. Centrali, congegni, una candela con tre motori.")]); return
	say([n("Sotto la pila, una tavola dritta e liscia, con le quote a margine."), n("Ser Grazio la gira due volte."), w("grazio", "Questa è progettata.")], func():
		world.remove(tavola); tavola = null; take("tavola_di_legno", "La tavola di legno")
		# il nome, Ser Grazio lo incide sul posto
		later(1.0, func():
			Audio.sfx("sfx_incisione")
			say([n("Ser Grazio prende il bulino. Misura due volte, incide una."), w("grazio", "La spaziatura, almeno, sarà giusta.")], func():
				take("nome_inciso", "Il nome inciso"))))

const LOOKS := {
	"stella": ["Il guscio di vetro si è incrinato. Dentro non c'è più niente: lo Scrigno ce l'hai tu.", ""],
	"cartellone": ["Sul cartellone: «EDIZIONE BUIO. La Vigilia come non l'avete mai vista.» La lampadina in cima è spenta.", ""],
	"cartello_sibilla": ["Un cartello: «Si prega di non sostare davanti a Sibilla.»", ""],
	"stendardo_intero": ["Uno stendardo avanzato, in magazzino: «SOLO PER STANOTTE». Sotto, in piccolo: «e per le prossime tre settimane».", ""],
	"targa": ["Sulla targa: «Inaugurata con grande successo.»", "Le virgolette sono dritte. Qualcuno aveva fretta di festeggiare."],
	"centrale": ["Il progetto di una centrale. A matita: «per la candela del corridoio».", "Mi gira la testa."],
	"quasi": ["Una dozzina di congegni a metà. Ognuno ha un cartellino: «quasi».", "La calligrafia migliora di cartellino in cartellino. I congegni no."],
	"archivio": ["Gonfaloni arrotolati, mai usati: «Processione straordinaria».", "Etichette a mano. Le uniche cose in ordine qui sotto."],
}

# il cartello del Congegno: il primo piano scritto a mano dalla Grafica, poi una riga
func read_tabella() -> void:
	var first := not talked.has("tabella_congegno")
	talked["tabella_congegno"] = true
	show_picture("zoom_tabella_congegno_960", func():
		say([n("«Congegno per riaccendere la Stella. Lavori in corso. Non toccare. T.» La T è ripassata tre volte.")], func():
			if first: gain_xp(Party.XP.sign, "sguardo"); Run.note("Il Congegno di Toppa: una macchina per riaccendere la Stella qui, senza andare a Pero.")))

func show_picture(name: String, then := Callable()) -> void:
	var c := Control.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new(); dim.color = Color(0.02, 0.03, 0.06, 0.82); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(dim)
	var r := TextureRect.new(); r.texture = Game.tex(name); r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); r.offset_left = 40; r.offset_right = -40; r.offset_top = 40; r.offset_bottom = -60
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(r)
	var h := Kit.text("clicca o premi E per chiudere", 14, Kit.HINT, Game.serif_i, HORIZONTAL_ALIGNMENT_CENTER)
	h.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); h.offset_top = -44; h.offset_bottom = -16; c.add_child(h)
	var t0 := Time.get_ticks_msec()
	var close := func():
		if Time.get_ticks_msec() - t0 < 300 or not is_instance_valid(c) or c.is_queued_for_deletion(): return
		c.queue_free()
		if then.is_valid(): then.call_deferred()
	c.gui_input.connect(func(e: InputEvent):
		if Kit.emulated(e): return
		if (e is InputEventMouseButton and not e.pressed) or (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_ESCAPE]): close.call())
	c.modulate.a = 0.0; create_tween().tween_property(c, "modulate:a", 1.0, 0.2)
	overlay(c); c.grab_focus.call_deferred()
	c.focus_mode = Control.FOCUS_ALL

func look_at(id: String) -> void:
	var first := not talked.has(id)
	talked[id] = true
	var lk: Array = LOOKS[id]
	var lines := [w("grazio", lk[1])] if Run.active == "grazio" and lk[1] != "" else [n(lk[0])]
	say(lines, func(): if first: gain_xp(Party.XP.sign, "sguardo"); Run.note(lk[0]))

# ------------------------------------------------------------------ 13. le rotelle
func read_ruolino() -> void:
	var lines := [n("«Giro 1: inchino a Sibilla. Giro 2: inchino a Sibilla.» Fino al giro 4.312."), n("A margine, a matita: «All'inchino il carro rallenta. Non ditelo ai tamburi.»")]
	if Run.active == "grazio": lines.append(w("grazio", "Sempre nello stesso punto. Lì si prende."))
	var first := not flags.has("ruolino")
	flags["ruolino"] = true; ritratto("ruolino")
	say(lines, func():
		if first:
			gain_xp(Party.XP.sign, "il ruolino")
			toast("Il ruolino delle Processioni", "All'inchino davanti a Sibilla il carro rallenta: per le rotelle hai mezzo secondo in più."); save())

func take_rotelle() -> void:
	procession[0].texture = Game.tex("carro_senza_rotelle")
	take("rotelle", "Le rotelle")
	later(0.3, func():
		say([n("Il carro riparte con un sobbalzo. Il corteo non guarda mai in basso.")], func():
			later(1.5, func(): bubbles.pop(procession[1], "Abbiamo sempre fatto così.", "portatore"))))

func take(id: String, name: String) -> void:
	inv[id] = true
	gain_xp(Party.XP.item, "")
	Run.note(name + ".")
	refresh_bag()
	if gift_parts() == 3 and not flags.has("dono"):
		flags["dono"] = true
		later(0.9, func():
			gain_xp(Party.XP.gift, "il dono")
			refresh_bag()
			toast("Un carrello da meccanico", "Tavola, rotelle e un nome inciso. Per qualcuno che lavora sempre da sotto.")
			Run.note("Il dono per Mastro Toppa: un carrello da meccanico, con il suo nome.")
			set_objective(objective_text()); save())
	else: toast(name)
	set_objective(objective_text()); save()

func take_carillon() -> void:
	if not flags.has("cuore"): say([n("Qualcosa sotto un telo. Non è tuo.")]); return
	flags["carillon"] = true
	world.remove(carillon); carillon = null
	say([n("Sotto il telo, un carillon. Finito.")], func():
		toast("Il carillon", "Nel marsupio. Portalo a chi l'ha ispirato, quando vuoi.")
		refresh_bag(); save())

# ------------------------------------------------------------------ 14. Minimo, 15. il Lanternaio
func talk_minimo() -> void:
	flags["minimo"] = true; ritratto("minimo")
	say([n("Sui gradini dell'archivio è seduto un uomo anziano con una mezza luna di carta."),
		w("minimo", "Forse sbaglio, ma... è più semplice di così."), n("Una piccola luce ti si posa sulla lanterna.")], func():
		gain_xp(50, "un incontro")
		Run.s.minimo_light = 1
		Game.settings.minimo = true; Game.save_settings()
		Run.note("Hai incontrato qualcuno.")
		world.remove(minimo); minimo = null
		toast("Una luce protettiva", "Nel puzzle di questo Canto, il primo errore non conta.")
		later(2.0, func(): bubbles.pop(lanternaio, "Non so chi fosse. Non mi piace non saperlo.", "lanternaio"))
		save())

func talk_lanternaio() -> void:
	if not flags.has("piazza"): say([w("lanternaio", "Giù. Le scale sono di là. Io vi raggiungo: ho un mantello da proteggere.")]); return
	if flags.has("leggenda") and not flags.has("mappa"):
		var gm := Gesto.new("vedetta"); overlay(gm)
		gm.done.connect(func(_r):
			flags["mappa"] = true; Run.s.albo["mappa"] = true; ritratto("mappa")
			Run.note("La mappa della Cittadella: tre torri, una piazza, un portone chiuso. A ovest si fa, a est si dice.")
			gain_xp(Party.XP.sign, "la Vedetta"); save())
		return
	var lines := [w("lanternaio", "Qualcuno deve guardare la luce. Ho deciso io chi.")]
	if "grazio" in Run.party: lines = [w("lanternaio", "Il portone lo apre solo chi l'ha chiuso. E lui non lo sa ancora.")]
	if not talked.has("congegno"): lines.append(w("lanternaio", "Già che ci sei: Toppa sta dietro il Congegno, dal lato del portone. Si vedono le gambe."))
	elif not "grazio" in Run.party: lines.append(w("lanternaio", "Già che ci sei: Grazio sta in cima al Curvo. Sali piano, giudica anche i gradini."))
	elif not flags.has("cestino_dato"): lines.append(w("lanternaio", "Già che ci sei: Toppa ha fame alle tre. Lo sa solo la Signora. E adesso io."))
	say(lines)

# ------------------------------------------------------------------ i gesti: miccia, timido, scorciatoia, scenette
func light_fuse() -> void:
	var k := int(counts.get("miccia", 0)); counts["miccia"] = k + 1
	Audio.sfx("sfx_miccia")
	later(0.9, func(): Audio.sfx("sfx_fuoco_oro"))
	var fw := world.glow(at(C.miccia) + Vector3(0, 0.6, 0), Color("ffd23f"), 0.6, 0.9)
	var tw := create_tween(); tw.tween_property(fw, "position:y", 5.0, 0.9)
	tw.tween_callback(func():
		var burst := world.figure("fuoco_oro", fw.position + Vector3(0, -0.5, 0), 3.0)
		world.remove(fw)
		var t2 := create_tween(); t2.tween_property(burst, "modulate:a", 0.0, 1.4); t2.tween_callback(func(): world.remove(burst))
		bubbles.pop(signora, ["Previsto.", "Previsto anche questo.", "Più grande."][mini(k, 2)], "signora"))
	if k == 0: gain_xp(5, "un botto")

func talk_timido() -> void:
	Audio.sfx("sfx_timido")
	say([w("timido", "Volevo solo... lasci stare.")], func():
		flags["timido_segue"] = true
		toast("Il timido", "Ti segue. Accompagnalo da chi sa fare le domande."))

func timido_scene() -> void:
	flags.erase("timido_segue"); flags["timido_fatto"] = true
	Audio.sfx("sfx_timido_aiutato")
	say([w("toppa", "Domanda. Si può tornare a casa senza comprare niente?"), w("timido", "Grazie.")], func():
		gain_xp(15, "una domanda")
		var tw := create_tween(); tw.tween_property(timido, "modulate:a", 0.0, 1.2)
		tw.tween_callback(func(): world.remove(timido); timido = null)
		Run.note("Toppa ha fatto la domanda che il timido non riusciva a fare."); save())

# i bracci tengono chiuso il portone [12,29]: ai lati, [10,29] e [14,29], lontani quanto basta da Toppa perché il tocco vada a lui; la riga 28 resta libera
func add_arm(i: int) -> void:
	var side := -1.0 if i % 2 == 0 else 1.0
	var a := world.figure("braccio_congegno", Vector3(12.5 + side * 2.0, 0.35 + float(i / 2) * 0.22, 29.15), 1.0)
	a.flip_h = side > 0
	arms.append(a)

func nearest_arm() -> Sprite3D:
	var best: Sprite3D = null; var bd := INF
	for a in arms:
		if not is_instance_valid(a): continue
		var d := Vector2(a.position.x - hero.position.x, a.position.z - hero.position.z).length()
		if d < bd: bd = d; best = a
	return best

func grab_arm() -> void:
	var a := nearest_arm()
	if a == null: return
	Audio.sfx("sfx_scorciatoia")
	var x0 := a.position.x
	var tw := create_tween()
	for i in 3: tw.tween_property(a, "position:x", x0 + 0.06, 0.05); tw.tween_property(a, "position:x", x0 - 0.06, 0.05)
	tw.tween_property(a, "position:x", x0, 0.05)
	var k := int(counts.get("presa", 0)); counts["presa"] = k + 1
	say([n(["Lo tiri. Non si muove di un dito.", "Tiene. Toppa le cose le fa per tenere.", "Niente. Sotto il Congegno qualcuno ridacchia."][k % 3]),
		w("toppa", ["Quello tiene chiuso il portone finché il Congegno non è finito. Per sicurezza.", "Domanda. Se lo togli, chi lo rimette? Io. Quindi no.", "Si apre quando ho finito. Aiutami, e finisco prima."][k % 3])])

func shortcut_try() -> void:
	var k := int(counts.get("arms", 0)); counts["arms"] = k + 1
	add_arm(k)
	Audio.sfx("sfx_scorciatoia")
	frozen = 0.6
	hero.position.z -= 0.6
	bubbles.pop(toppa, ["Lì no. Ho messo un braccio. Per sicurezza.", "Un braccio in più, per tenere fermo il primo.", "Adesso per passare serve un modulo. Il modulo è dietro il braccio."][k % 3], "toppa")

func live_scene() -> void:
	# cade uno stendardo; la Signora lo gestisce, cioè lo fa gestire a lui
	var spot := at([[7, 14], [17, 14], [6, 18], [18, 18]].pick_random())
	fallen = world.figure("stendardo_solo_per_stanotte", spot + Vector3(0, 1.0, -0.2))
	var tw := create_tween(); tw.tween_property(fallen, "position:y", 0.0, 0.5); tw.parallel().tween_property(fallen, "rotation:z", 1.4, 0.5)
	Audio.sfx("sfx_scenetta_stendardo")
	flags["stendardo_caduto"] = true
	later(0.8, func(): bubbles.pop(signora, "La gestiamo.", "signora"))
	later(3.0, func():
		Audio.sfx("sfx_finale_martelletto")
		if is_instance_valid(fallen): bubbles.pop(fallen, "Un attimo.", "toppa")
		later(1.6, func():
			if is_instance_valid(fallen):
				var t2 := create_tween(); t2.tween_property(fallen, "rotation:z", 0.0, 0.4); t2.parallel().tween_property(fallen, "position:y", 1.0, 0.4)
				t2.tween_interval(1.5); t2.tween_property(fallen, "modulate:a", 0.0, 0.6); t2.tween_callback(func(): world.remove(fallen))))

# ------------------------------------------------------------------ 16-18. il puzzle e il finale
func start_puzzle() -> void:
	if leaving or flags.has("puzzle_fatto") or overlay_open: return
	save()
	set_objective("Aiuta la folla")
	Audio.sfx("motivo_toppa")
	var fz := Folla.new({"grazio": "grazio" in Run.party, "cuore": flags.has("cuore"), "aiuto_banditore": true,
		"aiuto_signora": flags.has("aiuto_signora"), "minimo": int(Run.s.get("minimo_light", 0)) > 0, "look": Run.s.get("look", "m")})
	overlay(fz)
	fz.done.connect(func(res):
		flags["puzzle_fatto"] = true
		Run.s["stelle_canto1"] = res.get("stelle", {})
		gain_xp(Party.XP.puzzle, "la Folla")
		finale())

func finale() -> void:
	flags["finale"] = true
	place_lanternaio(); lanternaio.position = at([4, 15])   # arriva tardi, dalla piazza
	hero.position = at(C.toppa) + Vector3(-1.0, 0, 0); world.cam_look = hero.position
	Audio.music_once("momento_finale"); music_hold = t + 9999.0
	var full := flags.has("dono")
	var after_cart := func():
		var lines := []
		if full:
			lines = [w("toppa", "Bacio le mani."), w("toppa", "Comodo.")]
			if flags.has("cuore"): lines.append(w("toppa", "Però il mio faceva anche il caffè."))
			if "grazio" in Run.party: lines.append(w("grazio", "Questo lo firmo."))
		else:
			lines = [n("Mastro Toppa si rimette sotto il Congegno senza dire niente.")]
		lines.append_array([n("Toppa esce da sotto e si pulisce le lenti."), w("toppa", "Ci sono."), n("Guarda l'Apprendista."), w("toppa", "Domanda. Come ti chiami?")])
		say(lines, ask_name)
	var cart := func():
		if full:
			var gm := Gesto.new("carrello"); overlay(gm)
			gm.done.connect(func(_r): after_cart.call())
		else: after_cart.call()
	# il momento di cuore della Signora (copione §7): scende dal balcone e appoggia una mano sulla macchina
	if is_instance_valid(signora):
		var tw := create_tween(); tw.tween_property(signora, "position", at([13, 24]) + Vector3(0, 0, 0.3), 1.2)
	later(1.3, func():
		say([n("La Signora dei Prodigi scende dal balcone e appoggia una mano sulla macchina."), w("signora", "La gestiamo."),
			n("Poi, piano, all'Apprendista:"), w("signora", "Io prevedo. Lui fa. Senza di lui non accendo niente. Non diteglielo.")], cart))

func ask_name() -> void:
	var ne := NameEntry.new("Domanda. Come ti chiami?"); overlay(ne)
	ne.done.connect(func(nm: String):
		var who := nm if nm != "" else "l'Apprendista"
		Audio.sfx("sfx_gesso")
		ritratto("nome")
		say([n("Toppa lo scrive col gesso nel registro delle notti, nel suo stile: «Ore 18:58, %s. %s.»" % [who, g("Arrivato", "Arrivata")]), n("Non dice niente."),
			n("Ti mette in mano il martelletto."), w("toppa", "Non ci si rialza finché non è aggiustato."),
			n("Apre il portone con una delle chiavi che lascia sempre nella serratura.")], func():
			Audio.sfx("sfx_finale_portone")
			world.open_portone()
			Run.note("Il martelletto di Mastro Toppa: «Non ci si rialza finché non è aggiustato.»")
			lanternaio.position = at(L.lanternaio.al_portone_finale) + Vector3(1.0, 0, 0)
			later(0.8, closing)))

func closing() -> void:
	var full := flags.has("dono")
	Audio.sfx("sfx_spia")
	Run.s.albo["canto1"] = "colori" if full else "bianco_e_nero"
	Run.s["spie"] = maxi(1, int(Run.s.get("spie", 0)))
	refresh_bag()
	var lines := [w("lanternaio", "Cos'ho perso?"), w("toppa", "Bel tempismo."),
		n("Lo Scrigno, nel marsupio, si scalda. La prima spia si accende."),
		n("Proietta sul muro due gambe sotto una macchina e una piazza piena. Lo Scrigno ricorda." if full else "Proietta sul muro una vignetta in bianco e nero. Lo Scrigno ricorda, ma senza colori.")]
	say(lines, func():
		Audio.sfx("sfx_finale_proiezione")
		Run.note("L'albo della notte, prima vignetta: due gambe sotto una macchina e una piazza piena.")
		bubbles.pop(banditrice, "Viaggio a Pero. Edizione limitata.", "banditrice")
		later(2.4, func():
			var tail := func():
				say([w("signora", "Il Prodigio dell'anno. Ve l'avevo detto che era utile."), w("sibilla", "Il consiglio di Sibilla: partite."),
					w("lanternaio", "Un Canto. Facile. Il prossimo è il Vallo: lì gridano tutti, e nessuno risponde.")], func():
					var rg := Capitolo.new("II", "Il Vallo dell'Eco", "Lunedì.", "capitolo2"); overlay(rg)
					rg.finished.connect(func():
						say([w("lanternaio", "Il Vallo apre lunedì. Io arrivo un po' dopo.")], func():
							Run.s.chapter = 2; Run.s.here = {}; Run.save()
							leaving = true
							Game.go("res://screens/title.gd"))))
			if flags.has("carillon") and not flags.has("carillon_dato"):
				var gm := Gesto.new("carillon"); overlay(gm)
				gm.done.connect(func(_r):
					flags["carillon_dato"] = true; Run.s.albo["carillon"] = true
					say([w("signora", "Questo non l'ho chiesto."), w("toppa", "Appunto."), w("signora", "Questa non la gestisco.")], tail))
			else: tail.call()))

func time_up() -> void:
	if flags.has("tempo"): return
	flags["tempo"] = true
	say([w("lanternaio", "Va bene. Ci penso io."), w("lanternaio", "Facile."), n("Il Lanternaio ti accompagna davanti al Congegno, con quello che hai.")], start_puzzle)

# ------------------------------------------------------------------ stato
func save() -> void:
	if hero == null: return
	var p := hero.position
	Run.s.here = {"canto": 1, "pos": [snappedf(p.x, 0.01), snappedf(p.z, 0.01)], "inv": inv.keys(), "talked": talked.keys(), "flags": flags.keys(),
		"counts": counts, "clock": int(clock_t)}
	Run.save()

func say(lines: Array, cb := Callable()) -> void: path.clear(); dlg.say(lines, cb)

func overlay(c: Control) -> void:
	overlay_open = true; path.clear()
	add_child(c)
	c.tree_exited.connect(func(): overlay_open = false)

func busy() -> bool: return leaving or dlg.is_open or diary.is_open or overlay_open or scripted and dlg.is_open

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
	top_bar = TextureRect.new()
	var gt := GradientTexture2D.new(); var gr := Gradient.new(); gr.set_color(0, Color(Kit.NIGHT, 0.8)); gr.set_color(1, Color(Kit.NIGHT, 0.0)); gt.gradient = gr
	gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1); top_bar.texture = gt; top_bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(top_bar)
	# in alto a sinistra l'ora dentro una lanterna, che si consuma verso mezzanotte
	lantern = Kit.sheet("icone/lanterna_ora", 13); hud.add_child(lantern)
	flame = Kit.sheet("icone/lanterna_ora_fiamma", 4); hud.add_child(flame)
	clock_lbl = Kit.text("18:00", 13, Kit.BRASS, Game.cinzel); clock_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; hud.add_child(clock_lbl)
	# al centro l'obiettivo, su una riga
	objective = Kit.text("", 17, Kit.TEXT, Game.serif_i, HORIZONTAL_ALIGNMENT_CENTER); objective.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8)); objective.add_theme_constant_override("shadow_offset_y", 1)
	hud.add_child(objective)
	objective_help = Kit.text("", 14, Kit.BRASS, Game.serif_i, HORIZONTAL_ALIGNMENT_CENTER)
	objective_help.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.9)); objective_help.add_theme_constant_override("outline_size", 5)
	objective_help.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(objective_help)
	# il pannello della Grafica prende il posto della riga al centro; le due etichette restano come stato (banco)
	objective.visible = false; objective_help.visible = false
	obj_panel = Obiettivi.new(); hud.add_child(obj_panel)
	obj_arrow = Polygon2D.new(); obj_arrow.polygon = PackedVector2Array([Vector2(14, 0), Vector2(-8, -10), Vector2(-3, 0), Vector2(-8, 10)])
	obj_arrow.color = Color("e8c872"); obj_arrow.visible = false; hud.add_child(obj_arrow)
	# a destra il Diario, un libro; il sigillo quando c'è una pagina nuova
	diary_btn = Button.new(); diary_btn.flat = true
	for st in ["normal", "hover", "pressed", "focus"]: diary_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	diary_icon = Kit.sheet("icone/diario", 3); diary_btn.add_child(diary_icon)
	diary_seal = TextureRect.new(); diary_seal.texture = Game.tex("ui/icone/sigillo_nuovo"); diary_seal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	diary_seal.mouse_filter = Control.MOUSE_FILTER_IGNORE; diary_seal.visible = false; diary_btn.add_child(diary_seal)
	press_fx(diary_btn, func(on): Kit.frame(diary_icon, 1 if on else 0))
	diary_btn.pressed.connect(open_diary); hud.add_child(diary_btn)
	# il nome del luogo, in oro, solo quando ci entri
	area_lbl = Kit.text("", 20, Kit.GOLD, Game.cinzel, HORIZONTAL_ALIGNMENT_CENTER); outline(area_lbl)
	area_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8)); area_lbl.add_theme_constant_override("shadow_offset_y", 2)
	area_lbl.modulate.a = 0.0; hud.add_child(area_lbl)
	area_card = Cartiglio.new(); hud.add_child(area_card)
	# il segno sopra chi ti può parlare, e un solo tasto: verbo e cosa
	segno = Kit.sheet("azione/losanga_accesa", 4); segno.visible = false; hud.add_child(segno)
	prompt = Kit.text("", 12, Kit.BRASS, Game.cinzel, HORIZONTAL_ALIGNMENT_CENTER); prompt.visible = false
	prompt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9)); prompt.add_theme_constant_override("shadow_offset_y", 1); hud.add_child(prompt)
	act_btn = Kit.button("Parla", interact, 150, 44, 14); act_btn.visible = false; hud.add_child(act_btn)
	# il vecchio box in basso a destra resta solo come stato (banco); si vede l'etichetta sull'oggetto
	act_btn.modulate.a = 0.0; act_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_act_tag()
	# il marsupio (l'inventario) e lo Scrigno, in basso a sinistra, con il loro nome
	bag_btn = Button.new(); bag_btn.flat = true
	for st in ["normal", "hover", "pressed", "focus"]: bag_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var bbg := Kit.nine("tasto_normale"); bbg.name = "bg"; bag_btn.add_child(bbg)
	var bi := TextureRect.new(); bi.name = "ic"; bi.texture = Game.tex("marsupio"); bi.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; bi.mouse_filter = Control.MOUSE_FILTER_IGNORE; bag_btn.add_child(bi)
	press_fx(bag_btn, func(on): bbg.texture = Game.tex("ui/tasto_premuto" if on else "ui/tasto_normale"))
	bag_btn.pressed.connect(toggle_bag); hud.add_child(bag_btn)
	bag_lbl = Kit.text("MARSUPIO", 12, Kit.BRASS, Game.cinzel, HORIZONTAL_ALIGNMENT_CENTER); outline(bag_lbl); hud.add_child(bag_lbl)
	scrigno_bg = Kit.nine("pannello_brunito"); hud.add_child(scrigno_bg)
	scrigno_icon = TextureRect.new(); scrigno_icon.texture = Game.tex("scrigno"); scrigno_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scrigno_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(scrigno_icon)
	scrigno_lbl = Kit.text("SCRIGNO", 12, Kit.BRASS, Game.cinzel, HORIZONTAL_ALIGNMENT_CENTER); outline(scrigno_lbl); hud.add_child(scrigno_lbl)
	bag_panel = Control.new(); bag_panel.visible = false; bag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(bag_panel)
	party_bar = Control.new(); party_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(party_bar)
	party_hint = Kit.text("", 11, Kit.BRASS, Game.cinzel); party_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	party_hint.add_theme_constant_override("shadow_offset_y", 1); hud.add_child(party_hint)
	joy_base = Panel.new(); var jb := StyleBoxFlat.new(); jb.bg_color = Color(1, 1, 1, 0.06); jb.border_color = Color(1, 1, 1, 0.25); jb.set_border_width_all(1); jb.set_corner_radius_all(54)
	joy_base.add_theme_stylebox_override("panel", jb); joy_base.size = Vector2(108, 108); joy_base.visible = false; joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(joy_base)
	# suggerimento del primo passo: un cerchio con il dito che trascina, finché non ci si muove la prima volta
	move_hint = Control.new(); move_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring := Panel.new(); var rs := StyleBoxFlat.new(); rs.bg_color = Color(1, 1, 1, 0.05); rs.border_color = Color(Kit.GOLD, 0.5)
	rs.set_border_width_all(2); rs.set_corner_radius_all(54); ring.add_theme_stylebox_override("panel", rs); ring.size = Vector2(108, 108)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE; move_hint.add_child(ring)
	hint_dot = Panel.new(); var ds := StyleBoxFlat.new(); ds.bg_color = Color(Kit.GOLD, 0.85); ds.set_corner_radius_all(14)
	hint_dot.add_theme_stylebox_override("panel", ds); hint_dot.size = Vector2(28, 28); hint_dot.position = Vector2(40, 40)
	hint_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE; move_hint.add_child(hint_dot)
	ring.visible = false; hint_dot.visible = false   # solo PC: niente joystick da mostrare, resta la riga
	var touch := false   # solo PC (Marco, 16/12 16:51): i comandi da tastiera si mostrano sempre
	move_hint_lbl = Kit.text("Clicca dove vuoi andare, o usa WASD o le frecce", 16, Kit.TEXT, Game.serif, HORIZONTAL_ALIGNMENT_CENTER)
	move_hint_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8)); move_hint_lbl.add_theme_constant_override("shadow_offset_y", 2)
	move_hint.add_child(move_hint_lbl)
	move_hint.visible = false; hud.add_child(move_hint)
	# tastiera su Mac e PC: un promemoria nell'angolo per dieci secondi
	keys_hint = Kit.text("Frecce o WASD per camminare · E o Spazio per parlare · Q cambia guida · I il Diario", 12, Kit.BRASS, Game.serif, HORIZONTAL_ALIGNMENT_RIGHT)
	keys_hint.visible = not touch; hud.add_child(keys_hint)
	if not touch: later(10.0, func(): create_tween().tween_property(keys_hint, "modulate:a", 0.0, 1.0))
	hud.resized.connect(layout_hud)
	layout_hud()
	refresh_bag(); refresh_party()
	set_objective(objective_text() if talked.has("intro") else "")

# ogni tocco risponde: il tasto si stringe a 0,96 e suona
func press_fx(b: BaseButton, look: Callable) -> void:
	b.button_down.connect(func():
		look.call(true); b.pivot_offset = b.size / 2
		create_tween().tween_property(b, "scale", Vector2.ONE * 0.96, 0.06); Audio.sfx("sfx_tasto"))
	b.button_up.connect(func():
		look.call(false); create_tween().tween_property(b, "scale", Vector2.ONE, 0.12))

func outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.9)); l.add_theme_constant_override("outline_size", 6)

# una pillola scura sotto le scritte che stanno sopra il mondo (leggibili su qualsiasi fondo, Engagement 16/12)
func fit_pill(l: Label, new_rect := false) -> void:
	if new_rect: l.set_meta("rect", Rect2(l.position, l.size))
	if not l.has_meta("rect"): return   # prima del primo layout non c'è ancora uno spazio da riempire
	var r: Rect2 = l.get_meta("rect")
	var fsz := l.get_theme_font_size("font_size"); var f := l.get_theme_font("font")
	var padx := roundf(fsz * 0.6); var pady := roundf(fsz * 0.15)
	if not l.has_theme_stylebox_override("normal"):
		var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.02, 0.03, 0.07, 0.62)
		l.add_theme_stylebox_override("normal", sb)
	var st: StyleBoxFlat = l.get_theme_stylebox("normal")
	st.set_corner_radius_all(int(fsz)); st.content_margin_left = padx; st.content_margin_right = padx
	st.content_margin_top = pady; st.content_margin_bottom = pady
	var tw := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x + padx * 2.0
	var w := minf(tw, maxf(r.size.x, 1.0)) if l.autowrap_mode != TextServer.AUTOWRAP_OFF else tw
	var lines := 1 if tw <= r.size.x else 2
	l.autowrap_mode = TextServer.AUTOWRAP_OFF if lines == 1 else TextServer.AUTOWRAP_WORD_SMART
	var h := f.get_height(fsz) * lines + pady * 2.0
	l.size = Vector2(w, h)
	l.position = Vector2(r.position.x + (r.size.x - w) / 2.0, r.position.y + (r.size.y - h) / 2.0)

func layout_hud() -> void:
	Kit.measure(get_viewport()); Kit.refont(hud)
	var W := Kit.W(); var H := Kit.H()
	var sl: float = Kit.safe[0]; var st: float = Kit.safe[1]; var sr: float = Kit.safe[2]; var sb: float = Kit.safe[3]
	top_bar.position = Vector2.ZERO; top_bar.size = Kit.uv(W, st + 96)
	Kit.place(lantern, sl + 12, st + 10, 48, 48)
	Kit.place(flame, sl + 12 + 20, st + 10 + 17, 8, 12)
	Kit.put(clock_lbl, sl + 64, st + 10, 70, 48)
	obj_panel.position = Kit.uv(sl + 12, st + 10 + 48 + 8); obj_panel._build()
	Kit.place(diary_icon, 0, 0, 48, 48); diary_icon.position = Vector2.ZERO
	diary_btn.position = Kit.uv(W - sr - 12 - 48, st + 10); diary_btn.size = Kit.uv(48, 48)
	Kit.place(diary_seal, 34, 6, 12, 12)
	var ox := sl + 64 + Kit.pt(48)
	var ow := W - sr - 72 - ox
	Kit.put(objective, ox, st + 10, ow, 48); fit_pill(objective, true)
	Kit.put(area_lbl, sl + 12, st + 64, W - sl - sr - 24, Kit.pt(30))
	# in basso a sinistra: marsupio e Scrigno
	var by := H - sb - 16 - Kit.pt(16) - 56
	var lw := maxf(76.0, Kit.pt(72))   # le etichette in punti veri: sul telefono in verticale sono più larghe
	var bx := sl + maxf(16.0, lw / 2.0 - 28.0 + 16.0)   # l'etichetta MARSUPIO non tocca mai il bordo
	bag_btn.position = Kit.uv(bx, by); bag_btn.size = Kit.uv(56, 56)
	Kit.place(bag_btn.get_node("bg"), 0, 0, 56, 56); bag_btn.get_node("bg").position = Vector2.ZERO
	var bi: TextureRect = bag_btn.get_node("ic"); bi.scale = Vector2.ONE * 2.0 * Kit.s(); bi.position = Kit.uv(6, 14); bi.size = Vector2(22, 14)
	Kit.put(bag_lbl, bx + 28 - lw / 2.0, by + 58, lw, Kit.pt(18))
	var sx := bx + maxf(68.0, lw + 6.0)
	Kit.place(scrigno_bg, sx, by, 56, 56)
	scrigno_icon.scale = Vector2.ONE * 2.0 * Kit.s(); scrigno_icon.size = Vector2(24, 18); scrigno_icon.position = Kit.uv(sx + 4, by + 10)
	scrigno_icon.pivot_offset = Vector2(12, 9)
	Kit.put(scrigno_lbl, sx + 28 - lw / 2.0, by + 58, lw, Kit.pt(18))
	party_bar.position = Kit.uv(sl + 16, by - 12 - party_px()); party_bar.size = Kit.uv(200, party_px())
	Kit.put(party_hint, sl + 16, by - 12 - party_px() - Kit.pt(18), 300, Kit.pt(16))
	move_hint.position = Kit.uv(W / 2.0, H - sb - 130 - Kit.pt(60)) - Vector2(54, 0); move_hint.size = Vector2(108, 150)
	move_hint_lbl.size = Kit.uv(320, Kit.pt(22))
	# in verticale la riga va sopra il cerchio, così non copre le scritte di Marsupio e Scrigno
	move_hint_lbl.position = (Vector2(54, -8) - Kit.uv(160, Kit.pt(22))) if H > W else (Vector2(54, 118) - Kit.uv(160, 0))
	fit_pill(move_hint_lbl, true)
	Kit.put(keys_hint, W - sr - 16 - 560, H - sb - 12 - Kit.pt(16), 560, Kit.pt(16))
	if act_btn.visible: place_act_btn()
	if bag_panel.visible: layout_bag()

# i medaglioni della Compagnia: grandi almeno 44 punti, a scala intera
func party_scale() -> float: return maxf(1.0, roundf(48.0 * Kit.dpr / 80.0)) / Kit.ft
func party_px() -> float: return 80.0 * party_scale() / Kit.s()

# ------------------------------------------------------------------ etichetta d'azione (Grafica: ui/azione, ui/pc)
# Sta sopra l'oggetto o la persona a portata: icona del verbo, verbo, tasto E e clic sinistro. Si clicca anche lei.
var act_tag: Button
var act_tag_for := ""
const VERB_ICON := {"Parla": "parla", "Leggi": "leggi", "Prendi": "prendi", "Afferra": "prendi", "Guarda": "guarda", "Guarda meglio": "guarda",
	"Dona": "consegna", "Consegna": "consegna", "Porta": "consegna", "Regala": "consegna"}

func _nine(path: String, m: int) -> NinePatchRect:
	var r := NinePatchRect.new(); r.texture = Game.tex(path); r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.patch_margin_left = m; r.patch_margin_right = m; r.patch_margin_top = m; r.patch_margin_bottom = m
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE; return r

func _pix(path: String) -> TextureRect:
	var r := TextureRect.new(); r.texture = Game.tex(path); r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE; return r

func build_act_tag() -> void:
	act_tag = Button.new(); act_tag.flat = true; act_tag.visible = false
	for st in ["normal", "hover", "pressed", "focus", "disabled"]: act_tag.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	act_tag.pressed.connect(interact)
	var bg := _nine("ui/azione/etichetta", 10); bg.name = "bg"; act_tag.add_child(bg)
	var bk := _pix("ui/azione/etichetta_becco"); bk.name = "becco"; act_tag.add_child(bk)
	var ic := _pix("ui/azione/icona_parla"); ic.name = "icona"; act_tag.add_child(ic)
	var vl := Kit.text("", 13, Kit.TEXT, Game.cinzel); vl.name = "verbo"; vl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; act_tag.add_child(vl)
	var key := _nine("ui/pc/tasto_tastiera", 6); key.name = "tasto"; act_tag.add_child(key)
	var kl := Kit.text("E", 10, Kit.GOLD_HI, Game.cinzel, HORIZONTAL_ALIGNMENT_CENTER); kl.name = "lettera"; kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; act_tag.add_child(kl)
	var ms := _pix("ui/pc/icona_mouse_sinistro_16"); ms.name = "mouse"; act_tag.add_child(ms)
	hud.add_child(act_tag)

func set_act_tag(verb: String, text: String) -> void:
	var key := verb + "|" + text
	if key == act_tag_for: return
	act_tag_for = key
	var vl: Label = act_tag.get_node("verbo"); vl.text = text
	var ic: TextureRect = act_tag.get_node("icona"); ic.texture = Game.tex("ui/azione/icona_" + VERB_ICON.get(verb, "guarda"))
	var tw := ceilf(Game.cinzel.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.fs(13)).x / Kit.s())
	var h := 26.0
	var x := 8.0
	Kit.place(ic, x, 5, 16, 16); x += 16 + 6
	vl.position = Kit.uv(x, 0); vl.size = Kit.uv(tw + 2, h); x += tw + 8
	var k: NinePatchRect = act_tag.get_node("tasto"); k.scale = Vector2.ONE * Kit.s(); k.position = Kit.uv(x, 4); k.size = Vector2(18, 18)
	var kl: Label = act_tag.get_node("lettera"); kl.position = Kit.uv(x, 4); kl.size = Kit.uv(18, 18); x += 18 + 4
	Kit.place(act_tag.get_node("mouse"), x, 5, 16, 16); x += 16 + 8
	var bg: NinePatchRect = act_tag.get_node("bg"); bg.scale = Vector2.ONE * Kit.s(); bg.position = Vector2.ZERO; bg.size = Vector2(x, h)
	act_tag.size = Kit.uv(x, h + 6); act_tag.custom_minimum_size = act_tag.size
	act_tag.modulate.a = 0.0; act_tag.set_meta("y_in", 4.0)
	var tw2 := create_tween(); tw2.tween_property(act_tag, "modulate:a", 1.0, 0.15)
	tw2.parallel().tween_method(func(v: float): act_tag.set_meta("y_in", v), 4.0, 0.0, 0.15)

# l'etichetta sta sopra la losanga; mai fuori schermo, il becco resta sull'oggetto
func place_act_tag(anchor: Vector2) -> void:
	var w := act_tag.size.x; var hh := Kit.u(26)
	var x := clampf(anchor.x - w / 2.0, Kit.u(8), Kit.u(Kit.W()) - w - Kit.u(8))
	var y := anchor.y - hh - Kit.u(8)
	var below := y < Kit.u(84)   # sotto la riga dell'obiettivo non si va: allora l'etichetta scende sotto la losanga
	if below: y = anchor.y + Kit.u(30)
	y += Kit.u(float(act_tag.get_meta("y_in", 0.0)))
	act_tag.position = Vector2(x, y).round()
	var bk: TextureRect = act_tag.get_node("becco")
	bk.visible = not below
	Kit.place(bk, clampf((anchor.x - x) / Kit.s() - 5.0, 6.0, w / Kit.s() - 16.0), 24, 10, 6)

func place_act_btn() -> void:
	var W := Kit.W(); var H := Kit.H()
	var lbl: Label = act_btn.get_node("lbl")
	var w := clampf(ceilf(Game.cinzel.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.fs(14)).x / Kit.s()) + 36.0, 120.0, 300.0)
	Kit.resize_button(act_btn, w, 44)
	var x: float = W - Kit.safe[2] - 16 - w
	var y: float = H - Kit.safe[3] - 16 - Kit.pt(16) - 44 - 72
	# sul telefono in verticale non c'è posto accanto alla Compagnia: il tasto sale sopra
	var party_w: float = (84.0 * Run.party.size()) * party_scale() / Kit.s() if Run.party.size() > 1 else 140.0
	if Run.party.size() > 1 and x < Kit.safe[0] + 16 + party_w + 8:
		y = party_bar.position.y / Kit.s() - Kit.pt(22) - 12 - 44
	act_btn.position = Kit.uv(x, y)

const BAG := [["scrigno", "Lo Scrigno della Vigilia"], ["tavola_di_legno", "La tavola di legno"], ["nome_inciso", "Il nome inciso"], ["rotelle", "Le rotelle"],
	["carrello_con_nome", "Il carrello da meccanico"], ["carillon", "Il carillon"], ["cestino", "Il cestino della Signora"]]

func refresh_bag() -> void:
	var on := flags.has("marsupio")
	bag_btn.visible = on; bag_lbl.visible = on; scrigno_icon.visible = on; scrigno_bg.visible = on; scrigno_lbl.visible = on
	scrigno_icon.texture = Game.tex("scrigno_spia1" if int(Run.s.get("spie", 0)) > 0 else "scrigno")
	if bag_panel.visible: layout_bag()

func bag_items() -> Array:
	var out := []
	var done := flags.has("dono")
	for it in BAG:
		var id: String = it[0]
		var have := false
		match id:
			"scrigno": have = true
			"carrello_con_nome": have = done
			"carillon": have = flags.has("carillon") and not flags.has("carillon_dato")
			"cestino": have = flags.has("cestino_preso")
			_: have = inv.has(id) and not done
		if have: out.append(it)
	return out

func layout_bag() -> void:
	for c in bag_panel.get_children(): c.queue_free()
	var items := bag_items()
	var row_h := maxf(30.0, Kit.pt(24))
	var w := 260.0; var h := 40.0 + Kit.pt(20) + items.size() * row_h
	var by := (bag_btn.position.y / Kit.s()) - 8 - h
	var x: float = Kit.safe[0] + 16
	bag_panel.position = Vector2.ZERO; bag_panel.size = Kit.uv(Kit.W(), Kit.H())
	var bg := Kit.nine("pannello_brunito"); bag_panel.add_child(bg); Kit.place(bg, x, by, w, h)
	var ttl := Kit.text("Il marsupio", 14, Kit.GOLD, Game.cinzel); bag_panel.add_child(ttl); Kit.put(ttl, x + 16, by + 12, w - 32, Kit.pt(20))
	var y := by + 20 + Kit.pt(20)
	for it in items:
		var id: String = it[0]
		var ic := TextureRect.new(); ic.texture = Game.tex({"carillon": "carillon_aperto", "nome_inciso": "bulino_nome", "rotelle": "chiave_proiettile", "cestino": "cestino_in_mano"}.get(id, id))
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; ic.mouse_filter = Control.MOUSE_FILTER_IGNORE; ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		bag_panel.add_child(ic); Kit.place(ic, x + 14, y, 32, row_h)
		var l := Kit.text(it[1], 15, Kit.TEXT, Game.serif); l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bag_panel.add_child(l); Kit.put(l, x + 54, y, w - 70, row_h)
		y += row_h

func toggle_bag() -> void:
	bag_panel.visible = not bag_panel.visible
	if bag_panel.visible: layout_bag()

func set_objective(s: String) -> void:
	objective.text = s; fit_pill(objective)
	objective_help.text = objective_help_text() if s != "" else ""
	objective_help.size = Vector2(Kit.W() * Kit.s(), 0)
	objective_help.size = Vector2(objective_help.size.x, objective_help.get_minimum_size().y)
	objective_help.position = Vector2(0, objective.position.y + objective.size.y + 2)
	objective.modulate.a = 0.0; create_tween().tween_property(objective, "modulate:a", 1.0, 0.5)
	obj_panel.set_goal(s, objective_help.text, HELP2)

const HELP2 := "In cima al Curvo, a est. Si sale dalla porta d'argento."   # «Trova aiuto», l'obiettivo in parallelo

func refresh_party() -> void:
	for c in party_bar.get_children(): c.queue_free()
	party_hint.text = ""
	if Run.party.size() < 2: return
	var sc := party_scale()
	var x := 0.0
	for id in Run.party:
		var lead: bool = id == Run.active
		var b := Button.new(); b.flat = true
		for st in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.size = Vector2(80, 80) * sc; b.position = Vector2(x, 0)
		var m := Kit.medal_name(id)
		var pic: TextureRect
		if m != "" and Game.tex("ui/medaglioni/" + m):
			pic = Kit.sheet("medaglioni/" + m, 2)
		else:
			pic = TextureRect.new(); pic.texture = Game.portrait(id); pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.scale = Vector2.ONE * sc; pic.size = Vector2(80, 80); pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.modulate = Color.WHITE if lead else Color(0.6, 0.6, 0.65, 0.85)
		b.add_child(pic)
		press_fx(b, func(_on): pass)
		b.pressed.connect(lead_with.bind(id))
		party_bar.add_child(b)
		x += 84.0 * sc
	var h: Dictionary = Party.HEROES[Run.active]
	party_hint.text = ("Guidi tu" if Run.active == "tu" else "Guida %s · %s" % [h.short, h.field.name]).to_upper()

# dalle coordinate dell'interfaccia ai punti CSS della pagina (per Playwright): il canvas riempie la finestra
func css(v: Vector2) -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	var win: Vector2 = Vector2(JavaScriptBridge.eval("window.innerWidth", true), JavaScriptBridge.eval("window.innerHeight", true)) if OS.has_feature("web") else vp
	return Vector2(snappedf(v.x * win.x / vp.x, 0.1), snappedf(v.y * win.y / vp.y, 0.1))

func act_btn_text() -> String:
	if not act_btn.visible: return ""
	for c in act_btn.find_children("*", "Label", true, false): if c.text != "": return c.text
	return ""

# centri dei medaglioni in punti CSS, per le prove col tocco vero
func party_rects() -> Array:
	var r := []
	for c in party_bar.get_children():
		if c is Control and not c.is_queued_for_deletion():
			var g: Rect2 = c.get_global_rect(); var cc := css(g.get_center()); r.append([cc.x, cc.y, css(g.size).x])
	return r

func lead_with(id: String) -> void:
	if busy() or id == Run.active: return
	Run.set_active(id); refresh_party(); apply_leader()
	Audio.sfx("motivo_grazio" if id == "grazio" else "sfx_tasto")
	if id == "grazio" and not flags.has("lens_tip"):
		flags["lens_tip"] = true
		toast("Guarda meglio", "Con Ser Grazio alla guida si leggono le scritte minuscole e si trovano le cose nascoste.")

func open_diary() -> void:
	if busy(): return
	diary_seal.visible = false
	save(); diary.show_diary(String(zone_at_hero_name()))

func toast(head: String, sub := "") -> void:
	if toast_tw: toast_tw.kill()
	if toast_box and is_instance_valid(toast_box): toast_box.queue_free()
	var W := Kit.W()
	var w: float = minf(340.0, W - Kit.safe[0] - Kit.safe[2] - 24)
	var c := Control.new(); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.size = Kit.uv(W, 200)
	var hl := Kit.text(head, 15, Kit.GOLD, Game.cinzel, HORIZONTAL_ALIGNMENT_CENTER); hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sl := Kit.text(sub, 14, Kit.TEXT, Game.serif_i, HORIZONTAL_ALIGNMENT_CENTER); sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(hl); c.add_child(sl)
	hl.size = Kit.uv(w - 32, 10); sl.size = Kit.uv(w - 32, 10)
	# righe contate col font (la Label non è ancora nell'albero, get_line_count darebbe sempre 1)
	var lines := func(l: Label) -> int:
		var f: Font = l.get_theme_font("font"); var fz := l.get_theme_font_size("font_size")
		return maxi(1, f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, Kit.uv(w - 32, 0).x, fz).y / f.get_height(fz) + 0.01)
	var hh: float = Kit.pt(22) * int(lines.call(hl))
	var sh: float = (Kit.pt(19) * int(lines.call(sl))) if sub != "" else 0.0
	sl.visible = sub != ""
	var h := 28.0 + hh + sh + (6.0 if sub != "" else 0.0)
	var x := floorf((W - w) / 2.0); var y: float = maxf(Kit.safe[1] + 100.0, Kit.H() - Kit.safe[3] - 16 - Kit.pt(18) - 56 - 160 - h)   # in basso, sopra Marsupio e cerchio: non copre il balcone
	var bg := Kit.nine("pannello_brunito"); c.add_child(bg); c.move_child(bg, 0); Kit.place(bg, x, y, w, h)
	Kit.put(hl, x + 16, y + 14, w - 32, hh)
	Kit.put(sl, x + 16, y + 14 + hh + 6, w - 32, sh)
	hud.add_child(c)
	toast_box = c
	c.modulate.a = 0
	toast_tw = create_tween(); toast_tw.tween_property(c, "modulate:a", 1.0, 0.2); toast_tw.tween_interval(3.2 if sub != "" else 1.8)
	toast_tw.tween_property(c, "modulate:a", 0.0, 0.4); toast_tw.tween_callback(c.queue_free)

# i Ritratti del Diario: chi incontri apre il suo profilo, gli eventi aprono i segreti
func heard(who: String, text: String) -> void:
	for nm in Ritratti.heard(who, text): new_portrait("Nuovo ritratto: " + nm)

func ritratto(ev: String) -> void:
	for nm in Ritratti.event(ev): new_portrait("Un segreto nel Diario: " + nm)

func new_portrait(text: String) -> void:
	diary_seal.visible = true
	Audio.sfx("sfx_pagina")
	Kit.frame(diary_icon, 0)
	var l := Kit.text(text, 12, Kit.GOLD, Game.cinzel, HORIZONTAL_ALIGNMENT_RIGHT)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9)); l.add_theme_constant_override("shadow_offset_y", 1)
	hud.add_child(l)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	Kit.put(l, Kit.safe[0] + 12, Kit.safe[1] + 62 + notices * Kit.pt(21), Kit.W() - Kit.safe[0] - Kit.safe[2] - 24, Kit.pt(18))
	notices += 1
	l.modulate.a = 0.0
	var tw := create_tween(); tw.tween_property(l, "modulate:a", 1.0, 0.3); tw.tween_interval(2.8); tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func(): l.queue_free(); notices = maxi(0, notices - 1))
	# lo Scrigno lampeggia
	var tw2 := create_tween(); tw2.tween_property(scrigno_icon, "modulate", Color(1.6, 1.4, 0.9), 0.15); tw2.tween_property(scrigno_icon, "modulate", Color.WHITE, 0.4)

func zone_at_hero_name() -> String:
	for z in L.zones:
		if z.id == zone_id: return String(z.name)
	return ""

# il nome del luogo: in oro quando ci entri, poi sfuma
func show_area(name: String) -> void:
	area_lbl.text = name
	var tw := create_tween(); tw.tween_property(area_lbl, "modulate:a", 1.0, 0.35); tw.tween_interval(2.4); tw.tween_property(area_lbl, "modulate:a", 0.0, 0.8)

# ------------------------------------------------------------------ ciclo
func _process(dt: float) -> void:
	t += dt
	var b := busy()
	update_obj_arrow()
	update_cursor(dt)
	if sliding >= 0:
		update_slide(dt); world.tick(dt, hero.position); return
	var v := move
	var kv := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var wasd := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if wasd.length() > 0.1: kv = wasd.normalized()
	if kv.length() > 0.1: v = kv; path.clear()
	if v.length() < 0.05 and not path.is_empty(): v = follow_path()
	if b or frozen > 0: v = Vector2.ZERO
	if frozen > 0: frozen -= dt
	var p := hero.position
	var nx := p.x + v.x * SPEED * dt; var nz := p.z + v.y * SPEED * dt
	if blocked(p.x, p.z) and v.length() > 0.05:
		# incastrato contro uno spigolo (dopo lo scivolo, una spinta): si scivola verso il centro della casella, poi si riparte
		var cc := Vector2(floor(p.x) + 0.5, floor(p.z) + 0.5)
		var to := cc - Vector2(p.x, p.z)
		if to.length() > 0.01 and not solid_cell(int(cc.x), int(cc.y)):
			var st := to.normalized() * minf(to.length(), SPEED * dt)
			p.x += st.x; p.z += st.y
	else:
		if not blocked(nx, p.z): p.x = nx
		if not blocked(p.x, nz): p.z = nz
	hero.position = p
	halo.position = p + Vector3(0, 0.5, 0)
	# fogli dell'Apprendista: righe giù, su, lato (a sinistra si specchia); colonne 0-1 respiro, 2-5 passo
	var moving := v.length() > 0.05
	# fermarsi: un piccolo rimbalzo e uno sbuffo di neve o di polvere ai piedi
	if was_moving and not moving and not b:
		var tw := create_tween(); tw.tween_property(hero, "scale", Vector3(1.06, 0.92, 1), 0.06); tw.tween_property(hero, "scale", Vector3.ONE, 0.12)
		puff(p + Vector3(0, 0.02, 0.05), STEP_MAT.get(zone_id, "cotto"))
	was_moving = moving
	# il fiato, quando sei fermo all'aperto
	if not moving and not b and zone_id in ["terrazza", "piazza", "vedetta"]:
		breath_t -= dt
		if breath_t <= 0:
			breath_t = 2.5
			var side := -1.0 if hero.flip_h else 1.0
			puff(p + Vector3(0.22 * side, 0.78, 0.06), "fiato", hero.flip_h)
	else: breath_t = 1.2
	if moving and not has_moved:
		has_moved = true
		if circle: world.remove(circle); circle = null
	if circle: circle.material_override.albedo_color.a = 0.5 + sin(t * 4.0) * 0.3
	move_hint.visible = not has_moved and not b and talked.has("intro")
	if move_hint.visible: hint_dot.position = Vector2(40 + sin(t * 2.2) * 26, 40 + cos(t * 2.2) * 10)
	if moving:
		step_t -= dt
		if step_t <= 0:
			step_t = 0.3
			Audio.sfx("sfx_passo_%s_%d" % [STEP_MAT.get(zone_id, "cotto"), 1 + randi() % 4])
		var dc := Vector2i(int(floor(p.x)), int(floor(p.z)))
		if dc != last_cell:
			last_cell = dc
			for did in ["laboratorio", "base_curvo"]:
				var da: Array = L.doors[did].at
				if dc == Vector2i(da[0], da[1]): Audio.sfx("sfx_porta_rame" if did == "laboratorio" else "sfx_porta_argento")
		if absf(v.x) > absf(v.y): hero_row = 2; hero.flip_h = v.x < 0
		else: hero_row = 0 if v.y > 0 else 1; hero.flip_h = false
		hero_walk += dt
		hero.frame = (hero_row * 12 + 4 + int(hero_walk * 12) % 8) if hero_cols == 12 else (hero_row * 6 + 2 + int(hero_walk * 8) % 4)
	else:
		hero_walk = 0; hero.frame = (hero_row * 12 + int(t * 3) % 4) if hero_cols == 12 else (hero_row * 6 + int(t * 2) % 2)
	# la Compagnia segue sulla scia; il timido pure, un po' più indietro
	if trail.is_empty() or Vector2(trail[0].x - p.x, trail[0].z - p.z).length() > 0.08:
		trail.push_front(p)
		if trail.size() > 400: trail.pop_back()
	for i in followers.size():
		var idx: int = min(trail.size() - 1, (i + 1) * 12)
		if idx >= 0:
			var q: Vector3 = trail[idx]
			if idx > 0: followers[i].flip_h = trail[idx - 1].x < q.x
			followers[i].position = q
	if timido and flags.has("timido_segue") and trail.size() > 30: timido.position = trail[30]
	if not b:
		autosave_t += dt
		if autosave_t > 8.0: autosave_t = 0.0; save()
		clock_t += dt
		if clock_t >= 60 * MINUTE: time_up()
	var mins: int = min(60, int(clock_t / MINUTE))
	clock_lbl.text = "19:00" if mins >= 60 else "18:%02d" % mins
	Kit.frame(lantern, mins / 30); Kit.frame(flame, int(t * 8) % 4)
	update_zone()
	update_chase(dt, b)
	update_procession(dt, b)
	if photo_t >= 0: update_photo(dt, b)
	update_events(dt, b)
	update_figures(dt)
	update_cestino(dt)
	world.tick(dt, p)
	update_prompt()

# uno sbuffo: il fiato (bianco) o la polvere dei passi (neve chiara, cotto e legno scuri)
func puff(p: Vector3, kind: String, flip := false) -> void:
	var s := world.figure("fiato", p, 1.0, Vector2i(5, 1)); s.flip_h = flip
	s.modulate = {"fiato": Color(1, 1, 1, 0.8), "neve": Color(1, 1, 1, 0.7), "pietra": Color(0.75, 0.78, 0.85, 0.45), "cotto": Color(0.8, 0.6, 0.5, 0.45), "legno": Color(0.7, 0.55, 0.4, 0.45)}.get(kind, Color(1, 1, 1, 0.5))
	if kind != "fiato": s.scale = Vector3(1.2, 0.7, 1)
	var tw := create_tween()
	tw.tween_method(func(f: float): if is_instance_valid(s): s.frame = mini(4, int(f)), 0.0, 4.99, 0.5)
	tw.tween_callback(func(): world.remove(s))

func update_figures(dt: float) -> void:
	sib_talk = maxf(0.0, sib_talk - dt)
	var sib_tex := "sibilla_parla" if sib_talk > 0 else "sibilla_idle"
	if sibilla.texture != Game.tex(sib_tex): sibilla.texture = Game.tex(sib_tex); sibilla.hframes = 4 if sib_talk > 0 else 2
	sibilla.frame = int(t * (6 if sib_talk > 0 else 2)) % sibilla.hframes
	lenti.frame = int(t * 2) % 2
	toppa.position.x = 12.5 + sin(t * 0.7) * 0.06   # si sposta sotto la macchina, appena
	if timido: timido.frame = 0 if not flags.has("timido_segue") else int(t * 8) % 4
	# lo Scrigno vibra vicino al carillon, dopo il registro
	if scrigno_icon.visible:
		var near := carillon != null and flags.has("cuore") and hero.position.distance_to(at(C.carillon)) < 4.0
		scrigno_icon.rotation = sin(t * 40.0) * 0.08 if near else 0.0

func update_events(dt: float, b: bool) -> void:
	if b: return
	var p := hero.position
	var c := int(floor(p.x)); var r := int(floor(p.z))
	# la traccia dell'Edizione Buio: passandoci sotto
	if not talked.has("edizione_buio") and talked.has("intro") and absf(p.x - 12.5) < 2.6 and p.z > 7.5 and p.z < 11.0: edizione_buio()
	# il momento di cuore: passando sotto il balcone, la Signora cala il cestino
	if flags.has("marsupio") and not scripted and not dlg.is_open and not flags.has("cestino_cala") and photo_t < 0 and absf(p.x - at(L.cestino.cala_a).x) < 1.2 and absf(p.z - at(L.cestino.cala_a).z) < 1.0:
		cestino_cala()
	if cestino and flags.has("cestino_giu") and not busy() and p.distance_to(cestino.position * Vector3(1, 0, 1)) < 1.2: take_cestino()
	if flags.has("cestino_preso") and p.distance_to(at(L.cestino.porta_a)) < 1.7: give_cestino()
	# la scorciatoia dietro il Congegno
	# (la vecchia scorciatoia in riga 28 non c'è più: la riga resta libera per arrivare a Toppa)
	# il timido: una nuvoletta quando passi
	if timido and not talked.has("timido_visto") and flags.has("leggenda") and p.distance_to(timido.position) < 2.4:
		talked["timido_visto"] = true; bubbles.pop(timido, "Scusi... no, niente.", "timido")
	if timido and flags.has("timido_segue") and p.distance_to(at(C.toppa)) < 2.0: timido_scene()
	# Ser Grazio sugli stendardi, con lui alla guida: al massimo tre volte
	if Run.active == "grazio" and int(counts.get("grazio_stendardi", 0)) < 3:
		for sp in [[10, 4], [14, 4], [12, 10], [7, 14], [17, 14]]:
			if p.distance_to(at(sp)) < 1.3 and not talked.has("gs_%d_%d" % sp):
				talked["gs_%d_%d" % sp] = true
				var k := int(counts.get("grazio_stendardi", 0)); counts["grazio_stendardi"] = k + 1
				bubbles.pop(followers[0] if not followers.is_empty() else hero, ["Nessuno ci arriva.", "Tre righe. Nessuno arriva alla seconda.", "Ho misurato. Nessuno ci arriva, nemmeno chi l'ha scritto."][k], "grazio")
				break
	# scenette vive in piazza
	if flags.has("leggenda") and zone_id == "piazza" and photo_t < 0:
		scene_t -= dt
		if scene_t <= 0: scene_t = 80.0 + randf() * 30.0; live_scene()

func blocked(x: float, z: float) -> bool:
	for o in [Vector2(-0.26, -0.12), Vector2(0.26, -0.12), Vector2(-0.26, 0.22), Vector2(0.26, 0.22)]:
		var c := int(floor(x + o.x)); var r := int(floor(z + o.y))
		if solid_cell(c, r): return true
	return false

func solid_cell(c: int, r: int) -> bool:
	if world.is_solid(c, r) or gate_at(c, r): return true
	# la riga 28 dietro il Congegno resta libera: lì c'è Toppa (pianta v3.3, blocco "toppa"); i bracci tengono solo il portone
	return false

func gate_phase() -> float: return fmod(t, L.chase.cycle)
func gate_down() -> bool: return chasing and gate_phase() < L.chase.down

func gate_at(c: int, r: int) -> bool:
	if not gate_down(): return false
	for gg in gates:
		if gg.c == c and gg.r == r: return true
	return false

func update_zone() -> void:
	var p := hero.position
	var z := world.zone_at(int(p.x), int(p.z))
	if not z.is_empty() and z.id != zone_id:
		zone_id = z.id
		# F6: il nome della zona nel cartiglio, solo al primo ingresso
		var seen: Array = Run.s.get("zone_viste", [])
		if not z.id in seen:
			seen.append(z.id); Run.s["zone_viste"] = seen
			if not scripted: area_card.show_name(String(z.get("title", z.name)), String(z.get("sub", "")))
	if z.is_empty(): return
	var light: String = z.get("light", "")
	if z.id == "sala" and "grazio" in Run.party: light = "silenzio"
	if light != "": world.set_light(light)
	# musica: lo stato della zona; nel Dritto, durante l'inseguimento, il suo brano a tempo con i varchi;
	# sulla scala del Curvo tre altezze con la posizione condivisa
	var mus: String = z.get("music", "")
	if t < music_hold: return
	if z.id == "dritto":
		Audio.music("stato_dritto")
	elif z.has("heights"):
		for hk in z.heights:
			var rr: Array = z.heights[hk]
			if p.z >= rr[0] and p.z < rr[1] + 1: Audio.music("stato_" + hk, true)
	elif z.id == "piazza" and flags.has("leggenda") and not talked.has("giro_processione") and p.distance_to(procession[0].position) < 3.0:
		Audio.music("momento_processione_finestra2s" if flags.has("ruolino") else "momento_processione", false, fmod(t, L.procession.lap))
	elif mus != "" and not (mus == "stato_piazza" and flags.has("finale")): Audio.music(mus)
	if z.id == "piazza" and p.z > 14.2 and not flags.has("piazza") and talked.has("intro") and not busy(): enter_piazza()
	# il primo segnale verso Grazio (copione v14): un portatore, passando, guarda il Curvo
	if z.id == "piazza" and flags.has("marsupio") and not flags.has("portatore_curvo") and not "grazio" in Run.party and not busy() \
			and procession.size() > 2 and p.distance_to(procession[2].position) < 2.5:
		flags["portatore_curvo"] = true
		bubbles.pop(procession[2], "Lassù c'è uno che non scende mai.", "portatore")
	# davanti al Congegno, finché Toppa non è trovato, un portatore indica il lato del portone (Dialoghi v17, cambio 20)
	if not talked.has("congegno") and talked.has("intro") and not busy() and t > toppa_hint_t and absf(p.x - 12.5) < 5.0 and p.z > 19.0 and p.z < 24.2 and not procession.is_empty():
		toppa_hint_t = t + 14.0
		var near_p: Sprite3D = procession[0]
		for pp in procession: if pp.position.distance_to(p) < near_p.position.distance_to(p): near_p = pp
		bubbles.pop(near_p, "Toppa? Dietro il Congegno, dal lato del portone. Si vedono le gambe.", "portatore")

func update_chase(dt: float, b: bool) -> void:
	var down := gate_down()
	var ph := gate_phase()
	var warn: bool = chasing and ph > L.chase.cycle - L.chase.warn
	if warn and not flags.has("_warned"):
		flags["_warned"] = true
		if zone_id == "dritto": Audio.sfx("sfx_tocco")
	if not warn: flags.erase("_warned")
	for i in gates.size():
		var gg: Dictionary = gates[i]
		gg.s.visible = not flags.has("piazza")
		var target := 1.0 if down else 0.15
		gg.s.scale.y = lerpf(gg.s.scale.y, target, min(1.0, dt * 10))
		gate_marks[i].material_override.albedo_color.a = 0.7 if warn else 0.0
	var p := hero.position
	if chasing and down and not b and frozen <= 0 and gate_at(int(floor(p.x)), int(floor(p.z))): caught()
	for i in banditori.size():
		var bd: Dictionary = banditori[i]
		var s: Sprite3D = bd.s
		var tg: Vector3
		if photo_t >= 0: continue
		if chasing and not b and frozen <= 0:
			var lag: int = 40 + i * 14
			if trail.size() <= lag: continue   # finché l'Apprendista non ha preso il largo, aspettano
			tg = trail[lag]
		elif bd.get("walk_home", false): tg = bd.home
		elif bd.has("ronda") and flags.has("piazza"):
			patrol(bd, dt, b); continue
		else: walk_anim(bd, false); continue
		var d := Vector2(tg.x - s.position.x, tg.z - s.position.z)
		walk_anim(bd, d.length() > 0.05)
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
			l.rotation = (randf() - 0.5) * 0.3; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(l)
			var tw := create_tween(); tw.tween_property(l, "position:y", sp.y - 70, 1.3); tw.tween_property(l, "modulate:a", 0.0, 0.3); tw.tween_callback(l.queue_free)

# la ronda del Banditore sulla riga 14: avanti e indietro, si ferma sotto il balcone e alza lo sguardo
func patrol(bd: Dictionary, dt: float, b: bool) -> void:
	var s: Sprite3D = bd.s
	var near := hero.position.distance_to(s.position) < 1.3
	if b or near: walk_anim(bd, false); return
	if bd.pause > 0:
		bd.pause -= dt; walk_anim(bd, false); return
	var tg: Vector3 = bd.ronda[1] if bd.dir > 0 else bd.ronda[0]
	var mid := at(L.cestino.cala_a).x
	var x0 := s.position.x
	var d := Vector2(tg.x - s.position.x, tg.z - s.position.z)
	if d.length() < 0.05:
		bd.dir = -bd.dir; bd.pause = 1.2; return
	s.position += Vector3(d.x, 0, d.y).normalized() * minf(d.length(), 1.1 * dt)
	s.flip_h = d.x < 0
	walk_anim(bd, true)
	if (x0 - mid) * (s.position.x - mid) <= 0.0 and x0 != mid:
		s.position.x = mid; bd.pause = 2.0   # sotto il balcone: si ferma e guarda su

func walk_anim(bd: Dictionary, on: bool) -> void:
	var s: Sprite3D = bd.s
	if bd.get("walking", false) == on:
		if on and s.hframes == 4: s.frame = int(t * 8) % 4
		return
	bd["walking"] = on
	var tex := Game.tex(bd.id + ("_cammina" if on else "_idle"))
	if tex == null: return
	if on: world.breathing.erase(s)
	elif not s in world.breathing: world.breathing.append(s)
	s.texture = tex; s.hframes = 4 if on else 2; s.frame = 0
	for gh in world.ghosts:
		if gh[0] == s:
			gh[1].texture = tex; gh[1].hframes = s.hframes
			gh[1].material_override.set_shader_parameter("texture_albedo", tex)

# ------------------------------------------------------------------ 8b. il cestino della Signora
func cestino_cala() -> void:
	flags["cestino_cala"] = true
	var a := at(L.cestino.cala_a)
	var top: float = L.signora.elevation - 0.3
	cestino = world.figure("cestino_appeso", Vector3(a.x, top, a.z + 0.2), 1.0, Vector2i(2, 1))
	corda = world.figure("corda", Vector3(a.x, top, a.z + 0.2))
	Audio.sfx("sfx_carrello")
	var tw := create_tween()
	tw.tween_property(cestino, "position:y", 0.55, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		flags["cestino_giu"] = true   # prendibile subito, anche se la battuta non si apre
		say([w("signora", "Per lui. Alle tre ha sempre fame. Non dirgli che lo so.")], func():
			toast("Il cestino", "Qualcosa di caldo. Portalo a Mastro Toppa, sotto il Congegno.")))

func take_cestino() -> void:
	if cestino == null or flags.has("cestino_preso"): return
	flags["cestino_giu"] = true; flags["cestino_preso"] = true
	world.remove(cestino); world.remove(corda); cestino = null; corda = null
	Audio.sfx("sfx_marsupio")
	cestino_mano = world.figure("cestino_in_mano", hero.position)
	set_objective("Porta il cestino a Mastro Toppa")

func give_cestino(then_talk := false) -> void:
	flags.erase("cestino_preso"); flags["cestino_dato"] = true
	path.clear()
	var tp := at(L.cestino.porta_a)
	world.remove(cestino_mano); cestino_mano = null
	mano = world.figure("mastro_toppa_mano", Vector3(tp.x, 0, toppa.position.z + 0.3), 1.0, Vector2i(5, 1))
	mano_t = 0.0
	frozen = 1.0
	later(0.8, func():
		say([w("toppa", "Tiepido. Sa anche l'ora.")], func():
			gain_xp(Party.XP.talk, "cuore")
			Run.note("Un cestino caldo, calato dal balcone. «Non dirgli che lo so.» Lui lo sapeva.")
			set_objective(objective_text()); save()
			if then_talk or not talked.has("congegno"): talk_toppa()))

func update_cestino(dt: float) -> void:
	if corda and cestino:
		var len: float = maxf(0.05, L.signora.elevation - 0.3 - cestino.position.y - 0.4)
		corda.position = cestino.position + Vector3(0, 0.4, 0)
		corda.scale.y = len * World.PX / 8.0
		cestino.frame = int(t * 2) % 2
	if cestino_mano:
		cestino_mano.position = hero.position + Vector3(0, 1.05, 0.02)
	if mano:
		mano_t += dt
		var f := int(mano_t * 8)
		if f < 5: mano.frame = f
		elif mano_t > 1.6: world.remove(mano); mano = null

func caught() -> void:
	frozen = L.chase.penalty
	path.clear()
	Audio.sfx("sfx_tocco")
	toast("Un proclama intero", "Devi ascoltare un proclama intero. «%s»" % ["Solo per stanotte! E per le prossime tre settimane!", "Ultimi posti! Ce ne sono ancora quarantadue!", "Edizione Buio! Ora anche in formato tascabile!"].pick_random())
	for i in banditori.size():
		var idx: int = min(trail.size() - 1, 70 + i * 14)
		if idx >= 0: banditori[i].s.position = trail[idx]
	var p := hero.position
	for gg in gates:
		if gg.c == int(floor(p.x)) and gg.r == int(floor(p.z)):
			for q in trail:
				var free := true
				for g2 in gates: if g2.c == int(floor(q.x)) and g2.r == int(floor(q.z)): free = false
				if free: hero.position = q; break

func update_procession(dt: float, b: bool) -> void:
	var P: Dictionary = L.procession
	var vel: float = P.length / (P.lap - P.bow)
	var ph := fmod(t, P.lap); var d := 0.0
	var was_bowing := bowing
	bowing = false; bow_t = 99.0
	if ph < P.bow_at: d = P.bow_dist - (P.bow_at - ph) * vel
	elif ph < P.bow_at + P.bow: d = P.bow_dist; bowing = true; bow_t = ph - P.bow_at
	else: d = P.bow_dist + (ph - P.bow_at - P.bow) * vel
	if bowing and not was_bowing and flags.has("piazza") and hero.position.distance_to(procession[0].position) < 7.0:
		bubbles.pop(procession[1], "Omaggio a Sibilla!", "portatore", 1.8)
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
		if i > 0: procession[i].frame = 0 if bowing else int(t * 8 + i) % 4
		procession[i].rotation.z = 0.2 if bowing and i > 0 else 0.0
	# il giro della Processione: seguirla per un giro intero
	if not talked.has("giro_processione") and not b and flags.has("leggenda") and photo_t < 0:
		var cart: Vector3 = procession[0].position; var hp := hero.position
		if Vector2(cart.x - hp.x, cart.z - hp.z).length() < 2.6:
			ring_progress += 0.0 if bowing else vel * dt
			if not flags.has("ring_tip"):
				flags["ring_tip"] = true; toast("La Processione", "Seguila per un giro intero. A ogni giro si ferma un attimo davanti a Sibilla.")
		if ring_progress >= P.length:
			talked["giro_processione"] = true
			say([n("Un giro intero. Il corteo torna esattamente dove era partito."), w("portatore", "Un altro giro? Sempre.")], func():
				Run.note("Il giro della Processione: il corteo torna esattamente dove era partito.")
				trace_done("giro_processione", "traccia"))

# ------------------------------------------------------------------ tocca per andare
func pick_target(ui: Vector2) -> Dictionary:
	var best := {}; var bd := 56.0
	for tg in targets:
		var on = tg.get("on")
		if on is Callable and not on.call(): continue
		var q := where(tg)
		var sp := world.to_ui(q + Vector3(0, 0.6, 0))
		var d := sp.distance_to(ui)
		if d < bd: bd = d; best = tg
	return best

# col mouse sopra chi o cosa si può usare (o sulla freccia d'oro) il cursore diventa la losanga della Grafica
var _cur_t := 0.0
func update_cursor(dt: float) -> void:
	_cur_t -= dt
	if _cur_t > 0.0: return
	_cur_t = 0.1
	var m := get_viewport().get_mouse_position()
	var on := not busy() and frozen <= 0 and ((obj_arrow.visible and m.distance_to(obj_arrow.position) < Kit.u(36.0)) or not pick_target(m).is_empty())
	Input.set_default_cursor_shape(Input.CURSOR_CROSS if on else Input.CURSOR_ARROW)

func tap(ui: Vector2) -> void:
	if busy() or frozen > 0: return
	# un tocco sulla freccia d'oro: si va verso l'obiettivo lungo la strada vera
	if obj_arrow.visible and ui.distance_to(obj_arrow.position) < Kit.u(36.0):
		var gl := objective_goal()
		if gl.has("at"):
			var gp: Vector3 = gl.at
			path = find_path(Vector2i(int(floor(hero.position.x)), int(floor(hero.position.z))), Vector2i(int(floor(gp.x)), int(floor(gp.z))))
			path_target = {}
			if not path.is_empty():
				var fx := world.glow(Vector3(arrow_wp.x, 0.05, arrow_wp.z), Color("ffd23f"), 0.8, 0.7)
				var tw := create_tween(); tw.tween_property(fx, "scale", Vector3(0.2, 0.2, 0.2), 0.5); tw.tween_callback(func(): world.remove(fx))
				return
	# un tocco su un personaggio o un oggetto: ci si va e si parla
	var best := pick_target(ui)
	var goal: Vector3
	if not best.is_empty():
		if hero.position.distance_to(where(best)) < best.get("reach", REACH): best.act.call(); return
		goal = where(best); path_target = best; retargeted = false
	else:
		goal = world.from_ui(ui); path_target = {}
	var from := Vector2i(int(floor(hero.position.x)), int(floor(hero.position.z)))
	path = find_path(from, Vector2i(int(floor(goal.x)), int(floor(goal.z))))
	if path.is_empty() and path_target.is_empty():
		# tocco su un muro (QA W-2): si va alla casella libera più vicina sulla linea fra il tocco e l'eroe
		var n := int(ceil(Vector2(goal.x - hero.position.x, goal.z - hero.position.z).length() * 2.0))
		for i in range(1, n):
			var q := goal.lerp(hero.position, float(i) / float(n))
			var qc := Vector2i(int(floor(q.x)), int(floor(q.z)))
			if qc == from: break
			if solid_cell(qc.x, qc.y): continue
			path = find_path(from, qc)
			if not path.is_empty(): goal = Vector3(qc.x + 0.5, 0, qc.y + 0.5); break
	if path.is_empty() and path_target.is_empty(): return   # niente bagliore se non si va da nessuna parte
	var tap_fx := world.glow(Vector3(goal.x, 0.05, goal.z), Color("ffd23f"), 0.8, 0.7)
	var tw := create_tween(); tw.tween_property(tap_fx, "scale", Vector3(0.2, 0.2, 0.2), 0.5); tw.tween_callback(func(): world.remove(tap_fx))

func find_path(a: Vector2i, b: Vector2i) -> Array:
	if a == b: return []
	# se la meta è un muro (un personaggio sopra un banco, Sibilla), si punta alla casella libera più vicina
	if solid_cell(b.x, b.y):
		var best := b; var bd := 99.0
		for o in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(0, 2), Vector2i(0, -2)]:
			var q: Vector2i = b + o
			if not solid_cell(q.x, q.y) and Vector2(q - a).length() < bd: bd = Vector2(q - a).length(); best = q
		b = best
	var prev := {a: a}; var queue := [a]; var i := 0
	while i < queue.size() and i < 2000:
		var c: Vector2i = queue[i]; i += 1
		if c == b: break
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = c + o
			if prev.has(q) or world.is_solid(q.x, q.y): continue
			prev[q] = c; queue.append(q)
	if not prev.has(b): return []
	var out := []
	var c2: Vector2i = b
	while c2 != a: out.push_front(Vector3(c2.x + 0.5, 0, c2.y + 0.5)); c2 = prev[c2]
	return out

var retargeted := false
func follow_path() -> Vector2:
	if path_target.size() > 0 and hero.position.distance_to(where(path_target)) < path_target.get("reach", REACH) - 0.1:
		var tg: Dictionary = path_target; path.clear(); path_target = {}
		var on = tg.get("on")
		if not (on is Callable and not on.call()): tg.act.call()
		return Vector2.ZERO
	var nx: Vector3 = path[0]
	var d := Vector2(nx.x - hero.position.x, nx.z - hero.position.z)
	if d.length() > 1.6:
		# il percorso è stato calcolato da un'altra casella (per esempio a metà scivolo): lo si rifà da qui
		var goal: Vector3 = path[path.size() - 1]
		path = find_path(Vector2i(int(floor(hero.position.x)), int(floor(hero.position.z))), Vector2i(int(floor(goal.x)), int(floor(goal.z))))
		if path.is_empty(): path_target = {}; return Vector2.ZERO
		nx = path[0]; d = Vector2(nx.x - hero.position.x, nx.z - hero.position.z)
	if d.length() < 0.12:
		path.pop_front()
		if path.is_empty():
			# chi cammina (il Banditore in ronda) si è spostato: si insegue la sua posizione di adesso, una volta sola
			if path_target.size() > 0 and not retargeted:
				var q := where(path_target)
				retargeted = true
				path = find_path(Vector2i(int(floor(hero.position.x)), int(floor(hero.position.z))), Vector2i(int(floor(q.x)), int(floor(q.z))))
				if not path.is_empty(): return follow_path()
			path_target = {}; return Vector2.ZERO
		nx = path[0]; d = Vector2(nx.x - hero.position.x, nx.z - hero.position.z)
	return d.normalized()

# ------------------------------------------------------------------ interazione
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

# un solo invito all'azione: il segno sopra chi ti parla, il tasto con verbo e cosa («Parla con Toppa»)
const OBJ := {"lanternaio": "con il Lanternaio", "banditore": "con il Banditore", "banditrice": "con la Banditrice", "stella": "la Stella",
	"targa": "la targa", "cartellone": "il cartellone", "cartello_sibilla": "il cartello", "tabella_congegno": "il cartello del Congegno", "stendardo_intero": "lo stendardo", "centrale": "il progetto", "quasi": "il banco", "archivio": "l'archivio", "ruolino": "il ruolino", "sibilla": "Sibilla",
	"toppa": "con Toppa", "grazio": "con Ser Grazio", "finestra": "gli stendardi", "scivolo": "sullo stendardo", "registro": "il registro",
	"tavola": "la tavola", "carillon": "sotto il telo", "signora": "con la Signora", "carro": "le rotelle", "minimo": "con Minimo",
	"timido": "con il passante", "miccia": "la miccia", "cestino": "il cestino", "braccio": "il braccio"}

func update_prompt() -> void:
	var tg: Dictionary = {} if busy() else nearest()
	var had := act_btn.visible
	act_btn.visible = not tg.is_empty()
	segno.visible = not tg.is_empty()
	act_tag.visible = not tg.is_empty()
	if tg.is_empty(): act_tag_for = ""
	prompt.visible = false
	if tg.is_empty():
		if not busy() and not talked.has("giro_processione") and ring_progress > 0.5 and zone_id == "piazza":
			prompt.visible = true; prompt.text = "IL GIRO %d%%" % int(ring_progress / L.procession.length * 100)
			Kit.put(prompt, 0, 0, 120, Kit.pt(16))
			prompt.position = world.to_ui(procession[0].position + Vector3(0, 1.8, 0)) - Vector2(prompt.size.x / 2, 0)
		return
	var lb = tg.label
	var label: String = lb.call() if lb is Callable else lb
	var what: String = OBJ.get(tg.id, "")
	if label == "Dona": what = "il carillon"
	if label != "Parla": what = what.trim_prefix("con ")
	var full_lbl := (label + " " + what).strip_edges()
	var lbl: Label = act_btn.get_node("lbl")
	if lbl.text != full_lbl or not had:
		Kit.set_button_text(act_btn, full_lbl); place_act_btn()
	var q := where(tg)
	var top := 1.6
	if tg.id == "signora": q = signora.position; top = 1.4
	elif tg.id in ["toppa", "sibilla", "scivolo"]: q = hero.position; top = 1.5
	Kit.frame(segno, int(t * 8) % 4)
	segno.scale = Vector2.ONE * Kit.s(); segno.size = Vector2(20, 24)
	segno.position = (world.to_ui(q + Vector3(0, top, 0)) - Kit.uv(10, 24) - Kit.uv(0, Kit.pt(6))).round()
	set_act_tag(label, full_lbl)
	place_act_tag(segno.position + Kit.uv(10, -2))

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
			KEY_I: open_diary()   # solo I: Esc e Tab si premono per altro e il Diario si apriva da solo
	if e is InputEventScreenTouch:
		if e.pressed and touch_id == -1 and not busy():
			touch_id = e.index; touch_from = e.position; touch_t = Time.get_ticks_msec(); touch_moved = false
		elif not e.pressed and e.index == touch_id:
			touch_id = -1; move = Vector2.ZERO; joy_base.visible = false
			if not touch_moved and Time.get_ticks_msec() - touch_t < 350: tap(e.position)
	elif e is InputEventScreenDrag and e.index == touch_id:
		var d: Vector2 = e.position - touch_from
		if d.length() > 14 and not touch_moved:
			touch_moved = true; path.clear()
			joy_base.position = touch_from - joy_base.size / 2; joy_base.visible = true
		if touch_moved: move = d.normalized() * min(1.0, d.length() / 54.0) if d.length() > 8 else Vector2.ZERO
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and not DisplayServer.is_touchscreen_available() and not Kit.emulated(e) \
			and not ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", false):
		tap(e.position)   # col mouse il tocco emulato fa già il suo giro qui sopra

# ------------------------------------------------------------------ banco di prova (solo con ?banco)
var _js_cb
# chiudere la scheda o passare a un'altra app salva subito (prima si perdeva fino a 8 s, e l'ora tornava indietro)
var _hide_cb
func _save_on_hide() -> void:
	if not OS.has_feature("web"): return
	_hide_cb = JavaScriptBridge.create_callback(func(_a): if not leaving: save())
	var doc = JavaScriptBridge.get_interface("document"); var win = JavaScriptBridge.get_interface("window")
	doc.addEventListener("visibilitychange", _hide_cb)
	win.addEventListener("pagehide", _hide_cb)

func _test_api() -> void:
	_js_cb = JavaScriptBridge.create_callback(_test_cmd)
	JavaScriptBridge.get_interface("window").gtest = _js_cb

func _test_cmd(args: Array) -> void:
	var c := str(args[0]).split(" ")
	match c[0]:
		"at": hero.position = Vector3(float(c[1]), 0, float(c[2])); world.cam_look = hero.position; path.clear()
		"act": interact()
		"pick": dlg.choose(int(c[1]))
		"next": dlg.advance()
		"diary":
			if not diary.is_open: open_diary()
			if c.size() > 1: diary._go(c[1])
		"diaryclose": diary.hide_diary()
		"sel": diary.sel = c[1]; diary.rebuild()
		"ev": ritratto(c[1])
		"bag": toggle_bag()
		"gesto":   # chiude il gesto aperto come se fosse riuscito
			for ch in get_children(): if ch is Gesto: ch._finish(true)
			for ch in get_children(): if ch is NameEntry: ch._confirm()
		"folla": for ch in get_children(): if ch is Folla: ch.test_cmd(c.slice(1))
		"tap": tap(Vector2(float(c[1]), float(c[2])))
		"go": path = find_path(Vector2i(int(floor(hero.position.x)), int(floor(hero.position.z))), Vector2i(int(c[1]), int(c[2])))
		"clock": clock_t = float(c[1]) * MINUTE
		"lead": lead_with(c[1])
		"t": t = float(c[1])
	var ts := []
	for tg in targets:
		var on = tg.get("on")
		if on is Callable and not on.call(): continue
		var wp := where(tg); var sp := css(world.to_ui(wp + Vector3(0, 0.5, 0)))
		ts.append([tg.id, snappedf(wp.x, 0.1), snappedf(wp.z, 0.1), sp.x, sp.y, sp.x >= 0 and sp.y >= 0 and sp.x <= css(Vector2(Kit.W() * Kit.s(), 0)).x and sp.y <= css(Vector2(0, Kit.H() * Kit.s())).y])
	var gest := ""
	for ch in get_children():
		if ch is Gesto: gest = ch.kind
		if ch is Folla: gest = "folla:" + ch.state_str()
		if ch is NameEntry: gest = "nome"
	var st := {"talked": talked.keys(), "flags": flags.keys(), "inv": inv.keys(), "party": Run.party, "busy": busy(),
		"zone": zone_id, "pos": [snappedf(hero.position.x, 0.1), snappedf(hero.position.z, 0.1)], "near": nearest().get("id", ""), "targets": ts,
		"chapter": Run.s.chapter, "xp": Run.s.xp, "choosing": dlg.is_open and not dlg.choosing.is_empty(), "gesto": gest,
		"dlg": dlg.is_open, "line": dlg.full if dlg.is_open else "", "clock": clock_lbl.text, "objective": objective.text, "path": path.size(), "dbg": [str(path[0]) if path.size() > 0 else "", blocked(hero.position.x, hero.position.z), frozen, chasing, sliding, move, overlay_open, busy()],
		"music": Audio.state, "bowing": bowing, "photo": photo_t, "sliding": sliding, "albo": Run.s.albo, "name": Run.s.get("name", ""), "active": Run.active, "partybtns": party_rects(),
		"actbtn": ([css(act_btn.get_global_rect().get_center()).x, css(act_btn.get_global_rect().get_center()).y] if act_btn.visible else null), "acttext": act_btn_text(),
		"arrow": ([css(obj_arrow.position).x, css(obj_arrow.position).y, snappedf(obj_arrow.rotation, 0.01)] if obj_arrow.visible else null),
		"goal": ([snappedf(objective_goal().at.x, 0.1), snappedf(objective_goal().at.z, 0.1)] if objective_goal().has("at") else null), "help": objective_help.text}
	JavaScriptBridge.get_interface("window").gstate = JSON.stringify(st)

# attesa legata allo schermo: se si esce dal Canto, l'attesa sparisce con lui
func later(sec: float, cb: Callable) -> void:
	var tm := Timer.new(); tm.one_shot = true; tm.wait_time = sec; add_child(tm)
	tm.timeout.connect(func(): tm.queue_free(); cb.call())
	tm.start()

func _notification(what: int) -> void:
	# il browser può chiudere la scheda in qualsiasi momento: si salva quando la pagina perde il fuoco
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED] and hero and not leaving: save()

func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
