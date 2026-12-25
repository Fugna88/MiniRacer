class_name RaceSim
extends RefCounted

## Deterministic observational Mini4WD race simulation.
## Fixed timestep, seeded RNG, no rendering and no SceneTree dependency.
## Aggregated Vel / Acc / Grip / Stab / Risk drive the physics.

const FIXED_DT: float = 1.0 / 60.0
const MAX_SPEED_BASE: float = 5.35
const BASE_ACCEL: float = 5.4
const COURSE_OUT_RECOVER: float = 1.15
const STOCK_STAT: float = 50.0

var config: RaceConfig
var track: RaceTrack
var rng: SeededRng
var cars: Array[CarState] = []
var time: float = 0.0
var tick: int = 0
var race_over: bool = false


func start(p_config: RaceConfig, p_track: RaceTrack) -> void:
	config = p_config
	track = p_track
	rng = SeededRng.new(config.seed)
	cars.clear()
	time = 0.0
	tick = 0
	race_over = false
	var count: int = config.setups.size()
	for i in count:
		var car := CarState.new()
		car.setup = config.setups[i].duplicate_setup()
		car.lane = clampi(config.player_lane + i, 0, track.lane_count - 1)
		if count == 1:
			car.lane = clampi(config.player_lane, 0, track.lane_count - 1)
		car.s = float(count - 1 - i) * 0.42
		car.lateral = track.lane_center(car.lane)
		car.speed = 0.0
		car.battery = 1.0
		car.stability = 1.0
		car.lap = 0
		_place_on_track(car)
		cars.append(car)


func step() -> void:
	if track == null or cars.is_empty():
		return
	for car in cars:
		_step_car(car, FIXED_DT)
	time += FIXED_DT
	tick += 1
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
		"cars": packed,
	}


func _all_finished() -> bool:
	if cars.is_empty():
		return false
	for car in cars:
		if not car.finished:
			return false
	return true


func _step_car(car: CarState, dt: float) -> void:
	if car.finished:
		car.speed = maxf(0.0, car.speed - 3.0 * dt)
		car.s = track.wrap_s(car.s + car.speed * dt)
		_place_on_track(car)
		return

	if car.course_out:
		_step_course_out(car, dt)
		return

	var setup: CarSetup = car.setup
	var smp: TrackSample = track.sample(car.s)
	_sync_section_flags(car, smp)

	_update_battery(car, dt)
	var output: float = _battery_output(car)
	var vel_scale: float = setup.vel / STOCK_STAT
	var acc_scale: float = setup.acc / STOCK_STAT
	var slope_mod: float = clampf(1.0 - smp.slope * 0.62, 0.70, 1.24)

	var target_speed: float = MAX_SPEED_BASE * vel_scale * output * slope_mod
	var accel: float = BASE_ACCEL * acc_scale * output
	# Tiny seeded variation so identical setups are not perfectly cloned,
	# while remaining fully deterministic for a given seed.
	accel *= rng.next_range(0.992, 1.008)

	if car.speed < target_speed:
		car.speed = minf(target_speed, car.speed + accel * dt)
	else:
		var drag: float = 2.2 + (STOCK_STAT / maxf(setup.vel, 10.0)) * 0.35
		car.speed = maxf(target_speed, car.speed - drag * dt)

	car.peak_speed = maxf(car.peak_speed, car.speed)
	_apply_cornering_and_ramp(car, smp, dt)

	if car.course_out:
		return

	var prev_s: float = car.s
	car.s = track.wrap_s(car.s + car.speed * dt)
	if car.s < prev_s:
		car.lap += 1
		if car.lap >= track.laps:
			car.finished = true
			car.finish_time = time + dt
			car.lap = track.laps
	_place_on_track(car)


func _update_battery(car: CarState, dt: float) -> void:
	var setup: CarSetup = car.setup
	var speed_ratio: float = 0.0
	if MAX_SPEED_BASE > 0.0:
		speed_ratio = clampf(car.speed / MAX_SPEED_BASE, 0.0, 1.6)
	var demand: float = (setup.vel + setup.acc) / (STOCK_STAT * 2.0)
	var drain: float = (0.007 + 0.011 * demand) * (0.62 + 0.42 * speed_ratio)
	car.battery = maxf(0.0, car.battery - drain * dt)


func _battery_output(car: CarState) -> float:
	var quality: float = 0.78 + 0.22 * clampf(car.setup.acc / 90.0, 0.0, 1.0)
	var level: float = car.battery
	var sag: float = 0.38 + 0.62 * pow(level, 0.85)
	if level <= 0.02:
		sag = 0.22
	return quality * sag


func _apply_cornering_and_ramp(car: CarState, smp: TrackSample, dt: float) -> void:
	var setup: CarSetup = car.setup
	var grip_scale: float = setup.grip / STOCK_STAT
	var stab_scale: float = setup.stab / STOCK_STAT
	var risk_mult: float = maxf(0.12, 1.0 + setup.risk / 100.0)
	var bank_help: float = 1.0 + absf(smp.bank) * 0.62
	var capacity: float = 16.4 * grip_scale * (0.58 + 0.42 * stab_scale) * bank_help
	var demand: float = car.speed * car.speed * absf(smp.curvature)
	var recover: float = (0.14 + 0.10 * stab_scale) * dt
	var lane_c: float = track.lane_center(car.lane)
	var lane_half: float = track.lane_half_usable()

	if smp.on_curve and demand > capacity:
		var overload: float = demand / maxf(capacity, 0.1) - 1.0
		car.stability -= overload * (1.28 - 0.38 * stab_scale) * dt * 3.0
		var outward: float = -signf(smp.curvature)
		car.lateral += outward * overload * car.speed * dt * 0.18
		var risk: float = overload * risk_mult * (1.22 - 0.42 * stab_scale) * (1.12 - 0.28 * grip_scale) * dt * 1.55
		if rng.next_float() < risk or car.stability <= 0.0:
			_begin_course_out(car, smp)
			return
	elif smp.on_ramp or smp.segment_type == "ponte":
		var ramp_stress: float = car.speed * (absf(smp.slope) + (0.18 if smp.ramp_crest else 0.0))
		ramp_stress *= (1.16 - 0.28 * stab_scale)
		var ramp_limit: float = 2.55 + 1.15 * stab_scale + 0.35 * grip_scale
		if smp.segment_type == "ponte":
			ramp_stress = car.speed * 0.22 * (1.12 - 0.30 * stab_scale)
			ramp_limit = 2.9 + 1.05 * stab_scale
		if ramp_stress > ramp_limit or (smp.ramp_crest and car.speed > 4.6 + 1.1 * stab_scale):
			var excess: float = maxf(ramp_stress - ramp_limit, 0.0)
			car.stability -= (0.32 + excess * 0.28) * dt * 2.1
			car.lateral += rng.next_range(-1.0, 1.0) * car.speed * dt * 0.07
			var ramp_risk: float = (0.12 + excess * 0.38) * risk_mult * (1.12 - 0.40 * stab_scale) * dt
			if smp.ramp_crest and car.speed > 5.3:
				ramp_risk += 0.42 * risk_mult * dt
			if rng.next_float() < ramp_risk or car.stability <= 0.0:
				_begin_course_out(car, smp)
				return
		else:
			car.stability = minf(1.0, car.stability + recover * 0.65)
	else:
		car.stability = minf(1.0, car.stability + recover)
		car.lateral = move_toward(car.lateral, lane_c, 0.42 * dt)

	# Spondine keep the car in its lane unless a jump launches it out.
	var offset: float = car.lateral - lane_c
	if absf(offset) > lane_half:
		var wall_risk: float = (0.08 + car.speed * 0.035) * risk_mult * (1.18 - 0.45 * stab_scale) * dt * 8.0
		if car.speed > 3.4 and (rng.next_float() < wall_risk or car.stability < 0.22):
			_begin_course_out(car, smp)
			return
		car.lateral = lane_c + signf(offset) * lane_half
		car.stability = maxf(0.0, car.stability - 0.08 * dt * 6.0)
		car.speed *= 0.985


func _begin_course_out(car: CarState, smp: TrackSample) -> void:
	car.course_out = true
	car.course_out_timer = COURSE_OUT_RECOVER
	car.course_out_count += 1
	car.stability = 0.0
	var outward := Vector2(-smp.tangent.y, smp.tangent.x) * signf((car.lateral - track.lane_center(car.lane)) if absf(car.lateral - track.lane_center(car.lane)) > 0.01 else 1.0)
	car.fly_velocity = smp.tangent * car.speed * 0.85 + outward * (1.4 + car.speed * 0.25)
	car.heading = smp.heading


func _step_course_out(car: CarState, dt: float) -> void:
	car.course_out_timer -= dt
	car.speed = maxf(0.0, car.speed - 4.5 * dt)
	car.position.x += car.fly_velocity.x * dt
	car.position.y += car.fly_velocity.y * dt
	car.position.z = maxf(0.0, car.position.z - 1.8 * dt)
	car.fly_velocity *= 0.98
	car.heading += 2.4 * dt
	if car.course_out_timer <= 0.0:
		car.course_out = false
		car.lateral = track.lane_center(car.lane)
		car.speed = 0.0
		car.stability = 0.55
		_place_on_track(car)


func _place_on_track(car: CarState) -> void:
	var smp: TrackSample = track.sample(car.s)
	car.heading = smp.heading
	car.position = track.world_position(car.s, car.lateral)
	_sync_section_flags(car, smp)


func _sync_section_flags(car: CarState, smp: TrackSample) -> void:
	car.on_curve = smp.on_curve
	car.on_ramp = smp.on_ramp
	car.on_bridge = smp.on_bridge or smp.level == 1
	car.on_underpass = smp.on_underpass or track.is_under_bridge_xy(car.position)
