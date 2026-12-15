extends Node
# Lo stato del viaggio in corso: Compagnia, esperienza, Diario, punto del Canto.
# Vive in memoria e si scrive in uno dei tre slot (user://, sul web finisce in IndexedDB).

const SLOTS := 3
var s := {}

func fresh(slot: int, look := "m") -> Dictionary:
	return {"slot": slot, "look": look, "chapter": 1, "party": ["tu"], "active": "tu", "xp": 0,
		"journal": [], "here": {}, "minimo_at": 1 + randi() % 4, "minimo_light": 0, "albo": {}}

func _ready() -> void:
	s = fresh(0)

func new_game(slot: int, look: String) -> void:
	s = fresh(slot, look)
	save()

func path(i: int) -> String: return "user://slot%d.json" % i

func slot_data(i: int) -> Dictionary:
	if not FileAccess.file_exists(path(i)): return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path(i)))
	return d if d is Dictionary else {}

func load_slot(i: int) -> bool:
	var d := slot_data(i)
	if d.is_empty(): return false
	s = fresh(i); s.merge(d, true); s.slot = i
	return true

func save() -> void:
	var f := FileAccess.open(path(int(s.slot)), FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(s)); f.close()
	Game.settings.last_slot = int(s.slot); Game.save_settings()

func clear(i: int) -> void:
	if FileAccess.file_exists(path(i)): DirAccess.remove_absolute(path(i))

var party: Array:
	get: return s.party
var active: String:
	get: return s.active

func level() -> int: return Party.level_for(int(s.xp))

func set_active(id: String) -> void:
	if id in s.party: s.active = id

func cycle() -> String:
	var p: Array = s.party
	s.active = p[(p.find(s.active) + 1) % p.size()]
	return s.active

func recruit(id: String) -> bool:
	if id in s.party: return false
	s.party.append(id)
	return true

# ritorna il nuovo livello se è salito, altrimenti 0
func add_xp(n: int) -> int:
	var before := level()
	s.xp = int(s.xp) + n
	var after := level()
	return after if after > before else 0

func note(text: String) -> bool:
	for j in s.journal:
		if j.text == text: return false
	s.journal.append({"chapter": s.chapter, "text": text})
	Audio.sfx("sfx_pagina")
	return true
