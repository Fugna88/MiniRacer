class_name Catalog
extends RefCounted

## Loads data-driven parts, presets and tracks from JSON.

var parts: Dictionary = {}
var presets: Array[Dictionary] = []
var tracks: Dictionary = {}


func load_all() -> void:
	parts = _read_json("res://data/parts.json")
	var preset_root: Dictionary = _read_json("res://data/presets.json")
	presets.clear()
	var raw_presets: Variant = preset_root.get("presets", [])
	if typeof(raw_presets) == TYPE_ARRAY:
		for item in raw_presets:
			if typeof(item) == TYPE_DICTIONARY:
				presets.append(item)
	tracks["loop_v01"] = _read_json("res://data/tracks/loop_v01.json")


func get_preset(preset_id: String) -> Dictionary:
	for preset in presets:
		if str(preset.get("id", "")) == preset_id:
			return preset
	if presets.is_empty():
		return {}
	return presets[0]


func assemble_setup(preset_id: String) -> CarSetup:
	var preset: Dictionary = get_preset(preset_id)
	var setup := CarSetup.new()
	setup.id = str(preset.get("id", preset_id))
	setup.display_name = str(preset.get("nome", preset_id))
	setup.color_hex = str(preset.get("colore", "#d62828"))
	var slots: Dictionary = preset.get("parti", {})
	setup.part_ids = slots.duplicate(true)

	var motore: Dictionary = _part("motori", str(slots.get("motore", "")))
	var telaio_part: Dictionary = _part("telai", str(slots.get("telaio", "")))
	var gomme_part: Dictionary = _part("gomme", str(slots.get("gomme", "")))
	var rulli_part: Dictionary = _part("rulli", str(slots.get("rulli", "")))
	var rapporti_part: Dictionary = _part("rapporti", str(slots.get("rapporti", "")))
	var batteria_part: Dictionary = _part("batterie", str(slots.get("batteria", "")))

	setup.potenza = float(motore.get("potenza", 5.0))
	setup.accelerazione = float(motore.get("accelerazione", 5.0))
	setup.consumo_motore = float(motore.get("consumo", 1.0))
	setup.telaio = float(telaio_part.get("telaio", 5.0))
	setup.gomme = float(gomme_part.get("grip", 5.0))
	setup.rulli = float(rulli_part.get("stabilita", 5.0))
	setup.rapporti = float(rapporti_part.get("valore", 5.0))
	setup.batteria = float(batteria_part.get("qualita", 5.0))

	var mass: float = (
		float(telaio_part.get("peso", 5.0))
		+ float(motore.get("peso", 1.0))
		+ float(gomme_part.get("peso", 0.5))
		+ float(rulli_part.get("peso", 0.4))
		+ float(batteria_part.get("peso", 1.5))
	)
	# Map assembled mass (~6-11) onto the 1-10 Peso attribute.
	setup.peso = clampf((mass - 5.5) * 1.7, 1.0, 10.0)
	setup.clamp_stats()
	return setup


func build_track(track_id: String) -> RaceTrack:
	var data: Dictionary = tracks.get(track_id, {})
	if data.is_empty():
		data = _read_json("res://data/tracks/loop_v01.json")
	return RaceTrack.from_dict(data)


func _part(category: String, part_id: String) -> Dictionary:
	var list: Variant = parts.get(category, [])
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
