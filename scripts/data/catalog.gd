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
	"01_garage_g1_triangolo_velocita": [
		"garage_workbench.png",
		"garage_toolbox.png",
		"garage_tires.png",
		"garage_oil_cans.png",
	],
	"02_garage_g2_ovale_dossi_dolci": [
		"garage_workbench.png",
		"garage_toolbox.png",
		"garage_tires.png",
		"garage_oil_cans.png",
	],
	"03_garage_g3_rettangolo_uscite": [
		"garage_workbench.png",
		"garage_toolbox.png",
		"garage_tires.png",
		"garage_oil_cans.png",
	],
	"04_scuola_g1_esse_del_cortile": [
		"scuola_desk.png",
		"scuola_backpack.png",
		"scuola_cones.png",
		"scuola_lockers.png",
	],
	"05_scuola_g2_ovale_parabolico": [
		"scuola_desk.png",
		"scuola_backpack.png",
		"scuola_cones.png",
		"scuola_lockers.png",
	],
	"06_scuola_g3_esagono_ritmo": [
		"scuola_desk.png",
		"scuola_backpack.png",
		"scuola_cones.png",
		"scuola_lockers.png",
	],
	"07_campo_g1_ovale_lungo": [
		"basket_bench.png",
		"basket_balls.png",
		"basket_backpack.png",
		"basket_cone.png",
	],
	"08_campo_g2_rettangolo_paraboliche": [
		"basket_bench.png",
		"basket_balls.png",
		"basket_backpack.png",
		"basket_cone.png",
	],
	"09_campo_g3_campo_esse_veloci": [
		"basket_bench.png",
		"basket_balls.png",
		"basket_backpack.png",
		"basket_cone.png",
	],
	"10_negozio_g1_chicane_strette": [
		"soggiorno_sofa.png",
		"soggiorno_table.png",
		"soggiorno_plant.png",
		"soggiorno_lamp.png",
	],
	"11_negozio_g2_tornanti": [
		"soggiorno_sofa.png",
		"soggiorno_table.png",
		"soggiorno_plant.png",
		"soggiorno_lamp.png",
	],
	"12_negozio_g3_campionato_tecnico": [
		"soggiorno_sofa.png",
		"soggiorno_table.png",
		"soggiorno_plant.png",
		"soggiorno_lamp.png",
	],
}
const TRACK_BACKGROUNDS: Dictionary = {
	"circuito_4corsie": "bg_00_garage.png",
	"pista_01_facile": "bg_01_soggiorno.png",
	"pista_02_media": "bg_02_basket.png",
	"pista_03_difficile": "bg_03_scuola.png",
	"01_garage_g1_triangolo_velocita": "bg_00_garage.png",
	"02_garage_g2_ovale_dossi_dolci": "bg_00_garage.png",
	"03_garage_g3_rettangolo_uscite": "bg_00_garage.png",
	"04_scuola_g1_esse_del_cortile": "bg_03_scuola.png",
	"05_scuola_g2_ovale_parabolico": "bg_03_scuola.png",
	"06_scuola_g3_esagono_ritmo": "bg_03_scuola.png",
	"07_campo_g1_ovale_lungo": "bg_02_basket.png",
	"08_campo_g2_rettangolo_paraboliche": "bg_02_basket.png",
	"09_campo_g3_campo_esse_veloci": "bg_02_basket.png",
	"10_negozio_g1_chicane_strette": "bg_01_soggiorno.png",
	"11_negozio_g2_tornanti": "bg_01_soggiorno.png",
	"12_negozio_g3_campionato_tecnico": "bg_01_soggiorno.png",
}
const CAR_HD_KEYS: Dictionary = {
	"aero_formula_01": "car_aero_formula_01_hd",
	"gt_coupe_02": "car_gt_coupe_02_hd",
	"buggy_rally_03": "car_buggy_rally_03_hd",
	"fm01_vipera_fm": "car_fm01_vipera_fm_hd",
	"fm02_sharknose_fm": "car_fm02_sharknose_fm_hd",
	"fm03_baja_truck_fm": "car_fm03_baja_truck_fm_hd",
	"re01_lemans_proto": "car_re01_lemans_proto_hd",
	"re02_cyber_wedge": "car_re02_cyber_wedge_hd",
	"re03_kturb_hatch": "car_re03_kturb_hatch_hd",
}
const CAR_CUTOUT_KEYS: Dictionary = {
	"aero_formula_01": "car_aero_formula_01_cutout",
	"gt_coupe_02": "car_gt_coupe_02_cutout",
	"buggy_rally_03": "car_buggy_rally_03_cutout",
	"fm01_vipera_fm": "car_fm01_vipera_fm_cutout",
	"fm02_sharknose_fm": "car_fm02_sharknose_fm_cutout",
	"fm03_baja_truck_fm": "car_fm03_baja_truck_fm_cutout",
	"re01_lemans_proto": "car_re01_lemans_proto_cutout",
	"re02_cyber_wedge": "car_re02_cyber_wedge_cutout",
	"re03_kturb_hatch": "car_re03_kturb_hatch_cutout",
}
const CAR_EN_NAMES: Dictionary = {
	"aero_formula_01": "Aero Formula 01",
	"gt_coupe_02": "GT Coupe 02",
	"buggy_rally_03": "Buggy Rally 03",
	"fm01_vipera_fm": "FM-01 Vipera FM",
	"fm02_sharknose_fm": "FM-02 Sharknose FM",
	"fm03_baja_truck_fm": "FM-03 Baja Truck FM",
	"re01_lemans_proto": "RE-01 LeMans Proto",
	"re02_cyber_wedge": "RE-02 Cyber Wedge",
	"re03_kturb_hatch": "RE-03 K-Turbo Hatch",
}
const LAYOUT_EN_NAMES: Dictionary = {
	"posteriore_rwd": "Rear RWD",
	"posteriore_4wd": "Rear 4WD",
	"anteriore_fwd": "Front FWD",
	"anteriore_4wd": "Front 4WD",
}
const CATEGORY_EN_NAMES: Dictionary = {
	"motore": "Motor",
	"rapporti": "Gears",
	"trasmissione": "Drivetrain",
	"gomme": "Wheels / Tires",
	"telaio": "Chassis",
	"rulli": "Rollers",
	"batteria": "Battery",
	"aero": "Aero / Weights",
}
const HIGHLIGHT_KEYS: Dictionary = {
	"motore": "highlight_motor",
	"rapporti": "highlight_gears",
	"trasmissione": "highlight_drivetrain",
	"gomme": "highlight_wheels",
	"rulli": "highlight_rollers",
	"telaio": "highlight_chassis",
	"batteria": "highlight_chassis",
	"aero": "highlight_chassis",
}
const ARCADE_LOCATIONS: Array[Dictionary] = [
	{"id": "garage", "label": "Garage", "icon": "icon_home"},
	{"id": "school", "label": "School", "icon": "icon_school"},
	{"id": "court", "label": "Sports Field", "icon": "icon_court"},
	{"id": "shop", "label": "Hobby Shop", "icon": "icon_shop"},
]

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
	PhysicsConfig.ensure_loaded()
	parts = _read_json("res://data/parts.json")
	bases = {
		"vel": 50.0,
		"acc": 50.0,
		"grip": 50.0,
		"stab": 50.0,
		"risk": 0.0,
		"weight": 50.0,
		"efficiency": 50.0,
	}
	var raw_bases: Variant = parts.get("basi", {})
	if typeof(raw_bases) == TYPE_DICTIONARY:
		var b: Dictionary = raw_bases
		bases["vel"] = float(b.get("vel", b.get("speed", 50.0)))
		bases["acc"] = float(b.get("acc", b.get("acceleration", 50.0)))
		bases["grip"] = float(b.get("grip", 50.0))
		bases["stab"] = float(b.get("stab", b.get("stability", 50.0)))
		bases["risk"] = float(b.get("risk", 0.0))
		bases["weight"] = float(b.get("weight", b.get("wgt", 50.0)))
		bases["efficiency"] = float(b.get("efficiency", b.get("eff", 50.0)))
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


func car_hd_key(car_id: String) -> String:
	var resolved: String = str(get_car(car_id).get("id", default_car_id))
	return str(CAR_HD_KEYS.get(resolved, "car_01_hd"))


func car_cutout_key(car_id: String) -> String:
	var resolved: String = str(get_car(car_id).get("id", default_car_id))
	return str(CAR_CUTOUT_KEYS.get(resolved, "car_01_cutout"))


func car_display_name(car_id: String) -> String:
	var resolved: String = str(get_car(car_id).get("id", car_id))
	if CAR_EN_NAMES.has(resolved):
		return str(CAR_EN_NAMES[resolved])
	return str(get_car(car_id).get("nome", resolved))


func layout_display_name(layout_id: String) -> String:
	if LAYOUT_EN_NAMES.has(layout_id):
		return str(LAYOUT_EN_NAMES[layout_id])
	return str(get_layout(layout_id).get("nome", layout_id))


func category_display_name(category_id: String) -> String:
	if CATEGORY_EN_NAMES.has(category_id):
		return str(CATEGORY_EN_NAMES[category_id])
	return str(get_category(category_id).get("nome", category_id))


func chassis_key_for_layout(layout_id: String) -> String:
	match layout_id:
		"posteriore_rwd":
			return "chassis_re_2wd"
		"anteriore_fwd":
			return "chassis_fm_2wd"
		"anteriore_4wd":
			return "chassis_fm_4wd"
		_:
			return "chassis_re_4wd"


func highlight_key_for_category(category_id: String) -> String:
	return str(HIGHLIGHT_KEYS.get(category_id, ""))


func track_display_name(track_id: String) -> String:
	var entry: Dictionary = get_track_entry(track_id)
	var english: String = str(entry.get("name", ""))
	if not english.is_empty():
		return english
	return str(entry.get("nome", track_id))


func arcade_track_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry in track_menu:
		if bool(entry.get("arcade", false)) and bool(entry.get("giocabile", false)):
			ids.append(str(entry.get("id", "")))
	return ids


func arcade_tracks_for_location(location_id: String) -> Array[String]:
	var ids: Array[String] = []
	for entry in track_menu:
		if not bool(entry.get("arcade", false)):
			continue
		if str(entry.get("location", "")) == location_id:
			ids.append(str(entry.get("id", "")))
	return ids


func display_stats(setup: CarSetup) -> Dictionary:
	return {
		"speed": clampf(setup.speed, 0.0, 100.0),
		"acceleration": clampf(setup.acceleration, 0.0, 100.0),
		"weight": clampf(setup.weight, 0.0, 100.0),
		"stability": clampf(setup.stability, 0.0, 100.0),
		"efficiency": clampf(setup.efficiency, 0.0, 100.0),
	}


func max_display_stats(car_id: String, layout_id: String = "") -> Dictionary:
	var loadout: Dictionary = loadout_for_car(car_id)
	if not layout_id.is_empty():
		loadout["layout"] = layout_id
	var budget: int = car_slot_budget(car_id)
	var ranked: Array[Dictionary] = []
	for cat_id in CATEGORY_ORDER:
		for part_id in TIER_ORDER:
			if part_id == "stock":
				continue
			var trial: Dictionary = loadout.duplicate(true)
			trial[cat_id] = part_id
			if not bool(validate_loadout(trial).get("ok", false)):
				continue
			var part: Dictionary = get_part(cat_id, part_id)
			var score: float = float(part.get("vel", 0.0)) + float(part.get("acc", 0.0)) + float(part.get("stab", 0.0)) + float(part.get("eff", 0.0))
			ranked.append({"cat": cat_id, "part": part_id, "score": score, "slots": part_slot_cost(part)})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("score", 0.0)) > float(b.get("score", 0.0)))
	var used: Dictionary = {}
	var slots_used: int = 0
	for row in ranked:
		var cat_id: String = str(row.get("cat", ""))
		if used.has(cat_id):
			continue
		var cost: int = int(row.get("slots", 0))
		if slots_used + cost > budget:
			continue
		loadout[cat_id] = str(row.get("part", "stock"))
		used[cat_id] = true
		slots_used += cost
	return display_stats(assemble_setup(loadout))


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
	setup.car_id = str(chosen.get("car_id", ""))
	setup.part_ids = chosen.duplicate(true)
	setup.part_ids.erase("layout")
	setup.part_ids.erase("car_id")
	setup.part_ids.erase("id")
	var car: Dictionary = {}
	if not setup.car_id.is_empty() and cars_by_id.has(setup.car_id):
		car = cars_by_id[setup.car_id]
	var car_bases: Dictionary = {}
	if not car.is_empty():
		var raw_bases: Variant = car.get("base_stats", {})
		if typeof(raw_bases) == TYPE_DICTIONARY:
			car_bases = raw_bases
	setup.vel = float(car_bases.get("speed", bases.get("vel", 50.0)))
	setup.acc = float(car_bases.get("acceleration", bases.get("acc", 50.0)))
	setup.grip = float(bases.get("grip", 50.0))
	setup.stab = float(car_bases.get("stability", bases.get("stab", 50.0)))
	setup.risk = float(bases.get("risk", 0.0))
	setup.weight = float(car_bases.get("weight", bases.get("weight", 50.0)))
	setup.efficiency = float(car_bases.get("efficiency", bases.get("efficiency", 50.0)))
	setup.downforce = 0.0
	setup.cost_cr = 0
	setup.roller_tier = 0
	setup.battery_tier = 0
	for cat_id in CATEGORY_ORDER:
		var part: Dictionary = get_part(cat_id, str(chosen.get(cat_id, "stock")))
		setup.vel += float(part.get("vel", part.get("speed", 0.0)))
		setup.acc += float(part.get("acc", part.get("acceleration", 0.0)))
		setup.grip += float(part.get("grip", 0.0))
		setup.stab += float(part.get("stab", part.get("stability", 0.0)))
		setup.risk += float(part.get("risk", 0.0))
		setup.weight += float(part.get("weight", part.get("wgt", 0.0)))
		setup.efficiency += float(part.get("efficiency", part.get("eff", 0.0)))
		setup.downforce += float(part.get("downforce", 0.0))
		setup.cost_cr += int(part.get("costo", 0))
		if cat_id == "rulli":
			setup.roller_tier = _tier_index(str(part.get("id", "stock")))
		elif cat_id == "batteria":
			setup.battery_tier = _tier_index(str(part.get("id", "stock")))
	_apply_layout(setup, str(chosen.get("layout", default_layout_id)))
	var report: Dictionary = validate_loadout(chosen)
	setup.slots_used = int(report.get("slots_used", 0))
	setup.slots_total = int(report.get("slots_total", 5))
	setup.setup_valid = bool(report.get("ok", true))
	setup.chassis = str(report.get("chassis", chassis_code_for_layout(setup.layout_id)))
	setup.speed = setup.vel
	setup.acceleration = setup.acc
	setup.stability = setup.stab
	setup.clamp_stats()
	return setup


func random_loadout(rng: SeededRng) -> Dictionary:
	return random_loadout_for_car(rng, default_car_id)


func random_loadout_for_car(rng: SeededRng, car_id: String) -> Dictionary:
	var loadout: Dictionary = stock_loadout()
	var resolved: String = str(get_car(car_id).get("id", default_car_id))
	loadout["car_id"] = resolved
	loadout["layout"] = default_layout_for_car(resolved)
	var cats: Array[String] = CATEGORY_ORDER.duplicate()
	for i in range(cats.size() - 1, 0, -1):
		var j: int = rng.next_index(i + 1)
		var tmp: String = cats[i]
		cats[i] = cats[j]
		cats[j] = tmp
	for cat_id in cats:
		var options: Array[String] = compatible_part_ids(cat_id, resolved)
		if options.is_empty():
			loadout[cat_id] = "stock"
			continue
		var pick: String = options[rng.next_index(options.size())]
		var trial: Dictionary = loadout.duplicate(true)
		trial[cat_id] = pick
		if bool(validate_loadout(trial).get("ok", false)):
			loadout[cat_id] = pick
		else:
			loadout[cat_id] = "stock"
	var layouts_ok: Array[String] = compatible_layout_ids(resolved)
	if not layouts_ok.is_empty():
		loadout["layout"] = layouts_ok[rng.next_index(layouts_ok.size())]
	return loadout


func random_layout_id(rng: SeededRng) -> String:
	if layouts.is_empty():
		return default_layout_id
	var picked: Dictionary = layouts[rng.next_index(layouts.size())]
	return str(picked.get("id", default_layout_id))


func assemble_ai_setup(rng: SeededRng, color_hex: String, display_name: String, car_id: String) -> CarSetup:
	var resolved: String = car_id
	if not cars_by_id.has(resolved):
		resolved = default_car_id
	var setup: CarSetup = assemble_setup(random_loadout_for_car(rng, resolved))
	setup.id = car_id
	setup.display_name = display_name
	setup.color_hex = color_hex
	return setup


func chassis_code_for_car(car_id: String) -> String:
	var car: Dictionary = get_car(car_id)
	var chassis: String = str(car.get("chassis", ""))
	if chassis == "FM" or chassis == "RM":
		return chassis
	return "FM" if str(car.get("motore", "")) == "anteriore" else "RM"


func chassis_code_for_layout(layout_id: String) -> String:
	return "FM" if layout_id.begins_with("anteriore_") else "RM"


func car_slot_budget(car_id: String) -> int:
	if car_id.is_empty() or not cars_by_id.has(car_id):
		return 5
	return clampi(int(get_car(car_id).get("slots", 5)), 4, 7)


func part_slot_cost(part: Dictionary) -> int:
	if part.has("slots"):
		return maxi(int(part.get("slots", 0)), 0)
	return slot_cost_for_tier(str(part.get("id", "stock")))


func slot_cost_for_tier(part_id: String) -> int:
	match part_id:
		"v1", "v2":
			return 1
		"v3", "estrema":
			return 2
		_:
			return 0


func part_chassis_compat(part: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var raw: Variant = part.get("chassisCompat", ["FM", "RM"])
	if typeof(raw) == TYPE_ARRAY:
		for item in raw:
			out.append(str(item))
	if out.is_empty():
		out.append("FM")
		out.append("RM")
	return out


func is_part_compatible(part: Dictionary, chassis: String) -> bool:
	return part_chassis_compat(part).has(chassis)


func compatible_part_ids(category_id: String, car_id: String) -> Array[String]:
	var chassis: String = chassis_code_for_car(car_id)
	var ids: Array[String] = []
	var category: Dictionary = get_category(category_id)
	var list: Variant = category.get("pezzi", [])
	if typeof(list) != TYPE_ARRAY:
		return ids
	for item in list:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var part: Dictionary = item
		if is_part_compatible(part, chassis):
			ids.append(str(part.get("id", "stock")))
	return ids


func compatible_layout_ids(car_id: String) -> Array[String]:
	var chassis: String = chassis_code_for_car(car_id)
	var ids: Array[String] = []
	for layout in layouts:
		var layout_id: String = str(layout.get("id", ""))
		if chassis_code_for_layout(layout_id) == chassis:
			ids.append(layout_id)
	return ids


func validate_loadout(loadout: Dictionary) -> Dictionary:
	var car_id: String = str(loadout.get("car_id", ""))
	var chassis: String = chassis_code_for_car(car_id) if not car_id.is_empty() else chassis_code_for_layout(str(loadout.get("layout", default_layout_id)))
	var layout_id: String = str(loadout.get("layout", default_layout_id))
	var slots_total: int = car_slot_budget(car_id)
	var slots_used: int = 0
	var errors: Array[String] = []
	if not car_id.is_empty() and chassis_code_for_layout(layout_id) != chassis:
		errors.append("layout %s is not compatible with chassis %s" % [layout_id, chassis])
	for cat_id in CATEGORY_ORDER:
		var part_id: String = str(loadout.get(cat_id, "stock"))
		var part: Dictionary = get_part(cat_id, part_id)
		slots_used += part_slot_cost(part)
		if not car_id.is_empty() and not is_part_compatible(part, chassis):
			errors.append("%s %s is not compatible with chassis %s" % [cat_id, part_id, chassis])
	if slots_used > slots_total:
		errors.append("slot budget exceeded: %d / %d" % [slots_used, slots_total])
	return {
		"ok": errors.is_empty(),
		"slots_used": slots_used,
		"slots_total": slots_total,
		"chassis": chassis,
		"errors": errors,
	}


func sanitize_loadout(loadout: Dictionary) -> Dictionary:
	var cleaned: Dictionary = stock_loadout()
	for key in loadout.keys():
		cleaned[str(key)] = str(loadout[key])
	var car_id: String = str(cleaned.get("car_id", ""))
	if not car_id.is_empty():
		var layouts_ok: Array[String] = compatible_layout_ids(car_id)
		if not layouts_ok.is_empty() and not layouts_ok.has(str(cleaned.get("layout", ""))):
			cleaned["layout"] = layouts_ok[0]
	for cat_id in CATEGORY_ORDER:
		var trial: Dictionary = cleaned.duplicate(true)
		if not bool(validate_loadout(trial).get("ok", false)):
			cleaned[cat_id] = "stock"
	if not bool(validate_loadout(cleaned).get("ok", false)):
		for cat_id in CATEGORY_ORDER:
			cleaned[cat_id] = "stock"
	return cleaned


func _tier_index(part_id: String) -> int:
	match part_id:
		"v1":
			return 1
		"v2":
			return 2
		"v3":
			return 3
		"estrema":
			return 4
		_:
			return 0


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
	setup.drag_mult = float(layout.get("drag", 1.0))
	PhysicsConfig.ensure_loaded()
	var profile: Dictionary = PhysicsConfig.chassis_profile(PhysicsConfig.chassis_kind_for_layout(setup.layout_id))
	setup.mass = PhysicsConfig.mass_from_weight(setup.weight, float(layout.get("mass", 1.0)))
	setup.weight_front = float(profile.get("front_weight_bias", layout.get("weight_front", 0.5)))
	setup.takeoff_mult = float(profile.get("takeoff_pitch_factor", layout.get("takeoff", 1.0)))
	setup.corner_mult = float(profile.get("corner_factor", layout.get("corner", 1.0)))
	setup.exit_traction = float(profile.get("exit_factor", layout.get("exit_traction", 1.0)))
	setup.chassis = chassis_code_for_layout(setup.layout_id)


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
				var track_data: Dictionary = _read_json(path)
				if track_data.is_empty():
					push_warning("Track JSON missing or invalid: %s" % path)
				tracks[track_id] = track_data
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
