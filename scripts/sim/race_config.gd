class_name RaceConfig
extends RefCounted

## Serializable race start packet: track + seed + setups.
## Future multiplayer can exchange this payload and resimulate identically.

var track_id: String = "circuito_4corsie"
var seed: int = 1
var setups: Array[CarSetup] = []
var player_index: int = 0
var player_lane: int = 1
var lanes: Array[int] = []


func to_dict() -> Dictionary:
	var packed: Array = []
	for setup in setups:
		packed.append(setup.to_dict())
	return {
		"track_id": track_id,
		"seed": seed,
		"player_index": player_index,
		"player_lane": player_lane,
		"lanes": lanes.duplicate(),
		"setups": packed,
	}


static func from_dict(data: Dictionary) -> RaceConfig:
	var config := RaceConfig.new()
	config.track_id = str(data.get("track_id", "circuito_4corsie"))
	config.seed = int(data.get("seed", 1))
	config.player_index = int(data.get("player_index", 0))
	config.player_lane = int(data.get("player_lane", 1))
	config.setups.clear()
	config.lanes.clear()
	var raw: Variant = data.get("setups", [])
	if typeof(raw) == TYPE_ARRAY:
		for item in raw:
			if typeof(item) == TYPE_DICTIONARY:
				config.setups.append(CarSetup.from_dict(item))
	var raw_lanes: Variant = data.get("lanes", [])
	if typeof(raw_lanes) == TYPE_ARRAY:
		for item in raw_lanes:
			config.lanes.append(int(item))
	return config
