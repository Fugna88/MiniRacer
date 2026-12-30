class_name CareerState
extends RefCounted

## Local Career save. Works on desktop and Web (user:// / IndexedDB).

var intro_seen: bool = false
var credits: int = 200
var owned_cars: Array[String] = []
var active_car_id: String = ""
var owned_parts: Array[String] = []
var car_setups: Dictionary = {}
var unlocked_locations: int = 1
var single_wins: Dictionary = {}
var tournament_wins: Dictionary = {}
var boss_wins: Dictionary = {}
var seen_dialogues: Array[String] = []
var save_path: String = "user://career_save.json"


static func fresh(path: String = "") -> CareerState:
	CareerData.reload()
	var state := CareerState.new()
	state.save_path = path if not path.is_empty() else CareerData.save_path()
	state.reset_defaults()
	return state


static func load_or_create(path: String = "") -> CareerState:
	var state := CareerState.fresh(path)
	if FileAccess.file_exists(state.save_path):
		state.load_from_disk()
	else:
		state.save()
	return state


static func has_save(path: String = "") -> bool:
	var resolved: String = path if not path.is_empty() else CareerData.save_path()
	return FileAccess.file_exists(resolved)


static func wipe(path: String = "") -> CareerState:
	var resolved: String = path if not path.is_empty() else CareerData.save_path()
	if FileAccess.file_exists(resolved):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(resolved))
		if FileAccess.file_exists(resolved):
			var dir := DirAccess.open("user://")
			if dir != null:
				dir.remove(resolved.get_file())
	var state := CareerState.fresh(resolved)
	state.save()
	return state


func reset_defaults() -> void:
	intro_seen = false
	credits = CareerData.starting_credits()
	owned_cars = [CareerData.starter_car_id()]
	active_car_id = CareerData.starter_car_id()
	owned_parts = []
	car_setups = {}
	unlocked_locations = 1
	single_wins = {}
	tournament_wins = {}
	boss_wins = {}
	seen_dialogues = []


func reset_and_save() -> void:
	reset_defaults()
	save()


func to_dict() -> Dictionary:
	return {
		"intro_seen": intro_seen,
		"credits": credits,
		"owned_cars": owned_cars.duplicate(),
		"active_car_id": active_car_id,
		"owned_parts": owned_parts.duplicate(),
		"car_setups": car_setups.duplicate(true),
		"unlocked_locations": unlocked_locations,
		"single_wins": single_wins.duplicate(true),
		"tournament_wins": tournament_wins.duplicate(true),
		"boss_wins": boss_wins.duplicate(true),
		"seen_dialogues": seen_dialogues.duplicate(),
	}


func from_dict(data: Dictionary) -> void:
	reset_defaults()
	intro_seen = bool(data.get("intro_seen", false))
	credits = int(data.get("credits", CareerData.starting_credits()))
	owned_cars = _string_array(data.get("owned_cars", [CareerData.starter_car_id()]))
	if owned_cars.is_empty():
		owned_cars = [CareerData.starter_car_id()]
	active_car_id = str(data.get("active_car_id", owned_cars[0]))
	if not owned_cars.has(active_car_id):
		active_car_id = owned_cars[0]
	owned_parts = _string_array(data.get("owned_parts", []))
	var setups: Variant = data.get("car_setups", {})
	car_setups = setups.duplicate(true) if typeof(setups) == TYPE_DICTIONARY else {}
	unlocked_locations = clampi(int(data.get("unlocked_locations", 1)), 1, 4)
	single_wins = _dict_or_empty(data.get("single_wins", {}))
	tournament_wins = _dict_or_empty(data.get("tournament_wins", {}))
	boss_wins = _dict_or_empty(data.get("boss_wins", {}))
	seen_dialogues = _string_array(data.get("seen_dialogues", []))


func load_from_disk() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	from_dict(parsed)
	return true


func save() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Career save failed: %s" % save_path)
		return
	file.store_string(JSON.stringify(to_dict(), "\t"))
	file.close()


func mark_intro_seen() -> void:
	intro_seen = true
	save()


func has_seen_dialogue(event_id: String) -> bool:
	return seen_dialogues.has(event_id)


func mark_dialogue_seen(event_id: String) -> void:
	if event_id.is_empty() or seen_dialogues.has(event_id):
		return
	seen_dialogues.append(event_id)
	save()


func owns_car(car_id: String) -> bool:
	return owned_cars.has(car_id)


func owns_part(category_id: String, part_id: String) -> bool:
	if part_id == "stock" or part_id.is_empty():
		return true
	return owned_parts.has(_part_key(category_id, part_id))


func part_key(category_id: String, part_id: String) -> String:
	return _part_key(category_id, part_id)


func is_location_unlocked(location_index: int) -> bool:
	# Hobby Shop (index 4) stays open from the first visit.
	if location_index >= 4:
		return true
	return location_index <= unlocked_locations


func is_poi_accessible(location_id: String) -> bool:
	if location_id == "shop" or location_id == "garage":
		return true
	var location: Dictionary = CareerData.location_by_id(location_id)
	if location.is_empty():
		return false
	return is_location_unlocked(int(location.get("index", 1)))


func lock_message_id(location_id: String) -> String:
	if location_id == "school":
		return "lock_school"
	if location_id == "court":
		return "lock_court"
	return "lock_generic"


func shop_race_unlocked() -> bool:
	return is_boss_won("school") and is_boss_won("court")


func is_tournament_won(location_id: String) -> bool:
	return int(tournament_wins.get(location_id, 0)) > 0


func is_boss_unlocked(location_id: String) -> bool:
	return is_tournament_won(location_id)


func is_boss_won(location_id: String) -> bool:
	return int(boss_wins.get(location_id, 0)) > 0


func bosses_defeated() -> int:
	var count: int = 0
	for location in CareerData.locations():
		if is_boss_won(str(location.get("id", ""))):
			count += 1
	return count


func setup_for_car(catalog: Catalog, car_id: String) -> Dictionary:
	if car_setups.has(car_id) and typeof(car_setups[car_id]) == TYPE_DICTIONARY:
		var saved: Dictionary = (car_setups[car_id] as Dictionary).duplicate(true)
		saved["car_id"] = car_id
		return catalog.sanitize_loadout(saved)
	return catalog.loadout_for_car(car_id)


func store_setup(car_id: String, loadout: Dictionary) -> void:
	var packed: Dictionary = loadout.duplicate(true)
	packed["car_id"] = car_id
	car_setups[car_id] = packed
	active_car_id = car_id
	save()


func buy_car(car_id: String) -> Dictionary:
	if owns_car(car_id):
		return {"ok": false, "reason": "owned"}
	var unlock_at: int = CareerData.car_unlock_location(car_id)
	if unlock_at > unlocked_locations:
		return {"ok": false, "reason": "locked"}
	var price: int = CareerData.car_price(car_id)
	if credits < price:
		return {"ok": false, "reason": "credits"}
	credits -= price
	owned_cars.append(car_id)
	save()
	return {"ok": true, "reason": ""}


func buy_part(catalog: Catalog, category_id: String, part_id: String) -> Dictionary:
	if owns_part(category_id, part_id):
		return {"ok": false, "reason": "owned"}
	if CareerData.part_unlock_location(part_id) > unlocked_locations:
		return {"ok": false, "reason": "locked"}
	var part: Dictionary = catalog.get_part(category_id, part_id)
	var price: int = int(part.get("costo", 0))
	if credits < price:
		return {"ok": false, "reason": "credits"}
	credits -= price
	owned_parts.append(_part_key(category_id, part_id))
	save()
	return {"ok": true, "reason": ""}


func record_single_result(track_id: String, won: bool) -> int:
	var payout: int = CareerData.reward("single_win" if won else "single_finish")
	credits += payout
	if won:
		single_wins[track_id] = int(single_wins.get(track_id, 0)) + 1
	save()
	return payout


func record_tournament_win(location_id: String) -> int:
	var payout: int = CareerData.reward("tournament_bonus")
	credits += payout
	tournament_wins[location_id] = int(tournament_wins.get(location_id, 0)) + 1
	save()
	return payout


func record_boss_win(location_id: String, location_index: int) -> int:
	var payout: int = CareerData.reward("boss", location_index)
	credits += payout
	boss_wins[location_id] = int(boss_wins.get(location_id, 0)) + 1
	if location_index >= unlocked_locations and unlocked_locations < 4:
		unlocked_locations = location_index + 1
	save()
	return payout


func _part_key(category_id: String, part_id: String) -> String:
	return "%s:%s" % [category_id, part_id]


func _string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item in raw:
		var value: String = str(item)
		if not value.is_empty() and not out.has(value):
			out.append(value)
	return out


func _dict_or_empty(raw: Variant) -> Dictionary:
	if typeof(raw) == TYPE_DICTIONARY:
		return (raw as Dictionary).duplicate(true)
	return {}
