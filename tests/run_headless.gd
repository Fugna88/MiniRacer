extends SceneTree

## Headless verification for MiniRacer Block 1.
## Run: godot --headless --path . -s res://tests/run_headless.gd

var _failures: int = 0


func _initialize() -> void:
	print("MiniRacer headless checks")
	_check_catalog_and_stats()
	_check_track_closed_and_crossover()
	_check_determinism()
	_check_setup_behavior()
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
	var track: RaceTrack = catalog.build_track(Catalog.DEFAULT_TRACK_ID)
	var config := RaceConfig.new()
	config.track_id = track.id
	config.seed = seed
	config.player_lane = track.player_lane
	config.setups = setups
	var sim := RaceSim.new()
	sim.start(config, track)
	for _i in max_ticks:
		sim.step()
		if sim.race_over:
			break
	return sim


func _run_single(setup: CarSetup, seed: int) -> RaceSim:
	var setups: Array[CarSetup] = [setup]
	return _run_race(setups, seed, 60 * 120)


func _check_catalog_and_stats() -> void:
	var catalog := _catalog()
	if catalog.categories.size() != 8:
		_fail("expected 8 upgrade categories, got %d" % catalog.categories.size())
		return
	for cat_id in Catalog.CATEGORY_ORDER:
		var category: Dictionary = catalog.get_category(cat_id)
		var pezzi: Variant = category.get("pezzi", [])
		if typeof(pezzi) != TYPE_ARRAY or (pezzi as Array).size() != 5:
			_fail("category %s should have Stock+4 tiers" % cat_id)
			return
	_ok("catalog has 8 categories x Stock/V1/V2/V3/Estrema")

	var stock: CarSetup = catalog.assemble_setup(catalog.stock_loadout())
	if absf(stock.vel - 50.0) > 0.01 or absf(stock.acc - 50.0) > 0.01:
		_fail("stock bases should be Vel/Acc 50, got %.1f/%.1f" % [stock.vel, stock.acc])
		return
	if stock.cost_cr != 0 or absf(stock.risk) > 0.01:
		_fail("stock cost/risk should be 0")
		return
	_ok("stock setup Vel=50 Acc=50 Grip=50 Stab=50 Risk=0 CR=0")

	var motore_v1: Dictionary = catalog.stock_loadout()
	motore_v1["motore"] = "v1"
	var tuned: CarSetup = catalog.assemble_setup(motore_v1)
	if absf(tuned.vel - 56.0) > 0.01 or absf(tuned.acc - 54.0) > 0.01:
		_fail("Motore V1 should add Vel+6 Acc+4, got %.1f/%.1f" % [tuned.vel, tuned.acc])
		return
	if absf(tuned.risk - 2.0) > 0.01 or tuned.cost_cr != 100:
		_fail("Motore V1 should add Risk+2 and 100 CR")
		return
	_ok("Motore V1 aggrega Vel+6 Acc+4 Risk+2 100 CR")

	var packed: Dictionary = tuned.to_dict()
	var restored: CarSetup = CarSetup.from_dict(packed)
	if absf(restored.vel - tuned.vel) > 0.001 or restored.cost_cr != tuned.cost_cr:
		_fail("setup serialization mismatch")
	else:
		_ok("setup serialization roundtrip")


func _check_track_closed_and_crossover() -> void:
	var catalog := _catalog()
	var track: RaceTrack = catalog.build_track(Catalog.DEFAULT_TRACK_ID)
	if track.lane_count != 4:
		_fail("track must have 4 lanes, got %d" % track.lane_count)
		return
	if track.total_length < 30.0:
		_fail("track length too short: %.3f" % track.total_length)
		return
	var start: TrackSample = track.sample(0.0)
	var end: TrackSample = track.sample(track.total_length)
	var gap: float = start.position.distance_to(end.position)
	if gap > 0.05:
		_fail("track is not closed, gap=%.4f start=%s end=%s" % [gap, start.position, end.position])
		return

	var has_curve := false
	var has_ramp := false
	var has_bridge := false
	var has_under := false
	var max_z := 0.0
	var under_xy := Vector2.ZERO
	var bridge_xy := Vector2.ZERO
	var s: float = 0.0
	while s < track.total_length:
		var smp: TrackSample = track.sample(s)
		has_curve = has_curve or smp.on_curve
		has_ramp = has_ramp or smp.on_ramp
		has_bridge = has_bridge or smp.segment_type == "ponte"
		has_under = has_under or smp.on_underpass
		max_z = maxf(max_z, smp.position.z)
		if smp.on_underpass and under_xy == Vector2.ZERO:
			under_xy = Vector2(smp.position.x, smp.position.y)
		if smp.segment_type == "ponte" and bridge_xy == Vector2.ZERO:
			bridge_xy = Vector2(smp.position.x, smp.position.y)
		s += 0.1
	if not has_curve or not has_ramp or not has_bridge or not has_under:
		_fail("track missing curve/ramp/bridge/underpass")
		return
	if max_z < 1.0:
		_fail("bridge elevation too small: %.3f" % max_z)
		return
	if not track.has_crossover:
		_fail("track crossover was not detected")
		return

	var best: float = INF
	var under_z: float = 0.0
	var bridge_z: float = 0.0
	var su: float = 0.0
	while su < track.total_length:
		var a: TrackSample = track.sample(su)
		if a.on_underpass:
			var sb: float = 0.0
			while sb < track.total_length:
				var b: TrackSample = track.sample(sb)
				if b.segment_type == "ponte":
					var d: float = Vector2(a.position.x, a.position.y).distance_to(Vector2(b.position.x, b.position.y))
					if d < best:
						best = d
						under_z = a.position.z
						bridge_z = b.position.z
				sb += 0.15
		su += 0.15
	if best > 0.35:
		_fail("overpass/underpass XY are not aligned, dist=%.3f" % best)
		return
	if bridge_z - under_z < 0.9:
		_fail("crossover elevation delta too small: %.3f" % (bridge_z - under_z))
		return
	_ok("4-lane closed track length=%.2f max_z=%.2f crossover_xy=%.3f" % [track.total_length, max_z, best])


func _check_determinism() -> void:
	var catalog := _catalog()
	var setups: Array[CarSetup] = [catalog.assemble_setup(catalog.stock_loadout())]
	var a: RaceSim = _run_race(setups, 42, 900)
	var setups_b: Array[CarSetup] = [catalog.assemble_setup(catalog.stock_loadout())]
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


func _check_setup_behavior() -> void:
	var catalog := _catalog()
	var stock: RaceSim = _run_single(catalog.assemble_setup(catalog.stock_loadout()), 7)

	var speed_loadout: Dictionary = catalog.stock_loadout()
	speed_loadout["motore"] = "estrema"
	speed_loadout["rapporti"] = "v3"
	speed_loadout["batteria"] = "v3"
	var speed: RaceSim = _run_single(catalog.assemble_setup(speed_loadout), 7)

	var stable_loadout: Dictionary = catalog.stock_loadout()
	stable_loadout["telaio"] = "estrema"
	stable_loadout["rulli"] = "estrema"
	stable_loadout["aero"] = "estrema"
	stable_loadout["gomme"] = "estrema"
	var stable: RaceSim = _run_single(catalog.assemble_setup(stable_loadout), 7)

	print("  stock peak=%.2f finish=%.2f battery=%.2f course_out=%d" % [
		stock.cars[0].peak_speed, stock.cars[0].finish_time, stock.cars[0].battery, stock.cars[0].course_out_count
	])
	print("  veloce peak=%.2f finish=%.2f battery=%.2f course_out=%d" % [
		speed.cars[0].peak_speed, speed.cars[0].finish_time, speed.cars[0].battery, speed.cars[0].course_out_count
	])
	print("  stabile peak=%.2f finish=%.2f battery=%.2f course_out=%d" % [
		stable.cars[0].peak_speed, stable.cars[0].finish_time, stable.cars[0].battery, stable.cars[0].course_out_count
	])

	if speed.cars[0].peak_speed <= stock.cars[0].peak_speed + 0.4:
		_fail("high Vel setup should reach a higher peak speed than stock")
	else:
		_ok("high Vel peak speed higher")

	if not stock.cars[0].finished:
		_fail("stock setup should finish 3 laps")
	else:
		_ok("stock finished in %.2fs" % stock.cars[0].finish_time)

	if stock.cars[0].battery >= 0.999:
		_fail("battery should drain during the race")
	else:
		_ok("battery drained to %.3f" % stock.cars[0].battery)

	if stable.cars[0].course_out_count > stock.cars[0].course_out_count + 1:
		_fail("high Grip/Stab setup should not course-out more than stock")
	else:
		_ok("high Grip/Stab stays controlled")


func _check_battery_and_course_out() -> void:
	var catalog := _catalog()
	var reckless_loadout: Dictionary = catalog.stock_loadout()
	reckless_loadout["motore"] = "estrema"
	reckless_loadout["rapporti"] = "estrema"
	reckless_loadout["batteria"] = "estrema"
	reckless_loadout["trasmissione"] = "estrema"
	var reckless: CarSetup = catalog.assemble_setup(reckless_loadout)
	# Keep grip/stab at stock so Risk and speed dominate.
	var sim: RaceSim = _run_single(reckless, 99)
	if sim.cars[0].course_out_count <= 0:
		_fail("reckless high-Risk setup should course-out at least once")
	else:
		_ok("reckless setup course-out count=%d" % sim.cars[0].course_out_count)

	var safe_loadout: Dictionary = reckless_loadout.duplicate(true)
	safe_loadout["gomme"] = "estrema"
	safe_loadout["telaio"] = "estrema"
	safe_loadout["rulli"] = "estrema"
	safe_loadout["aero"] = "estrema"
	var safer: RaceSim = _run_single(catalog.assemble_setup(safe_loadout), 99)
	print("  reckless course_out=%d safer course_out=%d risk_reckless=%.0f risk_safer=%.0f" % [
		sim.cars[0].course_out_count,
		safer.cars[0].course_out_count,
		reckless.risk,
		catalog.assemble_setup(safe_loadout).risk,
	])
	if safer.cars[0].course_out_count > sim.cars[0].course_out_count:
		_fail("Grip/Stab upgrades should not increase course-out vs reckless speed build")
	else:
		_ok("Grip/Stab/Risk change course-out behaviour")
