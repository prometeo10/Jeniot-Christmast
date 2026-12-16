class_name World
extends SubViewportContainer
# Il diorama HD-2D di un Canto, pixel perfect.
# - La tela 3D ha una risoluzione bassa e si ingrandisce di un numero intero di volte sui pixel fisici.
# - Tutto sta a 32 pixel per casella; le figure guardano la camera, così i pixel restano quadrati.
# - La camera si sposta a passi di un pixel della grafica: camminando non tremola niente.
# Costruisce la mappa dai dati di livello (core/levels/*.gd).

const PX := 32.0
const WALL_H := 1.5
const PITCH := deg_to_rad(50.0)
const FOV := 24.0
const TARGET_SHORT := 300.0
const MIN_FIGURE_PT := 48.0

const GHOST_SHADER := """
shader_type spatial;
render_mode unshaded, depth_test_inverted, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D texture_albedo : filter_nearest;
void fragment() {
	vec4 c = texture(texture_albedo, UV);
	if (c.a < 0.5) discard;
	ALBEDO = vec3(0.91, 0.78, 0.45) * 0.85;
	// sagoma piena, senza trasparenza (F2)
}
"""

var L: Dictionary
var view: SubViewport
var root3d: Node3D
var cam: Camera3D
var env: Environment
var moon: DirectionalLight3D
var key_light: OmniLight3D
var lamp_pool: Array = []
var lanterns: Array = []
var breathing: Array = []
var ghosts: Array = []
var blinkers: Array = []
var layers: Array = []
var snow: GPUParticles3D
var cam_look := Vector3.ZERO
var cam_dist := 20.0
var light_cur := {}
var light_target := {}
var light_name := ""
var k := 1
var t := 0.0
var rows := 0
var cols := 0
var solids := {}
var congegno_front: ShaderMaterial
var congegno_box := Rect2i()
var portone: Sprite3D

func _init(level: Dictionary) -> void:
	L = level
	stretch = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	view = SubViewport.new()
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.positional_shadow_atlas_size = 0
	add_child(view)
	root3d = Node3D.new()
	view.add_child(root3d)
	rows = L.layout.size(); cols = L.layout[0].length()

func _ready() -> void:
	build_environment()
	build_map()
	get_viewport().size_changed.connect(fit)
	fit()
	var z: Dictionary = zone_at(int(L.start[0]), int(L.start[1]))
	set_light(z.get("light", "terrazza"), true)
	cam_look = Vector3(L.start[0] + 0.5, 0.5, L.start[1] + 0.5)

# la tela copre lo schermo in pixel fisici, ingrandita di k volte (intero)
var ui_sc := 1.0
func fit() -> void:
	var vp := get_viewport()
	var ft := vp.get_final_transform()
	var sc: float = ft.get_scale().x
	var phys := Vector2(vp.get_visible_rect().size) * sc
	# zoom intero: circa 300 pixel di gioco sul lato corto, ma i personaggi (32 px di gioco)
	# non scendono mai sotto i 48 punti a schermo, anche sui telefoni
	var dpr := 1.0
	if OS.has_feature("web"): dpr = float(JavaScriptBridge.eval("window.devicePixelRatio || 1"))
	else: dpr = DisplayServer.screen_get_scale()
	k = maxi(maxi(1, int(round(minf(phys.x, phys.y) / TARGET_SHORT))), int(ceil(MIN_FIGURE_PT / 32.0 * dpr)))
	scale = Vector2.ONE / sc
	ui_sc = sc
	# la tela è più grande di k pixel fisici per lato: così si può spostare di frazioni di pixel di gioco
	# (camera a sottopixel, vedi sub_offset) senza scoprire i bordi
	stretch_shrink = k
	size = phys + Vector2(2 * k, 2 * k)
	position = Vector2(-k, -k) / sc
	var vh: float = phys.y / k
	cam_dist = (vh / PX) / (2.0 * tan(deg_to_rad(FOV) / 2.0))

# da un punto del mondo alle coordinate dell'interfaccia
func to_ui(p: Vector3) -> Vector2:
	return cam.unproject_position(p) * k * scale.x + position

# dall'interfaccia al pavimento (y = 0): per il tocca per andare
func from_ui(ui: Vector2) -> Vector3:
	var vp := (ui - position) / (k * scale.x)
	var o := cam.project_ray_origin(vp); var d := cam.project_ray_normal(vp)
	if absf(d.y) < 0.0001: return Vector3(-99, 0, -99)
	var tt := -o.y / d.y
	return o + d * tt

# ------------------------------------------------------------------ ambiente
func build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("05080f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5b78b0")
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.glow_enabled = true
	env.glow_bloom = 0.1
	env.glow_hdr_threshold = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; root3d.add_child(we)
	moon = DirectionalLight3D.new()
	moon.light_color = Color("9fb8ff"); moon.shadow_enabled = true
	moon.rotation = Vector3(deg_to_rad(-55), deg_to_rad(-35), 0)
	moon.directional_shadow_max_distance = 30.0
	root3d.add_child(moon)
	key_light = OmniLight3D.new(); key_light.omni_range = 5.0; key_light.light_energy = 0.0; root3d.add_child(key_light)
	for i in 5:
		var l := OmniLight3D.new(); l.light_color = Color("ffb45a"); l.omni_range = 4.0; l.light_energy = 0.0; l.omni_attenuation = 1.6
		root3d.add_child(l); lamp_pool.append(l)
	cam = Camera3D.new(); cam.fov = FOV; root3d.add_child(cam)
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
	# Marco 16/12: "tutta questa neve dà fastidio, teniamo lo scenario pulito". La neve resta spenta.
	snow.emitting = false; snow.visible = false
	root3d.add_child(snow)

func set_light(name: String, instant := false) -> void:
	if not L.lights.has(name) or name == light_name: return
	light_name = name
	light_target = L.lights[name]
	if instant: light_cur = light_target.duplicate()

func apply_light(dt: float, hero: Vector3) -> void:
	var a: float = min(1.0, dt * 1.8)
	for key in ["dens", "amb", "moon", "glow"]:
		light_cur[key] = lerp(float(light_cur.get(key, light_target[key])), float(light_target[key]), a)
	var fc: Color = light_cur.get("fog", light_target.fog)
	fc = fc.lerp(light_target.fog, a); light_cur["fog"] = fc
	env.fog_light_color = fc; env.background_color = fc * 0.5; env.fog_density = light_cur.dens
	env.ambient_light_energy = light_cur.amb; moon.light_energy = light_cur.moon; env.glow_intensity = light_cur.glow
	if light_target.has("key"):
		key_light.light_color = light_target.key
		key_light.light_energy = lerp(key_light.light_energy, 2.5, a)
		var at = light_target.get("key_at")
		key_light.position = Vector3(at[0] + 0.5, 1.4, at[1] + 0.5) if at != null else hero + Vector3(0.3, 0.8, 0.2)
	else:
		key_light.light_energy = lerp(key_light.light_energy, 0.0, a)

# ------------------------------------------------------------------ mappa
func cell(c: int, r: int) -> String:
	if r < 0 or r >= rows or c < 0 or c >= cols: return "~"
	return L.layout[r][c]

func zone_at(c: int, r: int) -> Dictionary:
	for z in L.zones:
		if r >= z.rows[0] and r <= z.rows[1] and c >= z.cols[0] and c <= z.cols[1]: return z
	return {}

func near_zone(c: int, r: int) -> Dictionary:
	for d in range(1, 3):
		for o in [Vector2i(d, 0), Vector2i(-d, 0), Vector2i(0, d), Vector2i(0, -d)]:
			var z := zone_at(c + o.x, r + o.y)
			if not z.is_empty(): return z
	return {"wall": "dritto"}

var opened := {}
func is_solid(c: int, r: int) -> bool:
	if opened.has(Vector2i(c, r)): return false
	return "#~SACD".contains(cell(c, r)) or solids.has(Vector2i(c, r))

func pixel_mat(t2: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = t2
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.roughness = 0.8
	return m

# materiale dei muri con il taglio vicino all'eroe (shaders/muro.gdshader)
const MURO := preload("res://shaders/muro.gdshader")
var wall_mats: Array[ShaderMaterial] = []
func wall_mat(t2: Texture2D, col := Color.WHITE) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = MURO
	if t2: m.set_shader_parameter("tex", t2)
	else: m.set_shader_parameter("use_tex", false); m.set_shader_parameter("tint", col)
	wall_mats.append(m)
	return m

func build_map() -> void:
	var art: Dictionary = L.art
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(cols, rows); fl.mesh = pm
	fl.material_override = pixel_mat(Game.tex(art.floor)); fl.position = Vector3(cols / 2.0, 0, rows / 2.0)
	root3d.add_child(fl)
	# muri: facce solo dove si vedono, varianti per torre, cime scure
	var tools := {}
	var caps := {}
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
				if cell(c + d[0].x, r + d[0].y) == "#": continue
				quad_face(tools[key], Vector3(c + 0.5, 0, r + 0.5), d[1])
			var ck := "cima_" + String(z.wall)
			if not caps.has(ck):
				var cs := SurfaceTool.new(); cs.begin(Mesh.PRIMITIVE_TRIANGLES); caps[ck] = cs
			quad_top(caps[ck], c, r)
	for key in tools:
		var mi := MeshInstance3D.new(); var st: SurfaceTool = tools[key]; st.generate_normals(); mi.mesh = st.commit()
		mi.material_override = wall_mat(Game.tex(key)); root3d.add_child(mi)
	for key in caps:
		var mi := MeshInstance3D.new(); var st: SurfaceTool = caps[key]; st.generate_normals(); mi.mesh = st.commit()
		var ct := Game.tex(key)
		mi.material_override = wall_mat(ct, Color("141d33")); root3d.add_child(mi)
	build_congegno()
	build_plinth()
	build_doors()
	# stendardi sui muri
	for d in L.walls:
		var sp := Sprite3D.new(); sp.texture = Game.tex(d.sprite); sp.pixel_size = d.get("scale", 2.0) / PX
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST; sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.position = Vector3(d.at[0] + 0.5, WALL_H * 0.55, d.at[1] + 1.02)
		# «low»: il bordo basso a quella altezza (i gonfaloni alti salgono oltre il muro, sulla torre)
		if d.has("low") and sp.texture: sp.position.y = float(d.low) + sp.texture.get_height() * sp.pixel_size / 2.0
		root3d.add_child(sp)
	# arredi e lanterne
	for r in rows:
		for c in cols:
			var ch := cell(c, r)
			if ch == "." and cell(c, r - 1) == "#" and randf() < zone_at(c, r).get("lanterns", 0.2): lantern(Vector3(c + 0.5, 1.0, r + 0.08))
	# sfondo a strati dietro la prima zona, con parallasse
	var i := 0
	for b in art.backdrop:
		var bg := Sprite3D.new(); bg.texture = Game.tex(b.img); bg.pixel_size = 2.0 / PX; bg.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		bg.shaded = false; bg.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD if i > 0 else SpriteBase3D.ALPHA_CUT_DISABLED
		bg.position = Vector3(cols / 2.0, -9 + i * 0.5, -16 + i * 2); bg.rotation.x = -PITCH * 0.3; bg.render_priority = -10 + i
		root3d.add_child(bg); layers.append([bg, b.parallax]); i += 1
	build_atmos(art)
	build_festoons(art.get("festoni", []))
	for f in art.foreground:
		var fg := Sprite3D.new(); fg.texture = Game.tex(f.img); fg.pixel_size = f.get("scale", 1.0) / PX
		fg.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST; fg.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		fg.position = Vector3(f.at[0] + 0.5, f.y, f.at[1] + 0.5); fg.rotation.x = -PITCH; root3d.add_child(fg)

# festoni (Grafica, 16/12): [x0, x1, z, "muro"|"medio"|"corto"]; appesi fra due ganci con il bordo basso
# sopra i 48 px del muro, così non coprono mai l'Apprendista. 3 fotogrammi a 2 fps (lampadine a turno).
func build_festoons(list: Array) -> void:
	for f in list:
		var name: String = "festone_" + str(f[3])
		var sp := Sprite3D.new(); sp.texture = Game.tex(name); sp.hframes = 3
		if sp.texture == null: continue
		sp.pixel_size = 1.0 / PX; sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD; sp.double_sided = true
		var hgt := float(sp.texture.get_height()) / PX
		sp.position = Vector3((f[0] + f[1]) / 2.0, WALL_H + 2.0 / PX + hgt / 2.0, f[2] + 0.02)
		sp.frame = randi() % 3
		root3d.add_child(sp); anims.append([sp, 3, 2.0])

# ------------------------------------------------------------------ atmosfera
var anims: Array = []      # [sprite, fotogrammi, fps]
var fog_mat: StandardMaterial3D
var sparks: Array = []

func build_atmos(art: Dictionary) -> void:
	# sotto la Cittadella: la città e la nebbia, al posto del vuoto
	var below: Dictionary = art.get("below", {})
	if below.has("city"):
		var span := Vector2(cols + 90, rows + 90)
		var c := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = span; c.mesh = pm
		var m := StandardMaterial3D.new(); m.albedo_texture = Game.tex(below.city); m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.uv1_scale = Vector3(span.x * PX / 1024.0 / 1.6, span.y * PX / 1024.0 / 1.6, 1)
		m.albedo_color = Color(0.75, 0.78, 0.9)
		c.material_override = m; c.position = Vector3(cols / 2.0, -7.0, rows / 2.0); root3d.add_child(c)
		var f := MeshInstance3D.new(); var fm := PlaneMesh.new(); fm.size = span; f.mesh = fm
		fog_mat = StandardMaterial3D.new(); fog_mat.albedo_texture = Game.tex(below.fog); fog_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		fog_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fog_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fog_mat.uv1_scale = Vector3(span.x * PX / 512.0 / 1.3, span.y * PX / 512.0 / 1.3, 1); fog_mat.albedo_color = Color(1, 1, 1, 0.7)
		f.material_override = fog_mat; f.position = Vector3(cols / 2.0, -3.5, rows / 2.0); root3d.add_child(f)
	# lampioni con la fiamma e la pozza di luce
	for lp in art.get("lampioni", []):
		var p := Vector3(lp[0] + 0.5, 0, lp[1] + 0.5)
		var post := figure("lampione", p)
		var fl := figure("fiamma_lampione", Vector3.ZERO, 1.0, Vector2i(4, 1))
		fl.reparent(post, false); fl.offset = Vector2(0, 48); fl.position = Vector3(0, 0, 0.002); fl.rotation = Vector3.ZERO
		anims.append([fl, 4, 8.0])
		pool_of_light(p, lp[2] if lp.size() > 2 else "calda")
		lanterns.append({"p": p + Vector3(0, 1.8, 0), "h": glow(p + Vector3(0, 1.8, 0.05), Color("ffb45a") if (lp.size() < 3 or lp[2] == "calda") else Color("a8c8ff"), 0.9, 0.5), "ph": randf() * 6.0})
	# bracieri del laboratorio, con le scintille
	for bp in art.get("bracieri", []):
		var p := Vector3(bp[0] + 0.5, 0, bp[1] + 0.5)
		var br := figure("braciere", p, 1.0, Vector2i(4, 1)); anims.append([br, 4, 7.0])
		pool_of_light(p, "calda")
		for i in 5:
			var sp := figure("scintilla", p, 1.0, Vector2i(4, 1)); sp.visible = false
			sparks.append({"s": sp, "o": p + Vector3(0, 0.75, 0), "life": -randf() * 1.5, "max": 1.0, "v": Vector2.ZERO})
	# stendardi al vento: i fogli _vento hanno 4 fotogrammi, l'asta in alto al centro
	for n in root3d.get_children():
		if n is Sprite3D and n.texture and n.hframes == 1:
			var path: String = n.texture.resource_path
			if path.ends_with(".png") and (path.get_file().begins_with("stendardo_") or path.get_file().begins_with("gonfalone_")):
				var vname := path.get_file().get_basename() + "_vento"
				var vt := Game.tex(vname)
				if vt:
					n.texture = vt; n.hframes = 4; anims.append([n, 4, 3.0])

func pool_of_light(p: Vector3, kind: String) -> void:
	var s := Sprite3D.new(); s.texture = Game.tex("pozza_luce_" + kind); s.pixel_size = 1.0 / PX
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var m := StandardMaterial3D.new(); m.albedo_texture = s.texture; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST; m.albedo_color = Color(1, 1, 1, 0.55)
	s.material_override = m
	s.rotation = Vector3(-PI / 2, 0, 0); s.scale = Vector3(1, 0.8, 1)
	s.position = p + Vector3(0, 0.012, 0); s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root3d.add_child(s)

func tick_atmos(dt: float) -> void:
	for a in anims:
		if is_instance_valid(a[0]): a[0].frame = (int(t * a[2]) + (a[0].get_instance_id() % 3)) % a[1]
	if fog_mat: fog_mat.uv1_offset.x = fmod(t * 4.0 / 512.0, 1.0)
	for sp in sparks:
		sp.life += dt
		var s: Sprite3D = sp.s
		if sp.life < 0: s.visible = false; continue
		if sp.life == dt or s.visible == false:
			sp.max = randf_range(0.8, 1.4); sp.v = Vector2(randf_range(-8, 8), randf_range(20, 40)) / PX
			s.position = sp.o + Vector3(randf_range(-10, 10) / PX, 0, randf_range(-3, 3) / PX); s.visible = true
		s.position += Vector3(sp.v.x, sp.v.y, 0) * dt
		s.frame = clampi(int(sp.life / sp.max * 4.0), 0, 3)
		if sp.life >= sp.max: sp.life = -randf() * 0.6; s.visible = false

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
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for idx in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uvs[idx]); st.add_vertex(v[idx])

func glow(p: Vector3, col: Color, s: float, alpha := 0.6) -> Sprite3D:
	var g := Sprite3D.new()
	var gt := GradientTexture2D.new(); gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1, 0.5)
	var gr := Gradient.new(); gr.set_color(0, Color(col, 0.9)); gr.set_color(1, Color(col, 0)); gt.gradient = gr; gt.width = 64; gt.height = 64
	g.texture = gt; g.pixel_size = s / 64.0
	var m := StandardMaterial3D.new(); m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = gt; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1, 1, 1, alpha); m.disable_fog = true
	g.material_override = m; g.position = p; g.render_priority = 5
	root3d.add_child(g)
	return g

func lantern(p: Vector3) -> void:
	var img := Image.create(5, 7, false, Image.FORMAT_RGBA8)
	var rr := ["..K..", ".KKK.", "KYYYK", "KYTYK", "KYYYK", ".KKK.", "..K.."]
	var col := {"K": Color("1b1b24"), "Y": Color("ffd23f"), "T": Color.WHITE}
	for y in 7:
		for x in 5:
			if col.has(rr[y][x]): img.set_pixel(x, y, col[rr[y][x]])
	var s := Sprite3D.new(); s.texture = ImageTexture.create_from_image(img); s.pixel_size = 2.0 / PX
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST; s.shaded = false; s.position = p; s.rotation.x = -PITCH
	root3d.add_child(s)
	lanterns.append({"p": p, "h": glow(p, Color("ffb45a"), 1.2), "ph": randf() * 6.0})

# ------------------------------------------------------------------ figure
# figura in pixel art rivolta alla camera, base a terra. scale = ingrandimento intero
# per gli sprite ancora disegnati alla scala vecchia (12x16).
func figure(name: String, p: Vector3, scale := 1.0, frames := Vector2i(1, 1)) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = Game.tex(name); s.hframes = frames.x; s.vframes = frames.y
	s.pixel_size = scale / PX
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true; s.double_sided = true; s.centered = true
	if s.texture: s.offset = Vector2(0, s.texture.get_height() / frames.y / 2.0)
	s.rotation.x = -PITCH
	s.position = p
	root3d.add_child(s)
	return s

# un personaggio: se c'è il foglio di respiro (<nome>_idle, 2 fotogrammi) lo anima a 2 fps
func person(name: String, p: Vector3, ghost := true) -> Sprite3D:
	var s: Sprite3D
	if ResourceLoader.exists("res://assets/%s_idle.png" % name):
		s = figure(name + "_idle", p, 1.0, Vector2i(2, 1)); breathing.append(s)
	else:
		var tx := Game.tex(name)
		s = figure(name, p, 2.0 if tx and tx.get_height() <= 16 else 1.0)
	if ghost: add_ghost(s)
	return s

func swap(s: Sprite3D, name: String) -> void:
	var idle := "res://assets/%s_idle.png" % name
	s.texture = load(idle) if ResourceLoader.exists(idle) else Game.tex(name)
	for g in ghosts:
		if g[0] == s: g[1].texture = s.texture; g[1].material_override.set_shader_parameter("texture_albedo", s.texture)

# sagoma dorata, visibile solo dove un muro copre la figura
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

func remove(s: Node3D) -> void:
	if s == null: return
	breathing.erase(s)
	for g in ghosts.duplicate():
		if g[0] == s: ghosts.erase(g)
	s.queue_free()

# il Congegno: un blocco di 7x3 caselle e tre piani (4,5 caselle), fronte animato verso la camera
func build_congegno() -> void:
	var cc: Array = []
	for r in rows:
		for c in cols:
			if cell(c, r) == "C": cc.append(Vector2i(c, r))
	if cc.is_empty(): return
	var mn: Vector2i = cc[0]; var mx: Vector2i = cc[0]
	for p in cc: mn = Vector2i(min(mn.x, p.x), min(mn.y, p.y)); mx = Vector2i(max(mx.x, p.x), max(mx.y, p.y))
	congegno_box = Rect2i(mn, mx - mn + Vector2i.ONE)
	# un piano solo a schermo (48 px): tre piani coprirebbero il sagrato e l'inchino della Processione
	var w := float(congegno_box.size.x); var d := float(congegno_box.size.y); var h := WALL_H
	var x0 := float(mn.x); var z0 := float(mn.y); var x1 := x0 + w; var z1 := z0 + d
	var face := func(tex_name: String, verts: Array, frames := 1, vpart := 1.0) -> ShaderMaterial:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for idx in [0, 2, 1, 0, 3, 2]:
			st.set_uv(uvs[idx]); st.add_vertex(verts[idx])
		st.generate_normals()
		var mi := MeshInstance3D.new(); mi.mesh = st.commit()
		var m := wall_mat(Game.tex(tex_name)); m.set_shader_parameter("glow", 0.12)
		m.set_shader_parameter("uv_scale", Vector2(1.0 / frames, vpart)); m.set_shader_parameter("uv_offset", Vector2(0, 1.0 - vpart))
		mi.material_override = m; root3d.add_child(mi)
		return m
	# fronte (verso sud, la camera), fianchi, tetto
	congegno_front = face.call("congegno_fronte", [Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(x1, h, z1), Vector3(x0, h, z1)], 8, 1.0 / 3.0)
	face.call("congegno_lato", [Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3(x1, h, z0), Vector3(x1, h, z1)], 1, 1.0 / 3.0)
	face.call("congegno_lato", [Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(x0, h, z1), Vector3(x0, h, z0)], 1, 1.0 / 3.0)
	face.call("congegno_cima", [Vector3(x0, h, z1), Vector3(x1, h, z1), Vector3(x1, h, z0), Vector3(x0, h, z0)])
	for i in 7:
		var g := glow(Vector3(x0 + 0.5 + randf() * (w - 1), 0.6 + randf() * (h - 1.2), z1 + 0.05), [Color("ff4a5a"), Color("ffd23f"), Color("5ae0ff")][i % 3], 0.4)
		blinkers.append([g, randf() * 6.0])

# il piedistallo di Sibilla (A): un gradino di pietra chiara sotto il totem, al posto del buco nel pavimento
var plinth_h := 0.0
var plinth_center := Vector3.ZERO
func build_plinth() -> void:
	var cc: Array = []
	for r in rows:
		for c in cols:
			if cell(c, r) == "A": cc.append(Vector2i(c, r))
	if cc.is_empty(): return
	var mn: Vector2i = cc[0]; var mx: Vector2i = cc[0]
	for p in cc: mn = Vector2i(min(mn.x, p.x), min(mn.y, p.y)); mx = Vector2i(max(mx.x, p.x), max(mx.y, p.y))
	# disegnato dalla Grafica: piano 96x96 (anello d'ottone, disco rosso, impronte) e fronte 96x10, a 1 px = 1 px
	var x0 := float(mn.x); var z0 := float(mn.y); var x1 := float(mx.x) + 1.0; var z1 := float(mx.y) + 1.0
	var h := 0.32; plinth_h = h
	plinth_center = Vector3((x0 + x1) / 2.0, h, (z0 + z1) / 2.0)
	var quads := [
		["piedistallo_fronte", [Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(x1, h, z1), Vector3(x0, h, z1)], Vector2(1, 1)],
		["piedistallo_fronte", [Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3(x1, h, z0), Vector3(x1, h, z1)], Vector2(1, 1)],
		["piedistallo_fronte", [Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(x0, h, z1), Vector3(x0, h, z0)], Vector2(1, 1)],
		["piedistallo_piano", [Vector3(x0, h, z1), Vector3(x1, h, z1), Vector3(x1, h, z0), Vector3(x0, h, z0)], Vector2(1, 1)]]
	for q in quads:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for idx in [0, 2, 1, 0, 3, 2]:
			st.set_uv(uvs[idx] * q[2]); st.add_vertex(q[1][idx])
		st.generate_normals()
		var mi := MeshInstance3D.new(); mi.mesh = st.commit()
		var t2 := Game.tex(q[0])
		mi.material_override = pixel_mat(t2)
		root3d.add_child(mi)

# porte di rame e d'argento con l'insegna, il portone
func build_doors() -> void:
	var D: Dictionary = L.get("doors", {})
	for id in D:
		var at: Array = D[id].at
		var p := Vector3(at[0] + 0.5, 0, at[1] + 0.5)
		match id:
			"laboratorio":
				figure("porta_rame", p + Vector3(0, 0, 0.45)).modulate = Color(1, 1, 1, 1)
				figure("insegna_ovest_chiave", p + Vector3(0, 1.55, 0.45))
				lantern(p + Vector3(0.62, 1.1, 0.5))
			"base_curvo":
				figure("porta_argento", p + Vector3(0, 0, 0.45))
				figure("insegna_est_A", p + Vector3(0, 1.55, 0.45))
				lantern(p + Vector3(-0.62, 1.1, 0.5))
			"portone":
				portone = figure("portone_chiuso", p + Vector3(0, 0, -0.3))

func open_portone() -> void:
	var at: Array = L.doors.portone.at
	opened[Vector2i(at[0], at[1])] = true
	if portone: portone.texture = Game.tex("portone_aperto")

# ------------------------------------------------------------------ ciclo
func tick(dt: float, hero: Vector3) -> void:
	t += dt
	for s in breathing: s.frame = (int(t * 2) + s.get_instance_id() % 2) % 2
	for g in ghosts: g[1].frame = g[0].frame; g[1].flip_h = g[0].flip_h
	if congegno_front: congegno_front.set_shader_parameter("uv_offset", Vector2(float(int(t * 8) % 8) / 8.0, 2.0 / 3.0))
	for b in blinkers: b[0].material_override.albedo_color.a = 0.35 + max(0.0, sin(t * 3 + b[1])) * 0.6
	apply_light(dt, hero)
	tick_atmos(dt)
	for m in wall_mats: m.set_shader_parameter("hero_pos", hero)
	# lanterne: le più vicine accendono una luce vera (sul web 8 luci per oggetto)
	lanterns.sort_custom(func(a, b): return a.p.distance_squared_to(hero) < b.p.distance_squared_to(hero))
	for i in lamp_pool.size():
		if i < lanterns.size():
			lamp_pool[i].position = lanterns[i].p + Vector3(0, 0, 0.3)
			lamp_pool[i].light_energy = 1.6 + sin(t * 2.3 + lanterns[i].ph) * 0.3
	snow.position = Vector3(hero.x, 8, hero.z)
	moon.position = hero
	cam_look = cam_look.lerp(Vector3(hero.x, 0.5, hero.z - 0.3), 1.0 - pow(0.002, dt))
	var snap := Vector3(round(cam_look.x * PX) / PX, cam_look.y, round(cam_look.z * PX / sin(PITCH)) * sin(PITCH) / PX)
	cam.position = snap + Vector3(0, sin(PITCH) * cam_dist, cos(PITCH) * cam_dist)
	cam.look_at(snap)
	# camera a sottopixel: la scena si disegna sul pixel di gioco (niente tremolio dei pixel), poi la tela
	# si sposta del resto in pixel fisici. A zoom k la camera scorre a passi di 1 pixel fisico, non di k.
	var off := Vector2(-(cam_look.x - snap.x) * PX, -(cam_look.z - snap.z) * PX / sin(PITCH)) * k
	position = (Vector2(-k, -k) + off.round()) / ui_sc
	for l in layers: l[0].position.x = cols / 2.0 + (snap.x - cols / 2.0) * (1.0 - l[1])
