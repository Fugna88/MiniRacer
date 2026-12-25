extends SceneTree

## Headless verification for MiniRacer v0.1.
## Run: godot --headless --path . -s res://tests/run_headless.gd

var _failures: int = 0


func _initialize() -> void:
	print("MiniRacer headless checks")
	_check_track_closed()
	_check_determinism()
	_check_preset_behavior()
	_check_battery_and_course_out()
	if _failures == 0:
		print("ALL CHECKS PASSED")
		quit(0)
	else:
		print("FAILED CHECKS: %d" % _failures)
		quit(1)


func _fail(msg: String) -> void:
	_failures += 1
	print("FAIL: %s" % msg)


func _ok(msg: String) -> void:
	print("OK: %s" % msg)


func _catalog() -> Catalog:
	var catalog := Catalog.new()
	catalog.load_all()
	return catalog


func _run_race(setups: Array[CarSetup], seed: int, max_ticks: int) -> RaceSim:
	var catalog := _catalog()
	var track: RaceTrack = catalog.build_track("loop_v01")
	var config := RaceConfig.new()
	config.track_id = track.id
	config.seed = seed
	config.setups = setups
	var sim := RaceSim.new()
	sim.start(config, track)
	for _i in max_ticks:
		sim.step()
		if sim.race_over:
			break
	return sim


func _check_track_closed() -> void:
	var catalog := _catalog()
	var track: RaceTrack = catalog.build_track("loop_v01")
	if track.total_length < 20.0:
		_fail("track length too short: %.3f" % track.total_length)
		return
	var start: TrackSample = track.sample(0.0)
	var end: TrackSample = track.sample(track.total_length)
	var gap: float = start.position.distance_to(end.position)
	if gap > 0.05:
		_fail("track is not closed, gap=%.4f start=%s end=%s" % [gap, start.position, end.position])
		return
	var has_ramp := false
	var has_curve := false
	var max_z := 0.0
	var s: float = 0.0
	while s < track.total_length:
		var smp: TrackSample = track.sample(s)
		has_ramp = has_ramp or smp.on_ramp
		has_curve = has_curve or smp.on_curve
		max_z = maxf(max_z, smp.position.z)
		s += 0.1
	if not has_ramp or not has_curve:
		_fail("track missing curve or ramp")
		return
	if max_z < 0.4:
		_fail("ramp elevation too small: %.3f" % max_z)
		return
	_ok("track closed length=%.2f max_z=%.2f" % [track.total_length, max_z])


func _check_determinism() -> void:
	var catalog := _catalog()
	var setups: Array[CarSetup] = [
		catalog.assemble_setup("bilanciata"),
		catalog.assemble_setup("alta_velocita"),
	]
	var a: RaceSim = _run_race(setups, 42, 900)
	var setups_b: Array[CarSetup] = [
		catalog.assemble_setup("bilanciata"),
		catalog.assemble_setup("alta_velocita"),
	]
	var b: RaceSim = _run_race(setups_b, 42, 900)
	if a.tick != b.tick:
		_fail("determinism tick mismatch %d vs %d" % [a.tick, b.tick])
		return
	for i in a.cars.size():
		var ca: CarState = a.cars[i]
		var cb: CarState = b.cars[i]
		if absf(ca.s - cb.s) > 0.0001 or absf(ca.speed - cb.speed) > 0.0001:
			_fail("determinism car %d diverged" % i)
			return
		if absf(ca.battery - cb.battery) > 0.0001:
			_fail("determinism battery diverged on car %d" % i)
			return
		if ca.course_out_count != cb.course_out_count:
			_fail("determinism course-out diverged on car %d" % i)
			return
	_ok("determinism seed=42 ticks=%d" % a.tick)


func _check_preset_behavior() -> void:
	var catalog := _catalog()
	var balanced: RaceSim = _run_single(catalog.assemble_setup("bilanciata"), 7)
	var speed: RaceSim = _run_single(catalog.assemble_setup("alta_velocita"), 7)
	var stable: RaceSim = _run_single(catalog.assemble_setup("alta_stabilita"), 7)

	print("  bilanciata peak=%.2f finish=%.2f battery=%.2f course_out=%d" % [
		balanced.cars[0].peak_speed, balanced.cars[0].finish_time, balanced.cars[0].battery, balanced.cars[0].course_out_count
	])
	print("  alta_velocita peak=%.2f finish=%.2f battery=%.2f course_out=%d" % [
		speed.cars[0].peak_speed, speed.cars[0].finish_time, speed.cars[0].battery, speed.cars[0].course_out_count
	])
	print("  alta_stabilita peak=%.2f finish=%.2f battery=%.2f course_out=%d" % [
		stable.cars[0].peak_speed, stable.cars[0].finish_time, stable.cars[0].battery, stable.cars[0].course_out_count
	])

	if speed.cars[0].peak_speed <= balanced.cars[0].peak_speed:
		_fail("alta velocita should reach a higher peak speed than bilanciata")
	else:
		_ok("alta velocita peak speed higher")

	if stable.cars[0].peak_speed >= balanced.cars[0].peak_speed:
		_fail("alta stabilita should be slower than bilanciata")
	else:
		_ok("alta stabilita slower than bilanciata")

	if not balanced.cars[0].finished:
		_fail("bilanciata should finish 3 laps")
	else:
		_ok("bilanciata finished in %.2fs" % balanced.cars[0].finish_time)

	if balanced.cars[0].battery >= 0.999:
		_fail("battery should drain during the race")
	else:
		_ok("battery drained to %.3f" % balanced.cars[0].battery)


func _check_battery_and_course_out() -> void:
	var catalog := _catalog()
	var reckless := catalog.assemble_setup("alta_velocita")
	reckless.gomme = 1.0
	reckless.rulli = 1.0
	reckless.telaio = 1.0
	reckless.peso = 1.5
	reckless.potenza = 10.0
	reckless.rapporti = 10.0
	var sim: RaceSim = _run_single(reckless, 99)
	if sim.cars[0].course_out_count <= 0:
		_fail("reckless setup should course-out at least once")
	else:
		_ok("reckless setup course-out count=%d" % sim.cars[0].course_out_count)

	var packed: Dictionary = catalog.assemble_setup("bilanciata").to_dict()
	var restored: CarSetup = CarSetup.from_dict(packed)
	if absf(restored.potenza - float(packed["potenza"])) > 0.001:
		_fail("setup serialization mismatch")
	else:
		_ok("setup serialization roundtrip")


func _run_single(setup: CarSetup, seed: int) -> RaceSim:
	var setups: Array[CarSetup] = [setup]
	return _run_race(setups, seed, 60 * 90)
