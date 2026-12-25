class_name RaceSim
extends RefCounted

## Deterministic observational Mini4WD race simulation.
## Fixed timestep, seeded RNG, no rendering and no SceneTree dependency.

const FIXED_DT: float = 1.0 / 60.0
const MAX_SPEED_BASE: float = 6.3
const BASE_ACCEL: float = 5.6
const COURSE_OUT_RECOVER: float = 1.15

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
	var lane_span: float = track.width * 0.32
	var count: int = config.setups.size()
	for i in count:
		var car := CarState.new()
		car.setup = config.setups[i].duplicate_setup()
		# Stagger the grid so multi-angle sprites stay readable at the start.
		car.s = float(count - 1 - i) * 0.42
		if count == 1:
			car.lateral = 0.0
		else:
			car.lateral = lerpf(-lane_span, lane_span, float(i) / float(count - 1))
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
	car.on_curve = smp.on_curve
	car.on_ramp = smp.on_ramp

	_update_battery(car, dt)
	var output: float = _battery_output(car)
	var gear_top: float = 0.70 + 0.040 * setup.rapporti
	var gear_acc: float = 1.30 - 0.042 * setup.rapporti
	var weight_accel: float = 1.18 - 0.038 * setup.peso
	var slope_mod: float = clampf(1.0 - smp.slope * 0.55, 0.72, 1.22)

	var target_speed: float = (
		MAX_SPEED_BASE
		* (setup.potenza / 10.0)
		* gear_top
		* output
		* slope_mod
	)
	var accel: float = (
		BASE_ACCEL
		* (setup.accelerazione / 10.0)
		* gear_acc
		* output
		* weight_accel
	)
	# Tiny seeded variation so identical setups are not perfectly cloned,
	# while remaining fully deterministic for a given seed.
	accel *= rng.next_range(0.992, 1.008)

	if car.speed < target_speed:
		car.speed = minf(target_speed, car.speed + accel * dt)
	else:
		var drag: float = 2.4 + (10.0 - setup.potenza) * 0.08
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
		speed_ratio = clampf(car.speed / MAX_SPEED_BASE, 0.0, 1.2)
	var drain: float = (
		(0.010 + 0.016 * (setup.potenza / 10.0))
		* setup.consumo_motore
		* (0.65 + 0.45 * speed_ratio)
		* (1.22 - 0.045 * setup.batteria)
	)
	car.battery = maxf(0.0, car.battery - drain * dt)


func _battery_output(car: CarState) -> float:
	var quality: float = 0.52 + 0.048 * car.setup.batteria
	var level: float = car.battery
	# Output sag increases as the pack drains.
	var sag: float = 0.38 + 0.62 * pow(level, 0.85)
	if level <= 0.02:
		sag = 0.22
	return quality * sag


func _apply_cornering_and_ramp(car: CarState, smp: TrackSample, dt: float) -> void:
	var setup: CarSetup = car.setup
	var grip: float = (
		0.34 * setup.gomme
		+ 0.26 * setup.rulli
		+ 0.22 * setup.telaio
		+ 0.18 * setup.peso
	) / 10.0
	var bank_help: float = 1.0 + absf(smp.bank) * 0.55
	var capacity: float = 21.8 * grip * bank_help
	var demand: float = car.speed * car.speed * absf(smp.curvature)

	var recover: float = (0.16 + 0.04 * setup.telaio) * dt
	if smp.on_curve and demand > capacity:
		var overload: float = demand / maxf(capacity, 0.1) - 1.0
		car.stability -= overload * (1.35 - 0.06 * setup.rulli) * dt * 3.1
		var outward: float = -signf(smp.curvature)
		car.lateral += outward * overload * car.speed * dt * 0.22
		var risk: float = overload * (1.25 - 0.07 * setup.rulli) * (1.08 - 0.04 * setup.telaio) * dt * 1.35
		if rng.next_float() < risk or car.stability <= 0.0:
			_begin_course_out(car, smp)
			return
	elif smp.on_ramp:
		var ramp_stress: float = car.speed * absf(smp.slope) * (1.18 - 0.055 * setup.telaio)
		var ramp_limit: float = 3.4 + 0.22 * setup.telaio + 0.12 * setup.peso + 0.10 * setup.rulli
		if ramp_stress > ramp_limit or (smp.ramp_crest and car.speed > 5.4 + 0.18 * setup.telaio):
			var excess: float = maxf(ramp_stress - ramp_limit, 0.0)
			car.stability -= (0.35 + excess * 0.25) * dt * 2.0
			car.lateral += rng.next_range(-1.0, 1.0) * car.speed * dt * 0.08
			var ramp_risk: float = (0.15 + excess * 0.35) * (1.1 - 0.06 * setup.telaio) * dt
			if smp.ramp_crest and car.speed > 6.1:
				ramp_risk += 0.55 * dt
			if rng.next_float() < ramp_risk or car.stability <= 0.0:
				_begin_course_out(car, smp)
				return
		else:
			car.stability = minf(1.0, car.stability + recover * 0.6)
	else:
		car.stability = minf(1.0, car.stability + recover)
		car.lateral = move_toward(car.lateral, 0.0, 0.35 * dt)

	var half_width: float = track.width * 0.5
	if absf(car.lateral) > half_width:
		_begin_course_out(car, smp)


func _begin_course_out(car: CarState, smp: TrackSample) -> void:
	car.course_out = true
	car.course_out_timer = COURSE_OUT_RECOVER
	car.course_out_count += 1
	car.stability = 0.0
	var outward := Vector2(-smp.tangent.y, smp.tangent.x) * signf(car.lateral if absf(car.lateral) > 0.01 else 1.0)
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
		car.lateral = 0.0
		car.speed = 0.0
		car.stability = 0.55
		_place_on_track(car)


func _place_on_track(car: CarState) -> void:
	var smp: TrackSample = track.sample(car.s)
	car.heading = smp.heading
	car.position = track.world_position(car.s, car.lateral)
	car.on_curve = smp.on_curve
	car.on_ramp = smp.on_ramp
