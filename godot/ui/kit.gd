class_name Kit
# L'interfaccia disegnata dalla Grafica (kit in assets/ui, regole in godot32/ui/stile.json).
# Regola: 1 pixel disegnato = 1 punto, sempre a scala intera, mai filtrato. L'oro si tocca,
# l'ottone brunito si legge e basta.
#
# Gli elementi disegnati (pannelli, medaglioni, icone) sono ingranditi di n pixel fisici per pixel,
# con n intero. I testi invece non sono ingranditi, altrimenti si sfocano: si misurano in punti e
# si convertono nelle unità dell'interfaccia (fs). Le posizioni si danno in pixel disegnati (u, uv).
#
# Sul telefono in verticale il kit non entra a 3x: si scende a 2x, e i testi restano in punti veri.

const GOLD := Color("e8c872")
const GOLD_HI := Color("fff0ba")
const BRASS := Color("c4ac7c")
const BRASS_DK := Color("967a4a")
const NIGHT := Color("0c101e")
const TEXT := Color("eee4cc")
const INK := Color("46301a")
const INK_TITLE := Color("54361e")
const HINT := Color("96764f")

static var n := 1.0      # pixel fisici per pixel disegnato (intero)
static var tf := 1.0     # pixel fisici per punto di testo
static var ft := 1.0     # pixel fisici per unità dell'interfaccia
static var dpr := 1.0
static var phys := Vector2(540, 960)
static var safe := [0.0, 0.0, 0.0, 0.0]   # margini sicuri (notch), in pixel disegnati: sinistra, alto, destra, basso

# Ogni tocco arriva due volte: il tocco vero e il clic che Godot ne ricava (e, col mouse, il contrario).
# Chi legge a mano clic e tocchi scarta la copia emulata, altrimenti un tocco vale doppio.
static func emulated(e: InputEvent) -> bool:
	return e.device == InputEvent.DEVICE_ID_EMULATION

static func measure(vp: Viewport) -> void:
	ft = vp.get_final_transform().get_scale().x
	phys = Vector2(vp.get_visible_rect().size) * ft
	if OS.has_feature("web"): dpr = float(JavaScriptBridge.eval("window.devicePixelRatio || 1"))
	else: dpr = DisplayServer.screen_get_scale()
	var d := maxf(1.0, roundf(dpr))
	if dpr < 1.5:
		n = clampf(floorf(minf(phys.x / 700.0, phys.y / 420.0)), 1.0, 3.0)
	else:
		n = clampf(minf(d, floorf(phys.x / 420.0)), 1.0, d)
	tf = maxf(dpr, n)
	safe = [0.0, 0.0, 0.0, 0.0]
	if OS.has_feature("web"):
		var js := "(function(){var e=document.getElementById('safe');if(!e)return '0,0,0,0';var c=getComputedStyle(e);return [c.paddingLeft,c.paddingTop,c.paddingRight,c.paddingBottom].map(function(v){return parseFloat(v)||0}).join(',')})()"
		var parts := str(JavaScriptBridge.eval(js)).split(",")
		if parts.size() == 4:
			for i in 4: safe[i] = float(parts[i]) * dpr / n

# scala dei nodi disegnati e conversioni
static func s() -> float: return n / ft
static func u(v: float) -> float: return v * n / ft
static func uv(x: float, y: float) -> Vector2: return Vector2(x, y) * (n / ft)
static func fs(pt: float) -> int: return maxi(6, int(round(pt * tf / ft)))
static func W() -> float: return floorf(phys.x / n)   # larghezza dello schermo in pixel disegnati
static func H() -> float: return floorf(phys.y / n)
# un punto di testo in pixel disegnati (per misurare righe e spazi intorno ai testi)
static func pt(v: float) -> float: return v * tf / n

# un elemento disegnato: posizione e misura in pixel disegnati
static func place(c: Control, x: float, y: float, w := -1.0, h := -1.0) -> void:
	c.scale = Vector2.ONE * s()
	c.position = uv(roundf(x), roundf(y))
	if w >= 0: c.size = Vector2(roundf(w), roundf(h))

# un testo: posizione e misura in pixel disegnati, corpo in punti
static func put(l: Control, x: float, y: float, w: float, h: float) -> void:
	l.position = uv(x, y); l.size = uv(w, h)

static func text(t: String, size_pt: float, color: Color, font: Font, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", fs(size_pt))
	l.set_meta("pt", size_pt)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# dopo measure(): rimette i corpi giusti a tutti i testi del kit sotto root
static func refont(root: Node) -> void:
	for c in root.get_children():
		if c is Label and c.has_meta("pt"): c.add_theme_font_size_override("font_size", fs(float(c.get_meta("pt"))))
		refont(c)

# la freccia d'oro dei dialoghi (un triangolino, niente glifi che mancano nei caratteri)
static func arrow_tex() -> Texture2D:
	var img := Image.create(9, 6, false, Image.FORMAT_RGBA8)
	for y in 5:
		for x in range(y, 9 - y): img.set_pixel(x, y, GOLD if y < 4 else Color("a8842e"))
	for x in range(1, 8): img.set_pixel(x, 0, GOLD_HI)
	return ImageTexture.create_from_image(img)

static func nine(name: String, m := 12) -> NinePatchRect:
	var r := NinePatchRect.new()
	r.texture = Game.tex("ui/" + name)
	r.patch_margin_left = m; r.patch_margin_right = m; r.patch_margin_top = m; r.patch_margin_bottom = m
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

# un foglio di fotogrammi in fila: frame(r, i) sceglie il fotogramma
static func sheet(name: String, frames: int) -> TextureRect:
	var r := TextureRect.new()
	var base := Game.tex("ui/" + name)
	var at := AtlasTexture.new(); at.atlas = base
	var fw := base.get_width() / frames if base else 1
	at.region = Rect2(0, 0, fw, base.get_height() if base else 1)
	r.texture = at
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.stretch_mode = TextureRect.STRETCH_KEEP
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_meta("fw", fw); r.set_meta("frames", frames)
	return r

static func frame(r: TextureRect, i: int) -> void:
	var at: AtlasTexture = r.texture
	var fw: int = r.get_meta("fw")
	var k: int = clampi(i, 0, int(r.get_meta("frames")) - 1)
	if int(at.region.position.x) != k * fw: at.region = Rect2(k * fw, 0, fw, at.region.size.y)

# un tasto del kit: fondo a 9 fette (normale, premuto, disattivato), testo d'oro nitido sopra.
# Ogni tocco risponde: si stringe a 0,96 e suona sfx_tasto.
static func button(t: String, cb: Callable, w: float, h: float, size_pt := 14.0) -> Button:
	var b := Button.new()
	b.flat = true
	for st in ["normal", "hover", "pressed", "focus", "disabled"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var bg := nine("tasto_normale"); bg.name = "bg"; b.add_child(bg)
	var l := text(t, size_pt, GOLD, Game.cinzel, HORIZONTAL_ALIGNMENT_CENTER)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.name = "lbl"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(l)
	b.set_meta("w", w); b.set_meta("h", h)
	resize_button(b, w, h)
	b.button_down.connect(func():
		bg.texture = Game.tex("ui/tasto_premuto"); b.pivot_offset = b.size / 2
		b.create_tween().tween_property(b, "scale", Vector2.ONE * 0.96, 0.06)
		Audio.sfx("sfx_tasto"))
	b.button_up.connect(func():
		bg.texture = Game.tex("ui/tasto_normale")
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.12))
	b.pressed.connect(cb)
	return b

static func resize_button(b: Button, w: float, h: float) -> void:
	b.size = uv(w, h); b.custom_minimum_size = b.size
	var bg: NinePatchRect = b.get_node("bg")
	bg.scale = Vector2.ONE * s(); bg.position = Vector2.ZERO; bg.size = Vector2(w, h)
	var l: Label = b.get_node("lbl")
	l.position = uv(8, 2); l.size = uv(w - 16, h - 4)

static func set_button_text(b: Button, t: String) -> void:
	(b.get_node("lbl") as Label).text = t

static func disable(b: Button, off: bool) -> void:
	b.disabled = off
	(b.get_node("bg") as NinePatchRect).texture = Game.tex("ui/tasto_disattivato" if off else "ui/tasto_normale")
	(b.get_node("lbl") as Label).add_theme_color_override("font_color", Color("8a8a8a") if off else GOLD)

# l'icona di un personaggio nei medaglioni del kit
const MEDALS := {"lanternaio": "lanternaio", "toppa": "mastro_toppa", "signora": "signora_dei_prodigi", "grazio": "ser_grazio",
	"banditore": "banditore", "banditore_magenta": "banditore", "banditore_rosso": "banditore", "sibilla": "sibilla", "minimo": "minimo",
	"banditrice": "banditrice_del_curvo", "portatore": "portatori"}

static func medal_name(who: String) -> String:
	if who == "tu": return "apprendista_lei" if Run.s.get("look", "m") == "f" else "apprendista_lui"
	return MEDALS.get(who, "")
