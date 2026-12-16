class_name Ritratti
# I Ritratti del Diario: ogni personaggio incontrato sblocca il suo profilo (richiesta di Marco, 16/12).
# Testi in data/profili_canto1.json (dal thread Dialoghi), disegni in assets/ui/diario/ritratti (Grafica).
# Tre righe per scheda: la presentazione (al primo incontro), la frase che resta (quando viene detta,
# o dopo qualche battuta col personaggio) e il segreto (con l'interazione facoltativa indicata).
# Lo stato sta nel salvataggio, in Run.s.ritratti: {id: {met, frase, segreto, n}}.

const FILE := "res://data/profili_canto1.json"
const SPEAKER := {"tu": "apprendista", "lanternaio": "lanternaio", "toppa": "mastro_toppa", "signora": "signora_dei_prodigi",
	"grazio": "ser_grazio", "sibilla": "sibilla", "banditore": "banditore", "banditore_magenta": "banditore", "banditore_rosso": "banditore",
	"banditrice": "banditrice_del_curvo", "portatore": "portatori", "minimo": "minimo"}

static var _data: Array = []

static func profiles() -> Array:
	if _data.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if d is Dictionary: _data = d.profili
	return _data

static func profile(id: String) -> Dictionary:
	for p in profiles():
		if p.id == id: return p
	return {}

static func state(id: String) -> Dictionary:
	if not Run.s.has("ritratti") or not (Run.s.ritratti is Dictionary): Run.s["ritratti"] = {}
	var all: Dictionary = Run.s.ritratti
	if not all.has(id): all[id] = {"met": false, "frase": false, "segreto": false, "n": 0}
	return all[id]

static func complete(id: String) -> bool:
	var st := state(id)
	return st.met and st.frase and st.segreto

static func count() -> int:
	var c := 0
	for p in profiles():
		if state(p.id).met: c += 1
	return c

static func _norm(s: String) -> String:
	return s.to_lower().replace("«", "").replace("»", "").replace("\"", "").replace("…", "...").strip_edges()

# una battuta detta (dialogo o fumetto): sblocca incontro e frase. Torna i nomi dei profili appena aperti.
static func heard(who: String, text: String) -> Array:
	var news := []
	var tn := _norm(text)
	if tn != "":
		for p in profiles():
			var st := state(p.id)
			if not st.frase and _norm(p.frase) != "" and tn.contains(_norm(p.frase)):
				st.frase = true
				if not st.met and p.id == "apprendista": st.met = true
	var id: String = SPEAKER.get(who, "")
	if id == "": return news
	var st := state(id)
	st.n = int(st.n) + 1
	if not st.met:
		st.met = true; news.append(profile(id).get("nome", id))
	if not st.frase and int(st.n) >= 5: st.frase = true
	return news

# un evento della storia: sblocca i segreti che ne dipendono
static func event(ev: String) -> Array:
	var news := []
	for p in profiles():
		if p.evento == ev:
			var st := state(p.id)
			if not st.segreto:
				st.segreto = true
				if not st.met: st.met = true
				news.append(p.nome)
	return news
