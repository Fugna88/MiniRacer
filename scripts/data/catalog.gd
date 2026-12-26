class_name Catalog
extends RefCounted

## Loads data-driven upgrade parts, default loadout and tracks from JSON.

const CATEGORY_ORDER: Array[String] = [
	"motore",
	"rapporti",
	"trasmissione",
	"gomme",
	"telaio",
	"rulli",
	"batteria",
	"aero",
]
const TIER_ORDER: Array[String] = ["stock", "v1", "v2", "v3", "estrema"]
const DEFAULT_TRACK_ID: String = "circuito_4corsie"

var parts: Dictionary = {}
var categories: Array[Dictionary] = []
var bases: Dictionary = {"vel": 50.0, "acc": 50.0, "grip": 50.0, "stab": 50.0, "risk": 0.0}
var default_loadout: Dictionary = {}
var tracks: Dictionary = {}


func load_all() -> void:
	parts = _read_json("res://data/parts.json")
	bases = {
		"vel": 50.0,
		"acc": 50.0,
		"grip": 50.0,
		"stab": 50.0,
		"risk": 0.0,
	}
	var raw_bases: Variant = parts.get("basi", {})
	if typeof(raw_bases) == TYPE_DICTIONARY:
		var b: Dictionary = raw_bases
		bases["vel"] = float(b.get("vel", 50.0))
		bases["acc"] = float(b.get("acc", 50.0))
		bases["grip"] = float(b.get("grip", 50.0))
		bases["stab"] = float(b.get("stab", 50.0))
		bases["risk"] = float(b.get("risk", 0.0))
	categories.clear()
	var raw_cats: Variant = parts.get("categorie", [])
	if typeof(raw_cats) == TYPE_ARRAY:
		for item in raw_cats:
			if typeof(item) == TYPE_DICTIONARY:
				categories.append(item)
	default_loadout = _read_json("res://data/loadout.json")
	tracks[DEFAULT_TRACK_ID] = _read_json("res://data/tracks/circuito_4corsie.json")


func stock_loadout() -> Dictionary:
	var loadout: Dictionary = {}
	var raw: Variant = default_loadout.get("parti", {})
	if typeof(raw) == TYPE_DICTIONARY:
		loadout = (raw as Dictionary).duplicate(true)
	for cat_id in CATEGORY_ORDER:
		if not loadout.has(cat_id):
			loadout[cat_id] = "stock"
	return loadout


func get_category(category_id: String) -> Dictionary:
	for category in categories:
		if str(category.get("id", "")) == category_id:
			return category
	return {}


func get_part(category_id: String, part_id: String) -> Dictionary:
	var category: Dictionary = get_category(category_id)
	var list: Variant = category.get("pezzi", [])
	if typeof(list) != TYPE_ARRAY:
		return {}
	for item in list:
		if typeof(item) == TYPE_DICTIONARY and str(item.get("id", "")) == part_id:
			return item
	if typeof(list) == TYPE_ARRAY and not (list as Array).is_empty():
		var first: Variant = (list as Array)[0]
		if typeof(first) == TYPE_DICTIONARY:
			return first
	return {}


func assemble_setup(loadout: Dictionary = {}) -> CarSetup:
	var chosen: Dictionary = stock_loadout()
	for key in loadout.keys():
		chosen[str(key)] = str(loadout[key])
	var setup := CarSetup.new()
	setup.id = str(default_loadout.get("id", "custom"))
	setup.display_name = str(default_loadout.get("nome", "Setup Officina"))
	setup.color_hex = str(default_loadout.get("colore", "#d62828"))
	setup.part_ids = chosen.duplicate(true)
	setup.vel = float(bases.get("vel", 50.0))
	setup.acc = float(bases.get("acc", 50.0))
	setup.grip = float(bases.get("grip", 50.0))
	setup.stab = float(bases.get("stab", 50.0))
	setup.risk = float(bases.get("risk", 0.0))
	setup.downforce = 0.0
	setup.cost_cr = 0
	for cat_id in CATEGORY_ORDER:
		var part: Dictionary = get_part(cat_id, str(chosen.get(cat_id, "stock")))
		setup.vel += float(part.get("vel", 0.0))
		setup.acc += float(part.get("acc", 0.0))
		setup.grip += float(part.get("grip", 0.0))
		setup.stab += float(part.get("stab", 0.0))
		setup.risk += float(part.get("risk", 0.0))
		setup.downforce += float(part.get("downforce", 0.0))
		setup.cost_cr += int(part.get("costo", 0))
	setup.clamp_stats()
	return setup


func random_loadout(rng: SeededRng) -> Dictionary:
	var loadout: Dictionary = {}
	for cat_id in CATEGORY_ORDER:
		loadout[cat_id] = TIER_ORDER[rng.next_index(TIER_ORDER.size())]
	return loadout


func assemble_ai_setup(rng: SeededRng, color_hex: String, display_name: String, car_id: String) -> CarSetup:
	var setup: CarSetup = assemble_setup(random_loadout(rng))
	setup.id = car_id
	setup.display_name = display_name
	setup.color_hex = color_hex
	return setup


func build_track(track_id: String) -> RaceTrack:
	var data: Dictionary = tracks.get(track_id, {})
	if data.is_empty():
		data = _read_json("res://data/tracks/circuito_4corsie.json")
	return RaceTrack.from_dict(data)


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Missing data file: %s" % path)
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Invalid JSON object: %s" % path)
		return {}
	return parsed
