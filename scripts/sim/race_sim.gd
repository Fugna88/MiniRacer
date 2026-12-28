class_name RaceSim
extends RefCounted

## Deterministic observational Mini4WD race simulation.
## Fixed timestep, seeded RNG, no rendering and no SceneTree dependency.
## Aggregated 5-stat Speed / Acc / Weight / Stab / Efficiency and chassis drive the physics.
## Numeric energy, mapping, discharge, empty-battery and track-loss constants come from
## data/sim_physics_config.json via PhysicsConfig.

const FIXED_DT: float = 1.0 / 60.0
const BASE_ACCEL: float = 5.4
const COURSE_OUT_PENALTY: float = 1.0
const STOCK_STAT: float = 50.0
const GRAVITY: float = 8.65
const TAKEOFF_VZ_SCALE: float = 0.38
const LANDING_FLASH: float = 0.42
const STABILITY_CRITICAL: float = 0.45
const STABILITY_PAUSE: float = 0.35
const STABILITY_REFILL: float = 2.85
const SECTORS_PER_LAP: int = 4

var config: RaceConfig
var track: RaceTrack
var rng: SeededRng
var cars: Array[CarState] = []
var time: float = 0.0
var tick: int = 0
var race_over: bool = false


func start(p_config: RaceConfig, p_track: RaceTrack) -> void:
	PhysicsConfig.ensure_loaded()
	config = p_config
	track = p_track
	rng = SeededRng.new(config.seed)
	cars.clear()
	time = 0.0
	tick = 0
	race_over = false
	var count: int = config.setups.size()
	var assigned: Array[int] = _starting_lanes(count)
	for i in count:
		var car := CarState.new()
		car.setup = config.setups[i].duplicate_setup()
		car.lane = assigned[i]
		car.s = 0.85
		car.lateral = track.lane_center(car.lane)
		car.speed = 0.0
		car.battery = 1.0
		car.stability = 1.0
		car.stability_pause = 0.0
		car.was_critical = false
		car.coasting = false
		car.retired = false
		car.dnf_reason = ""
		car.coast_stall_time = 0.0
		car.on_bump_latched = false
		car.lap = 0
		car.sector = 1
		car.lane_changed_this_sector = false
		car.lane_change_from = car.lane
		car.lane_change_to = car.lane
		_place_on_track(car)
		cars.append(car)
	_update_race_positions()


func step() -> void:
	if track == null or cars.is_empty():
		return
	var dt: float = PhysicsConfig.fixed_dt_seconds
	for car in cars:
		_step_car(car, dt)
	time += dt
	tick += 1
	if time >= PhysicsConfig.max_race_time_seconds:
		for car in cars:
			if not car.finished and not car.retired:
				_retire_car(car, "retired_timeout")
	_update_race_positions()
	race_over = _all_finished()


func snapshot() -> Dictionary:
	var packed: Array = []
	for car in cars:
		packed.append(car.to_snapshot())
	return {
		"time": time,
		"tick": tick,
		"race_over": race_over,
		"laps": track.laps if track != null else 0,
		"sectors_per_lap": track.sectors_per_lap if track != null else SECTORS_PER_LAP,
		"cars": packed,
	}


func race_progress(car: CarState) -> float:
	if track == null:
		return 0.0
	if car.finished:
		return 1000000.0 - car.finish_time
	if car.retired:
		return -1000.0 + float(car.lap * track.sectors_per_lap + maxi(car.sector - 1, 0))
	var sectors_done: int = car.lap * track.sectors_per_lap + maxi(car.sector - 1, 0)
	return float(sectors_done) * track.total_length + car.s


func g_eff(car: CarState) -> float:
	var downforce: float = 0.0
	var mass: float = 1.0
	var weight_front: float = 0.50
	var takeoff_mult: float = 1.0
	if car.setup != null:
		downforce = car.setup.downforce
		mass = car.setup.mass
		weight_front = car.setup.weight_front
		takeoff_mult = car.setup.takeoff_mult
	var planted: float = mass * (0.78 + 0.44 * weight_front) / maxf(takeoff_mult, 0.45)
	return GRAVITY * planted + downforce


func _starting_lanes(count: int) -> Array[int]:
	var lanes: Array[int] = []
	var used: Dictionary = {}
	var player_lane: int = clampi(config.player_lane, 0, track.lane_count - 1)
	if config.lanes.size() == count:
		for i in count:
			var lane: int = clampi(config.lanes[i], 0, track.lane_count - 1)
			lanes.append(lane)
		return lanes
	for i in count:
		if i == config.player_index:
			lanes.append(player_lane)
			used[player_lane] = true
		else:
			lanes.append(-1)
	var next_lane: int = 0
	for i in count:
		if lanes[i] >= 0:
			continue
		while next_lane < track.lane_count and used.has(next_lane):
			next_lane += 1
		var chosen: int = next_lane if next_lane < track.lane_count else (i % track.lane_count)
		lanes[i] = chosen
		used[chosen] = true
		next_lane += 1
	return lanes


func _all_finished() -> bool:
	if cars.is_empty():
		return false
	for car in cars:
		if not car.finished and not car.retired:
			return false
	return true


func _update_race_positions() -> void:
	var order: Array[int] = []
	for i in cars.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		var pa: float = race_progress(cars[a])
		var pb: float = race_progress(cars[b])
		if absf(pa - pb) > 0.0001:
			return pa > pb
		return a < b
	)
	for rank in order.size():
		cars[order[rank]].race_pos = rank + 1


func _step_car(car: CarState, dt: float) -> void:
	if car.landing_timer > 0.0:
		car.landing_timer = maxf(0.0, car.landing_timer - dt)

	if car.finished:
		car.speed = maxf(0.0, car.speed - 3.0 * dt)
		car.s = track.wrap_s(car.s + car.speed * dt)
		_place_on_track(car)
		return

	if car.retired:
		car.speed = 0.0
		car.coasting = false
		_place_on_track(car)
		return

	if car.course_out:
		_step_course_out(car, dt)
		return

	if car.airborne:
		_step_flight(car, dt)
		return

	var setup: CarSetup = car.setup
	var smp: TrackSample = track.car_surface_sample(car.s, car.lane, car.lateral)
	_sync_section_flags(car, smp)

	_update_battery(car, smp, dt)
	var output: float = _battery_output(car)
	car.coasting = car.battery <= 0.0 and not car.finished and not car.retired
	var speed_ref: float = maxf(PhysicsConfig.speed_ratio_ref_mps, 0.1)
	var vel_scale: float = (setup.engine_speed / maxf(PhysicsConfig.stock_engine_speed(), 0.1)) * setup.layout_vel
	var acc_scale: float = (setup.engine_acc / maxf(PhysicsConfig.stock_engine_acc(), 0.1)) * setup.layout_acc
	var slope_mod: float = clampf(1.0 - smp.slope * 0.62, 0.70, 1.24)
	var exit_boost: float = 1.0
	if car.was_critical and not smp.on_curve:
		exit_boost = setup.exit_traction

	var drag: float = (2.2 + (STOCK_STAT / maxf(setup.vel, 10.0)) * 0.35) * setup.drag_mult
	if output <= 0.0 or car.coasting:
		car.speed = maxf(0.0, car.speed - drag * dt)
	else:
		var target_speed: float = speed_ref * vel_scale * output * slope_mod
		var accel: float = BASE_ACCEL * acc_scale * output * exit_boost
		accel *= rng.next_range(0.992, 1.008)
		if car.speed < target_speed:
			car.speed = minf(target_speed, car.speed + accel * dt)
		else:
			car.speed = maxf(target_speed, car.speed - drag * dt)

	_apply_track_losses(car, smp, dt)
	car.peak_speed = maxf(car.peak_speed, car.speed)
	_apply_lane_changer(car, smp, dt)
	_apply_cornering_and_ramp(car, smp, dt)

	if car.course_out:
		return

	if _try_takeoff(car, smp):
		_step_flight(car, dt)
		return

	var prev_s: float = car.s
	car.s = track.wrap_s(car.s + car.speed * dt)
	_advance_sector_if_wrapped(car, prev_s, dt)
	_place_on_track(car)
	_update_stability_recovery(car, dt)
	_update_coast_retire(car, dt)


func _update_battery(car: CarState, smp: TrackSample, dt: float) -> void:
	if car.battery <= 0.0 or car.finished or car.retired:
		car.battery = maxf(car.battery, 0.0)
		return
	var setup: CarSetup = car.setup
	var speed_ratio: float = clampf(
		car.speed / maxf(PhysicsConfig.speed_ratio_ref_mps, 0.1),
		PhysicsConfig.speed_ratio_clamp.x,
		PhysicsConfig.speed_ratio_clamp.y
	)
	var mix: float = clampf(PhysicsConfig.normalization_mix, 0.0, 1.0)
	var pace: float = mix * 1.0 + (1.0 - mix) * speed_ratio
	var eff: float = clampf(setup.efficiency, PhysicsConfig.efficiency_stat_clamp.x, PhysicsConfig.efficiency_stat_clamp.y)
	var eff_mult: float = maxf(0.20, 1.0 - PhysicsConfig.efficiency_slope * (eff - 50.0))
	var curvature_term: float = 0.0
	if PhysicsConfig.corner_curvature_divisor > 0.0:
		curvature_term = (car.speed * car.speed * absf(smp.curvature)) / PhysicsConfig.corner_curvature_divisor
	var corner_load: float = clampf(
		PhysicsConfig.corner_load_coeff * curvature_term,
		PhysicsConfig.corner_load_clamp.x,
		PhysicsConfig.corner_load_clamp.y
	)
	var slope_load: float = PhysicsConfig.slope_load_coeff * maxf(smp.slope, 0.0)
	var roller_red: float = PhysicsConfig.roller_reduction(setup.roller_tier)
	var capacity: float = PhysicsConfig.battery_capacity_mah(setup.battery_tier)
	var power: float = clampf((setup.speed + setup.acceleration) * 0.5, PhysicsConfig.power_clamp.x, PhysicsConfig.power_clamp.y)
	var ref_time: float = PhysicsConfig.default_ref_time_seconds
	if track != null:
		ref_time = PhysicsConfig.reference_time_seconds(track.total_length, track.laps)
	var drain: float = (PhysicsConfig.energy_k / maxf(ref_time, PhysicsConfig.min_ref_time_seconds))
	drain *= eff_mult * pace * (1.0 + corner_load) * (1.0 + slope_load) * (1.0 - roller_red)
	drain *= (power / 50.0) * (PhysicsConfig.base_capacity_mah / maxf(capacity, 1.0))
	drain *= clampf(setup.mass, PhysicsConfig.mass_clamp.x, PhysicsConfig.mass_clamp.y)
	car.battery = maxf(0.0, car.battery - drain * dt)


func _battery_output(car: CarState) -> float:
	return PhysicsConfig.battery_output(car.battery)


func _apply_track_losses(car: CarState, smp: TrackSample, dt: float) -> void:
	if smp.on_curve:
		var setup: CarSetup = car.setup
		var grip_scale: float = (setup.engine_grip / maxf(PhysicsConfig.stock_engine_grip(), 0.1)) * setup.layout_grip
		var stab_scale: float = (setup.engine_stab / maxf(PhysicsConfig.stock_engine_stab(), 0.1)) * setup.layout_stab
		var capacity: float = 16.4 * grip_scale * (0.58 + 0.42 * stab_scale) * setup.corner_mult
		var demand: float = car.speed * car.speed * absf(smp.curvature)
		if demand > capacity:
			var overload: float = demand / maxf(capacity, 0.1) - 1.0
			car.speed = maxf(0.0, car.speed - PhysicsConfig.corner_scrub * overload * dt)
	if smp.on_bump:
		if not car.on_bump_latched:
			car.speed = maxf(0.0, car.speed * (1.0 - PhysicsConfig.bump_loss))
			car.on_bump_latched = true
	else:
		car.on_bump_latched = false


func _update_coast_retire(car: CarState, dt: float) -> void:
	if car.finished or car.retired:
		return
	if car.battery > 0.0:
		car.coasting = false
		car.coast_stall_time = 0.0
		return
	car.coasting = true
	if PhysicsConfig.empty_mode != "coast_then_retire":
		return
	if car.speed < PhysicsConfig.retire_speed_threshold_mps:
		car.coast_stall_time += dt
		if car.coast_stall_time >= PhysicsConfig.retire_hold_seconds:
			_retire_car(car, PhysicsConfig.dnf_reason)
	else:
		car.coast_stall_time = 0.0


func _retire_car(car: CarState, reason: String) -> void:
	car.retired = true
	car.coasting = false
	car.dnf_reason = reason
	car.speed = 0.0
	car.finished = false


func _apply_lane_changer(car: CarState, smp: TrackSample, dt: float) -> void:
	if smp.on_lane_changer or track.sample(car.s).on_lane_changer:
		if not car.lane_changed_this_sector and not car.lane_changing:
			car.lane_changing = true
			car.lane_change_from = car.lane
			car.lane_change_to = track.next_lane(car.lane)
		if car.lane_changing:
			var span: float = maxf(track.lane_changer_s1 - track.lane_changer_s0, 0.2)
			var u: float = clampf((car.s - track.lane_changer_s0) / span, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			var from_c: float = track.lane_center(car.lane_change_from)
			var to_c: float = track.lane_center(car.lane_change_to)
			car.lateral = lerpf(from_c, to_c, eased)
			if u >= 0.995:
				car.lane = car.lane_change_to
				car.lateral = to_c
				car.lane_changing = false
				car.lane_changed_this_sector = true
	else:
		if car.lane_changing:
			car.lane = car.lane_change_to
			car.lateral = track.lane_center(car.lane)
			car.lane_changing = false
			car.lane_changed_this_sector = true
		car.lateral = move_toward(car.lateral, track.lane_center(car.lane), 0.55 * dt)


func _apply_cornering_and_ramp(car: CarState, smp: TrackSample, dt: float) -> void:
	var setup: CarSetup = car.setup
	var grip_scale: float = (setup.engine_grip / maxf(PhysicsConfig.stock_engine_grip(), 0.1)) * setup.layout_grip
	var stab_scale: float = (setup.engine_stab / maxf(PhysicsConfig.stock_engine_stab(), 0.1)) * setup.layout_stab
	var risk_mult: float = maxf(0.12, 1.0 + setup.risk / 100.0)
	var bank_help: float = 1.0 + absf(smp.bank) * 1.18
	if smp.on_banked:
		bank_help += 0.16
	var capacity: float = 16.4 * grip_scale * (0.58 + 0.42 * stab_scale) * bank_help * setup.corner_mult
	var demand: float = car.speed * car.speed * absf(smp.curvature)
	var lane_c: float = track.lane_lateral_at(car.s, car.lane)
	var lane_half: float = track.lane_half_usable()
	var critical: bool = false

	if smp.on_curve and demand > capacity:
		critical = true
		var overload: float = demand / maxf(capacity, 0.1) - 1.0
		car.stability -= overload * (1.28 - 0.38 * stab_scale) * dt * 3.0
		var outward: float = -signf(smp.curvature)
		if not car.lane_changing:
			car.lateral += outward * overload * car.speed * dt * 0.18
		var base_risk: float = overload * risk_mult * (1.22 - 0.42 * stab_scale) * (1.12 - 0.28 * grip_scale) * dt * 1.55
		if smp.on_banked:
			base_risk *= 0.62
		if _resolve_probabilistic_course_out(car, smp, dt, base_risk):
			return
	elif smp.on_ramp or smp.on_bridge or smp.on_bump:
		critical = smp.ramp_crest or smp.on_bump
		var ramp_stress: float = car.speed * (absf(smp.slope) + (0.12 if smp.ramp_crest else 0.0))
		ramp_stress *= (1.16 - 0.28 * stab_scale)
		if smp.on_bump:
			ramp_stress *= 0.72 + 0.40 * setup.takeoff_mult
		var ramp_limit: float = 2.85 + 1.15 * stab_scale + 0.35 * grip_scale
		if smp.on_bridge:
			ramp_stress = car.speed * 0.16 * (1.12 - 0.30 * stab_scale)
			ramp_limit = 3.1 + 1.05 * stab_scale
		if ramp_stress > ramp_limit:
			critical = true
			var excess: float = maxf(ramp_stress - ramp_limit, 0.0)
			car.stability -= (0.22 + excess * 0.22) * dt * 2.1
			if not car.lane_changing:
				car.lateral += rng.next_range(-1.0, 1.0) * car.speed * dt * 0.05
			var ramp_risk: float = (0.08 + excess * 0.28) * risk_mult * (1.12 - 0.40 * stab_scale) * dt
			if _resolve_probabilistic_course_out(car, smp, dt, ramp_risk):
				return
	elif smp.on_curve:
		# Holding a clean line still counts as a corner phase for recovery timing.
		critical = demand > capacity * 0.82

	if critical:
		car.was_critical = true
		car.stability_pause = STABILITY_PAUSE
	elif car.landing_timer > 0.0:
		car.was_critical = true
		car.stability_pause = STABILITY_PAUSE

	if car.lane_changing:
		return

	var offset: float = car.lateral - lane_c
	if absf(offset) > lane_half:
		car.lateral = lane_c + signf(offset) * lane_half
		car.stability = maxf(0.0, car.stability - 0.08 * dt * 6.0)
		car.speed *= PhysicsConfig.wall_loss_rate
		var wall_risk: float = (0.08 + car.speed * 0.035) * risk_mult * (1.18 - 0.45 * stab_scale) * dt * 8.0
		if car.speed > 3.4:
			_resolve_probabilistic_course_out(car, smp, dt, wall_risk)


func _update_stability_recovery(car: CarState, dt: float) -> void:
	if car.course_out or car.airborne:
		return
	var smp: TrackSample = track.sample(car.s)
	var still_critical: bool = car.airborne or car.landing_timer > 0.0 or smp.on_curve
	if still_critical:
		car.stability_pause = STABILITY_PAUSE
		car.was_critical = true
		return
	if car.stability_pause > 0.0:
		car.stability_pause = maxf(0.0, car.stability_pause - dt)
		return
	if car.was_critical or car.stability < 0.999:
		car.stability = minf(1.0, car.stability + STABILITY_REFILL * dt)
		if car.stability >= 0.999:
			car.stability = 1.0
			car.was_critical = false


func _try_takeoff(car: CarState, smp: TrackSample) -> bool:
	if car.airborne or car.course_out or car.finished:
		return false
	if not _setup_can_hop(car.setup):
		return false
	var kappa: float = smp.vertical_curvature
	var at_lip: bool = smp.ramp_crest and absf(smp.slope) <= 0.085
	if not at_lip or kappa >= -0.02:
		return false
	var lift: float = car.speed * car.speed * maxf(0.0, -kappa)
	if lift <= g_eff(car):
		return false
	var takeoff_slope: float = _takeoff_slope(car, smp.slope)
	if takeoff_slope < 0.040:
		return false
	var theta: float = atan(takeoff_slope)
	car.airborne = true
	car.jump_count += 1
	car.flight_time = 0.0
	car.hop_airtime = 0.0
	car.flight_vs = car.speed * cos(theta)
	car.flight_vz0 = car.speed * sin(theta) * TAKEOFF_VZ_SCALE * car.setup.takeoff_mult
	car.flight_vz = car.flight_vz0
	car.flight_z0 = smp.position.z
	car.flight_origin = Vector2(car.position.x, car.position.y)
	car.flight_tangent = smp.tangent
	car.flight_s0 = car.s
	car.heading = smp.heading
	car.speed = car.flight_vs
	car.was_critical = true
	car.stability_pause = STABILITY_PAUSE
	return true


func _setup_can_hop(setup: CarSetup) -> bool:
	if setup == null:
		return false
	# Stock / V1 / V2 stay planted; only aggressive V3 / Estrema pace can hop.
	var speed_tier: int = maxi(
		setup.part_tier("motore"),
		maxi(setup.part_tier("rapporti"), maxi(setup.part_tier("batteria"), setup.part_tier("trasmissione")))
	)
	return speed_tier >= 3


func _takeoff_slope(car: CarState, current_slope: float) -> float:
	var best: float = current_slope
	for dist in [0.16, 0.28, 0.42, 0.58, 0.74]:
		var lip: TrackSample = track.car_surface_sample(car.s - dist, car.lane, car.lateral)
		if lip.slope > best:
			best = lip.slope
	return best


func _step_flight(car: CarState, dt: float) -> void:
	var flight_sample: TrackSample = track.sample(car.s)
	_update_battery(car, flight_sample, dt)
	car.flight_time += dt
	car.hop_airtime += dt
	var t: float = car.flight_time
	var g: float = g_eff(car)
	var dist: float = car.flight_vs * t
	var xy: Vector2 = car.flight_origin + car.flight_tangent * dist
	var z: float = car.flight_z0 + car.flight_vz0 * t - 0.5 * g * t * t
	car.flight_vz = car.flight_vz0 - g * t
	car.position = Vector3(xy.x, xy.y, z)
	car.heading = car.flight_tangent.angle()
	car.speed = car.flight_vs
	car.stability = maxf(0.0, car.stability - 0.38 * dt)

	var projected: Dictionary = track.project_xy(xy, car.flight_s0 + dist * 0.92)
	var s_land: float = float(projected["s"])
	var lateral: float = float(projected["lateral"])
	var land_lane: int = car.lane
	if car.lane_changing:
		land_lane = car.lane_change_from
	var surface_z: float = track.lane_height_at(s_land, land_lane, lateral)
	var smp: TrackSample = track.car_surface_sample(s_land, land_lane, lateral)
	car.s = s_land
	car.lateral = lateral
	car.surface_z = surface_z
	_sync_section_flags(car, smp)
	car.on_bridge = car.on_bridge or z > track.bridge_height * 0.35

	if car.flight_time >= 0.04 and car.flight_vz <= 0.08 and z <= surface_z + 0.004:
		_resolve_landing(car, smp, lateral, dt)


func _resolve_landing(car: CarState, smp: TrackSample, lateral: float, dt: float) -> void:
	var setup: CarSetup = car.setup
	var lane_c: float = track.lane_lateral_at(car.s, car.lane)
	var lane_half: float = track.lane_half_usable()
	var rail_outer: float = lane_half + track.wall_thickness + 0.04
	var offset: float = absf(lateral - lane_c)
	var track_vz: float = car.flight_vs * smp.slope
	var delta_vz: float = absf(car.flight_vz - track_vz)
	car.last_delta_vz = delta_vz
	var mitigation: float = _landing_mitigation(setup)
	car.airborne = false
	car.landing_timer = LANDING_FLASH
	car.s = smp.s
	car.lateral = lateral
	car.was_critical = true
	car.stability_pause = STABILITY_PAUSE

	if offset > rail_outer or absf(lateral) > track.half_width() + 0.02:
		_begin_course_out(car, smp)
		return

	if offset > lane_half:
		car.stability = maxf(0.0, car.stability - (0.34 + delta_vz * 0.18) * (1.12 - 0.35 * mitigation))
		car.lateral = lane_c + signf(lateral - lane_c) * lane_half
		var risk_mult: float = maxf(0.12, 1.0 + setup.risk / 100.0)
		var rail_risk: float = (0.28 + (1.0 - car.stability) * 0.45) * risk_mult
		if _resolve_probabilistic_course_out(car, smp, dt, rail_risk) or car.stability <= 0.0:
			if not car.course_out:
				_begin_course_out(car, smp)
			return
	else:
		car.lateral = clampf(lateral, lane_c - lane_half, lane_c + lane_half)
		var drop: float = (0.10 + delta_vz * 0.22) * (1.18 - 0.55 * mitigation)
		car.stability = maxf(0.0, car.stability - drop)
		if car.stability < STABILITY_CRITICAL:
			var risk_mult_in: float = maxf(0.12, 1.0 + setup.risk / 100.0)
			var land_risk: float = (0.10 + (STABILITY_CRITICAL - car.stability) * 0.85) * risk_mult_in
			if _resolve_probabilistic_course_out(car, smp, dt, land_risk):
				return

	car.speed = maxf(0.0, car.flight_vs * 0.97)
	_place_on_track(car)


func _landing_mitigation(setup: CarSetup) -> float:
	var stab_scale: float = setup.engine_stab / maxf(PhysicsConfig.stock_engine_stab(), 0.1)
	var telaio: float = float(setup.part_tier("telaio")) / 4.0
	var aero: float = float(setup.part_tier("aero")) / 4.0
	var rulli: float = float(setup.part_tier("rulli")) / 4.0
	var front: float = setup.weight_front
	return clampf(0.24 * stab_scale + 0.24 * telaio + 0.20 * aero + 0.16 * rulli + 0.16 * front, 0.12, 1.20)


func _resolve_probabilistic_course_out(car: CarState, smp: TrackSample, dt: float, base_risk: float) -> bool:
	if car.course_out:
		return true
	if car.stability <= 0.0:
		_begin_course_out(car, smp)
		return true
	var setup: CarSetup = car.setup
	var risk_mult: float = maxf(0.12, 1.0 + setup.risk / 100.0)
	var remain: float = clampf(car.stability, 0.0, 1.0)
	var p: float = maxf(base_risk, 0.0) * (1.20 - 0.72 * remain)
	if remain < STABILITY_CRITICAL:
		p += (STABILITY_CRITICAL - remain) * risk_mult * (0.55 + 0.45 * (1.0 - remain)) * maxf(dt, 0.08) * 3.4
	p = clampf(p, 0.0, 0.92)
	if p <= 0.00001:
		return false
	if rng.next_float() < p:
		_begin_course_out(car, smp)
		return true
	return false


func _begin_course_out(car: CarState, smp: TrackSample) -> void:
	car.course_out = true
	car.course_out_timer = COURSE_OUT_PENALTY
	car.course_out_count += 1
	car.stability = 0.0
	car.speed = 0.0
	car.airborne = false
	car.lane_changing = false
	car.course_out_s = car.s
	car.course_out_lateral = car.lateral
	car.heading = smp.heading
	car.fly_velocity = Vector2.ZERO
	var hold_lateral: float = car.lateral
	car.position = track.car_world_position(car.s, car.lane, hold_lateral)
	if car.position.z < smp.position.z:
		car.position.z = smp.position.z
	car.surface_z = smp.position.z
	_sync_section_flags(car, smp)


func _step_course_out(car: CarState, dt: float) -> void:
	car.course_out_timer -= dt
	car.speed = 0.0
	car.s = car.course_out_s
	car.lateral = car.course_out_lateral
	var smp: TrackSample = track.car_surface_sample(car.s, car.lane, car.lateral)
	car.heading = smp.heading
	car.position = track.car_world_position(car.s, car.lane, car.lateral)
	car.surface_z = smp.position.z
	_sync_section_flags(car, smp)
	if car.course_out_timer <= 0.0:
		car.course_out = false
		car.s = car.course_out_s
		var lane_c: float = track.lane_lateral_at(car.s, car.lane)
		var lane_half: float = track.lane_half_usable()
		car.lateral = clampf(car.course_out_lateral, lane_c - lane_half, lane_c + lane_half)
		car.speed = 0.0
		car.stability = 0.82
		car.stability_pause = STABILITY_PAUSE
		car.was_critical = true
		_place_on_track(car)


func _advance_sector_if_wrapped(car: CarState, prev_s: float, dt: float) -> void:
	if car.s >= prev_s:
		return
	car.sector += 1
	car.lane_changed_this_sector = false
	car.lane_changing = false
	if car.sector > track.sectors_per_lap:
		car.sector = 1
		car.lap += 1
		if car.lap >= track.laps:
			if car.battery <= 0.0 and not PhysicsConfig.finish_by_inertia_allowed:
				_retire_car(car, PhysicsConfig.dnf_reason)
				return
			car.finished = true
			car.coasting = false
			car.finish_time = time + dt
			car.lap = track.laps
			car.sector = track.sectors_per_lap


func _place_on_track(car: CarState) -> void:
	var smp: TrackSample = track.car_surface_sample(car.s, car.lane, car.lateral)
	car.heading = smp.heading
	car.position = track.car_world_position(car.s, car.lane, car.lateral)
	car.surface_z = smp.position.z
	car.bank = smp.bank
	car.roll = smp.bank * (0.55 + 0.45 * clampf((-car.lateral) / maxf(track.half_width(), 0.2), -1.0, 1.0))
	_sync_section_flags(car, smp)


func _sync_section_flags(car: CarState, smp: TrackSample) -> void:
	car.on_curve = smp.on_curve
	car.on_ramp = smp.on_ramp
	car.on_bridge = smp.on_bridge or smp.level == 1
	var on_changer_straight: bool = track.sample(car.s).on_lane_changer
	car.on_underpass = smp.on_underpass or (
		on_changer_straight and not car.on_bridge and track.is_under_bridge_xy(car.position)
	)
	car.on_lane_changer = smp.on_lane_changer or track.sample(car.s).on_lane_changer
	car.on_bump = smp.on_bump
	car.on_banked = smp.on_banked
	car.bank = smp.bank
