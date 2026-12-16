class_name Pianta
# Canto I: la Cittadella delle Tre Torri, pianta simmetrica v3.2 (approvata il 16/12: un solo Banditore, il cestino).
# Fa fede data/pianta_canto1.json, copiato dal progetto (livelli/canto1/pianta.json).
# Qui la si traduce nel formato che usano World e lo schermo del Canto.
# Coordinate [colonna, riga]. Solo nomi d'arte.

const FILE := "res://data/pianta_canto1.json"

const LIGHTS := {
	"terrazza": {"fog": Color("0a1426"), "dens": 0.017, "amb": 0.55, "moon": 1.3, "glow": 0.5},
	"vedetta": {"fog": Color("0c1830"), "dens": 0.012, "amb": 0.5, "moon": 1.5, "glow": 0.6},
	"sala": {"fog": Color("0e1020"), "dens": 0.015, "amb": 0.45, "moon": 0.8, "glow": 0.6, "key": Color("ffd9a0"), "key_at": [21, 2]},
	"silenzio": {"fog": Color("0a1426"), "dens": 0.015, "amb": 0.45, "moon": 1.2, "glow": 0.5, "key": Color("ffcf7a"), "key_at": [21, 2]},
	"calda": {"fog": Color("140e0a"), "dens": 0.02, "amb": 0.38, "moon": 0.5, "glow": 0.6, "key": Color("ffb45a")},
	"fredda": {"fog": Color("0a1630"), "dens": 0.018, "amb": 0.5, "moon": 1.4, "glow": 0.5},
	"rumore": {"fog": Color("120e22"), "dens": 0.019, "amb": 0.55, "moon": 1.1, "glow": 0.7},
	"archivi": {"fog": Color("0a1426"), "dens": 0.027, "amb": 0.35, "moon": 0.6, "glow": 0.4},
	"sotto": {"fog": Color("140e0a"), "dens": 0.021, "amb": 0.32, "moon": 0.45, "glow": 0.6, "key": Color("ffb45a")},
}

const WALL := {"muro_dritto": "dritto", "muro_storto": "storto", "muro_curvo": "curvo", "muro_sala": "sala"}

static var _cache := {}

static func data() -> Dictionary:
	if not _cache.is_empty(): return _cache
	var f := FileAccess.open(FILE, FileAccess.READ)
	var P: Dictionary = JSON.parse_string(f.get_as_text())
	var zones := []
	for z in P.zone:
		var r: Array = z.rettangolo
		var light: String = String(z.luce).split(":")[0].strip_edges()
		if not LIGHTS.has(light): light = "rumore"
		var zz := {"id": z.id, "name": z.nome, "cols": [r[0][0], r[1][0]], "rows": [r[0][1], r[1][1]], "wall": WALL.get(z.muro, "dritto"),
			"light": light, "music": z.musica if String(z.musica).begins_with("momento") else "stato_" + z.musica}
		if z.has("altezze"): zz["heights"] = z.altezze
		var sc: Dictionary = z.get("a_schermo", {})
		zz["title"] = sc.get("titolo", z.nome); zz["sub"] = sc.get("sottotitolo", "")
		zones.append(zz)
	var C: Dictionary = P.personaggi_e_cose
	_cache = {
		"name": "Canto I · Il Regno dei Banditori",
		"layout": P.mappa,
		"start": P.partenza.apprendista,
		"zones": zones,
		"lights": LIGHTS,
		"doors": P.porte,
		"art": {
			"floor": "pavimento_canto1",
			# atmosfera della Grafica (godot32/atmosfera.json): orizzonte a tre strati a nord, città e nebbia sotto
			"backdrop": [{"img": "fondale/orizzonte_1_cielo", "parallax": 0.1}, {"img": "fondale/orizzonte_2_torri", "parallax": 0.25}, {"img": "fondale/orizzonte_3_tetti", "parallax": 0.45}],
			"below": {"city": "fondale/citta_sotto", "fog": "fondale/nebbia"},
			# lampioni (calda/fredda = pozza di luce a terra), bracieri del laboratorio con le scintille.
			# Niente sull'asse colonna 12 né sul passo dell'anello della Processione.
			"lampioni": [[8, 2, "calda"], [16, 2, "calda"], [6, 15, "calda"], [18, 15, "fredda"], [6, 24, "calda"], [18, 24, "fredda"], [23, 18, "fredda"], [1, 2, "fredda"]],
			"bracieri": [[4, 14], [1, 18]],
			# festoni [x0, x1, z, tipo]: solo lungo i muri delle righe 14 e 24, mai sulla colonna 12 né sulle scale del Dritto.
			# Riga 14: i muri nord della piazza e delle due ali. Riga 24: fra il muro e il Congegno, ai due lati del sagrato.
			"festoni": [[6, 9, 14, "medio"], [16, 19, 14, "medio"], [3, 5, 14, "corto"], [20, 22, 14, "corto"],
				[7, 9, 25, "corto"], [16, 18, 25, "corto"]],
			"foreground": [],
		},
		"furniture": {},
		"walls": [
			# F5/F6 (Marco 16/12): via gli stendardi SOLO PER STANOTTE; i gonfaloni delle tre torri (32x96, a 1x)
			{"sprite": "gonfalone_storto", "at": [1, 13], "scale": 1.0, "low": 0.35},
			{"sprite": "gonfalone_curvo", "at": [23, 13], "scale": 1.0, "low": 0.35},
			{"sprite": "gonfalone_dritto", "at": [8, 13], "scale": 1.0, "low": 0.35},
			{"sprite": "gonfalone_dritto", "at": [16, 13], "scale": 1.0, "low": 0.35},
			# lo stendardo intero (F5/F8): non in piazza, nel deposito, sul muro nord (riga 25, colonne 20-23)
			{"sprite": "stendardo_intero_solo_per_stanotte", "at": [21.5, 25], "scale": 1.0, "low": 0.05},
			{"sprite": "stendardo_edizione_buio", "at": C.edizione_buio, "scale": 2.0},
		],
		"chase": {"gates": [], "down": 2.5, "cycle": 4.0, "warn": 0.5, "penalty": 5.0,
			"flying": ["Solo per stanotte!", "Ultimi posti!", "Edizione Buio!", "Nuovo! Stessa formula!"]},
		"C": C,
		"signora": {"at": P.signora.balcone, "talk_from": P.signora.si_parla_da, "elevation": float(P.signora.elevazione)},
		"lanternaio": P.lanternaio,
		# il momento di cuore: il cestino cala dal balcone a [12,14] e va portato a Toppa, dietro il Congegno davanti al portone
		"cestino": {"cala_a": [12, 14], "porta_a": P.get("toppa", {}).get("casella", [12, 28])},
		"slide": P.scivolo,
		"photo": {},
		# l'anello della Processione: le caselle p, in senso orario, a metà casella
		"procession": {"ring": [[8.5, 16.5], [16.5, 16.5], [16.5, 22.5], [8.5, 22.5]], "length": 28.0, "lap": 20.0, "bow_at": 15.0, "bow": 2.0,
			"bow_dist": 18.0, "grab": 1.5, "grab_long": 2.0},
		"truth": "La Cittadella non è chiusa dai Banditori. È chiusa da qualcuno che sta provando a fare l'impossibile, da solo, perché lei gliel'ha chiesto.",
	}
	return _cache
