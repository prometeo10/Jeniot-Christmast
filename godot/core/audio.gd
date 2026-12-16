extends Node
# Suono: tre bus (Music passa per MusicDuck, che si abbassa sotto i dialoghi; SFX a parte).
# I brani stanno in res://audio/<nome>.ogg. Sul web non sono nel pacchetto d'avvio (per partire
# in meno di 10 s): stanno in audio.pck, che si scarica dopo l'avvio e si aggiunge al volo.
# Finché non è arrivato, o se un file manca, si tace senza errori; poi riparte lo stato in corso.
# Per sostituire un brano basta rimpiazzare il file in godot/audio/ e riesportare.

const DUCK_DB := -9.0
const FADE := 2.0

var players: Array[AudioStreamPlayer] = []   # due lettori per la musica, per incrociarli
var cur := 0
var state := ""
var sfx_pool: Array[AudioStreamPlayer] = []
var duck_tw: Tween
var cache := {}

func _ready() -> void:
	_make_bus("MusicDuck", "Master")   # un bus manda solo a quelli alla sua sinistra: prima MusicDuck
	_make_bus("Music", "MusicDuck")
	_make_bus("SFX", "Master")
	# Sul web l'audio va a "campioni" (Web Audio): il volume di un lettore NON si aggiorna dopo play(),
	# quindi la musica partita a -40 dB restava muta (Marco 16/12). Le dissolvenze si fanno sul volume
	# di due bus, MusicA e MusicB, e i lettori suonano sempre a 0 dB.
	_make_bus("MusicA", "Music"); _make_bus("MusicB", "Music"); _make_bus("Strato", "Music")
	for i in 2:
		var p := AudioStreamPlayer.new(); p.bus = ["MusicA", "MusicB"][i]; p.volume_db = 0; add_child(p); players.append(p)
	for i in 10:
		var s := AudioStreamPlayer.new(); s.bus = "SFX"; add_child(s); sfx_pool.append(s)
	apply_settings()
	if OS.has_feature("web"): _fetch_pack()
	# iPhone con l'interruttore del silenzioso: Safari 17+ suona lo stesso se la sessione è "playback"
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { if (navigator.audioSession) navigator.audioSession.type = 'playback'; } catch (e) {}")

var pack_ready := not OS.has_feature("web")
# prima i suoni della caduta (1 MB), poi tutto il resto (13 MB)
var packs := ["audio_caduta.pck", "audio.pck"]
func _fetch_pack() -> void:
	if packs.is_empty(): pack_ready = true; print("Audio pronto"); return
	var name: String = packs.pop_front()
	var req := HTTPRequest.new(); add_child(req)
	req.download_file = "user://" + name
	req.accept_gzip = false   # il browser decomprime già da solo
	req.request_completed.connect(func(result: int, code: int, _h, _b):
		req.queue_free()
		if result == HTTPRequest.RESULT_SUCCESS and code == 200 and ProjectSettings.load_resource_pack("user://" + name):
			cache.clear()
			# il brano chiesto prima che il pacchetto arrivasse: se è in loop riparte (anche la scelta dell'eroe)
			var st := state; state = ""
			if st != "" and not once: music(st)
			else: state = st
			_fetch_pack()
		else: push_warning("Audio non caricato: %s (%d, %d)" % [name, result, code]))
	req.request(str(JavaScriptBridge.eval("new URL('%s', location.href).href" % name)))

func _make_bus(name: String, send: String) -> void:
	if AudioServer.get_bus_index(name) != -1: return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, name)
	AudioServer.set_bus_send(i, send)

# volumi dal cursore 0..1, con curva quadratica (come chiede il sonoro)
func apply_settings() -> void:
	var muted: bool = Game.settings.get("muted", false)
	AudioServer.set_bus_mute(0, muted)
	for pair in [["Music", "vol_music"], ["SFX", "vol_sfx"]]:
		var v: float = float(Game.settings.get(pair[1], 0.8))
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(pair[0]), linear_to_db(maxf(v * v, 0.0001)))

func stream(name: String, loop := false) -> AudioStream:
	var key := name + ("@loop" if loop else "")
	if cache.has(key): return cache[key]
	var path := "res://audio/%s.ogg" % name
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if s is AudioStreamOggVorbis and loop: s = s.duplicate(); s.loop = true
	cache[key] = s
	return s

# stato musicale: incrocio di due secondi; keep_pos tiene la posizione (le tre altezze della scala)
var once := false   # lo stato attuale è un brano da una volta sola (music_once)

# il brano c'è già (i pacchetti audio arrivano dopo l'avvio)
func ready_for(name: String) -> bool: return ResourceLoader.exists("res://audio/%s.ogg" % name)

func music(name: String, keep_pos := false, start_at := 0.0) -> void:
	if name == state: return
	once = false
	var s := stream(name, true)
	var old := players[cur]
	var pos := old.get_playback_position() if keep_pos and old.playing else start_at
	state = name
	cur = 1 - cur
	var nw := players[cur]
	fade_bus(old, -80.0, FADE, true)
	if s:
		_bus_db(nw, -40.0); nw.stream = s; nw.volume_db = 0; nw.play(pos)
		fade_bus(nw, 0.0, FADE)

func stop_music() -> void: music("")

var fades := {}
func _bus_db(p: AudioStreamPlayer, db: float) -> void:
	if fades.has(p.bus): fades[p.bus].kill(); fades.erase(p.bus)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(p.bus), db)

# dissolvenza sul bus del lettore; a fine discesa il lettore si ferma
func fade_bus(p: AudioStreamPlayer, to_db: float, secs: float, stop_after := false) -> void:
	var i := AudioServer.get_bus_index(p.bus)
	if fades.has(p.bus): fades[p.bus].kill()
	var tw := create_tween(); fades[p.bus] = tw
	tw.tween_method(func(v: float): AudioServer.set_bus_volume_db(i, v), AudioServer.get_bus_volume_db(i), to_db, secs)
	if stop_after: tw.tween_callback(p.stop)

# un brano che si suona una volta sola sul bus della musica (la caduta, il finale): ferma lo stato di zona
func music_once(name: String) -> void:
	state = name; once = true
	var s := stream(name)
	var old := players[cur]
	cur = 1 - cur
	var nw := players[cur]
	fade_bus(old, -80.0, 0.4, true)
	if s: _bus_db(nw, 0.0); nw.stream = s; nw.volume_db = 0; nw.play()

func sfx(name: String, pitch_jitter := false) -> void:
	var s := stream(name)
	if not s: return
	for p in sfx_pool:
		if not p.playing:
			p.stream = s
			p.pitch_scale = pow(2.0, randf_range(-1, 1) / 12.0) if pitch_jitter else 1.0
			p.play(); return

# musica sotto i dialoghi: giù di 9 dB in 0,08 s, su in 0,35 s
func duck(on: bool) -> void:
	var i := AudioServer.get_bus_index("MusicDuck")
	if duck_tw: duck_tw.kill()
	duck_tw = create_tween()
	duck_tw.tween_method(func(v: float): AudioServer.set_bus_volume_db(i, v), AudioServer.get_bus_volume_db(i), DUCK_DB if on else 0.0, 0.08 if on else 0.35)

# banco: lo stato dell'audio leggibile dalla pagina (window.gaudio), per le prove e per Marco
var dbg_t := 0.0
func _process(dt: float) -> void:
	if not OS.has_feature("web"): return
	dbg_t += dt
	if dbg_t < 1.0: return
	dbg_t = 0.0
	var buses := {}
	for i in AudioServer.bus_count: buses[AudioServer.get_bus_name(i)] = [snappedf(AudioServer.get_bus_volume_db(i), 0.1), AudioServer.is_bus_mute(i)]
	var pl := []
	for p in players: pl.append([p.bus, p.playing, p.stream.resource_path.get_file() if p.stream else ""])
	JavaScriptBridge.get_interface("window").gaudio = JSON.stringify({"state": state, "pack": pack_ready, "buses": buses, "players": pl})
