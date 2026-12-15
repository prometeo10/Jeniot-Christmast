extends Control
# Prototipo Godot della Cittadella (Canto I), per il confronto con la versione three.js.
# Pixel perfect: il mondo si disegna su una tela a bassa risoluzione e si ingrandisce di un numero
# intero di volte; tutto sta a 32 pixel per casella; le figure guardano la camera, così i pixel
# restano quadrati; la camera si aggancia alla griglia dei pixel.
# Solo nomi d'arte. Dati della mappa da src/levels/cittadella.js.

const PX := 32.0                 # pixel per casella, per tutto
const WALL_H := 1.5              # muri da 32x48
const PITCH := deg_to_rad(50.0)
const FOV := 24.0
const SPEED := 3.4
const TARGET_SHORT := 300.0      # lato corto della tela, in pixel della grafica

const LAYOUT := [
	"~~~~~~~~~~~~~~~~#######",
	"~~~~~~.........~#.....#",
	"~~~~~...........#.B.B.#",
	"~~~~~.....S.....#..T..#",
	"~~~~~~.........~##...##",
	"#######.....#######.###",
	"#######.#G#.#######.###",
	"#######.#.#.#######.###",
	"#######.#.#.#######.###",
	"#######...G...#####.###",
	"#########.#.#.#####.###",
	"#########.#.#.#####.###",
	"#######...#.G.#####.###",
	"#######.###.#.#####.###",
	"#######.....#.#####.###",
	"#########.....#####.###",
	"######.........####.###",
	"#....#.........#....###",
	"#.BB.K.........K......#",
	"#....#.ppppppp.#......#",
	"#.B..#.p.....p.#####..#",
	"####.#.p.AAA.p.#####..#",
	"#....#.p.AAA.p.#####..#",
	"#.BBB#.p.....p.....#..#",
	"#....K.ppppppp.....K..#",
	"######.........#####..#",
	"#......CCCCCCC.....####",
	"#.B.B..CCCCCCC........#",
	"#######CCCCCCC#########",
	"##########D############",
]
const ZONES := [
	{"id": "terrazza", "rows": [0, 4], "cols": [5, 15], "name": "La Terrazza dei Balconi", "wall": "dritto", "light": "terrazza"},
	{"id": "sala", "rows": [0, 4], "cols": [16, 22], "name": "La Sala della Lanterna", "wall": "sala", "light": "sala"},
	{"id": "scala", "rows": [5, 27], "cols": [19, 21], "name": "La scala del Curvo", "wall": "curvo", "light": "storto"},
	{"id": "dritto", "rows": [5, 16], "cols": [6, 14], "name": "Le scale del Dritto", "wall": "dritto", "light": "rumore"},
	{"id": "piazza", "rows": [16, 29], "cols": [6, 18], "name": "La Piazza di Sibilla", "wall": "dritto", "light": "rumore"},
	{"id": "laboratorio", "rows": [17, 24], "cols": [0, 5], "name": "Lo Storto, il laboratorio", "wall": "storto", "light": "sotto"},
	{"id": "archivio", "rows": [25, 28], "cols": [0, 6], "name": "L'archivio delle Processioni", "wall": "dritto", "light": "archivi"},
]
const LIGHTS := {
	"terrazza": {"fog": Color("0a1426"), "dens": 0.020, "amb": 0.55, "moon": 1.3, "glow": 0.5},
	"sala": {"fog": Color("0e1020"), "dens": 0.018, "amb": 0.45, "moon": 0.8, "glow": 0.6, "key": Color("ffd9a0")},
	"rumore": {"fog": Color("120e22"), "dens": 0.026, "amb": 0.55, "moon": 1.1, "glow": 0.7},
	"archivi": {"fog": Color("0a1426"), "dens": 0.034, "amb": 0.35, "moon": 0.6, "glow": 0.4},
	"storto": {"fog": Color("0a1426"), "dens": 0.028, "amb": 0.45, "moon": 0.9, "glow": 0.5},
	"sotto": {"fog": Color("140e0a"), "dens": 0.026, "amb": 0.3, "moon": 0.4, "glow": 0.6, "key": Color("ffb45a")},
}

var view: SubViewport
var box: SubViewportContainer
var world: Node3D
var cam: Camera3D
var env: Environment
var moon: DirectionalLight3D
var key_light: OmniLight3D
var lamp_pool: Array = []
var lanterns: Array = []
var hero: Sprite3D
var hero_anim := {"row": 0, "flip": false, "t": 0.0}
var breathing: Array = []
var procession: Array = []
var npcs: Array = []
var snow: GPUParticles3D
var cam_look := Vector3(10.5, 0, 4.5)
var light_cur := {}
var light_target := {}
var zone_id := ""
var t := 0.0
var move := Vector2.ZERO
var touch_id := -1
var touch_from := Vector2.ZERO

# interfaccia
var ui: Control
var area_lbl: Label
var hint_lbl: Label
var prompt_lbl: Label
var dlg: Panel
var dlg_name: Label
var dlg_text: Label
var dlg_lines: Array = []
var dlg_i := 0
var act_btn: Button
var cinzel: FontFile
var inter: FontFile
var inter_i: FontFile
var ui_scale := 1.0

func tex(name: String) -> Texture2D:
	return load("res://assets/%s.png" % name)

func _ready() -> void:
	cinzel = load("res://fonts/cinzel-latin-700-normal.woff2")
	inter = load("res://fonts/inter-latin-400-normal.woff2")
	inter_i = load("res://fonts/inter-latin-400-italic.woff2")
	box = SubViewportContainer.new()
	box.stretch = true
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	view = SubViewport.new()
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.positional_shadow_atlas_size = 0
	box.add_child(view)
	world = Node3D.new()
	view.add_child(world)
	build_environment()
	build_map()
	build_people()
	build_ui()
	get_viewport().size_changed.connect(layout)
	layout()
	set_light("terrazza", true)
	# per le prove: ?at=x,z mette l'Apprendista in un punto della mappa
	if OS.has_feature("web"):
		var q: String = str(JavaScriptBridge.eval("location.search"))
		if q.contains("at="):
			var xy := q.split("at=")[1].split("&")[0].split(",")
			hero.position = Vector3(float(xy[0]), 0, float(xy[1])); cam_look = hero.position
	say([["", "18:00. La Stella cade dalla cima della torre e ti finisce fra le mani."],
		["Il Lanternaio", "Il primo giorno. Bel tempismo."],
		["", "Prova Godot: cammina con il dito o con le frecce, tocca Parla vicino alle persone."]])

# ------------------------------------------------------------------ tela e interfaccia
func layout() -> void:
	var s := get_viewport_rect().size
	box.size = s
	# ingrandimento intero: il lato corto della tela vale circa TARGET_SHORT pixel della grafica
	var k: int = max(1, int(round(min(s.x, s.y) / TARGET_SHORT)))
	box.stretch_shrink = k
	ui_scale = min(s.x / 540.0, s.y / 960.0)
	ui.size = s
	var fs := func(l: Control, n: float): l.add_theme_font_size_override("font_size", int(n * ui_scale))
	fs.call(area_lbl, 18); fs.call(hint_lbl, 13); fs.call(prompt_lbl, 15); fs.call(dlg_name, 17); fs.call(dlg_text, 21); fs.call(act_btn, 15)
	area_lbl.position = Vector2(0, 20 * ui_scale); area_lbl.size = Vector2(s.x, 40 * ui_scale)
	hint_lbl.position = Vector2(0, 56 * ui_scale); hint_lbl.size = Vector2(s.x, 30 * ui_scale)
	var w: float = min(s.x - 40 * ui_scale, 720 * ui_scale)
	dlg.size = Vector2(w, 210 * ui_scale); dlg.position = Vector2((s.x - w) / 2, s.y - 240 * ui_scale)
	dlg_name.position = Vector2(24, 18) * ui_scale; dlg_name.size = Vector2(w - 48 * ui_scale, 30 * ui_scale)
	dlg_text.position = Vector2(24, 56) * ui_scale; dlg_text.size = Vector2(w - 48 * ui_scale, 140 * ui_scale)
	act_btn.size = Vector2(96, 96) * ui_scale; act_btn.position = Vector2(s.x - 130 * ui_scale, s.y - 200 * ui_scale)
	fit_camera()

func build_ui() -> void:
	ui = Control.new(); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(ui)
	var gold := Color("e8c872")
	area_lbl = Label.new(); area_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	area_lbl.add_theme_font_override("font", cinzel); area_lbl.add_theme_color_override("font_color", gold)
	area_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8)); ui.add_child(area_lbl)
	hint_lbl = Label.new(); hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.add_theme_font_override("font", inter_i); hint_lbl.add_theme_color_override("font_color", Color("cfd8e3"))
	hint_lbl.text = "Prova Godot · pixel perfect, 32 pixel per casella"
	ui.add_child(hint_lbl)
	prompt_lbl = Label.new(); prompt_lbl.add_theme_font_override("font", cinzel); prompt_lbl.add_theme_color_override("font_color", gold)
	prompt_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9)); prompt_lbl.visible = false; ui.add_child(prompt_lbl)
	dlg = Panel.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.02, 0.03, 0.06, 0.9); sb.border_color = Color(gold, 0.7)
	sb.set_border_width_all(1); dlg.add_theme_stylebox_override("panel", sb); dlg.visible = false; ui.add_child(dlg)
	dlg_name = Label.new(); dlg_name.add_theme_font_override("font", cinzel); dlg_name.add_theme_color_override("font_color", gold); dlg.add_child(dlg_name)
	dlg_text = Label.new(); dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dlg_text.add_theme_font_override("font", inter); dlg.add_child(dlg_text)
	act_btn = Button.new(); act_btn.text = "PARLA"; act_btn.visible = false
	act_btn.add_theme_font_override("font", cinzel); act_btn.add_theme_color_override("font_color", gold)
	var bb := StyleBoxFlat.new(); bb.bg_color = Color(0.02, 0.03, 0.06, 0.75); bb.border_color = gold; bb.set_border_width_all(2); bb.set_corner_radius_all(60)
	act_btn.add_theme_stylebox_override("normal", bb); act_btn.add_theme_stylebox_override("hover", bb); act_btn.add_theme_stylebox_override("pressed", bb)
	act_btn.pressed.connect(interact); ui.add_child(act_btn)

func say(lines: Array) -> void:
	dlg_lines = lines; dlg_i = -1; dlg.visible = true; advance()

func advance() -> void:
	dlg_i += 1
	if dlg_i >= dlg_lines.size():
		dlg.visible = false
		return
	var l: Array = dlg_lines[dlg_i]
	dlg_name.text = String(l[0]).to_upper(); dlg_name.visible = l[0] != ""
	dlg_text.text = l[1]
	dlg_text.add_theme_font_override("font", inter if l[0] != "" else inter_i)
	dlg_text.add_theme_color_override("font_color", Color("e8edf4") if l[0] != "" else Color("b9c4d4"))

# ------------------------------------------------------------------ ambiente
func build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("05080f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5b78b0")
	env.ambient_light_energy = 0.5
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color("0a1426")
	env.fog_density = 0.02
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.1
	env.glow_hdr_threshold = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; world.add_child(we)
	moon = DirectionalLight3D.new()
	moon.light_color = Color("9fb8ff"); moon.light_energy = 1.2; moon.shadow_enabled = true
	moon.rotation = Vector3(deg_to_rad(-55), deg_to_rad(-35), 0)
	moon.directional_shadow_max_distance = 30.0
	world.add_child(moon)
	key_light = OmniLight3D.new(); key_light.omni_range = 5.0; key_light.light_energy = 0.0; world.add_child(key_light)
	for i in 5:
		var l := OmniLight3D.new(); l.light_color = Color("ffb45a"); l.omni_range = 4.0; l.light_energy = 0.0; l.omni_attenuation = 1.6
		world.add_child(l); lamp_pool.append(l)
	cam = Camera3D.new(); cam.fov = FOV; world.add_child(cam)
	# neve
	snow = GPUParticles3D.new()
	snow.amount = 400; snow.lifetime = 8.0; snow.preprocess = 8.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(12, 0.1, 12)
	pm.direction = Vector3(0, -1, 0); pm.spread = 10; pm.initial_velocity_min = 0.6; pm.initial_velocity_max = 0.9; pm.gravity = Vector3(0.1, -0.05, 0)
	snow.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(1.0 / PX, 1.0 / PX)
	var qm := StandardMaterial3D.new(); qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; qm.albedo_color = Color(1, 1, 1, 0.85)
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = qm; snow.draw_pass_1 = q
	snow.position = Vector3(10, 8, 10)
	world.add_child(snow)

func fit_camera() -> void:
	# distanza scelta perché, all'altezza dell'Apprendista, un pixel della grafica sia un pixel della tela
	if view == null: return
	var vh: float = view.size.y
	var d: float = (vh / PX) / (2.0 * tan(deg_to_rad(FOV) / 2.0))
	cam.set_meta("dist", d)

func set_light(name: String, instant := false) -> void:
	if not LIGHTS.has(name): return
	light_target = LIGHTS[name]
	if instant: light_cur = light_target.duplicate()

func apply_light(dt: float) -> void:
	var k: float = min(1.0, dt * 1.8)
	for key in ["dens", "amb", "moon", "glow"]:
		light_cur[key] = lerp(float(light_cur.get(key, light_target[key])), float(light_target[key]), k)
	var fc: Color = light_cur.get("fog", light_target["fog"])
	fc = fc.lerp(light_target["fog"], k); light_cur["fog"] = fc
	env.fog_light_color = fc; env.background_color = fc * 0.5; env.fog_density = light_cur["dens"]
	env.ambient_light_energy = light_cur["amb"]; moon.light_energy = light_cur["moon"]; env.glow_intensity = light_cur["glow"]
	if light_target.has("key"):
		key_light.light_color = light_target["key"]; key_light.light_energy = lerp(key_light.light_energy, 2.5, k)
	else:
		key_light.light_energy = lerp(key_light.light_energy, 0.0, k)

# ------------------------------------------------------------------ mappa
func cell(c: int, r: int) -> String:
	if r < 0 or r >= LAYOUT.size() or c < 0 or c >= LAYOUT[0].length(): return "~"
	return LAYOUT[r][c]

func zone_at(c: int, r: int) -> Dictionary:
	for z in ZONES:
		if r >= z.rows[0] and r <= z.rows[1] and c >= z.cols[0] and c <= z.cols[1]: return z
	return {}

func near_zone(c: int, r: int) -> Dictionary:
	for d in range(1, 3):
		for o in [Vector2i(d, 0), Vector2i(-d, 0), Vector2i(0, d), Vector2i(0, -d)]:
			var z := zone_at(c + o.x, r + o.y)
			if not z.is_empty(): return z
	return {"wall": "dritto"}

func solid(c: int, r: int) -> bool:
	return "#~SABTCD".contains(cell(c, r))

func pixel_mat(t2: Texture2D, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = t2
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.roughness = 0.8
	if unshaded: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func build_map() -> void:
	var rows := LAYOUT.size(); var cols: int = LAYOUT[0].length()
	# pavimento: un solo piano dipinto, 32 pixel per casella
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(cols, rows); fl.mesh = pm
	fl.material_override = pixel_mat(tex("pavimento_cittadella")); fl.position = Vector3(cols / 2.0, 0, rows / 2.0)
	world.add_child(fl)
	# muri: facce solo dove si vedono, texture a varianti per torre, cime scure
	var tools := {}
	var cap := SurfaceTool.new(); cap.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dirs := [[Vector2i(0, 1), Vector3(0, 0, 1)], [Vector2i(0, -1), Vector3(0, 0, -1)], [Vector2i(1, 0), Vector3(1, 0, 0)], [Vector2i(-1, 0), Vector3(-1, 0, 0)]]
	for r in rows:
		for c in cols:
			if cell(c, r) != "#": continue
			var open := false
			for d in dirs:
				if cell(c + d[0].x, r + d[0].y) != "#": open = true
			if not open: continue
			var z := zone_at(c, r)
			if z.is_empty(): z = near_zone(c, r)
			var v: int = 1 + absi((c * 73856093) ^ (r * 19349663)) % 3
			var key := "muro_%s_%d" % [z.wall, v]
			if not tools.has(key):
				var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); tools[key] = st
			for d in dirs:
				var n: Vector2i = d[0]
				var nc := cell(c + n.x, r + n.y)
				if nc == "#": continue
				quad_face(tools[key], Vector3(c + 0.5, 0, r + 0.5), d[1])
			quad_top(cap, c, r)
	for key in tools:
		var mi := MeshInstance3D.new(); var st: SurfaceTool = tools[key]; st.generate_normals(); mi.mesh = st.commit()
		mi.material_override = pixel_mat(tex(key)); world.add_child(mi)
	var capm := MeshInstance3D.new(); cap.generate_normals(); capm.mesh = cap.commit()
	var cm := StandardMaterial3D.new(); cm.albedo_color = Color("141d33"); cm.roughness = 0.9; capm.material_override = cm; world.add_child(capm)
	# il Congegno, tre piani di moduli
	var cg := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(7, 3.0, 3); cg.mesh = bm
	var cmat := pixel_mat(tex("congegno_modulo")); cmat.uv1_triplanar = true; cmat.uv1_world_triplanar = true; cmat.uv1_scale = Vector3(1, 1, 1)
	cmat.emission_enabled = true; cmat.emission = Color("3a2a08"); cg.material_override = cmat
	cg.position = Vector3(10.5, 1.5, 27.5); world.add_child(cg)
	for i in 9:
		var s := sprite_light(Vector3(7.5 + randf() * 6, 0.4 + randf() * 2.4, 29.02), [Color("ff4a5a"), Color("ffd23f"), Color("5ae0ff")][i % 3])
		s.set_meta("ph", randf() * 6.0)
	# stendardi sui muri e la bottega della Sala
	for d in [["stendardo_edizione_buio", 10, 8], ["stendardo_solo_per_stanotte", 8, 5], ["stendardo_solo_per_stanotte", 12, 5],
			["bottega_stendardo_1", 17, 0], ["bottega_stendardo_2", 18, 0], ["bottega_stendardo_3_difettoso", 19, 0], ["bottega_stendardo_4", 20, 0], ["bottega_stendardo_5", 21, 0]]:
		var sp := Sprite3D.new(); sp.texture = tex(d[0]); sp.pixel_size = 2.0 / PX; sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD; sp.position = Vector3(d[1] + 0.5, WALL_H * 0.55, d[2] + 1.02); world.add_child(sp)
	# arredi
	var furn := {"laboratorio": "banco_da_lavoro", "archivio": "gonfaloni_arrotolati", "sala": "cassettiera_caratteri"}
	for r in rows:
		for c in cols:
			var ch := cell(c, r)
			if ch == "B": figure(furn.get(zone_at(c, r).get("id", ""), "banco_da_lavoro"), Vector3(c + 0.5, 0, r + 0.5), 2.0)
			if ch == "T": figure("tavolo_compagnia", Vector3(c + 0.5, 0, r + 0.5), 2.0)
			if ch == "." and cell(c, r - 1) == "#" and randf() < 0.2: lantern(Vector3(c + 0.5, 1.0, r + 0.08))
	figure("stella_caduta", Vector3(10.5, 0, 3.4))
	glow(Vector3(10.5, 0.5, 3.5), Color("ffd23f"), 1.4)
	# il portone
	var door := MeshInstance3D.new(); var db := BoxMesh.new(); db.size = Vector3(1.6, 1.5, 0.2); door.mesh = db
	var dm := StandardMaterial3D.new(); dm.albedo_color = Color("0b0b10"); door.material_override = dm; door.position = Vector3(10.5, 0.75, 29.1); world.add_child(door)
	# sfondo a strati dietro la Terrazza
	var i := 0
	for n in ["strato0_cielo", "strato1_citta", "strato2_tre_torri"]:
		var bg := Sprite3D.new(); bg.texture = tex(n); bg.pixel_size = 3.0 / PX; bg.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		bg.shaded = false; bg.fixed_size = false; bg.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD if i > 0 else SpriteBase3D.ALPHA_CUT_DISABLED
		bg.position = Vector3(11.5, -9 + i * 0.5, -16 + i * 2); bg.rotation.x = -PITCH * 0.3; bg.render_priority = -10 + i
		bg.set_meta("parallax", [0.0, 0.15, 0.3][i]); bg.add_to_group("layers"); world.add_child(bg); i += 1
	# primo piano: un arco e due festoni
	for f in [["primo_piano_arco", 10, 16, 1.2], ["primo_piano_festone", 10, 18, 2.4], ["primo_piano_festone", 10, 25, 2.4]]:
		var fg := Sprite3D.new(); fg.texture = tex(f[0]); fg.pixel_size = 1.0 / PX * (1.5 if f[0] == "primo_piano_festone" else 1.0)
		fg.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST; fg.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		fg.position = Vector3(f[1] + 0.5, f[3], f[2] + 0.5); fg.rotation.x = -PITCH; world.add_child(fg)

func quad_face(st: SurfaceTool, c: Vector3, n: Vector3) -> void:
	var right := Vector3(-n.z, 0, n.x)
	var o := c + n * 0.5
	var a := o - right * 0.5; var b := o + right * 0.5
	var verts := [a, b, b + Vector3(0, WALL_H, 0), a + Vector3(0, WALL_H, 0)]
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for idx in [0, 2, 1, 0, 3, 2]:
		st.set_uv(uvs[idx]); st.add_vertex(verts[idx])

func quad_top(st: SurfaceTool, c: int, r: int) -> void:
	var y := WALL_H
	var v := [Vector3(c, y, r), Vector3(c + 1, y, r), Vector3(c + 1, y, r + 1), Vector3(c, y, r + 1)]
	for idx in [0, 1, 2, 0, 2, 3]:
		st.add_vertex(v[idx])

func glow(p: Vector3, col: Color, s: float) -> Sprite3D:
	var g := Sprite3D.new()
	var gt := GradientTexture2D.new(); gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1, 0.5)
	var gr := Gradient.new(); gr.set_color(0, Color(col, 0.9)); gr.set_color(1, Color(col, 0)); gt.gradient = gr; gt.width = 64; gt.height = 64
	g.texture = gt; g.pixel_size = s / 64.0; g.billboard = BaseMaterial3D.BILLBOARD_ENABLED; g.shaded = false
	g.modulate = Color(1, 1, 1, 0.6); g.position = p; g.render_priority = 5
	var m := StandardMaterial3D.new(); m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = gt; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = false; m.albedo_color = Color(1, 1, 1, 0.6); m.disable_fog = true
	g.material_override = m
	world.add_child(g)
	return g

func sprite_light(p: Vector3, col: Color) -> Sprite3D:
	var g := glow(p, col, 0.45); g.add_to_group("blink"); return g

func lantern(p: Vector3) -> void:
	var img := Image.create(5, 7, false, Image.FORMAT_RGBA8)
	var rows := ["..K..", ".KKK.", "KYYYK", "KYTYK", "KYYYK", ".KKK.", "..K.."]
	var col := {"K": Color("1b1b24"), "Y": Color("ffd23f"), "T": Color.WHITE}
	for y in 7:
		for x in 5:
			var ch: String = rows[y][x]
			if col.has(ch): img.set_pixel(x, y, col[ch])
	var s := Sprite3D.new(); s.texture = ImageTexture.create_from_image(img); s.pixel_size = 1.0 / PX * 2.0
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST; s.shaded = false; s.position = p; s.rotation.x = -PITCH
	world.add_child(s)
	var h := glow(p, Color("ffb45a"), 1.2)
	lanterns.append({"p": p, "h": h, "ph": randf() * 6.0})

# ------------------------------------------------------------------ personaggi
# figura in pixel art: rivolta alla camera (pixel quadrati), base a terra. scale = ingrandimento intero
# per gli sprite ancora disegnati alla scala vecchia.
func figure(name: String, p: Vector3, scale := 1.0, frames := Vector2i(1, 1)) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex(name); s.hframes = frames.x; s.vframes = frames.y
	s.pixel_size = scale / PX
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true; s.double_sided = true
	s.centered = true
	var fh: float = s.texture.get_height() / frames.y
	s.offset = Vector2(0, fh / 2.0)
	s.rotation.x = -PITCH
	s.position = p
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	world.add_child(s)
	return s

# sagoma dorata, visibile solo dove un muro copre la figura (test di profondità invertito)
const GHOST_SHADER := """
shader_type spatial;
render_mode unshaded, depth_test_inverted, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D texture_albedo : filter_nearest;
void fragment() {
	vec4 c = texture(texture_albedo, UV);
	if (c.a < 0.5) discard;
	ALBEDO = vec3(0.91, 0.78, 0.45);
	ALPHA = 0.6;
}
"""
var ghosts: Array = []
func add_ghost(s: Sprite3D) -> void:
	var g := Sprite3D.new()
	g.texture = s.texture; g.hframes = s.hframes; g.vframes = s.vframes; g.pixel_size = s.pixel_size
	g.centered = true; g.offset = s.offset; g.double_sided = true
	var sh := Shader.new(); sh.code = GHOST_SHADER
	var m := ShaderMaterial.new(); m.shader = sh; m.render_priority = 10
	m.set_shader_parameter("texture_albedo", s.texture)
	g.material_override = m
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.add_child(g)
	ghosts.append([s, g])

func person(name: String, p: Vector3) -> Sprite3D:
	var idle := "res://assets/%s_idle.png" % name
	if ResourceLoader.exists(idle):
		var s := figure(name + "_idle", p, 1.0, Vector2i(2, 1)); breathing.append(s); return s
	return figure(name, p)

func build_people() -> void:
	hero = figure("apprendista_lui_sheet", Vector3(10.5, 0, 4.6), 1.0, Vector2i(6, 3))
	add_ghost(hero)
	glow(Vector3(10.5, 0.5, 4.6), Color("ffd9a0"), 1.6).set_meta("follow", true)
	npcs.append({"s": person("lanternaio", Vector3(12.5, 0, 2.5)), "name": "Il Lanternaio", "lines": [["Il Lanternaio", "I tuoi compagni li ritroverai lungo la strada. Uno per Canto, più o meno."]]})
	npcs.append({"s": person("banditore_magenta", Vector3(7.5, 0, 16.5)), "name": "Banditore", "lines": [["Banditore", "Senza di lui gli stendardi non si srotolano. Ma non dirglielo."]]})
	npcs.append({"s": person("banditore_rosso", Vector3(14.5, 0, 17.5)), "name": "Banditore", "lines": [["Banditore", "(sussurra) Ho finito la voce alle cinque. Il proclama delle sei l'ha fatto il congegno."]]})
	npcs.append({"s": person("ser_grazio", Vector3(19.5, 0, 2.5)), "name": "Ser Grazio", "lines": [["Ser Grazio", "Non scendo per quelle scale. Non con quegli stendardi."]]})
	npcs.append({"s": person("mastro_toppa_sotto", Vector3(10.5, 0, 25.4)), "name": "Mastro Toppa", "lines": [["", "Da sotto il Congegno spuntano due gambe."], ["Mastro Toppa", "Un attimo. Ci sono."]]})
	var sib := figure("sibilla_voce_della_piazza", Vector3(10.5, 0, 22.6), 2.0)
	npcs.append({"s": sib, "name": "Sibilla", "at": Vector3(10.5, 0, 23.2), "lines": [["Sibilla", "Ogni strada ha due direzioni. Quasi nessuno guarda la seconda."]]})
	glow(Vector3(10.5, 2.2, 22.4), Color("ffd9a0"), 3.0)
	figure("balcone_alto", Vector3(16.5, 2.2, 16.6))
	var sig := person("signora_dei_prodigi", Vector3(16.5, 2.5, 16.5))
	npcs.append({"s": sig, "name": "La Signora dei Prodigi", "at": Vector3(14.5, 0, 16.5), "lines": [["La Signora dei Prodigi", "Riaccendiamola qui, stasera, e più grande di prima."]]})
	for i in 4: add_ghost(npcs[i].s)
	procession.append(figure("carro_processione", Vector3.ZERO))
	for i in 4: procession.append(person("portatore_processione", Vector3.ZERO))

# ------------------------------------------------------------------ ciclo
func _process(dt: float) -> void:
	t += dt
	var v := move
	if not dlg.visible:
		var kv := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		if kv.length() > 0.1: v = kv
	else: v = Vector2.ZERO
	var p := hero.position
	var nx := p.x + v.x * SPEED * dt; var nz := p.z + v.y * SPEED * dt
	if not blocked(nx, p.z): p.x = nx
	if not blocked(p.x, nz): p.z = nz
	hero.position = p
	# fotogrammi dell'Apprendista: righe giù, su, lato (a sinistra si specchia)
	var moving := v.length() > 0.05
	if moving:
		if abs(v.x) > abs(v.y): hero_anim.row = 2; hero_anim.flip = v.x < 0
		else: hero_anim.row = 0 if v.y > 0 else 1; hero_anim.flip = false
		hero_anim.t += dt
		hero.frame = hero_anim.row * 6 + 2 + int(hero_anim.t * 8) % 4
	else:
		hero_anim.t = 0
		hero.frame = hero_anim.row * 6 + int(t * 2) % 2
	hero.flip_h = hero_anim.flip
	for s in breathing: s.frame = (int(t * 2) + s.get_instance_id() % 2) % 2
	for pair in ghosts: pair[1].frame = pair[0].frame; pair[1].flip_h = pair[0].flip_h
	for g in get_tree().get_nodes_in_group("blink"):
		g.modulate.a = 0.35 + max(0.0, sin(t * 3 + g.get_meta("ph", 0.0))) * 0.6
	update_procession()
	# zona e luce
	var z := zone_at(int(p.x), int(p.z))
	if not z.is_empty() and z.id != zone_id:
		zone_id = z.id; area_lbl.text = String(z.name).to_upper(); set_light(z.light)
	apply_light(dt)
	if light_target.has("key"): key_light.position = Vector3(p.x + 0.3, 0.8, p.z + 0.2)
	# lanterne: le più vicine accendono una luce vera (il renderer web regge 8 luci per oggetto)
	lanterns.sort_custom(func(a, b): return a.p.distance_squared_to(p) < b.p.distance_squared_to(p))
	for i in lamp_pool.size():
		if i < lanterns.size():
			lamp_pool[i].position = lanterns[i].p + Vector3(0, 0, 0.3)
			lamp_pool[i].light_energy = 1.6 + sin(t * 2.3 + lanterns[i].ph) * 0.3
	for g in world.get_children():
		if g is Sprite3D and g.has_meta("follow"): g.position = Vector3(p.x, 0.5, p.z)
	snow.position = Vector3(p.x, 8, p.z)
	update_camera(dt)
	update_prompt()

func blocked(x: float, z: float) -> bool:
	for o in [Vector2(-0.26, -0.12), Vector2(0.26, -0.12), Vector2(-0.26, 0.22), Vector2(0.26, 0.22)]:
		if solid(int(floor(x + o.x)), int(floor(z + o.y))): return true
	return false

func update_camera(dt: float) -> void:
	var p := hero.position
	cam_look = cam_look.lerp(Vector3(p.x, 0.5, p.z - 0.3), 1.0 - pow(0.002, dt))
	# aggancio alla griglia dei pixel: la camera si sposta a passi di un pixel della grafica
	var snap := Vector3(round(cam_look.x * PX) / PX, cam_look.y, round(cam_look.z * PX / sin(PITCH)) * sin(PITCH) / PX)
	var d: float = cam.get_meta("dist", 20.0)
	cam.position = snap + Vector3(0, sin(PITCH) * d, cos(PITCH) * d)
	cam.look_at(snap)
	for l in get_tree().get_nodes_in_group("layers"):
		l.position.x = 11.5 + (snap.x - 11.5) * (1.0 - l.get_meta("parallax"))
	moon.position = p

# la Processione gira sull'anello e si inchina davanti a Sibilla
func update_procession() -> void:
	var ring := [Vector2(7.5, 19.5), Vector2(13.5, 19.5), Vector2(13.5, 24.5), Vector2(7.5, 24.5)]
	var lap := 20.0; var bow_at := 15.0; var bow := 2.0; var length := 22.0; var vel := length / (lap - bow)
	var ph := fmod(t, lap); var d := 0.0; var bowing := false
	if ph < bow_at: d = 14.0 - (bow_at - ph) * vel
	elif ph < bow_at + bow: d = 14.0; bowing = true
	else: d = 14.0 + (ph - bow_at - bow) * vel
	for i in procession.size():
		var dd := fposmod(d - i * 1.15, length)
		var pos := Vector2.ZERO; var dir := 0.0
		for k in 4:
			var a: Vector2 = ring[k]; var b: Vector2 = ring[(k + 1) % 4]
			var seg := a.distance_to(b)
			if dd <= seg:
				pos = a.lerp(b, dd / seg); dir = sign(b.x - a.x); break
			dd -= seg
		var s: Sprite3D = procession[i]
		s.position = Vector3(pos.x, 0, pos.y)
		if dir != 0: s.flip_h = dir < 0

func nearest() -> Dictionary:
	var p := hero.position; var best := {}; var bd := 1.35
	for n in npcs:
		var at: Vector3 = n.get("at", n.s.position)
		var d := Vector2(at.x - p.x, at.z - p.z).length()
		if d < bd: bd = d; best = n
	return best

func update_prompt() -> void:
	var n: Dictionary = nearest() if not dlg.visible else {}
	act_btn.visible = not n.is_empty()
	prompt_lbl.visible = not n.is_empty()
	if n.is_empty(): return
	var at: Vector3 = n.s.position + Vector3(0, 1.4, 0)
	var sp := cam.unproject_position(at) * box.stretch_shrink
	prompt_lbl.text = "PARLA"
	prompt_lbl.position = sp - Vector2(prompt_lbl.size.x / 2, 0)

func interact() -> void:
	if dlg.visible: advance(); return
	var n := nearest()
	if not n.is_empty(): say(n.lines)

# ------------------------------------------------------------------ comandi: dito ovunque, frecce, Spazio
func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER, KEY_E]:
		interact(); return
	if e is InputEventScreenTouch:
		if e.pressed:
			if dlg.visible: advance(); return
			if act_btn.visible and act_btn.get_global_rect().has_point(e.position): return
			if touch_id == -1: touch_id = e.index; touch_from = e.position
		elif e.index == touch_id:
			touch_id = -1; move = Vector2.ZERO
	elif e is InputEventScreenDrag and e.index == touch_id:
		var d: Vector2 = e.position - touch_from
		var r := 54.0 * ui_scale
		move = d.normalized() * min(1.0, d.length() / r) if d.length() > 8 else Vector2.ZERO
