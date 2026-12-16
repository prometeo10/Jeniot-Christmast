class_name FollaSim
extends RefCounted
# La Folla della Vigilia, le regole: traduzione passo per passo di puzzle/canto1/v2/simulatore.py.
# Il gioco deve dare gli stessi risultati del simulatore: qui non c'è grafica, solo il mondo a caselle.
# Caselle: # pietra · = slogan · r gradino di lettere · < > Processione · . aria · E ingresso · * Stella · ~ incanto di Sibilla

const PASS := ".E*~"
const SOFT := "=r"
const FALLMAX := 4
const SCALA_N := 6
const SKILL := {"basta_cosi": "blocca", "taglia_corto": "taglia", "va_al_sodo": "scava", "una_riga_alla_volta": "scala"}

var rows: Array = []      # la mappa di partenza
var g: Array = []         # la mappa viva (array di array di caratteri)
var H := 0
var Wd := 0
var n := 20
var gap := 3
var need := 16
var T := 200
var skills := {}
var left := {}
var toppa := []           # [passo di partenza, passi per casella] oppure vuoto
var entry := Vector2i.ZERO
var walkers: Array = []
var removed := {}         # Vector2i -> passo in cui è stata tolta
var queued: Array = []    # [indice, compito] da applicare al prossimo passo
var t := 0
var used := 0
var px := -1              # colonna di Toppa
var over := false
var events: Array = []    # cosa è successo nell'ultimo passo, per la grafica e i fumetti
var rescue := false       # la luce di Minimo: il primo omino perso si salva lo stesso

func setup(level: Dictionary, with_scala: bool) -> void:
	rows = level.mappa
	H = rows.size(); Wd = String(rows[0]).length()
	n = int(level.omini); need = int(level.da_salvare); T = int(level.passi_massimi)
	skills = {}
	for k in level.compiti:
		var v = level.compiti[k]
		skills[SKILL[k]] = int(v) if (v is int or v is float) else (1 if with_scala else 0)
	toppa = [int(level.toppa.parte_al_passo), int(level.toppa.passi_per_casella)] if level.has("toppa") else []
	reset()

func reset() -> void:
	g = []
	for y in H:
		var r := []
		for x in Wd:
			var c := String(rows[y])[x]
			r.append(c)
			if c == "E": entry = Vector2i(x, y)
		g.append(r)
	left = skills.duplicate()
	walkers = []; removed = {}; queued = []; t = 0; used = 0; px = -1; over = false; events = []

func cell(x: int, y: int) -> String:
	return g[y][x] if x >= 0 and x < Wd and y >= 0 and y < H else "#"

func saved() -> int:
	var s := 0
	for w in walkers: if w.st == "salvo": s += 1
	return s

func lost() -> int:
	var s := 0
	for w in walkers: if w.st in ["incantato", "scoraggiato"]: s += 1
	return s

func give(i: int, sk: String) -> void: queued.append([i, sk])

func _arrive(w: Dictionary) -> void:
	var c := cell(w.x, w.y)
	if c == "*": w.st = "salvo"; events.append(["salvo", w.i])
	elif c == "~": _lose(w, "incantato")

func _lose(w: Dictionary, why: String) -> void:
	if rescue:
		rescue = false; w.st = "salvo"; events.append(["luce", w.i]); return
	w.st = why; events.append([why, w.i])

# un passo del simulatore
func step() -> void:
	if over: return
	spawn(); tick()

func spawn() -> void:
	events = []
	if t % gap == 0 and walkers.size() < n:
		walkers.append({"i": walkers.size(), "x": entry.x, "y": entry.y, "d": 1, "role": "", "um": false, "fall": 0, "st": "walk", "k": 0, "wait": true,
			"ox": entry.x, "oy": entry.y})

func tick() -> void:
	for a in queued:
		var i: int = a[0]; var sk: String = a[1]
		if i < walkers.size() and walkers[i].st == "walk" and int(left.get(sk, 0)) > 0:
			var w: Dictionary = walkers[i]
			if w.role == "blocca": continue
			w.role = sk; w.k = SCALA_N if sk == "scala" else 0; w.wait = true
			left[sk] = int(left[sk]) - 1; used += 1
			events.append(["compito", i, sk])
	queued = []
	var blockers := {}
	for w in walkers:
		w.ox = w.x; w.oy = w.y
		if w.st == "walk" and w.role == "blocca": blockers[Vector2i(w.x, w.y)] = true
	for w in walkers:
		if w.st != "walk" or w.role == "blocca": continue
		var x: int = w.x; var y: int = w.y
		var below := cell(x, y + 1)
		if w.role == "scava":
			if SOFT.contains(below):
				g[y + 1][x] = "."; removed[Vector2i(x, y + 1)] = t; w.y = y + 1; events.append(["scavo", w.i, x, y + 1]); continue
			w.role = ""
		if PASS.contains(below):
			w.y = y + 1; w.fall += 1
			_arrive(w)
			continue
		if w.fall > 0:
			if w.fall > FALLMAX and not w.um: _lose(w, "scoraggiato")
			w.fall = 0; continue
		if below == "<": w.d = -1
		if below == ">": w.d = 1
		var d: int = w.d; var ax := x + d
		if w.role == "scala" and w.wait:
			# aggancio al bordo: cammina finché davanti non manca il pavimento, poi costruisce
			if PASS.contains(cell(ax, y)) and PASS.contains(cell(ax, y + 1)): w.wait = false
		if w.role == "scala" and not w.wait:
			# posa un gradino davanti ai piedi e ci sale sopra
			if cell(ax, y) == "." and PASS.contains(cell(ax, y - 1)) and PASS.contains(cell(x, y - 1)) and not blockers.has(Vector2i(ax, y)):
				g[y][ax] = "r"; w.x = ax; w.y = y - 1; w.k -= 1
				events.append(["gradino", w.i, ax, y])
				if w.k == 0: w.role = ""
				_arrive(w)
				continue
			w.role = ""   # davanti c'è un ostacolo o manca l'aria: smette di costruire e riprende a camminare
		if w.role == "taglia":
			if SOFT.contains(cell(ax, y)):
				g[y][ax] = "."; removed[Vector2i(ax, y)] = t; w.x = ax; events.append(["taglio", w.i, ax, y]); continue
			w.role = ""
		var ahead := cell(ax, y)
		if PASS.contains(ahead) and not blockers.has(Vector2i(ax, y)):
			w.x = ax
		elif not PASS.contains(ahead) and not blockers.has(Vector2i(ax, y)) and PASS.contains(cell(ax, y - 1)) and PASS.contains(cell(x, y - 1)) and not blockers.has(Vector2i(ax, y - 1)):
			w.x = ax; w.y = y - 1
		else:
			w.d = -d; continue
		_arrive(w)
	if not toppa.is_empty() and t >= toppa[0]:
		var k: int = (t - toppa[0]) / toppa[1]; var span := Wd - 2; var per := 2 * (span - 1)
		var m := k % per; px = 1 + (m if m < span else per - m)
		var occ := {}
		for w in walkers: if w.st == "walk": occ[Vector2i(w.x, w.y)] = true
		for c in removed.keys():
			if c.x == px and not occ.has(c):
				g[c.y][c.x] = "="; removed.erase(c); events.append(["richiuso", -1, c.x, c.y])
	t += 1
	if t >= T: over = true
	if walkers.size() == n:
		var done := true
		for w in walkers:
			if w.st == "walk" and w.role != "blocca": done = false; break
		if done: over = true

# colonna di Toppa al passo dopo (chi ha letto il registro la vede in anticipo)
func toppa_next() -> int:
	if toppa.is_empty() or t + toppa[1] < toppa[0]: return -1
	var k: int = (t + toppa[1] - toppa[0]) / toppa[1]; var span := Wd - 2; var per := 2 * (span - 1)
	var m := k % per; return 1 + (m if m < span else per - m)

# piano di prova come trig() del simulatore: [x, y, compito, passo minimo]
static func run_plan(level: Dictionary, with_scala: bool, triggers: Array) -> Array:
	var s := FollaSim.new(); s.setup(level, with_scala)
	var done := {}
	while not s.over:
		s.spawn()
		for j in triggers.size():
			if done.has(j): continue
			var tr: Array = triggers[j]
			if s.t < (int(tr[3]) if tr.size() > 3 else 0): continue
			for w in s.walkers:
				if w.st == "walk" and w.role == "" and w.x == tr[0] and w.y == tr[1] and w.fall == 0:
					s.give(w.i, tr[2]); done[j] = true; break
		s.tick()
	return [s.saved(), s.used, s.t - 1]
