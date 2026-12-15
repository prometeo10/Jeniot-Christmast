class_name Party
# La Compagnia: l'Apprendista e i maestri che si incontrano lungo il viaggio.
# Ognuno insegna un dono di campo (field), usato in esplorazione e nei puzzle.

const HEROES := {
	"tu": {"name": "L'Apprendista", "short": "Apprendista", "sprite": "apprendista_lui", "field": {"id": "lanterna", "name": "Lanterna", "text": "Porta l'ultima scintilla della Stella."}},
	"grazio": {"name": "Ser Grazio", "short": "Ser Grazio", "sprite": "ser_grazio", "field": {"id": "sguardo", "name": "Guarda meglio", "text": "Vede i dettagli nascosti: tracce, passaggi, scritte minuscole."}},
	"solo": {"name": "Solo, il Bardo Senza Banda", "short": "Solo", "sprite": "solo", "field": {"id": "accordo", "name": "Accordo", "text": "Taglia i nastri rossi che sbarrano la strada."}},
	"sigma": {"name": "Sigma, il Ragazzo d'Oro", "short": "Sigma", "sprite": "", "field": {"id": "calcolo", "name": "Calcolo", "text": "Legge le probabilità: sa sempre quale strada è più libera."}},
	"maris": {"name": "Maris, la Quieta", "short": "Maris", "sprite": "", "field": {"id": "quiete", "name": "Quiete", "text": "La sua lanterna non trema mai."}},
	"felis": {"name": "Felis, la Cacciatrice", "short": "Felis", "sprite": "", "field": {"id": "caccia", "name": "Caccia", "text": "Segue le tracce che si muovono."}},
	"minimo": {"name": "Minimo, l'Eremita della Mezza Luna", "short": "Minimo", "sprite": "minimo", "field": {"id": "luce", "name": "Forse sbaglio, ma...", "text": "Una piccola luce che protegge."}},
}

const LEVELS := [0, 40, 100, 180, 280, 400, 550]

const XP := {"sign": 4, "talk": 10, "trace": 10, "item": 12, "gift": 25, "recruit": 20, "heart": 25, "puzzle": 60}

static func level_for(xp: int) -> int:
	var lv := 1
	for i in LEVELS.size():
		if xp >= LEVELS[i]: lv = i + 1
	return lv

static func next_at(xp: int) -> int:
	for v in LEVELS:
		if xp < v: return v
	return LEVELS[-1]
