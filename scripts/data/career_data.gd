class_name CareerData
extends RefCounted

## Career Mode catalogs: locations, shop prices, bosses and dialogues.

const CONFIG_PATH: String = "res://data/career_config.json"
const BOSSES_PATH: String = "res://data/career_bosses.json"
const DIALOGUES_PATH: String = "res://data/dialogues.json"

static var _config: Dictionary = {}
static var _bosses: Array[Dictionary] = []
static var _dialogues: Dictionary = {}
static var _loaded: bool = false


static func reload() -> void:
	_loaded = false
	_ensure_loaded()


static func config() -> Dictionary:
	_ensure_loaded()
	return _config


static func starting_credits() -> int:
	return int(config().get("starting_credits", 200))


static func starter_car_id() -> String:
	return str(config().get("starter_car_id", "aero_formula_01"))


static func save_path() -> String:
	return str(config().get("save_path", "user://career_save.json"))


static func locations() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw: Variant = config().get("locations", [])
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item in raw:
		if typeof(item) == TYPE_DICTIONARY:
			out.append(item)
	return out


static func location_by_id(location_id: String) -> Dictionary:
	for location in locations():
		if str(location.get("id", "")) == location_id:
			return location
	return {}


static func location_by_index(index: int) -> Dictionary:
	for location in locations():
		if int(location.get("index", 0)) == index:
			return location
	return {}


static func location_tracks(location_id: String) -> Array[String]:
	var ids: Array[String] = []
	var raw: Variant = location_by_id(location_id).get("tracks", [])
	if typeof(raw) == TYPE_ARRAY:
		for item in raw:
			ids.append(str(item))
	return ids


static func bosses() -> Array[Dictionary]:
	_ensure_loaded()
	return _bosses


static func boss_for_location(location_index: int) -> Dictionary:
	for boss in bosses():
		if int(boss.get("location", 0)) == location_index:
			return boss
	return {}


static func dialogues() -> Dictionary:
	_ensure_loaded()
	return _dialogues


static func dialogue_lines(event_id: String) -> Array:
	var raw: Variant = dialogues().get(event_id, [])
	if typeof(raw) == TYPE_ARRAY:
		return raw
	return []


static func has_dialogue(event_id: String) -> bool:
	return dialogues().has(event_id) and not dialogue_lines(event_id).is_empty()


static func car_shop_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw: Variant = config().get("cars", [])
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item in raw:
		if typeof(item) == TYPE_DICTIONARY:
			out.append(item)
	return out


static func car_price(car_id: String) -> int:
	for entry in car_shop_entries():
		if str(entry.get("id", "")) == car_id:
			return int(entry.get("price", 0))
	return 0


static func car_unlock_location(car_id: String) -> int:
	for entry in car_shop_entries():
		if str(entry.get("id", "")) == car_id:
			return int(entry.get("unlock_location", 1))
	return 1


static func part_unlock_location(part_id: String) -> int:
	var table: Variant = config().get("part_unlock", {})
	if typeof(table) == TYPE_DICTIONARY:
		return int((table as Dictionary).get(part_id, 1))
	return 1


static func part_display_name(category_id: String, part_id: String) -> String:
	var names: Variant = config().get("part_names", {})
	var key: String = "%s:%s" % [category_id, part_id]
	if typeof(names) == TYPE_DICTIONARY and (names as Dictionary).has(key):
		return str((names as Dictionary)[key])
	return part_id.capitalize()


static func reward(kind: String, location_index: int = 1) -> int:
	var rewards: Variant = config().get("rewards", {})
	if typeof(rewards) != TYPE_DICTIONARY:
		return 0
	var table: Dictionary = rewards
	if kind == "boss":
		var raw: Variant = table.get("boss", [])
		if typeof(raw) == TYPE_ARRAY:
			var idx: int = clampi(location_index - 1, 0, (raw as Array).size() - 1)
			if idx >= 0 and idx < (raw as Array).size():
				return int((raw as Array)[idx])
		return 0
	return int(table.get(kind, 0))


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_config = _read_object(CONFIG_PATH)
	_bosses.clear()
	var boss_root: Dictionary = _read_object(BOSSES_PATH)
	var raw_bosses: Variant = boss_root.get("bosses", [])
	if typeof(raw_bosses) == TYPE_ARRAY:
		for item in raw_bosses:
			if typeof(item) == TYPE_DICTIONARY:
				_bosses.append(item)
	_dialogues = _read_object(DIALOGUES_PATH)


static func _read_object(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("CareerData missing: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("CareerData invalid JSON: %s" % path)
		return {}
	return parsed
