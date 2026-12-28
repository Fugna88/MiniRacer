class_name PhysicsConfig
extends RefCounted

## Loads data/sim_physics_config.json once and exposes typed physics/energy constants.
## Missing keys fall back to the Block 13 defaults so sim/ never scatters magic numbers.

const PATH: String = "res://data/sim_physics_config.json"

static var _loaded: bool = false
static var raw: Dictionary = {}

static var fixed_dt_seconds: float = 0.016666666666666666
static var max_race_time_seconds: float = 300.0

static var speed_base: float = 38.0
static var speed_slope: float = 0.45
static var acc_base: float = 10.0
static var acc_slope: float = 0.18
static var grip_base: float = 20.0
static var grip_slope: float = 0.45
static var stab_base: float = 20.0
static var stab_slope: float = 0.45

static var energy_k: float = 0.48
static var efficiency_slope: float = 0.011
static var efficiency_stat_clamp: Vector2 = Vector2(0.0, 100.0)
static var normalization_mix: float = 0.15
static var track_ref_speed_mps: float = 6.0
static var default_ref_time_seconds: float = 120.0
static var min_ref_time_seconds: float = 1.0
static var speed_ratio_ref_mps: float = 5.35
static var speed_ratio_clamp: Vector2 = Vector2(0.0, 1.6)
static var corner_load_coeff: float = 0.12
static var corner_curvature_divisor: float = 20.0
static var corner_load_clamp: Vector2 = Vector2(0.0, 2.0)
static var slope_load_coeff: float = 0.3
static var roller_reduction_by_tier: Array[float] = [0.0, 0.2, 0.35, 0.5]
static var roller_reduction_clamp: Vector2 = Vector2(0.0, 0.6)
static var battery_capacity_multiplier_by_tier: Array[float] = [1.0, 1.0, 1.0, 1.0]
static var base_capacity_mah: float = 1000.0
static var capacity_clamp_mah: Vector2 = Vector2(100.0, 5000.0)
static var mass_clamp: Vector2 = Vector2(0.7, 1.4)
static var power_clamp: Vector2 = Vector2(0.0, 100.0)

static var knee_soc: float = 0.35
static var output_at_full: float = 1.0
static var output_at_knee: float = 0.82
static var output_above_zero_floor: float = 0.3
static var smoothstep_below_knee: bool = true

static var empty_mode: String = "coast_then_retire"
static var output_at_zero_battery: float = 0.0
static var retire_speed_threshold_mps: float = 0.05
static var retire_hold_seconds: float = 0.25
static var finish_by_inertia_allowed: bool = true
static var dnf_reason: String = "retired_battery"

static var wall_loss_rate: float = 0.906818268602891
static var corner_scrub: float = 3.0
static var bump_loss: float = 0.25

static var chassis_profiles: Dictionary = {}


static func ensure_loaded() -> void:
	if _loaded:
		return
	reload()


static func reload() -> void:
	raw = _read_json(PATH)
	_apply(raw)
	_loaded = true


static func loaded_from_disk() -> bool:
	ensure_loaded()
	return not raw.is_empty()


static func map_speed(stat: float) -> float:
	ensure_loaded()
	return speed_base + speed_slope * stat


static func map_acc(stat: float) -> float:
	ensure_loaded()
	return acc_base + acc_slope * stat


static func map_grip(stat: float) -> float:
	ensure_loaded()
	return grip_base + grip_slope * stat


static func map_stab(stat: float) -> float:
	ensure_loaded()
	return stab_base + stab_slope * stat


static func stock_engine_speed() -> float:
	return map_speed(50.0)


static func stock_engine_acc() -> float:
	return map_acc(50.0)


static func stock_engine_grip() -> float:
	return map_grip(50.0)


static func stock_engine_stab() -> float:
	return map_stab(50.0)


static func mass_from_weight(weight_stat: float, layout_mass: float) -> float:
	ensure_loaded()
	var derived: float = 0.75 + 0.005 * weight_stat
	return clampf(derived * layout_mass, mass_clamp.x, mass_clamp.y)


static func roller_reduction(tier: int) -> float:
	ensure_loaded()
	var idx: int = clampi(tier, 0, maxi(roller_reduction_by_tier.size() - 1, 0))
	var value: float = 0.0
	if idx < roller_reduction_by_tier.size():
		value = roller_reduction_by_tier[idx]
	return clampf(value, roller_reduction_clamp.x, roller_reduction_clamp.y)


static func battery_capacity_mah(tier: int) -> float:
	ensure_loaded()
	var idx: int = clampi(tier, 0, maxi(battery_capacity_multiplier_by_tier.size() - 1, 0))
	var mult: float = 1.0
	if idx < battery_capacity_multiplier_by_tier.size():
		mult = battery_capacity_multiplier_by_tier[idx]
	return clampf(base_capacity_mah * mult, capacity_clamp_mah.x, capacity_clamp_mah.y)


static func chassis_profile(kind: String) -> Dictionary:
	ensure_loaded()
	if chassis_profiles.has(kind):
		return chassis_profiles[kind]
	if chassis_profiles.has("default"):
		return chassis_profiles["default"]
	return {
		"front_weight_bias": 0.5,
		"takeoff_pitch_factor": 1.0,
		"corner_factor": 1.0,
		"exit_factor": 1.0,
	}


static func chassis_kind_for_layout(layout_id: String) -> String:
	if layout_id.begins_with("anteriore_"):
		return "front_motor"
	if layout_id.begins_with("posteriore_"):
		return "rear_motor"
	return "default"


static func battery_output(soc: float) -> float:
	ensure_loaded()
	if soc <= 0.0:
		return output_at_zero_battery
	if soc >= knee_soc:
		var span: float = maxf(1.0 - knee_soc, 0.0001)
		var t_high: float = clampf((soc - knee_soc) / span, 0.0, 1.0)
		return lerpf(output_at_knee, output_at_full, t_high)
	var u: float = clampf(soc / maxf(knee_soc, 0.0001), 0.0, 1.0)
	if smoothstep_below_knee:
		u = u * u * (3.0 - 2.0 * u)
	return lerpf(output_above_zero_floor, output_at_knee, u)


static func reference_time_seconds(track_length: float, laps: int) -> float:
	ensure_loaded()
	var estimated: float = 0.0
	if track_ref_speed_mps > 0.0 and track_length > 0.0:
		estimated = (track_length * float(maxi(laps, 1))) / track_ref_speed_mps
	return maxf(maxf(default_ref_time_seconds, estimated), min_ref_time_seconds)


static func _apply(data: Dictionary) -> void:
	var simulation: Dictionary = _dict(data.get("simulation", {}))
	fixed_dt_seconds = float(simulation.get("fixed_dt_seconds", 0.016666666666666666))
	max_race_time_seconds = float(simulation.get("max_race_time_seconds", 300.0))

	var mapping: Dictionary = _dict(data.get("stat_mapping", {}))
	speed_base = float(mapping.get("speed_base", 38.0))
	speed_slope = float(mapping.get("speed_slope", 0.45))
	acc_base = float(mapping.get("acc_base", 10.0))
	acc_slope = float(mapping.get("acc_slope", 0.18))
	grip_base = float(mapping.get("grip_base", 20.0))
	grip_slope = float(mapping.get("grip_slope", 0.45))
	stab_base = float(mapping.get("stab_base", 20.0))
	stab_slope = float(mapping.get("stab_slope", 0.45))

	var energy: Dictionary = _dict(data.get("energy_model", {}))
	energy_k = float(energy.get("energy_k", 0.48))
	efficiency_slope = float(energy.get("efficiency_slope", 0.011))
	efficiency_stat_clamp = _vec2(energy.get("efficiency_stat_clamp", [0.0, 100.0]), Vector2(0.0, 100.0))
	normalization_mix = float(energy.get("normalization_mix", 0.15))
	track_ref_speed_mps = float(energy.get("track_ref_speed_mps", 6.0))
	default_ref_time_seconds = float(energy.get("default_ref_time_seconds", 120.0))
	min_ref_time_seconds = float(energy.get("min_ref_time_seconds", 1.0))
	speed_ratio_ref_mps = float(energy.get("speed_ratio_ref_mps", 5.35))
	speed_ratio_clamp = _vec2(energy.get("speed_ratio_clamp", [0.0, 1.6]), Vector2(0.0, 1.6))
	corner_load_coeff = float(energy.get("corner_load_coeff", 0.12))
	corner_curvature_divisor = float(energy.get("corner_curvature_divisor", 20.0))
	corner_load_clamp = _vec2(energy.get("corner_load_clamp", [0.0, 2.0]), Vector2(0.0, 2.0))
	slope_load_coeff = float(energy.get("slope_load_coeff", 0.3))
	roller_reduction_by_tier = _float_array(energy.get("roller_reduction_by_tier", [0.0, 0.2, 0.35, 0.5]))
	roller_reduction_clamp = _vec2(energy.get("roller_reduction_clamp", [0.0, 0.6]), Vector2(0.0, 0.6))
	battery_capacity_multiplier_by_tier = _float_array(energy.get("battery_capacity_multiplier_by_tier", [1.0, 1.0, 1.0, 1.0]))
	base_capacity_mah = float(energy.get("base_capacity_mah", 1000.0))
	capacity_clamp_mah = _vec2(energy.get("capacity_clamp_mah", [100.0, 5000.0]), Vector2(100.0, 5000.0))
	mass_clamp = _vec2(energy.get("mass_clamp", [0.7, 1.4]), Vector2(0.7, 1.4))
	power_clamp = _vec2(energy.get("power_clamp", [0.0, 100.0]), Vector2(0.0, 100.0))

	var curve: Dictionary = _dict(data.get("battery_discharge_curve", {}))
	knee_soc = float(curve.get("knee_soc", 0.35))
	output_at_full = float(curve.get("output_at_full", 1.0))
	output_at_knee = float(curve.get("output_at_knee", 0.82))
	output_above_zero_floor = float(curve.get("output_above_zero_floor", 0.3))
	smoothstep_below_knee = bool(curve.get("smoothstep_below_knee", true))

	var empty: Dictionary = _dict(data.get("battery_empty_rule", {}))
	empty_mode = str(empty.get("mode", "coast_then_retire"))
	output_at_zero_battery = float(empty.get("output_at_zero_battery", 0.0))
	retire_speed_threshold_mps = float(empty.get("retire_speed_threshold_mps", 0.05))
	retire_hold_seconds = float(empty.get("retire_hold_seconds", 0.25))
	finish_by_inertia_allowed = bool(empty.get("finish_by_inertia_allowed", true))
	dnf_reason = str(empty.get("dnf_reason", "retired_battery"))

	var losses: Dictionary = _dict(data.get("track_losses", {}))
	wall_loss_rate = float(losses.get("wall_loss_rate", 0.906818268602891))
	corner_scrub = float(losses.get("corner_scrub", 3.0))
	bump_loss = float(losses.get("bump_loss", 0.25))

	chassis_profiles = {
		"front_motor": {
			"front_weight_bias": 0.6,
			"takeoff_pitch_factor": 0.8,
			"corner_factor": 1.03,
			"exit_factor": 0.98,
		},
		"rear_motor": {
			"front_weight_bias": 0.4,
			"takeoff_pitch_factor": 1.1,
			"corner_factor": 0.98,
			"exit_factor": 1.03,
		},
		"default": {
			"front_weight_bias": 0.5,
			"takeoff_pitch_factor": 1.0,
			"corner_factor": 1.0,
			"exit_factor": 1.0,
		},
	}
	var profiles: Dictionary = _dict(data.get("chassis_profiles", {}))
	for key in profiles.keys():
		var profile: Dictionary = _dict(profiles[key])
		var fallback: Dictionary = chassis_profiles.get(str(key), chassis_profiles["default"])
		chassis_profiles[str(key)] = {
			"front_weight_bias": float(profile.get("front_weight_bias", fallback.get("front_weight_bias", 0.5))),
			"takeoff_pitch_factor": float(profile.get("takeoff_pitch_factor", fallback.get("takeoff_pitch_factor", 1.0))),
			"corner_factor": float(profile.get("corner_factor", fallback.get("corner_factor", 1.0))),
			"exit_factor": float(profile.get("exit_factor", fallback.get("exit_factor", 1.0))),
		}


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("Missing physics config %s; using Block 13 defaults" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Invalid physics config %s; using Block 13 defaults" % path)
		return {}
	return parsed


static func _dict(value: Variant) -> Dictionary:
	if typeof(value) == TYPE_DICTIONARY:
		return value
	return {}


static func _vec2(value: Variant, fallback: Vector2) -> Vector2:
	if typeof(value) == TYPE_ARRAY and (value as Array).size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	return fallback


static func _float_array(value: Variant) -> Array[float]:
	var out: Array[float] = []
	if typeof(value) != TYPE_ARRAY:
		return out
	for item in value:
		out.append(float(item))
	return out
