class_name Catalog
extends RefCounted

## Loads data-driven upgrade parts, drivetrain layouts, default loadout and tracks from JSON.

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
const DEFAULT_LAYOUT_ID: String = "posteriore_4wd"
const DEFAULT_CAR_ID: String = "aero_formula_01"
const CAR_MENU_DIR: String = "res://assets/cars/menu/"
const CAR_ISO_DIR: String = "res://assets/cars/ingame_iso/"
const CAR_MINIMAP_DIR: String = "res://assets/cars/minimap/"
const BACKGROUND_DIR: String = "res://assets/backgrounds/"
const PROP_DIR: String = "res://assets/backgrounds/props/"
const AUDIO_DIR: String = "res://assets/audio/"
const MENU_HUB_DIR: String = "res://assets/menu_hub/"
const TRACK_PROPS: Dictionary = {
	"circuito_4corsie": [
		"garage_workbench.png",
		"garage_toolbox.png",
		"garage_tires.png",
		"garage_oil_cans.png",
	],
	"pista_01_facile": [
		"soggiorno_sofa.png",
		"soggiorno_table.png",
		"soggiorno_plant.png",
		"soggiorno_lamp.png",
	],
	"pista_02_media": [
		"basket_bench.png",
		"basket_balls.png",
		"basket_backpack.png",
		"basket_cone.png",
	],
	"pista_03_difficile": [
		"scuola_desk.png",
		"scuola_backpack.png",
		"scuola_cones.png",
		"scuola_lockers.png",
	],
}
const TRACK_BACKGROUNDS: Dictionary = {
	"circuito_4corsie": "bg_00_garage.png",
	"pista_01_facile": "bg_01_soggiorno.png",
	"pista_02_media": "bg_02_basket.png",
	"pista_03_difficile": "bg_03_scuola.png",
}

var parts: Dictionary = {}
var categories: Array[Dictionary] = []
var bases: Dictionary = {"vel": 50.0, "acc": 50.0, "grip": 50.0, "stab": 50.0, "risk": 0.0}
var default_loadout: Dictionary = {}
var tracks: Dictionary = {}
var layouts: Array[Dictionary] = []
var layouts_by_id: Dictionary = {}
var default_layout_id: String = DEFAULT_LAYOUT_ID
var cars: Array[Dictionary] = []
var cars_by_id: Dictionary = {}
var default_car_id: String = DEFAULT_CAR_ID
var track_menu: Array[Dictionary] = []
var track_menu_by_id: Dictionary = {}
var default_track_id: String = DEFAULT_TRACK_ID
var track_menu_note: String = ""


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
	_load_layouts()
	_load_cars()
	_load_track_menu()


func stock_loadout() -> Dictionary:
	var loadout: Dictionary = {}
	var raw: Variant = default_loadout.get("parti", {})
	if typeof(raw) == TYPE_DICTIONARY:
		loadout = (raw as Dictionary).duplicate(true)
	for cat_id in CATEGORY_ORDER:
		if not loadout.has(cat_id):
			loadout[cat_id] = "stock"
	loadout["layout"] = str(default_loadout.get("layout", default_layout_id))
	return loadout


func get_car(car_id: String) -> Dictionary:
	if cars_by_id.has(car_id):
		return cars_by_id[car_id]
	if cars_by_id.has(default_car_id):
		return cars_by_id[default_car_id]
	return {}


func car_image_path(car_id: String) -> String:
	var car: Dictionary = get_car(car_id)
	var path: String = str(car.get("immagine", ""))
	if path.is_empty():
		var file_name: String = str(car.get("file", ""))
		if not file_name.is_empty():
			path = CAR_MENU_DIR + file_name
	return path


func car_ids() -> Array[String]:
	var ids: Array[String] = []
	for car in cars:
		var car_id: String = str(car.get("id", ""))
		if not car_id.is_empty():
			ids.append(car_id)
	return ids


func car_iso_sheet_path(car_id: String) -> String:
	var resolved: String = str(get_car(car_id).get("id", default_car_id))
	return CAR_ISO_DIR + resolved + "_sheet.png"


func car_minimap_sheet_path(car_id: String) -> String:
	var resolved: String = str(get_car(car_id).get("id", default_car_id))
	return CAR_MINIMAP_DIR + resolved + "_sheet.png"


func track_background_path(track_id: String) -> String:
	var entry: Dictionary = get_track_entry(track_id)
	var file_name: String = str(entry.get("sfondo", ""))
	if file_name.is_empty():
		file_name = str(TRACK_BACKGROUNDS.get(track_id, TRACK_BACKGROUNDS.get(DEFAULT_TRACK_ID, "bg_00_garage.png")))
	if file_name.begins_with("res://"):
		return file_name
	return BACKGROUND_DIR + file_name


func track_prop_paths(track_id: String) -> Array[String]:
	var files: Array = TRACK_PROPS.get(track_id, TRACK_PROPS.get(DEFAULT_TRACK_ID, []))
	var paths: Array[String] = []
	for file_name in files:
		paths.append(PROP_DIR + str(file_name))
	return paths


func default_layout_for_car(car_id: String) -> String:
	var car: Dictionary = get_car(car_id)
	var layout_id: String = str(car.get("layout_default", default_layout_id))
	if layouts_by_id.has(layout_id):
		return layout_id
	return default_layout_id


func loadout_for_car(car_id: String, base_loadout: Dictionary = {}) -> Dictionary:
	var loadout: Dictionary = stock_loadout() if base_loadout.is_empty() else base_loadout.duplicate(true)
	for cat_id in CATEGORY_ORDER:
		if not loadout.has(cat_id):
			loadout[cat_id] = "stock"
	loadout["layout"] = default_layout_for_car(car_id)
	loadout["car_id"] = str(get_car(car_id).get("id", default_car_id))
	return loadout


func get_track_entry(track_id: String) -> Dictionary:
	if track_menu_by_id.has(track_id):
		return track_menu_by_id[track_id]
	if track_menu_by_id.has(default_track_id):
		return track_menu_by_id[default_track_id]
	return {}


func is_track_playable(track_id: String) -> bool:
	var entry: Dictionary = get_track_entry(track_id)
	return bool(entry.get("giocabile", false)) and not str(entry.get("data_path", "")).is_empty()


func playable_track_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry in track_menu:
		if bool(entry.get("giocabile", false)) and not str(entry.get("data_path", "")).is_empty():
			ids.append(str(entry.get("id", "")))
	return ids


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


func get_layout(layout_id: String) -> Dictionary:
	if layouts_by_id.has(layout_id):
		return layouts_by_id[layout_id]
	if layouts_by_id.has(default_layout_id):
		return layouts_by_id[default_layout_id]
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
	setup.part_ids.erase("layout")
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
	_apply_layout(setup, str(chosen.get("layout", default_layout_id)))
	setup.clamp_stats()
	return setup


func random_loadout(rng: SeededRng) -> Dictionary:
	var loadout: Dictionary = {}
	for cat_id in CATEGORY_ORDER:
		loadout[cat_id] = TIER_ORDER[rng.next_index(TIER_ORDER.size())]
	loadout["layout"] = random_layout_id(rng)
	return loadout


func random_layout_id(rng: SeededRng) -> String:
	if layouts.is_empty():
		return default_layout_id
	var picked: Dictionary = layouts[rng.next_index(layouts.size())]
	return str(picked.get("id", default_layout_id))


func assemble_ai_setup(rng: SeededRng, color_hex: String, display_name: String, car_id: String) -> CarSetup:
	var setup: CarSetup = assemble_setup(random_loadout(rng))
	setup.id = car_id
	setup.display_name = display_name
	setup.color_hex = color_hex
	return setup


func build_track(track_id: String) -> RaceTrack:
	var data: Dictionary = tracks.get(track_id, {})
	if data.is_empty():
		var entry: Dictionary = track_menu_by_id.get(track_id, {})
		var path: String = str(entry.get("data_path", ""))
		if path.is_empty() or not bool(entry.get("giocabile", false)):
			path = "res://data/tracks/circuito_4corsie.json"
		data = _read_json(path)
		if not data.is_empty():
			tracks[track_id] = data
	if data.is_empty():
		data = _read_json("res://data/tracks/circuito_4corsie.json")
	return RaceTrack.from_dict(data)


func _apply_layout(setup: CarSetup, layout_id: String) -> void:
	var layout: Dictionary = get_layout(layout_id)
	setup.layout_id = str(layout.get("id", default_layout_id))
	setup.layout_name = str(layout.get("nome", setup.layout_id))
	setup.layout_vel = float(layout.get("vel", 1.0))
	setup.layout_acc = float(layout.get("acc", 1.0))
	setup.layout_grip = float(layout.get("grip", 1.0))
	setup.layout_stab = float(layout.get("stab", 1.0))
	setup.mass = float(layout.get("mass", 1.0))
	setup.weight_front = float(layout.get("weight_front", 0.5))
	setup.takeoff_mult = float(layout.get("takeoff", 1.0))
	setup.drag_mult = float(layout.get("drag", 1.0))
	setup.corner_mult = float(layout.get("corner", 1.0))
	setup.exit_traction = float(layout.get("exit_traction", 1.0))


func _load_cars() -> void:
	cars.clear()
	cars_by_id.clear()
	var data: Dictionary = _read_json("res://data/cars.json")
	default_car_id = str(data.get("default", DEFAULT_CAR_ID))
	var raw: Variant = data.get("cars", [])
	if typeof(raw) != TYPE_ARRAY:
		return
	for item in raw:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var car: Dictionary = item
		var car_id: String = str(car.get("id", ""))
		if car_id.is_empty():
			continue
		if str(car.get("immagine", "")).is_empty():
			car["immagine"] = CAR_MENU_DIR + str(car.get("file", ""))
		cars.append(car)
		cars_by_id[car_id] = car


func _load_track_menu() -> void:
	track_menu.clear()
	track_menu_by_id.clear()
	tracks.clear()
	track_menu_note = ""
	var data: Dictionary = _read_json("res://data/track_menu.json")
	default_track_id = str(data.get("default", DEFAULT_TRACK_ID))
	track_menu_note = str(data.get("nota", ""))
	var raw: Variant = data.get("piste", [])
	if typeof(raw) != TYPE_ARRAY:
		raw = []
	for item in raw:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = item
		var track_id: String = str(entry.get("id", ""))
		if track_id.is_empty():
			continue
		track_menu.append(entry)
		track_menu_by_id[track_id] = entry
		if bool(entry.get("giocabile", false)):
			var path: String = str(entry.get("data_path", ""))
			if not path.is_empty():
				tracks[track_id] = _read_json(path)
	if not tracks.has(DEFAULT_TRACK_ID):
		tracks[DEFAULT_TRACK_ID] = _read_json("res://data/tracks/circuito_4corsie.json")


func _load_layouts() -> void:
	layouts.clear()
	layouts_by_id.clear()
	var data: Dictionary = _read_json("res://data/layouts.json")
	default_layout_id = str(data.get("default", DEFAULT_LAYOUT_ID))
	var raw: Variant = data.get("layouts", [])
	if typeof(raw) != TYPE_ARRAY:
		return
	for item in raw:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var layout: Dictionary = item
		var layout_id: String = str(layout.get("id", ""))
		if layout_id.is_empty():
			continue
		layouts.append(layout)
		layouts_by_id[layout_id] = layout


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
