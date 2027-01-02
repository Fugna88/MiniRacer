extends SceneTree

## Headless verification for MiniRacer Blocks 7-10.
## Run: godot --headless --path . -s res://tests/run_headless.gd

var _failures: int = 0


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("MiniRacer headless checks")
	_check_catalog_and_stats()
	_check_layouts()
	_check_track_closed_and_crossover()
	_check_lower_bridge_and_gentle_ramps()
	_check_bumps_and_banked_curve()
	_check_determinism()
	_check_setup_behavior()
	_check_battery_and_course_out()
	_check_lane_changer_and_sectors()
	_check_planted_and_hop()
	_check_banked_curve_stability()
	_check_stability_recovery()
	_check_layout_physics()
	_check_lateral_landing_course_out()
	_check_course_out_standstill_recovery()
	_check_four_car_race()
	_check_presentation_scale_and_occlusion()
	_check_hud_layout_and_minimap()
	_check_car_catalog()
	_check_track_menu_catalog()
	_check_all_playable_tracks()
	_check_selection_menus()
	_check_block7_assets_and_presentation()
	_check_block8_hub_and_assets()
	_check_block9_auto_setup()
	_check_block10_ui_sprites_camera()
	_check_block11_arcade_flow_and_assets()
	_check_block12_ui_assets_and_tracks()
	_check_block13_physics_and_balancing()
	_check_block14_career_mode()
	_check_block15_ui_layout()
	_check_block16_ui_race_map()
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
	return _run_race(setups, seed, 60 * 300)


func _fresh_sim(setup: CarSetup, seed: int) -> RaceSim:
	var catalog := _catalog()
	var track: RaceTrack = catalog.build_track(Catalog.DEFAULT_TRACK_ID)
	var config := RaceConfig.new()
	config.track_id = track.id
	config.seed = seed
	config.player_lane = track.player_lane
	config.setups = [setup]
	var sim := RaceSim.new()
	sim.start(config, track)
	return sim


func _speed_loadout(tier: String) -> Dictionary:
	var catalog := _catalog()
	var loadout: Dictionary = catalog.stock_loadout()
	loadout["motore"] = tier
	loadout["rapporti"] = tier
	loadout["batteria"] = tier
	loadout["trasmissione"] = tier
	return loadout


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

	var aero_loadout: Dictionary = catalog.stock_loadout()
	aero_loadout["aero"] = "estrema"
	var aero: CarSetup = catalog.assemble_setup(aero_loadout)
	if aero.downforce < 1.0:
		_fail("Aero Estrema should add downforce, got %.2f" % aero.downforce)
		return
	_ok("Aero & Pesi adds downforce %.2f" % aero.downforce)

	var packed: Dictionary = tuned.to_dict()
	var restored: CarSetup = CarSetup.from_dict(packed)
	if absf(restored.vel - tuned.vel) > 0.001 or restored.cost_cr != tuned.cost_cr:
		_fail("setup serialization mismatch")
	else:
		_ok("setup serialization roundtrip")


func _check_layouts() -> void:
	var catalog := _catalog()
	if catalog.layouts.size() != 4:
		_fail("expected 4 Tipo Telaio layouts, got %d" % catalog.layouts.size())
		return
	var ids: Array[String] = ["posteriore_rwd", "posteriore_4wd", "anteriore_fwd", "anteriore_4wd"]
	for layout_id in ids:
		var layout: Dictionary = catalog.get_layout(layout_id)
		if str(layout.get("id", "")) != layout_id:
			_fail("missing layout %s" % layout_id)
			return
	var rwd_loadout: Dictionary = catalog.stock_loadout()
	rwd_loadout["layout"] = "posteriore_rwd"
	var rwd: CarSetup = catalog.assemble_setup(rwd_loadout)
	var fwd_loadout: Dictionary = catalog.stock_loadout()
	fwd_loadout["layout"] = "anteriore_4wd"
	var fwd: CarSetup = catalog.assemble_setup(fwd_loadout)
	if rwd.layout_vel <= fwd.layout_vel:
		_fail("Posteriore RWD should keep a straight-line speed edge")
		return
	if fwd.weight_front <= rwd.weight_front or fwd.takeoff_mult >= rwd.takeoff_mult:
		_fail("Anteriore 4WD should be more nose-planted than Posteriore RWD")
		return
	_ok("4 layouts loaded; RWD vel edge and 4WD front plant")


func _check_track_closed_and_crossover() -> void:
	var catalog := _catalog()
	var track: RaceTrack = catalog.build_track("circuito_4corsie")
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

	var curve_count := 0
	var straight_count := 0
	for seg in track.segments:
		var tipo: String = str(seg.get("tipo", ""))
		if tipo == "curva":
			curve_count += 1
			if absf(rad_to_deg(float(seg.get("angolo", 0.0)))) < 179.0:
				_fail("oval curves must be 180 degrees")
				return
		elif tipo == "rettilineo":
			straight_count += 1
	if curve_count != 2 or straight_count != 2:
		_fail("pure oval needs 2 straights + 2 curves, got %d/%d" % [straight_count, curve_count])
		return

	var has_changer := false
	var max_z := 0.0
	var s: float = 0.0
	while s < track.total_length:
		var smp: TrackSample = track.sample_lane(s, 0)
		has_changer = has_changer or smp.on_lane_changer
		max_z = maxf(max_z, smp.position.z)
		s += 0.1
	if not has_changer:
		_fail("track missing overpass lane-changer section")
		return
	if max_z < 0.28:
		_fail("bridge elevation too small: %.3f" % max_z)
		return
	if not track.has_crossover:
		_fail("track crossover was not detected")
		return
	_ok("circuito_4corsie oval length=%.2f max_z=%.2f" % [track.total_length, max_z])


func _check_lower_bridge_and_gentle_ramps() -> void:
	var catalog := _catalog()
	var track: RaceTrack = catalog.build_track(Catalog.DEFAULT_TRACK_ID)
	if track.bridge_height > 0.55:
		_fail("bridge should be lowered for Mini4WD scale, height=%.3f" % track.bridge_height)
		return
	if track.changer_ramp < 2.2:
		_fail("lane-changer ramps should stay gradual, ramp=%.2f" % track.changer_ramp)
		return
	if track.max_ramp_slope > 0.32:
		_fail("ramp slope still too steep: %.3f" % track.max_ramp_slope)
		return
	var crest: TrackSample = track.sample_lane(track.climb_crest_s - 0.02, track.overpass_lane)
	if crest.vertical_curvature >= -0.02:
		_fail("climb crest should have negative vertical curvature, got %.4f" % crest.vertical_curvature)
		return
	_ok("lower bridge h=%.2f ramp_slope=%.3f crest_k=%.3f" % [
		track.bridge_height, track.max_ramp_slope, crest.vertical_curvature
	])


func _check_bumps_and_banked_curve() -> void:
	var catalog := _catalog()
	var track: RaceTrack = catalog.build_track(Catalog.DEFAULT_TRACK_ID)
	if track.bumps.size() != 2:
		_fail("expected 2 bumps on the start straight, got %d" % track.bumps.size())
		return
	if float(track.bumps[0]["s0"]) < 1.6:
		_fail("bumps should sit away from the start line")
		return
	var bump_s: float = track.bump_crest_s[0]
	var bump: TrackSample = track.sample(bump_s)
	if not bump.on_bump or bump.position.z < 0.02:
		_fail("bump crest should raise the start straight, z=%.3f" % bump.position.z)
		return
	var flat: TrackSample = track.sample((track.flat_curve_s0 + track.flat_curve_s1) * 0.5)
	var banked: TrackSample = track.sample((track.banked_curve_s0 + track.banked_curve_s1) * 0.5)
	if absf(flat.bank) > 0.02:
		_fail("one 180 curve should stay flat")
		return
	if absf(banked.bank) < 0.20 or not banked.on_banked:
		_fail("the other 180 curve should be a banked parabolica")
		return
	var inner_z: float = track.sample_lane(banked.s, 0).position.z
	var outer_z: float = track.sample_lane(banked.s, 3).position.z
	if outer_z <= inner_z + 0.04:
		_fail("banked outer lane should sit higher, inner=%.3f outer=%.3f" % [inner_z, outer_z])
		return
	_ok("2 bumps + flat/banked 180 curves outer_z=%.3f" % outer_z)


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
		if ca.course_out_count != cb.course_out_count or ca.lane != cb.lane or ca.sector != cb.sector:
			_fail("determinism course-out/lane/sector diverged on car %d" % i)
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

	print("  stock peak=%.2f finish=%.2f battery=%.2f course_out=%d jumps=%d" % [
		stock.cars[0].peak_speed, stock.cars[0].finish_time, stock.cars[0].battery, stock.cars[0].course_out_count, stock.cars[0].jump_count
	])
	print("  veloce peak=%.2f finish=%.2f battery=%.2f course_out=%d jumps=%d" % [
		speed.cars[0].peak_speed, speed.cars[0].finish_time, speed.cars[0].battery, speed.cars[0].course_out_count, speed.cars[0].jump_count
	])
	print("  stabile peak=%.2f finish=%.2f battery=%.2f course_out=%d jumps=%d" % [
		stable.cars[0].peak_speed, stable.cars[0].finish_time, stable.cars[0].battery, stable.cars[0].course_out_count, stable.cars[0].jump_count
	])

	if speed.cars[0].peak_speed <= stock.cars[0].peak_speed + 0.4:
		_fail("high Vel setup should reach a higher peak speed than stock")
	else:
		_ok("high Vel peak speed higher")

	if not stock.cars[0].finished:
		_fail("stock setup should finish 3 giri / 12 settori")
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


func _check_lane_changer_and_sectors() -> void:
	var catalog := _catalog()
	var setup: CarSetup = catalog.assemble_setup(catalog.stock_loadout())
	var sim: RaceSim = _fresh_sim(setup, 11)
	sim.cars[0].lane = 0
	sim.cars[0].lateral = sim.track.lane_center(0)
	sim.cars[0].lane_change_from = 0
	sim.cars[0].lane_change_to = 0
	var start_lane: int = 0
	if sim.cars[0].sector != 1 or sim.cars[0].lap != 0:
		_fail("race should start at Giro 0 / Settore 1")
		return
	var expected: Array[int] = [3, 2, 1, 0]
	var change_idx := 0
	var first_wrap_sector := -1
	var lanes_driven: Dictionary = {start_lane: true}
	for _i in 60 * 90:
		var prev_sector: int = sim.cars[0].sector
		var prev_lane: int = sim.cars[0].lane
		sim.step()
		var car: CarState = sim.cars[0]
		lanes_driven[car.lane] = true
		if car.lane != prev_lane and not car.lane_changing:
			if change_idx < expected.size() and car.lane != expected[change_idx]:
				_fail("lane changer should follow 0->3->2->1->0, got %d after %d" % [car.lane, prev_lane])
				return
			change_idx += 1
		if first_wrap_sector < 0 and car.sector != prev_sector:
			first_wrap_sector = car.sector
		if car.lap >= 1:
			break
	if change_idx < 4:
		_fail("car should complete 4 lane-changer shifts in one Giro, saw %d" % change_idx)
		return
	if first_wrap_sector != 2:
		_fail("first start/finish crossing should advance to Settore 2, got %d" % first_wrap_sector)
		return
	if sim.cars[0].lap < 1:
		_fail("four sectors should complete 1 Giro, lap=%d sector=%d" % [sim.cars[0].lap, sim.cars[0].sector])
		return
	if lanes_driven.size() < 4:
		_fail("car should drive all 4 lanes in one Giro, saw %d" % lanes_driven.size())
		return
	if sim.cars[0].lane != start_lane:
		_fail("after 4 lane changes the car should return to the start lane")
		return
	_ok("lane changer 0-3-2-1-0 and 4 settori = 1 Giro")


func _check_planted_and_hop() -> void:
	var catalog := _catalog()
	var stock: RaceSim = _run_single(catalog.assemble_setup(catalog.stock_loadout()), 21)
	var v2: RaceSim = _run_single(catalog.assemble_setup(_speed_loadout("v2")), 21)
	var v3: RaceSim = _fresh_sim(catalog.assemble_setup(_speed_loadout("v3")), 21)
	print("  planted stock jumps=%d v2 jumps=%d" % [stock.cars[0].jump_count, v2.cars[0].jump_count])
	if stock.cars[0].jump_count > 0:
		_fail("stock setup should stay planted, jumps=%d" % stock.cars[0].jump_count)
		return
	if v2.cars[0].jump_count > 0:
		_fail("V2 setup should stay planted, jumps=%d" % v2.cars[0].jump_count)
		return
	_ok("Stock and V2 stay planted")

	var car: CarState = v3.cars[0]
	car.lane = 0
	car.lateral = v3.track.lane_center(0)
	car.s = maxf(v3.track.climb_crest_s - 0.22, 0.0)
	car.speed = 8.6
	car.battery = 1.0
	car.position = v3.track.car_world_position(car.s, car.lane, car.lateral)
	car.surface_z = car.position.z
	var saw_air := false
	var max_gap := 0.0
	var min_stab := 1.0
	var vz_takeoff := 0.0
	var air_ticks := 0
	for _i in 180:
		v3.step()
		car = v3.cars[0]
		if car.airborne:
			if not saw_air:
				vz_takeoff = car.flight_vz0
			saw_air = true
			air_ticks += 1
			max_gap = maxf(max_gap, car.position.z - car.surface_z)
			min_stab = minf(min_stab, car.stability)
		elif saw_air:
			break
	if not saw_air:
		_fail("V3 car should hop at the lane-changer crest")
		return
	if vz_takeoff <= 0.02:
		_fail("takeoff should keep upward velocity, vz=%.3f" % vz_takeoff)
		return
	if max_gap < 0.02:
		_fail("airborne car should separate from the track/shadow, gap=%.3f" % max_gap)
		return
	if air_ticks > 28:
		_fail("hop should stay short and snappy, air_ticks=%d" % air_ticks)
		return
	if min_stab >= 0.98:
		_fail("stability should drop while airborne, min=%.3f" % min_stab)
		return
	_ok("V3 snappy hop vz=%.3f gap=%.3f ticks=%d" % [vz_takeoff, max_gap, air_ticks])


func _check_banked_curve_stability() -> void:
	var catalog := _catalog()
	var setup: CarSetup = catalog.assemble_setup(catalog.stock_loadout())
	var track: RaceTrack = catalog.build_track(Catalog.DEFAULT_TRACK_ID)
	var flat_s: float = (track.flat_curve_s0 + track.flat_curve_s1) * 0.5
	var bank_s: float = (track.banked_curve_s0 + track.banked_curve_s1) * 0.5
	var flat_sim: RaceSim = _fresh_sim(setup, 3)
	flat_sim.cars[0].s = flat_s
	flat_sim.cars[0].speed = 9.4
	flat_sim.cars[0].stability = 1.0
	for _i in 40:
		flat_sim.cars[0].s = flat_s
		flat_sim.cars[0].speed = 9.4
		flat_sim.step()
	var bank_sim: RaceSim = _fresh_sim(catalog.assemble_setup(catalog.stock_loadout()), 3)
	bank_sim.cars[0].s = bank_s
	bank_sim.cars[0].speed = 9.4
	bank_sim.cars[0].stability = 1.0
	for _i in 40:
		bank_sim.cars[0].s = bank_s
		bank_sim.cars[0].speed = 9.4
		bank_sim.step()
	if bank_sim.cars[0].stability < flat_sim.cars[0].stability + 0.02:
		_fail("banked parabolica should hold stability better than the flat curve, bank=%.3f flat=%.3f" % [
			bank_sim.cars[0].stability, flat_sim.cars[0].stability
		])
		return
	_ok("banked curve stability %.3f vs flat %.3f" % [bank_sim.cars[0].stability, flat_sim.cars[0].stability])


func _check_stability_recovery() -> void:
	var catalog := _catalog()
	var sim: RaceSim = _fresh_sim(catalog.assemble_setup(catalog.stock_loadout()), 8)
	var car: CarState = sim.cars[0]
	# Leave the car on the start straight after a drained stability event.
	car.s = 6.4
	car.speed = 2.4
	car.stability = 0.42
	car.was_critical = true
	car.stability_pause = RaceSim.STABILITY_PAUSE
	car.on_curve = false
	var pause_ticks := 0
	var recovered_at := -1
	for i in 90:
		var before: float = sim.cars[0].stability
		sim.step()
		if sim.cars[0].stability_pause > 0.0:
			pause_ticks += 1
			if sim.cars[0].stability > before + 0.02:
				_fail("stability should wait during the 0.35s pause")
				return
		elif recovered_at < 0 and sim.cars[0].stability >= 0.98:
			recovered_at = i
			break
	if pause_ticks < 18 or pause_ticks > 26:
		_fail("stability pause should last about 0.35s, ticks=%d" % pause_ticks)
		return
	if recovered_at < 0:
		_fail("stability should refill rapidly after the pause, stab=%.3f" % sim.cars[0].stability)
		return
	if recovered_at - pause_ticks > 24:
		_fail("stability refill should be rapid, extra ticks=%d" % (recovered_at - pause_ticks))
		return
	_ok("stability pause ticks=%d refill by tick=%d" % [pause_ticks, recovered_at])


func _check_layout_physics() -> void:
	var catalog := _catalog()
	var rwd_loadout: Dictionary = catalog.stock_loadout()
	rwd_loadout["layout"] = "posteriore_rwd"
	var awd_loadout: Dictionary = catalog.stock_loadout()
	awd_loadout["layout"] = "anteriore_4wd"
	var rwd: RaceSim = _run_single(catalog.assemble_setup(rwd_loadout), 14)
	var awd: RaceSim = _run_single(catalog.assemble_setup(awd_loadout), 14)
	print("  rwd peak=%.2f jumps=%d  awd peak=%.2f jumps=%d" % [
		rwd.cars[0].peak_speed, rwd.cars[0].jump_count, awd.cars[0].peak_speed, awd.cars[0].jump_count
	])
	if rwd.cars[0].peak_speed + 0.02 < awd.cars[0].peak_speed:
		_fail("Posteriore RWD should keep a slight top-speed advantage")
		return
	var rwd_setup: CarSetup = catalog.assemble_setup(rwd_loadout)
	var awd_setup: CarSetup = catalog.assemble_setup(awd_loadout)
	var rwd_sim: RaceSim = _fresh_sim(rwd_setup, 1)
	var awd_sim: RaceSim = _fresh_sim(awd_setup, 1)
	if rwd_sim.g_eff(rwd_sim.cars[0]) >= awd_sim.g_eff(awd_sim.cars[0]):
		_fail("front-weight 4WD should raise effective gravity versus rear RWD")
		return
	_ok("layout physics RWD peak=%.2f AWD g=%.2f" % [rwd.cars[0].peak_speed, awd_sim.g_eff(awd_sim.cars[0])])


func _check_lateral_landing_course_out() -> void:
	var catalog := _catalog()
	var sim: RaceSim = _fresh_sim(catalog.assemble_setup(catalog.stock_loadout()), 5)
	var car: CarState = sim.cars[0]
	var s_takeoff: float = sim.track.descent_crest_s + 0.35
	var smp: TrackSample = sim.track.sample(s_takeoff)
	car.s = s_takeoff
	car.lane = sim.track.player_lane
	car.lateral = sim.track.lane_center(car.lane)
	car.speed = 8.6
	car.airborne = true
	car.flight_time = 0.0
	car.flight_vs = 8.6
	car.flight_vz0 = 1.15
	car.flight_vz = 1.15
	car.flight_z0 = smp.position.z + 0.02
	car.flight_origin = Vector2(smp.position.x, smp.position.y) + Vector2(-smp.tangent.y, smp.tangent.x) * car.lateral
	car.flight_tangent = smp.tangent
	car.flight_s0 = s_takeoff
	car.position = Vector3(car.flight_origin.x, car.flight_origin.y, car.flight_z0)
	var course_before: int = car.course_out_count
	for _i in 90:
		sim.step()
		if sim.cars[0].course_out or (not sim.cars[0].airborne and _i > 2):
			if not sim.cars[0].airborne:
				break
	car = sim.cars[0]
	if car.course_out_count <= course_before and not car.course_out:
		_fail("straight flight into the curve should course-out beyond the rail, lateral=%.3f" % car.lateral)
		return
	_ok("lateral landing check course-out count=%d" % car.course_out_count)


func _check_course_out_standstill_recovery() -> void:
	var catalog := _catalog()
	var reckless_loadout: Dictionary = catalog.stock_loadout()
	reckless_loadout["motore"] = "estrema"
	reckless_loadout["rapporti"] = "estrema"
	reckless_loadout["batteria"] = "estrema"
	reckless_loadout["trasmissione"] = "estrema"
	var sim: RaceSim = _fresh_sim(catalog.assemble_setup(reckless_loadout), 99)
	var found := false
	for _i in 60 * 90:
		sim.step()
		if sim.cars[0].course_out:
			found = true
			break
	if not found:
		_fail("could not trigger course-out for recovery check")
		return
	var exit_s: float = sim.cars[0].s
	var penalty_ticks := 0
	while sim.cars[0].course_out and penalty_ticks < 80:
		if absf(sim.cars[0].speed) > 0.001:
			_fail("course-out penalty should hold the car at standstill")
			return
		if absf(sim.cars[0].s - exit_s) > 0.0001:
			_fail("course-out should pause at the exact exit s")
			return
		sim.step()
		penalty_ticks += 1
	if penalty_ticks < 58 or penalty_ticks > 62:
		_fail("course-out penalty should last 1.0s, ticks=%d" % penalty_ticks)
		return
	if sim.cars[0].course_out:
		_fail("car should resume after the 1s penalty")
		return
	if absf(sim.cars[0].speed) > 0.001:
		_fail("car should resume from standstill, speed=%.3f" % sim.cars[0].speed)
		return
	if absf(sim.cars[0].s - exit_s) > 0.0001:
		_fail("car should resume at the exit point")
		return
	if sim.cars[0].stability < 0.7:
		_fail("stability should be restored after recovery, got %.2f" % sim.cars[0].stability)
		return
	_ok("1.0s standstill recovery at exit s=%.3f ticks=%d" % [exit_s, penalty_ticks])


func _check_four_car_race() -> void:
	var catalog := _catalog()
	var rng := SeededRng.new(77)
	var setups: Array[CarSetup] = [catalog.assemble_setup(catalog.stock_loadout())]
	setups[0].color_hex = "#d62828"
	var colors: Array[String] = ["#1d4ed8", "#16a34a", "#eab308"]
	for i in 3:
		setups.append(catalog.assemble_ai_setup(rng, colors[i], "AI%d" % i, "ai_%d" % i))
	var catalog_track: RaceTrack = catalog.build_track(Catalog.DEFAULT_TRACK_ID)
	var start_config := RaceConfig.new()
	start_config.track_id = catalog_track.id
	start_config.seed = 77
	start_config.player_lane = catalog_track.player_lane
	start_config.setups = setups
	var start_sim := RaceSim.new()
	start_sim.start(start_config, catalog_track)
	var start_lanes: Dictionary = {}
	for car in start_sim.cars:
		start_lanes[car.lane] = true
	if start_lanes.size() != 4:
		_fail("4 cars should start on 4 distinct lanes, unique=%d" % start_lanes.size())
		return
	var sim: RaceSim = _run_race(setups, 77, 1200)
	if sim.cars.size() != 4:
		_fail("expected 4 cars, got %d" % sim.cars.size())
		return
	var hexes: Dictionary = {}
	var changed := 0
	var layouts_seen: Dictionary = {}
	for i in sim.cars.size():
		var car: CarState = sim.cars[i]
		hexes[car.setup.color_hex] = true
		layouts_seen[car.setup.layout_id] = true
		if car.setup.part_ids.is_empty():
			_fail("AI/player setup missing part ids")
			return
		if car.lane != start_sim.cars[i].lane or car.sector > 1 or car.lap > 0:
			changed += 1
	if changed < 4:
		_fail("each of the 4 cars should change lane or advance a sector")
		return
	if hexes.size() != 4:
		_fail("4 cars should have distinct colors")
		return
	if layouts_seen.size() < 1:
		_fail("AI cars should receive a Tipo Telaio layout")
		return
	var rng_b := SeededRng.new(77)
	var setups_b: Array[CarSetup] = [catalog.assemble_setup(catalog.stock_loadout())]
	for i in 3:
		setups_b.append(catalog.assemble_ai_setup(rng_b, colors[i], "AI%d" % i, "ai_%d" % i))
	for i in 4:
		if str(setups[i].part_ids) != str(setups_b[i].part_ids) or setups[i].layout_id != setups_b[i].layout_id:
			_fail("AI random upgrades/layouts should be deterministic for a seed")
			return
	var rng_c := SeededRng.new(78)
	var other: CarSetup = catalog.assemble_ai_setup(rng_c, colors[0], "AI0", "ai_0")
	if other.part_ids.is_empty() or other.layout_id.is_empty():
		_fail("random AI loadout empty")
		return
	var positions: Dictionary = {}
	for car in sim.cars:
		positions[car.race_pos] = true
	if positions.size() != 4:
		_fail("live race positions should rank all 4 cars")
		return
	_ok("4-car race lanes/colors/positions/layouts seed=77 ticks=%d" % sim.tick)


func _check_presentation_scale_and_occlusion() -> void:
	var catalog := _catalog()
	var track: RaceTrack = catalog.build_track(Catalog.DEFAULT_TRACK_ID)
	var lane_span: float = IsoMath.lateral_iso_span(track.lane_width)
	var car_span: float = IsoMath.lateral_iso_span(SpriteFactory.visual_car_width())
	var ratio: float = car_span / maxf(lane_span, 0.001)
	if ratio < 0.68 or ratio > 0.90:
		_fail("car/lane visual ratio should sit like a Mini4WD, got %.3f" % ratio)
		return
	_ok("car/lane visual ratio=%.3f" % ratio)

	if TrackView.Z_GROUND_WALL_FAR >= TrackView.Z_CAR_GROUND:
		_fail("far spondina must draw behind the ground car")
		return
	if TrackView.Z_CAR_GROUND >= TrackView.Z_GROUND_WALL_NEAR:
		_fail("near spondina must draw in front of the ground car")
		return
	if TrackView.Z_CAR_GROUND >= TrackView.Z_BRIDGE:
		_fail("underpass car must draw behind the overpass deck")
		return
	if TrackView.Z_BRIDGE >= TrackView.Z_CAR_BRIDGE:
		_fail("car on the overpass must draw above the deck")
		return
	if TrackView.Z_CAR_BRIDGE >= TrackView.Z_BRIDGE_WALL_NEAR:
		_fail("near bridge rail must cover the car on the deck")
		return
	_ok("occlusion z bands: far rail < car < near rail < bridge < deck car")

	var view := TrackView.new()
	view.setup(track)
	root.add_child(view)
	if view.wall_chunk_count() < 20:
		_fail("expected split spondina chunks, got %d" % view.wall_chunk_count())
		view.queue_free()
		return
	var start_iso: Vector2 = IsoMath.world_to_iso(track.world_position(0.0, track.lane_center(track.player_lane)))
	view.update_occlusion(start_iso, false)
	var near_count := 0
	var far_count := 0
	for child in view.get_children():
		if child is TrackWallChunk and not (child as TrackWallChunk).elevated:
			var chunk := child as TrackWallChunk
			if chunk.z_index == TrackView.Z_GROUND_WALL_NEAR:
				near_count += 1
			elif chunk.z_index == TrackView.Z_GROUND_WALL_FAR:
				far_count += 1
	if near_count <= 0 or far_count <= 0:
		_fail("spondine should split into near and far chunks around the car")
		view.queue_free()
		return
	_ok("spondina chunks near=%d far=%d total=%d" % [near_count, far_count, view.wall_chunk_count()])
	view.queue_free()


func _check_hud_layout_and_minimap() -> void:
	var catalog := _catalog()
	var track: RaceTrack = catalog.build_track(Catalog.DEFAULT_TRACK_ID)
	var hud := RaceHud.new()
	root.add_child(hud)
	hud.bind_catalog(catalog, catalog.stock_loadout())
	hud.bind_track(track, Color.html("#d62828"))
	hud.set_layout_vertical(false)
	if hud.is_vertical_layout():
		_fail("HUD should enter horizontal layout")
		hud.queue_free()
		return
	var layout_btn: Button = hud.find_child("LayoutToggle", true, false) as Button
	if layout_btn == null or layout_btn.text != "HUD: Landscape":
		_fail("horizontal HUD toggle should read HUD: Landscape")
		hud.queue_free()
		return
	var telaio: OptionButton = hud.find_child("LayoutSelector", true, false) as OptionButton
	if telaio == null or telaio.item_count != 4:
		_fail("garage should expose 4 Tipo Telaio options")
		hud.queue_free()
		return
	hud.set_layout_vertical(true)
	if not hud.is_vertical_layout():
		_fail("HUD should enter vertical layout")
		hud.queue_free()
		return
	if layout_btn.text != "HUD: Portrait":
		_fail("vertical HUD toggle should read HUD: Portrait")
		hud.queue_free()
		return
	telaio = hud.find_child("LayoutSelector", true, false) as OptionButton
	if telaio == null or telaio.item_count != 4:
		_fail("vertical garage should keep the 4 Tipo Telaio options")
		hud.queue_free()
		return
	var minimap: RaceMinimap = hud.find_child("Minimap", true, false) as RaceMinimap
	if minimap == null:
		_fail("minimap missing from HUD")
		hud.queue_free()
		return
	var fake_cars: Array = [
		{"position": track.world_position(0.0, track.lane_center(0)), "color_hex": "#d62828"},
		{"position": track.world_position(0.2, track.lane_center(1)), "color_hex": "#1d4ed8"},
		{"position": track.world_position(0.4, track.lane_center(2)), "color_hex": "#16a34a"},
		{"position": track.world_position(0.6, track.lane_center(3)), "color_hex": "#eab308"},
	]
	minimap.set_cars(fake_cars)
	if minimap.dot_count() != 4:
		_fail("minimap should show 4 car dots, got %d" % minimap.dot_count())
		hud.queue_free()
		return
	var snap := {
		"time": 1.0,
		"sectors_per_lap": 4,
		"cars": [
			{
				"lap": 0,
				"sector": 2,
				"race_pos": 1,
				"speed": 4.2,
				"battery": 0.9,
				"stability": 0.8,
				"finished": false,
				"course_out": false,
				"airborne": false,
				"landing": false,
				"on_underpass": false,
				"on_bridge": false,
				"on_lane_changer": false,
				"on_bump": false,
				"on_banked": false,
				"position": track.world_position(1.0, track.lane_center(1)),
				"color_hex": "#d62828",
			},
			fake_cars[1],
			fake_cars[2],
			fake_cars[3],
		],
	}
	hud.update_from_snapshot(snap, 0, track.laps, 0.0)
	var menu_btn: Button = hud.find_child("MenuButton", true, false) as Button
	if menu_btn == null:
		_fail("garage HUD should expose a Menu / Cambia Auto/Pista button")
		hud.queue_free()
		return
	var audio_btn: Button = hud.find_child("AudioToggle", true, false) as Button
	if audio_btn == null:
		_fail("HUD should expose an Audio On/Off toggle in both layouts")
		hud.queue_free()
		return
	hud.set_layout_vertical(false)
	audio_btn = hud.find_child("AudioToggle", true, false) as Button
	if audio_btn == null:
		_fail("horizontal HUD should keep the Audio toggle")
		hud.queue_free()
		return
	_ok("HUD horizontal/vertical toggle, Tipo Telaio, settore/pos, 4-car minimap and Audio toggle")
	hud.queue_free()


func _check_car_catalog() -> void:
	var catalog := _catalog()
	if catalog.cars.size() != 9:
		_fail("expected 9 menu cars, got %d" % catalog.cars.size())
		return
	var expected: Array[Dictionary] = [
		{"id": "aero_formula_01", "file": "aero_formula_01.jpg", "layout": "posteriore_4wd", "motore": "posteriore"},
		{"id": "gt_coupe_02", "file": "gt_coupe_02.jpg", "layout": "posteriore_rwd", "motore": "posteriore"},
		{"id": "buggy_rally_03", "file": "buggy_rally_03.jpg", "layout": "posteriore_4wd", "motore": "posteriore"},
		{"id": "fm01_vipera_fm", "file": "fm01_vipera_fm.png", "layout": "anteriore_4wd", "motore": "anteriore"},
		{"id": "fm02_sharknose_fm", "file": "fm02_sharknose_fm.png", "layout": "anteriore_fwd", "motore": "anteriore"},
		{"id": "fm03_baja_truck_fm", "file": "fm03_baja_truck_fm.png", "layout": "anteriore_4wd", "motore": "anteriore"},
		{"id": "re01_lemans_proto", "file": "re01_lemans_proto.png", "layout": "posteriore_4wd", "motore": "posteriore"},
		{"id": "re02_cyber_wedge", "file": "re02_cyber_wedge.png", "layout": "posteriore_rwd", "motore": "posteriore"},
		{"id": "re03_kturb_hatch", "file": "re03_kturb_hatch.png", "layout": "posteriore_4wd", "motore": "posteriore"},
	]
	var seen: Dictionary = {}
	for spec in expected:
		var car_id: String = str(spec["id"])
		var car: Dictionary = catalog.get_car(car_id)
		if str(car.get("id", "")) != car_id:
			_fail("missing car catalog entry %s" % car_id)
			return
		if str(car.get("nome", "")).is_empty() or str(car.get("categoria", "")).is_empty():
			_fail("car %s missing display name or category" % car_id)
			return
		if str(car.get("motore", "")) != str(spec["motore"]):
			_fail("car %s engine category mismatch" % car_id)
			return
		var layout_id: String = catalog.default_layout_for_car(car_id)
		if layout_id != str(spec["layout"]):
			_fail("car %s default layout should be %s, got %s" % [car_id, spec["layout"], layout_id])
			return
		if not catalog.layouts_by_id.has(layout_id):
			_fail("car %s default layout %s is not a valid Tipo Telaio" % [car_id, layout_id])
			return
		var prefix: String = "anteriore_" if str(spec["motore"]) == "anteriore" else "posteriore_"
		if not layout_id.begins_with(prefix):
			_fail("car %s default layout %s does not match %s" % [car_id, layout_id, spec["motore"]])
			return
		var image_path: String = catalog.car_image_path(car_id)
		if not image_path.ends_with(str(spec["file"])):
			_fail("car %s image path mismatch: %s" % [car_id, image_path])
			return
		if not FileAccess.file_exists(image_path):
			_fail("missing HD car image %s" % image_path)
			return
		var tex: Texture2D = UiChrome.load_menu_texture(image_path)
		if tex == null or tex.get_width() < 512 or tex.get_height() < 512:
			_fail("HD car image %s should load as a menu texture" % image_path)
			return
		var loadout: Dictionary = catalog.loadout_for_car(car_id)
		if str(loadout.get("layout", "")) != layout_id:
			_fail("garage loadout for %s should preselect %s" % [car_id, layout_id])
			return
		seen[car_id] = true
	if seen.size() != 9:
		_fail("car catalog uniqueness failed")
		return
	_ok("9-car catalog images and default Tipo Telaio layouts")


func _check_track_menu_catalog() -> void:
	var catalog := _catalog()
	if catalog.track_menu.size() != 16:
		_fail("expected oval + 3 regression + 12 arcade track slots, got %d" % catalog.track_menu.size())
		return
	var expected_names := {
		"circuito_4corsie": "Mini4WD Oval — Block 5",
		"pista_01_facile": "Track 01 — Easy",
		"pista_02_media": "Track 02 — Medium",
		"pista_03_difficile": "Track 03 — Hard",
	}
	for track_id in expected_names.keys():
		var entry: Dictionary = catalog.get_track_entry(str(track_id))
		if str(entry.get("id", "")) != str(track_id):
			_fail("missing track catalog entry %s" % track_id)
			return
		if str(entry.get("nome", "")) != str(expected_names[track_id]):
			_fail("track %s display name mismatch" % track_id)
			return
		if not catalog.is_track_playable(str(track_id)):
			_fail("%s must be playable" % track_id)
			return
		var path: String = str(entry.get("data_path", ""))
		if not FileAccess.file_exists(path):
			_fail("missing track JSON %s" % path)
			return
		var bg_path: String = catalog.track_background_path(str(track_id))
		if not FileAccess.file_exists(bg_path):
			_fail("missing track background %s for %s" % [bg_path, track_id])
			return
	var oval: Dictionary = catalog.get_track_entry("circuito_4corsie")
	var specs: Variant = oval.get("specs", [])
	if typeof(specs) != TYPE_ARRAY:
		_fail("oval specs missing")
		return
	var spec_text := str(specs)
	for needed in ["4 lanes", "Lane Changer", "2 Bumps", "1 Banked Curve"]:
		if spec_text.find(needed) < 0:
			_fail("oval specs should include %s" % needed)
			return
	if catalog.playable_track_ids().size() != 16:
		_fail("oval, 3 regression tracks and 12 arcade tracks should be playable")
		return
	if catalog.arcade_track_ids().size() != 12:
		_fail("expected 12 arcade tracks, got %d" % catalog.arcade_track_ids().size())
		return
	_ok("track catalog: reference oval + 12 arcade location tracks")


func _check_all_playable_tracks() -> void:
	var catalog := _catalog()
	var expected := {
		"circuito_4corsie": {"segments": 4, "length": 41.65, "bumps": 2},
		"pista_01_facile": {"segments": 8, "length": 63.587, "bumps": 2},
		"pista_02_media": {"segments": 16, "length": 67.185, "bumps": 2},
		"pista_03_difficile": {"segments": 12, "length": 44.632, "bumps": 3},
	}
	for track_id in expected.keys():
		var spec: Dictionary = expected[track_id]
		var track: RaceTrack = catalog.build_track(str(track_id))
		if track.id != str(track_id):
			_fail("build_track(%s) loaded id %s" % [track_id, track.id])
			return
		if track.lane_count != 4:
			_fail("%s must have 4 lanes" % track_id)
			return
		if track.segments.size() != int(spec["segments"]):
			_fail("%s expected %d segments, got %d" % [track_id, int(spec["segments"]), track.segments.size()])
			return
		if absf(track.total_length - float(spec["length"])) > 0.05:
			_fail("%s length %.3f != %.3f" % [track_id, track.total_length, float(spec["length"])])
			return
		if track.bumps.size() != int(spec["bumps"]):
			_fail("%s expected %d bumps, got %d" % [track_id, int(spec["bumps"]), track.bumps.size()])
			return
		var start: TrackSample = track.sample(0.0)
		var end: TrackSample = track.sample(track.total_length)
		var gap: float = start.position.distance_to(end.position)
		if gap > 0.08:
			_fail("%s is not closed, gap=%.4f" % [track_id, gap])
			return
		if not track.has_crossover:
			_fail("%s missing lane-changer crossover" % track_id)
			return
		var view := TrackView.new()
		view.setup(track)
		root.add_child(view)
		if view.wall_chunk_count() < 8:
			_fail("%s renderer produced too few wall chunks" % track_id)
			view.queue_free()
			return
		view.queue_free()
		var minimap := RaceMinimap.new()
		root.add_child(minimap)
		minimap.setup(track)
		minimap.queue_free()
		var setup: CarSetup = catalog.assemble_setup(catalog.stock_loadout())
		var config := RaceConfig.new()
		config.track_id = track.id
		config.seed = 21
		config.player_lane = track.player_lane
		config.setups = [setup]
		var sim := RaceSim.new()
		sim.start(config, track)
		sim.step()
		if sim.cars.is_empty() or sim.tick != 1:
			_fail("%s simulation tick failed" % track_id)
			return
		var snap: Dictionary = sim.snapshot()
		if snap.is_empty() or not snap.has("cars"):
			_fail("%s snapshot missing after tick" % track_id)
			return
	_ok("all 4 tracks load, close, render, and simulate one tick")
	for track_id in catalog.arcade_track_ids():
		var track: RaceTrack = catalog.build_track(track_id)
		if track.id != track_id:
			_fail("build_track(%s) loaded id %s" % [track_id, track.id])
			return
		if track.lane_count != 4:
			_fail("%s must have 4 lanes" % track_id)
			return
		var start: TrackSample = track.sample(0.0)
		var end: TrackSample = track.sample(track.total_length)
		if start.position.distance_to(end.position) > 0.12:
			_fail("%s is not closed" % track_id)
			return
		if not track.has_crossover:
			_fail("%s missing lane-changer crossover" % track_id)
			return
		var setup: CarSetup = catalog.assemble_setup(catalog.stock_loadout())
		var config := RaceConfig.new()
		config.track_id = track.id
		config.seed = 21
		config.player_lane = track.player_lane
		config.setups = [setup]
		var sim := RaceSim.new()
		sim.start(config, track)
		sim.step()
		if sim.cars.is_empty() or sim.tick != 1:
			_fail("%s simulation tick failed" % track_id)
			return
	_ok("12 arcade tracks load, close, and simulate one tick")


func _check_selection_menus() -> void:
	var catalog := _catalog()
	var cars := CarSelectMenu.new()
	root.add_child(cars)
	cars.bind_catalog(catalog, catalog.default_car_id, "arcade")
	cars.set_layout_vertical(false)
	var title: Label = cars.find_child("Title", true, false) as Label
	if title == null or title.text != "Select Car":
		_fail("car select should be titled Select Car")
		cars.queue_free()
		return
	var subtitle: Label = cars.find_child("CarSelectSubtitle", true, false) as Label
	if subtitle == null or subtitle.text.find("9 HD cars") < 0:
		_fail("car select subtitle should mention 9 HD cars")
		cars.queue_free()
		return
	if cars.find_child("CarHd", true, false) == null:
		_fail("car select should show the HD showcase")
		cars.queue_free()
		return
	if cars.find_child("ArrowLeft", true, false) == null or cars.find_child("ArrowRight", true, false) == null:
		_fail("car select should expose left/right arrows")
		cars.queue_free()
		return
	if cars.find_child("StatBars", true, false) == null:
		_fail("car select should show the 5 stat bars")
		cars.queue_free()
		return
	if cars.find_child("AudioToggle", true, false) == null:
		_fail("car select should expose an Audio On/Off toggle")
		cars.queue_free()
		return
	var confirm_car: Button = cars.find_child("ConfirmCar", true, false) as Button
	if confirm_car == null or confirm_car.text != "GO TO WORKSHOP":
		_fail("arcade car select should send the player to the Workshop")
		cars.queue_free()
		return
	var start_id: String = cars.selected_car_id
	cars.call("_cycle", 1)
	if cars.selected_car_id == start_id:
		_fail("right arrow should cycle to the next car")
		cars.queue_free()
		return
	cars.bind_catalog(catalog, catalog.default_car_id, "career")
	confirm_car = cars.find_child("ConfirmCar", true, false) as Button
	if confirm_car == null or confirm_car.text != "CONFIRM CAR":
		_fail("career car select should use CONFIRM CAR")
		cars.queue_free()
		return
	cars.set_layout_vertical(true)
	if not cars.is_vertical_layout():
		_fail("car select should enter vertical layout")
		cars.queue_free()
		return
	cars.queue_free()

	var tracks := TrackSelectMenu.new()
	root.add_child(tracks)
	tracks.bind_catalog(catalog, catalog.arcade_track_ids()[0])
	tracks.set_layout_vertical(false)
	var track_title: Label = tracks.find_child("Title", true, false) as Label
	if track_title == null or track_title.text != "Select Track":
		_fail("track select should be titled Select Track")
		tracks.queue_free()
		return
	if tracks.find_child("TrackPreview", true, false) == null:
		_fail("track select should draw a top-down preview")
		tracks.queue_free()
		return
	if tracks.find_child("LocationName", true, false) == null:
		_fail("track select should expose location tabs")
		tracks.queue_free()
		return
	tracks.call("_select_location", "school")
	if tracks.selected_location_id != "school":
		_fail("School tab should select the School location")
		tracks.queue_free()
		return
	if tracks.find_child("TrackCard_04_scuola_g1_esse_del_cortile", true, false) == null:
		_fail("School list should show Courtyard Esses")
		tracks.queue_free()
		return
	var confirm: Button = tracks.find_child("ConfirmTrack", true, false) as Button
	if confirm == null or confirm.text != "CONFIRM TRACK":
		_fail("track select should confirm the selected track")
		tracks.queue_free()
		return
	if tracks.find_child("AudioToggle", true, false) == null:
		_fail("track select should expose an Audio On/Off toggle")
		tracks.queue_free()
		return
	tracks.set_layout_vertical(true)
	if not tracks.is_vertical_layout():
		_fail("track select should enter vertical layout")
		tracks.queue_free()
		return
	_ok("English car select and arcade track select, 9 cars, 12 tracks, dual layout")
	tracks.queue_free()


func _png_size(path: String) -> Vector2i:
	var tex: Texture2D = UiChrome.load_menu_texture(path)
	if tex == null:
		return Vector2i.ZERO
	return Vector2i(tex.get_width(), tex.get_height())


func _check_block7_assets_and_presentation() -> void:
	var catalog := _catalog()
	var iso_ok := 0
	var mini_ok := 0
	for car_id in catalog.car_ids():
		var iso_path: String = catalog.car_iso_sheet_path(car_id)
		var mini_path: String = catalog.car_minimap_sheet_path(car_id)
		if not FileAccess.file_exists(iso_path):
			_fail("missing iso sheet %s" % iso_path)
			return
		if not FileAccess.file_exists(mini_path):
			_fail("missing minimap sheet %s" % mini_path)
			return
		var iso_size: Vector2i = _png_size(iso_path)
		var mini_size: Vector2i = _png_size(mini_path)
		if iso_size != Vector2i(1536, 48):
			_fail("iso sheet %s should be 1536x48, got %s" % [iso_path, iso_size])
			return
		if mini_size != Vector2i(768, 48):
			_fail("minimap sheet %s should be 768x48, got %s" % [mini_path, mini_size])
			return
		var iso_frames: Array[Texture2D] = SpriteFactory.load_iso_frames(car_id)
		var mini_frames: Array[Texture2D] = SpriteFactory.load_minimap_frames(car_id)
		if iso_frames.size() != 32:
			_fail("car %s should slice into 32 isometric frames, got %d" % [car_id, iso_frames.size()])
			return
		if mini_frames.size() != 16:
			_fail("car %s minimap should slice into 16 directional frames, got %d" % [car_id, mini_frames.size()])
			return
		iso_ok += 1
		mini_ok += 1
	if iso_ok != 9 or mini_ok != 9:
		_fail("expected 9 iso and 9 minimap sheets, got %d/%d" % [iso_ok, mini_ok])
		return
	_ok("9 iso sheets load as 32-dir 1536x48 atlases; minimap stays 16-dir 768x48")

	var expected_bg := {
		"circuito_4corsie": "bg_00_garage.png",
		"pista_01_facile": "bg_01_soggiorno.png",
		"pista_02_media": "bg_02_basket.png",
		"pista_03_difficile": "bg_03_scuola.png",
	}
	for track_id in expected_bg.keys():
		var bg_path: String = catalog.track_background_path(str(track_id))
		if not bg_path.ends_with(str(expected_bg[track_id])):
			_fail("track %s background mismatch: %s" % [track_id, bg_path])
			return
		if not FileAccess.file_exists(bg_path):
			_fail("missing background %s" % bg_path)
			return
		var bg_size: Vector2i = _png_size(bg_path)
		if bg_size != Vector2i(512, 512):
			_fail("background %s should be 512x512, got %s" % [bg_path, bg_size])
			return
	_ok("4 seamless 512x512 track backgrounds mapped to the playable circuits")

	var audio_files: Array[String] = [
		"menu_garage_dmg.ogg",
		"race_track_dmg.ogg",
		"results_victory_dmg.ogg",
		"overworld_dmg.ogg",
		"sfx_jump_dmg.ogg",
		"sfx_landing_dmg.ogg",
		"sfx_landing_dmg.wav",
		"sfx_rollers_loop_dmg.ogg",
		"sfx_rollers_loop_dmg.wav",
		"sfx_drift_dmg.ogg",
		"sfx_crash_dmg.ogg",
	]
	for file_name in audio_files:
		var audio_path: String = Catalog.AUDIO_DIR + file_name
		if not FileAccess.file_exists(audio_path):
			_fail("missing audio file %s" % audio_path)
			return
	_ok("DMG-01 audio package: 4 BGM + rollers/landing SFX")

	if SpriteFactory.minimap_heading_to_frame(0.0) != 0:
		_fail("minimap frame 0 should face East")
		return
	if SpriteFactory.minimap_heading_to_frame(PI * 0.5) != 12:
		_fail("minimap north heading should use the clockwise north frame")
		return
	if SpriteFactory.screen_heading_to_frame(0.0) != 0:
		_fail("iso frame 0 should face world +X")
		return
	if SpriteFactory.screen_heading_to_frame(PI * 0.5) != 8:
		_fail("iso frame 8 should face world +Y")
		return
	if SpriteFactory.screen_heading_to_frame(PI) != 16:
		_fail("iso frame 16 should face world -X")
		return
	if SpriteFactory.screen_heading_to_frame(PI * 1.5) != 24:
		_fail("iso frame 24 should face world -Y")
		return
	_ok("32-dir world-yaw iso frames and 16-dir minimap East/North selection")

	var floor := TrackFloorView.new()
	root.add_child(floor)
	var floor_tex: Texture2D = UiChrome.load_menu_texture(catalog.track_background_path("circuito_4corsie"))
	if floor_tex == null:
		_fail("garage floor texture should load")
		floor.queue_free()
		return
	floor.setup(floor_tex)
	var cam := Camera2D.new()
	root.add_child(cam)
	cam.zoom = Vector2(4.85, 4.85)
	cam.position = Vector2(120, 80)
	floor.cover_camera(cam)
	var sprite: Sprite2D = floor.get_node_or_null("FloorSprite") as Sprite2D
	if sprite == null or not sprite.region_enabled:
		_fail("floor should use a repeating region sprite")
		cam.queue_free()
		floor.queue_free()
		return
	if sprite.texture_repeat != CanvasItem.TEXTURE_REPEAT_ENABLED:
		_fail("floor texture repeat should be enabled")
		cam.queue_free()
		floor.queue_free()
		return
	if sprite.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
		_fail("floor should use nearest filtering")
		cam.queue_free()
		floor.queue_free()
		return
	if sprite.region_rect.size.x < 512.0 or sprite.region_rect.size.y < 512.0:
		_fail("floor region should cover the camera view")
		cam.queue_free()
		floor.queue_free()
		return
	_ok("world-anchored repeating floor covers the race camera")
	cam.queue_free()
	floor.queue_free()

	var expected_props := {
		"circuito_4corsie": ["garage_workbench.png", "garage_toolbox.png", "garage_tires.png", "garage_oil_cans.png"],
		"pista_01_facile": ["soggiorno_sofa.png", "soggiorno_table.png", "soggiorno_plant.png", "soggiorno_lamp.png"],
		"pista_02_media": ["basket_bench.png", "basket_balls.png", "basket_backpack.png", "basket_cone.png"],
		"pista_03_difficile": ["scuola_desk.png", "scuola_backpack.png", "scuola_cones.png", "scuola_lockers.png"],
	}
	var prop_files := 0
	for track_id in expected_props.keys():
		var paths: Array[String] = catalog.track_prop_paths(str(track_id))
		var names: Array = expected_props[track_id]
		if paths.size() != 4:
			_fail("%s should expose 4 off-track props, got %d" % [track_id, paths.size()])
			return
		for i in 4:
			var prop_path: String = paths[i]
			if not prop_path.ends_with(str(names[i])):
				_fail("%s prop %d mismatch: %s" % [track_id, i, prop_path])
				return
			if not FileAccess.file_exists(prop_path):
				_fail("missing prop %s" % prop_path)
				return
			var prop_tex: Texture2D = UiChrome.load_menu_texture(prop_path)
			if prop_tex == null or prop_tex.get_width() < 64 or prop_tex.get_height() < 64:
				_fail("prop %s should load as a transparent isometric texture" % prop_path)
				return
			prop_files += 1
		var track: RaceTrack = catalog.build_track(str(track_id))
		var props := TrackPropsView.new()
		root.add_child(props)
		props.setup(track, str(track_id), paths)
		if props.prop_count() != 4:
			_fail("%s should place 4 perimeter props, got %d" % [track_id, props.prop_count()])
			props.queue_free()
			return
		if props.min_prop_clearance() < 0.45:
			_fail("%s props too close to the outer rail, clearance=%.3f" % [track_id, props.min_prop_clearance()])
			props.queue_free()
			return
		for body in props.get_children():
			var prop_sprite: Sprite2D = body.get_node_or_null("Body") as Sprite2D
			if prop_sprite == null or prop_sprite.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
				_fail("%s prop should use nearest filtering" % track_id)
				props.queue_free()
				return
			if body.get_node_or_null("Shadow") == null:
				_fail("%s prop missing ground shadow" % track_id)
				props.queue_free()
				return
		props.queue_free()
	if prop_files != 16:
		_fail("expected 16 prop textures, got %d" % prop_files)
		return
	_ok("16 isometric off-track props load and sit outside all 4 circuits")


func _check_block8_hub_and_assets() -> void:
	var files: Array[Dictionary] = [
		{"path": "res://assets/menu_hub/bg_main_menu.png", "size": Vector2i(640, 360)},
		{"path": "res://assets/menu_hub/bg_garage_workshop.png", "size": Vector2i(640, 360)},
		{"path": "res://assets/menu_hub/bg_hobby_shop.png", "size": Vector2i(640, 360)},
		{"path": "res://assets/menu_hub/map_city.png", "size": Vector2i(640, 360)},
		{"path": "res://assets/menu_hub/pin_garage.png", "size": Vector2i(48, 48)},
		{"path": "res://assets/menu_hub/pin_soggiorno.png", "size": Vector2i(48, 48)},
		{"path": "res://assets/menu_hub/pin_basket.png", "size": Vector2i(48, 48)},
		{"path": "res://assets/menu_hub/pin_scuola.png", "size": Vector2i(48, 48)},
	]
	for spec in files:
		var path: String = str(spec["path"])
		if not FileAccess.file_exists(path):
			_fail("missing menu hub asset %s" % path)
			return
		var got: Vector2i = _png_size(path)
		if got != spec["size"]:
			_fail("%s should be %s, got %s" % [path, spec["size"], got])
			return
	_ok("8 menu hub backgrounds and pins match 640x360 / 48x48")

	var catalog := _catalog()
	var hub := MenuHub.new()
	root.add_child(hub)
	hub.bind_state(catalog, "", "", false, false, false)
	for button_name in ["CarsButton", "TracksButton", "RaceButton"]:
		if hub.find_child(button_name, true, false) == null:
			_fail("menu hub missing %s" % button_name)
			hub.queue_free()
			return
	if hub.find_child("AutoSetupToggle", true, false) != null:
		_fail("arcade hub should not expose the Auto-Setup toggle")
		hub.queue_free()
		return
	var race_btn: Button = hub.find_child("RaceButton", true, false) as Button
	var cars_btn: Button = hub.find_child("CarsButton", true, false) as Button
	var tracks_btn: Button = hub.find_child("TracksButton", true, false) as Button
	if cars_btn == null or cars_btn.text != "SELECT CAR":
		_fail("hub Select Car button missing")
		hub.queue_free()
		return
	if tracks_btn == null or tracks_btn.text != "SELECT TRACK":
		_fail("hub Select Track button missing")
		hub.queue_free()
		return
	if race_btn == null or race_btn.text != "START RACE":
		_fail("hub Start Race button missing")
		hub.queue_free()
		return
	if hub.find_child("ArcadeBands", true, false) == null:
		_fail("arcade hub should show 3 vertical bands")
		hub.queue_free()
		return
	if race_btn.disabled != true:
		_fail("Start Race should stay locked until car and track are confirmed")
		hub.queue_free()
		return
	var gara_image: TextureRect = race_btn.find_child("CardImage", true, false) as TextureRect
	if gara_image == null or gara_image.texture == null:
		_fail("hub Gara card should use card_gara.png")
		hub.queue_free()
		return
	if gara_image.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
		_fail("hub cards should use nearest filtering")
		hub.queue_free()
		return
	hub.set_layout_vertical(true)
	if not hub.is_vertical_layout():
		_fail("menu hub should enter vertical layout")
		hub.queue_free()
		return
	_ok("Arcade Hub exposes 3 bands, Auto-Setup and locked Start Race")
	hub.queue_free()

	var workshop := WorkshopMenu.new()
	root.add_child(workshop)
	workshop.bind_catalog(catalog, catalog.stock_loadout())
	if workshop.find_child("Title", true, false) == null:
		_fail("workshop title missing")
		workshop.queue_free()
		return
	var title: Label = workshop.find_child("Title", true, false) as Label
	if title == null or title.text != "Workshop":
		_fail("workshop should be titled Workshop")
		workshop.queue_free()
		return
	if workshop.find_child("LayoutSelector", true, false) == null:
		_fail("workshop should expose Chassis Type")
		workshop.queue_free()
		return
	if workshop.find_child("BodyToggle", true, false) == null:
		_fail("workshop should expose BODY ON/OFF")
		workshop.queue_free()
		return
	var confirm_setup: Button = workshop.find_child("ConfirmSetup", true, false) as Button
	if confirm_setup == null or confirm_setup.text != "CONFIRM SETUP":
		_fail("workshop should expose CONFIRM SETUP")
		workshop.queue_free()
		return
	_ok("Workshop loads the interactive garage configurator")
	workshop.queue_free()


func _check_block9_auto_setup() -> void:
	var catalog := _catalog()
	var report: Dictionary = AutoSetup.run_benchmark(catalog, "circuito_4corsie", 4, 21)
	var rows: Array = report.get("setups_tested", [])
	if rows.size() != 4:
		_fail("auto-setup should evaluate 4 setups, got %d" % rows.size())
		return
	var best: Dictionary = report.get("optimal_setup", {})
	if best.is_empty() or str(best.get("id", "")).is_empty():
		_fail("auto-setup should pick an optimal setup")
		return
	_ok("Auto-Setup benchmark scored %d setups, best=%s" % [rows.size(), str(best.get("id", ""))])

	var output: Array = []
	var exe: String = OS.get_executable_path()
	var project_path: String = ProjectSettings.globalize_path("res://")
	var args: PackedStringArray = PackedStringArray([
		"--headless",
		"--path", project_path,
		"--script", "res://tools/auto_setup_runner.gd",
		"--",
		"--track=circuito_4corsie",
		"--iterations=4",
	])
	var code: int = OS.execute(exe, args, output, true)
	if code != 0:
		_fail("auto_setup_runner exited %d: %s" % [code, str(output)])
		return
	var json_line := ""
	for line in output:
		var text: String = str(line).strip_edges()
		if text.begins_with("{") and text.ends_with("}"):
			json_line = text
	if json_line.is_empty():
		# OS.execute may join stdout into one string.
		var joined: String = "\n".join(PackedStringArray(output))
		var start: int = joined.find("{")
		var end: int = joined.rfind("}")
		if start >= 0 and end > start:
			json_line = joined.substr(start, end - start + 1)
	var parsed: Variant = JSON.parse_string(json_line)
	if typeof(parsed) != TYPE_DICTIONARY:
		_fail("auto_setup_runner should print JSON, got %s" % str(output))
		return
	var payload: Dictionary = parsed
	if str(payload.get("track_id", "")) != "circuito_4corsie":
		_fail("runner track_id mismatch")
		return
	if int(payload.get("iterations", 0)) != 4:
		_fail("runner should honor --iterations=4")
		return
	if typeof(payload.get("optimal_setup", {})) != TYPE_DICTIONARY:
		_fail("runner JSON missing optimal_setup")
		return
	_ok("headless auto_setup_runner printed JSON for 4 oval setups")


func _check_block10_ui_sprites_camera() -> void:
	var files: Array[Dictionary] = [
		{"path": "res://assets/menu_hub/bg_main_menu_portrait.png", "size": Vector2i(360, 640)},
		{"path": "res://assets/menu_hub/bg_garage_workshop_portrait.png", "size": Vector2i(360, 640)},
		{"path": "res://assets/menu_hub/bg_hobby_shop_portrait.png", "size": Vector2i(360, 640)},
		{"path": "res://assets/menu_hub/map_city_portrait.png", "size": Vector2i(360, 640)},
		{"path": "res://assets/menu_hub/card_officina.png", "size": Vector2i(320, 180)},
		{"path": "res://assets/menu_hub/card_selezione_auto.png", "size": Vector2i(320, 180)},
		{"path": "res://assets/menu_hub/card_seleziona_pista.png", "size": Vector2i(320, 180)},
		{"path": "res://assets/menu_hub/card_gara.png", "size": Vector2i(320, 180)},
	]
	for spec in files:
		var path: String = str(spec["path"])
		if not FileAccess.file_exists(path):
			_fail("missing Block 10 asset %s" % path)
			return
		var got: Vector2i = _png_size(path)
		if got != spec["size"]:
			_fail("%s should be %s, got %s" % [path, spec["size"], got])
			return
	_ok("portrait menu backgrounds and 4 hub cards match 360x640 / 320x180")

	if SpriteFactory.ISO_ANGLE_COUNT != 32 or SpriteFactory.MINIMAP_ANGLE_COUNT != 16:
		_fail("SpriteFactory should keep 32 iso dirs and 16 minimap dirs")
		return
	if RaceController.CAMERA_ZOOM_WIDE < 6.0 or RaceController.CAMERA_ZOOM_VERTICAL < 5.6:
		_fail("race camera should sit closer to the player car")
		return
	_ok("32-dir iso sprites and closer race camera zoom")


func _check_block11_arcade_flow_and_assets() -> void:
	if not FileAccess.file_exists("res://assets/menu_hub/title_splash.jpg"):
		_fail("missing title splash title_splash.jpg")
		return
	var splash_size: Vector2i = _png_size("res://assets/menu_hub/title_splash.jpg")
	if splash_size != Vector2i(1792, 1008):
		_fail("title splash should be 1792x1008, got %s" % splash_size)
		return
	_ok("title splash 1792x1008 is present")

	var splash := TitleSplash.new()
	root.add_child(splash)
	var prompt: Label = splash.find_child("TapToStart", true, false) as Label
	if prompt == null or prompt.text != "TAP TO START":
		_fail("title splash should show TAP TO START")
		splash.queue_free()
		return
	var splash_bg: TextureRect = splash.find_child("TitleSplash", true, false) as TextureRect
	if splash_bg == null or splash_bg.texture == null:
		_fail("title splash should display title_splash.jpg")
		splash.queue_free()
		return
	_ok("title splash shows TAP TO START over the splash art")
	splash.queue_free()

	var modes := ModeSelect.new()
	root.add_child(modes)
	var career: Button = modes.find_child("CareerButton", true, false) as Button
	var arcade: Button = modes.find_child("ArcadeButton", true, false) as Button
	if career == null or career.disabled:
		_fail("CAREER should be visible and selectable")
		modes.queue_free()
		return
	if modes.find_child("ComingSoon", true, false) != null:
		_fail("CAREER should no longer show a COMING SOON badge")
		modes.queue_free()
		return
	if modes.find_child("ResetCareer", true, false) == null:
		_fail("Mode Select should expose RESET CAREER")
		modes.queue_free()
		return
	if arcade == null or arcade.disabled:
		_fail("ARCADE should be selectable")
		modes.queue_free()
		return
	_ok("mode select unlocks CAREER and keeps ARCADE open")
	modes.queue_free()

	var catalog := _catalog()
	var hub := MenuHub.new()
	root.add_child(hub)
	hub.bind_state(catalog, catalog.default_car_id, catalog.default_track_id, false, true, true)
	if not hub.race_unlocked():
		_fail("Start Race should unlock after car+workshop and track confirmation")
		hub.queue_free()
		return
	hub.bind_state(catalog, catalog.default_car_id, "", false, true, false)
	if hub.race_unlocked():
		_fail("Start Race should stay locked without a track")
		hub.queue_free()
		return
	_ok("Arcade Hub unlocks Start Race only after car and track confirmation")
	hub.queue_free()

	if TrackPaint.wall_draw_thickness(catalog.build_track(Catalog.DEFAULT_TRACK_ID)) > 0.04:
		_fail("visual spondine should stay slender")
		return
	_ok("visual track rails use a thin Mini4WD profile")

	var audio: Node = root.get_node_or_null("GameAudio")
	if audio == null:
		audio = load("res://scripts/presentation/game_audio.gd").new()
		root.add_child(audio)
	if audio.has_method("rollers_path"):
		var rollers: String = str(audio.call("rollers_path"))
		if rollers.find("sfx_rollers_loop_dmg") < 0:
			_fail("race audio should use sfx_rollers_loop_dmg, got %s" % rollers)
			return
	if audio.has_method("landing_path"):
		var landing: String = str(audio.call("landing_path"))
		if landing.find("sfx_landing_dmg") < 0:
			_fail("landing SFX should use sfx_landing_dmg, got %s" % landing)
			return
	_ok("race audio uses rollers loop and updated landing SFX")

	var vp_w: int = int(ProjectSettings.get_setting("display/window/size/viewport_width", 0))
	var vp_h: int = int(ProjectSettings.get_setting("display/window/size/viewport_height", 0))
	if vp_w < 1920 or vp_h < 1080:
		_fail("in-race viewport should be at least 1920x1080, got %dx%d" % [vp_w, vp_h])
		return
	_ok("race viewport is 1920x1080 for sharper rendering")


func _check_block12_ui_assets_and_tracks() -> void:
	if not FileAccess.file_exists("res://data/assets_manifest.json"):
		_fail("missing data/assets_manifest.json")
		return
	var keys: Array[String] = [
		"bg_main_menu_pc", "bg_main_menu_mobile", "bg_shop_pc", "bg_shop_mobile",
		"bg_garage_pc", "bg_garage_mobile", "font_bold", "font_regular",
		"ui_arrow_left", "ui_arrow_right", "ui_statbar_bg", "ui_statbar_fill",
		"bgm_boss", "sfx_ui_arrow", "sfx_ui_equip", "sfx_ui_prompt",
		"car_aero_formula_01_hd", "car_aero_formula_01_cutout",
		"chassis_re_4wd", "highlight_motor", "icon_home", "icon_school", "icon_court", "icon_shop",
	]
	for key in keys:
		var path: String = AssetsManifest.path_for(key)
		if path.is_empty() or not FileAccess.file_exists(path):
			_fail("manifest key %s missing file %s" % [key, path])
			return
	var missing_tex: Texture2D = AssetsManifest.texture("does_not_exist_block12")
	if missing_tex == null:
		_fail("missing manifest texture should return a placeholder")
		return
	if AssetsManifest.font_bold() == null or AssetsManifest.font_regular() == null:
		_fail("Pixelify Sans fonts should load or fall back")
		return
	_ok("Block 12 manifest, Pixelify fonts, UI kit and safe fallbacks")

	var catalog := _catalog()
	if catalog.arcade_track_ids().size() != 12:
		_fail("arcade catalog should list 12 tracks")
		return
	for location_id in ["garage", "school", "court", "shop"]:
		if catalog.arcade_tracks_for_location(location_id).size() != 3:
			_fail("%s should expose 3 arcade tracks" % location_id)
			return
	_ok("12 arcade tracks grouped 3 per location")

	var oval: RaceTrack = catalog.build_track("circuito_4corsie")
	var straight_count := 0
	var curve_180 := 0
	for seg in oval.segments:
		var tipo: String = str(seg.get("tipo", ""))
		if tipo == "rettilineo":
			straight_count += 1
		elif tipo == "curva" and absf(rad_to_deg(float(seg.get("angolo", 0.0)))) >= 179.0:
			curve_180 += 1
	if straight_count != 2 or curve_180 != 2:
		_fail("reference oval should keep 2 straights + 2 180 curves")
		return
	_ok("2-straight / 2x180 assertion stays scoped to the reference oval")


func _check_block13_physics_and_balancing() -> void:
	PhysicsConfig.reload()
	if not PhysicsConfig.loaded_from_disk():
		_fail("data/sim_physics_config.json should load from disk")
		return
	if absf(PhysicsConfig.fixed_dt_seconds - (1.0 / 60.0)) > 0.0000001:
		_fail("simulation.fixed_dt_seconds should stay 1/60, got %.9f" % PhysicsConfig.fixed_dt_seconds)
		return
	if absf(PhysicsConfig.energy_k - 0.48) > 0.0001:
		_fail("energy_k should come from JSON, got %.3f" % PhysicsConfig.energy_k)
		return
	if PhysicsConfig.roller_reduction_by_tier.size() < 4:
		_fail("roller_reduction_by_tier should expose 4 tiers")
		return
	if absf(PhysicsConfig.roller_reduction(1) - 0.2) > 0.0001:
		_fail("roller reduction tier 1 should be 0.2")
		return
	if PhysicsConfig.empty_mode != "coast_then_retire":
		_fail("battery_empty_rule.mode should be coast_then_retire")
		return
	if absf(PhysicsConfig.map_speed(50.0) - 60.5) > 0.001:
		_fail("stat_mapping speed 50 should map to 60.5")
		return
	var front: Dictionary = PhysicsConfig.chassis_profile("front_motor")
	var rear: Dictionary = PhysicsConfig.chassis_profile("rear_motor")
	if float(front.get("front_weight_bias", 0.0)) <= float(rear.get("front_weight_bias", 1.0)):
		_fail("front_motor profile should carry more front weight than rear_motor")
		return
	_ok("external JSON physics config loaded with mapping, energy, rollers and chassis profiles")

	var catalog := _catalog()
	var stock: CarSetup = catalog.assemble_setup(catalog.stock_loadout())
	if absf(stock.weight - 50.0) > 0.01 or absf(stock.efficiency - 50.0) > 0.01:
		_fail("stock 5-stat weight/efficiency should be 50, got %.1f/%.1f" % [stock.weight, stock.efficiency])
		return
	var motore_v1: Dictionary = catalog.stock_loadout()
	motore_v1["motore"] = "v1"
	var tuned: CarSetup = catalog.assemble_setup(motore_v1)
	if tuned.efficiency >= stock.efficiency or tuned.weight <= stock.weight:
		_fail("Motore V1 should trade efficiency for weight, eff=%.1f wgt=%.1f" % [tuned.efficiency, tuned.weight])
		return
	_ok("5-stat bonus-malus aggrega weight/efficiency from parts")

	var over: Dictionary = catalog.loadout_for_car("gt_coupe_02")
	over["motore"] = "v3"
	over["rapporti"] = "v3"
	over["batteria"] = "v3"
	var over_report: Dictionary = catalog.validate_loadout(over)
	if bool(over_report.get("ok", true)):
		_fail("GT Coupe 4-slot budget should reject 6 slots of V3 parts")
		return
	if int(over_report.get("slots_used", 0)) <= int(over_report.get("slots_total", 0)):
		_fail("over-budget loadout should report slots_used > slots_total")
		return
	_ok("slot budget enforcement rejects over-budget setups")

	var fm_loadout: Dictionary = catalog.loadout_for_car("fm02_sharknose_fm")
	fm_loadout["telaio"] = "estrema"
	var fm_report: Dictionary = catalog.validate_loadout(fm_loadout)
	if bool(fm_report.get("ok", true)):
		_fail("RM-only telaio Estrema should be incompatible with FM Sharknose")
		return
	var rm_loadout: Dictionary = catalog.loadout_for_car("aero_formula_01")
	rm_loadout["aero"] = "estrema"
	var rm_report: Dictionary = catalog.validate_loadout(rm_loadout)
	if bool(rm_report.get("ok", true)):
		_fail("FM-only aero Estrema should be incompatible with RM Aero Formula")
		return
	var motor_ok: Dictionary = catalog.loadout_for_car("fm01_vipera_fm")
	motor_ok["motore"] = "v2"
	if not bool(catalog.validate_loadout(motor_ok).get("ok", false)):
		_fail("motors should stay universal on FM/RM chassis")
		return
	_ok("chassisCompat enforcement keeps motors universal and rejects chassis-specific parts")

	var coast_setup: CarSetup = catalog.assemble_setup(catalog.stock_loadout())
	var coast_sim: RaceSim = _fresh_sim(coast_setup, 13)
	coast_sim.cars[0].battery = 0.0
	coast_sim.cars[0].speed = 2.4
	coast_sim.cars[0].s = 6.4
	var output_zero := false
	for _i in 8:
		coast_sim.step()
		if coast_sim.cars[0].battery <= 0.0 and coast_sim.cars[0].coasting:
			output_zero = true
	if not output_zero:
		_fail("empty battery should enter coasting with motor output 0")
		return
	if coast_sim.cars[0].retired:
		_fail("coasting car with residual speed should not retire immediately")
		return
	coast_sim.cars[0].speed = 0.0
	var retired := false
	for _j in 30:
		coast_sim.step()
		if coast_sim.cars[0].retired:
			retired = true
			break
	if not retired or coast_sim.cars[0].dnf_reason != "retired_battery":
		_fail("coast_then_retire should retire after speed stays below 0.05 m/s for 0.25s")
		return
	var snap: Dictionary = coast_sim.snapshot()
	var snap_car: Dictionary = (snap.get("cars", []) as Array)[0]
	if not bool(snap_car.get("retired_battery", false)):
		_fail("snapshot should expose retired_battery for HUD")
		return
	_ok("coast_then_retire drops thrust at 0%% and retires after the configured stall hold")

	var finish_setup: CarSetup = catalog.assemble_setup(catalog.stock_loadout())
	var finish_sim: RaceSim = _fresh_sim(finish_setup, 17)
	var finish_car: CarState = finish_sim.cars[0]
	finish_car.battery = 0.0
	finish_car.speed = 4.0
	finish_car.lap = finish_sim.track.laps - 1
	finish_car.sector = finish_sim.track.sectors_per_lap
	finish_car.s = finish_sim.track.total_length - 0.05
	var crossed := false
	for _k in 30:
		finish_sim.step()
		if finish_sim.cars[0].finished:
			crossed = true
			break
		if finish_sim.cars[0].retired:
			break
	if not crossed:
		_fail("coasting across the finish line should count as a valid finish")
		return
	_ok("finish by inertia is allowed while coasting")

	var oval: RaceSim = _run_single(catalog.assemble_setup(catalog.stock_loadout()), 7)
	if not oval.cars[0].finished:
		_fail("reference oval stock regression should still finish")
		return
	if oval.cars[0].retired:
		_fail("reference oval stock regression should not retire on battery")
		return
	_ok("reference oval regression stock finish=%.2fs battery=%.3f" % [
		oval.cars[0].finish_time, oval.cars[0].battery
	])

	var workshop := WorkshopMenu.new()
	root.add_child(workshop)
	workshop.bind_catalog(catalog, catalog.loadout_for_car(catalog.default_car_id))
	var slots_label: Label = workshop.find_child("WorkshopSlots", true, false) as Label
	if slots_label == null or slots_label.text.find("Slots:") < 0:
		_fail("workshop should surface slot usage")
		workshop.queue_free()
		return
	_ok("workshop surfaces %s" % slots_label.text)
	workshop.queue_free()


func _check_block14_career_mode() -> void:
	if not FileAccess.file_exists("res://assets/character/player_walk_sheet.png"):
		_fail("missing player_walk_sheet.png")
		return
	if AssetsManifest.path_for("player_walk_sheet").is_empty():
		_fail("player_walk_sheet should be registered in the asset manifest")
		return
	if CareerData.bosses().size() != 4:
		_fail("career bosses should list 4 calibrated 1v1 rivals")
		return
	var expected_bosses: Array[String] = [
		"Marco \"The Neighbor\"",
		"Elena \"The Brain\"",
		"Dario \"Turbo\"",
		"Master Kenji",
	]
	for i in expected_bosses.size():
		var boss: Dictionary = CareerData.boss_for_location(i + 1)
		if str(boss.get("boss_name", "")) != expected_bosses[i]:
			_fail("boss %d should be %s" % [i + 1, expected_bosses[i]])
			return
	_ok("Career assets, walk sheet and 4 calibrated bosses are registered")

	var save_path := "user://career_save_block14_test.json"
	var state: CareerState = CareerState.wipe(save_path)
	if state.intro_seen or state.credits != 200 or state.unlocked_locations != 1:
		_fail("fresh career save should start at intro/credits 200/location 1")
		return
	if state.owned_cars.size() != 1 or state.active_car_id.is_empty():
		_fail("fresh career should own exactly one starter car")
		return
	state.credits = 640
	state.intro_seen = true
	state.mark_dialogue_seen("career_start")
	state.save()
	var loaded: CareerState = CareerState.load_or_create(save_path)
	if not loaded.intro_seen or loaded.credits != 640 or not loaded.has_seen_dialogue("career_start"):
		_fail("career save/load should restore intro, credits and seen dialogues")
		return
	loaded.reset_and_save()
	var reset_state: CareerState = CareerState.load_or_create(save_path)
	if reset_state.intro_seen or reset_state.credits != 200 or reset_state.has_seen_dialogue("career_start"):
		_fail("career reset should restore the first-launch defaults")
		return
	_ok("Career save/load/reset persists user://career_save.json")

	var catalog := _catalog()
	reset_state.credits = 500
	var buy_part: Dictionary = reset_state.buy_part(catalog, "motore", "v1")
	if not bool(buy_part.get("ok", false)) or not reset_state.owns_part("motore", "v1"):
		_fail("shop should sell an unlocked V1 motor for credits")
		return
	var buy_again: Dictionary = reset_state.buy_part(catalog, "motore", "v1")
	if bool(buy_again.get("ok", true)) or str(buy_again.get("reason", "")) != "owned":
		_fail("owned shop parts should be non-purchasable")
		return
	var locked_part: Dictionary = reset_state.buy_part(catalog, "motore", "estrema")
	if bool(locked_part.get("ok", true)) or str(locked_part.get("reason", "")) != "locked":
		_fail("higher-tier parts should stay locked until later locations")
		return
	var buy_car: Dictionary = reset_state.buy_car("gt_coupe_02")
	if not bool(buy_car.get("ok", false)) or not reset_state.owns_car("gt_coupe_02"):
		_fail("shop should sell an unlocked car")
		return
	_ok("Career shop purchase, owned lock and coming-soon tiers")

	reset_state.record_tournament_win("garage")
	if not reset_state.is_boss_unlocked("garage"):
		_fail("winning the location tournament should unlock the 1v1 Boss")
		return
	reset_state.record_boss_win("garage", 1)
	if reset_state.unlocked_locations != 2 or reset_state.bosses_defeated() != 1:
		_fail("boss victory should unlock the next location")
		return
	reset_state.record_tournament_win("school")
	reset_state.record_boss_win("school", 2)
	reset_state.record_tournament_win("court")
	reset_state.record_boss_win("court", 3)
	reset_state.record_tournament_win("shop")
	reset_state.record_boss_win("shop", 4)
	if reset_state.bosses_defeated() != 4:
		_fail("career progression should record 4 boss wins")
		return
	_ok("tournament unlocks Boss races and Boss wins unlock the next location")

	var overlay := DialogueOverlay.new()
	root.add_child(overlay)
	var finished_missing := [false]
	overlay.finished.connect(func() -> void: finished_missing[0] = true)
	overlay.try_trigger("missing_event_id_block14", reset_state)
	if overlay.is_active() or not finished_missing[0]:
		_fail("DialogueOverlay should skip missing event IDs without freezing")
		overlay.queue_free()
		return
	reset_state.mark_dialogue_seen("career_champion")
	var finished_seen := [false]
	overlay.finished.connect(func() -> void: finished_seen[0] = true)
	overlay.try_trigger("career_champion", reset_state)
	if overlay.is_active() or not finished_seen[0]:
		_fail("DialogueOverlay should skip already-seen event IDs")
		overlay.queue_free()
		return
	overlay.queue_free()
	_ok("DialogueOverlay missing/seen ID resilience")

	var map := CareerMap.new()
	root.add_child(map)
	map.bind_state(catalog, reset_state)
	if map.find_child("TokyoMap", true, false) == null or map.find_child("CareerHud", true, false) == null:
		_fail("Career Map should render Tokyo and the career HUD")
		map.queue_free()
		return
	if map.find_child("Marker_garage", true, false) == null or map.find_child("Marker_shop", true, false) == null:
		_fail("Career Map should build the 4 location markers")
		map.queue_free()
		return
	map.queue_free()
	_ok("Career Map builds Tokyo markers and HUD")


func _check_block15_ui_layout() -> void:
	if not FileAccess.file_exists("res://data/ui_layout.json"):
		_fail("data/ui_layout.json should exist")
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui_layout.json"))
	if typeof(parsed) != TYPE_DICTIONARY:
		_fail("ui_layout.json should parse as an object")
		return
	var screens: Variant = (parsed as Dictionary).get("screens", [])
	if typeof(screens) != TYPE_ARRAY or (screens as Array).is_empty():
		_fail("ui_layout.json should list screens")
		return
	var by_id: Dictionary = {}
	for raw in screens:
		if typeof(raw) != TYPE_DICTIONARY:
			_fail("each ui_layout screen should be an object")
			return
		var entry: Dictionary = raw
		var screen_id: String = str(entry.get("id", ""))
		var orientation: String = str(entry.get("orientation", ""))
		var screen_name: String = str(entry.get("name", ""))
		if screen_id.is_empty() or orientation.is_empty() or screen_name.is_empty():
			_fail("ui_layout screen needs id, orientation and Italian name")
			return
		if orientation != "landscape" and orientation != "portrait":
			_fail("ui_layout orientation should be landscape or portrait")
			return
		if typeof(entry.get("elements", null)) != TYPE_ARRAY or (entry.get("elements") as Array).is_empty():
			_fail("ui_layout screen %s/%s should list elements" % [screen_id, orientation])
			return
		if not by_id.has(screen_id):
			by_id[screen_id] = {}
		by_id[screen_id][orientation] = true
		for raw_el in entry.get("elements"):
			if typeof(raw_el) != TYPE_DICTIONARY:
				_fail("ui_layout element should be an object")
				return
			var element: Dictionary = raw_el
			for key in ["id", "label", "type", "x", "y", "w", "h", "z"]:
				if not element.has(key):
					_fail("ui_layout element missing %s on %s" % [key, screen_id])
					return
	var required: Array[String] = [
		"splash", "mode_select", "menu_hub", "car_select", "workshop", "track_select",
		"career_map", "career_location_garage", "career_location_school", "career_location_court",
		"career_location_shop", "career_shop", "race_hud", "race_results", "race_results_overlay",
		"career_shop_hub", "popup_career_lock", "popup_enter_confirm", "poi_fade", "dialogue", "popup_reset",
	]
	for screen_id in required:
		if not by_id.has(screen_id):
			_fail("ui_layout missing screen %s" % screen_id)
			return
		var orients: Dictionary = by_id[screen_id]
		if not orients.has("landscape") or not orients.has("portrait"):
			_fail("ui_layout screen %s should have landscape and portrait" % screen_id)
			return
	for screen_id in by_id.keys():
		var orients: Dictionary = by_id[screen_id]
		if not orients.has("landscape") or not orients.has("portrait"):
			_fail("ui_layout screen %s should have both orientations" % screen_id)
			return
	_ok("ui_layout.json parses and every screen has both orientations")

	var layout: Node = root.get_node_or_null("UILayout")
	if layout == null:
		_fail("UILayout autoload missing")
		return
	layout.call("apply_screen", "missing_screen", root, false)
	layout.call("apply_screen", "splash", root, false)
	_ok("missing layout screen or element falls back without errors")

	var splash := TitleSplash.new()
	root.add_child(splash)
	if splash.has_method("_on_resize"):
		splash.call("_on_resize")
	var prompt: Control = splash.find_child("TapToStart", true, false) as Control
	if prompt == null:
		_fail("splash prompt missing")
		splash.queue_free()
		return
	var before: Rect2 = prompt.get_global_rect()
	layout.call("apply_screen", "splash", splash, false)
	var after: Rect2 = prompt.get_global_rect()
	if before.position.distance_to(after.position) > 1.5 or before.size.distance_to(after.size) > 1.5:
		_fail("applying default splash layout should keep TapToStart rect")
		splash.queue_free()
		return
	splash.queue_free()

	var mode := ModeSelect.new()
	root.add_child(mode)
	mode.set_layout_vertical(false)
	var header: Control = mode.find_child("Header", true, false) as Control
	var reset_btn: Control = mode.find_child("ResetCareer", true, false) as Control
	if header == null or reset_btn == null:
		_fail("mode select layout nodes missing")
		mode.queue_free()
		return
	var header_before: Rect2 = header.get_global_rect()
	var reset_before: Rect2 = reset_btn.get_global_rect()
	layout.call("apply_screen", "mode_select", mode, false)
	if header_before.position.distance_to(header.get_global_rect().position) > 1.5:
		_fail("applying default mode_select layout should keep Header rect")
		mode.queue_free()
		return
	if reset_before.position.distance_to(reset_btn.get_global_rect().position) > 1.5:
		_fail("applying default mode_select layout should keep ResetCareer rect")
		mode.queue_free()
		return
	mode.queue_free()

	var hud := RaceHud.new()
	root.add_child(hud)
	var catalog := _catalog()
	hud.bind_catalog(catalog, catalog.stock_loadout())
	hud.set_layout_vertical(false)
	var top: Control = hud.find_child("TopBar", true, false) as Control
	var minimap: Control = hud.find_child("Minimap", true, false) as Control
	if top == null or minimap == null:
		_fail("race HUD layout nodes missing")
		hud.queue_free()
		return
	var top_before: Rect2 = top.get_global_rect()
	var map_before: Rect2 = minimap.get_global_rect()
	layout.call("apply_screen", "race_hud", hud, false)
	if top_before.position.distance_to(top.get_global_rect().position) > 1.5 or map_before.position.distance_to(minimap.get_global_rect().position) > 1.5:
		_fail("applying default race HUD layout should keep TopBar and Minimap rects")
		hud.queue_free()
		return
	hud.queue_free()
	_ok("applying ui_layout.json reproduces the current default rects")
	_check_ui_layout_z_order()


func _check_ui_layout_z_order() -> void:
	var layout: Node = root.get_node_or_null("UILayout")
	if layout == null:
		_fail("UILayout autoload missing for z-order check")
		return

	var mode := ModeSelect.new()
	root.add_child(mode)
	mode.set_layout_vertical(false)
	var title: Control = mode.find_child("Title", true, false) as Control
	var header: Control = mode.find_child("Header", true, false) as Control
	var cover: Control = mode.find_child("CoverBackground", true, false) as Control
	if title == null or header == null or cover == null:
		_fail("mode select nodes missing for z-order check")
		mode.queue_free()
		return
	var title_parent_before: Node = title.get_parent()
	var title_z_before: int = title.z_index
	var header_z_before: int = header.z_index
	var cover_z_before: int = cover.z_index
	var title_rel_before: bool = title.z_as_relative
	layout.call("apply_screen", "mode_select", mode, false)
	if title.get_parent() != title_parent_before:
		_fail("default ui_layout should keep Title nested in the header")
		mode.queue_free()
		layout.call("reload")
		return
	if title.z_index != title_z_before or header.z_index != header_z_before or cover.z_index != cover_z_before:
		_fail("default ui_layout should keep current z_index values")
		mode.queue_free()
		layout.call("reload")
		return
	if title.z_as_relative != title_rel_before:
		_fail("default ui_layout should keep Title z_as_relative")
		mode.queue_free()
		layout.call("reload")
		return

	var live: Dictionary = layout.get("_live")
	var mutated: bool = false
	for raw_screen in live.get("screens", []):
		if typeof(raw_screen) != TYPE_DICTIONARY:
			continue
		var screen: Dictionary = raw_screen
		if str(screen.get("id", "")) != "mode_select" or str(screen.get("orientation", "")) != "landscape":
			continue
		var next_z: int = 1
		for raw_el in screen.get("elements", []):
			if typeof(raw_el) != TYPE_DICTIONARY:
				continue
			var spec: Dictionary = raw_el
			var element_id: String = str(spec.get("id", ""))
			if element_id == "CoverBackground":
				spec["z"] = 0
			elif element_id == "Title":
				spec["z"] = 40
			elif element_id == "Header":
				spec["z"] = 2
			else:
				spec["z"] = next_z
				next_z += 1
				if next_z == 2:
					next_z = 3
		mutated = true
		break
	if not mutated:
		_fail("could not mutate live mode_select z values")
		mode.queue_free()
		layout.call("reload")
		return

	layout.call("apply_screen", "mode_select", mode, false)
	title = mode.find_child("Title", true, false) as Control
	header = mode.find_child("Header", true, false) as Control
	cover = mode.find_child("CoverBackground", true, false) as Control
	if title == null or header == null or cover == null:
		_fail("mode select nodes missing after z-order apply")
		mode.queue_free()
		layout.call("reload")
		return
	if cover.z_index != 0 or header.z_index != 2 or title.z_index != 40:
		_fail("UILayout should apply ui_layout.json z values to node z_index")
		mode.queue_free()
		layout.call("reload")
		return
	if title.z_as_relative or header.z_as_relative or cover.z_as_relative:
		_fail("custom z order should use absolute z_index so nested nodes stack independently")
		mode.queue_free()
		layout.call("reload")
		return
	if title.z_index <= header.z_index or title.z_index <= cover.z_index:
		_fail("higher ui_layout z should place Title above Header and CoverBackground")
		mode.queue_free()
		layout.call("reload")
		return
	mode.queue_free()
	layout.call("reload")
	_ok("UILayout applies ui_layout.json z values to draw order")


func _check_block16_ui_race_map() -> void:
	CareerData.reload()
	UiTexts.reload()

	var flow_script: Script = load("res://scripts/game/game_flow.gd")
	var flow: Node = flow_script.new()
	root.add_child(flow)
	if int(flow.get("screen")) != 0:
		_fail("game should start on the title splash")
		flow.queue_free()
		return
	if not bool(flow.call("starts_with_mode_select")):
		_fail("Career/Arcade mode select must appear after the splash on every start")
		flow.queue_free()
		return
	flow.call("_show_mode_select")
	var mode_select: CanvasLayer = flow.get("mode_select") as CanvasLayer
	if int(flow.get("screen")) != 1 or mode_select == null or not mode_select.visible:
		_fail("mode select should be visible after the title splash regardless of career save")
		flow.queue_free()
		return
	flow.queue_free()
	_ok("mode select appears after splash even when a career save exists")

	if UiTexts.t("lock_school") != "today the school is closed, you can't go inside":
		_fail("ui_texts should load the school lock message")
		return
	if UiTexts.t("missing_block16_id", "fallback-ok") != "fallback-ok":
		_fail("ui_texts missing id should use the provided fallback")
		return
	if UiTexts.t("lock_court").is_empty():
		_fail("ui_texts missing file/id path should still return a built-in default")
		return
	_ok("ui_texts loads English strings and falls back safely")

	var laps := RaceLapTimes.new()
	laps.reset(2, 3, 4, ["Player", "Blu"])
	laps.observe({"time": 0.0, "laps": 3, "sectors_per_lap": 4, "cars": [
		{"name": "Player", "lap": 0, "sector": 1, "finished": false},
		{"name": "Blu", "lap": 0, "sector": 1, "finished": false},
	]})
	laps.observe({"time": 10.0, "laps": 3, "sectors_per_lap": 4, "cars": [
		{"name": "Player", "lap": 1, "sector": 1, "finished": false},
		{"name": "Blu", "lap": 1, "sector": 1, "finished": false},
	]})
	laps.observe({"time": 19.5, "laps": 3, "sectors_per_lap": 4, "cars": [
		{"name": "Player", "lap": 2, "sector": 1, "finished": false},
		{"name": "Blu", "lap": 2, "sector": 1, "finished": false},
	]})
	laps.observe({"time": 30.0, "laps": 3, "sectors_per_lap": 4, "cars": [
		{"name": "Player", "lap": 3, "sector": 4, "finished": true, "finish_time": 29.4},
		{"name": "Blu", "lap": 3, "sector": 4, "finished": true, "finish_time": 30.0},
	]})
	var table: Array = laps.lap_times()
	if table.size() != 2 or (table[0] as Array).size() != 3 or (table[1] as Array).size() != 3:
		_fail("lap table should store every lap for every car, got %s" % str(table))
		return
	var fastest: Dictionary = laps.fastest_lap()
	if int(fastest.get("car", -1)) != 0 or absf(float(fastest.get("time", 0.0)) - 9.5) > 0.01:
		_fail("fastest lap should be the single best lap of the race, got %s" % str(fastest))
		return
	var overlay := RaceResultsOverlay.new()
	root.add_child(overlay)
	var catalog := _catalog()
	overlay.bind_result(true, 1, catalog.default_car_id, catalog, table, laps.car_names(), fastest, true, false)
	if overlay.find_child("ResultCarHd", true, false) == null or overlay.find_child("ResultPosition", true, false) == null:
		_fail("results overlay should show the player HD car and finishing position")
		overlay.queue_free()
		return
	if overlay.find_child("ResultLapTable", true, false) == null:
		_fail("results overlay should include the lap-time table")
		overlay.queue_free()
		return
	overlay.queue_free()
	_ok("results overlay lap table records every car and highlights the fastest lap")

	var school: Dictionary = CareerData.location_by_id("school")
	var court: Dictionary = CareerData.location_by_id("court")
	var shop: Dictionary = CareerData.location_by_id("shop")
	if str(school.get("icon", "")) != "icon_school" or float(school.get("x", 0.0)) > 0.30:
		_fail("School marker should use the school icon on the school campus")
		return
	if str(court.get("icon", "")) != "icon_court" or float(court.get("x", 0.0)) < 0.50:
		_fail("Sports Field marker should use the court icon on the sports field")
		return
	if CareerData.location_by_id("station").is_empty() == false:
		_fail("Station should not have a career marker yet")
		return
	_ok("career markers map School and Sports Field correctly; Station has none")

	var state: CareerState = CareerState.fresh("user://career_block16_test.json")
	if state.is_poi_accessible("school") or state.is_poi_accessible("court"):
		_fail("School and Sports Field should start locked")
		return
	if not state.is_poi_accessible("shop") or not state.is_poi_accessible("garage"):
		_fail("Garage and Hobby Shop should stay accessible")
		return
	if state.lock_message_id("school") != "lock_school" or UiTexts.t(state.lock_message_id("school")).find("school is closed") < 0:
		_fail("locked School should use the closed-school message")
		return
	if UiTexts.t(state.lock_message_id("court")).find("no place for noobs") < 0:
		_fail("locked Sports Field should use the noobs message")
		return
	if state.shop_race_unlocked():
		_fail("Hobby Shop Race should stay locked before both bosses")
		return
	state.record_boss_win("school", 2)
	if state.shop_race_unlocked():
		_fail("Hobby Shop Race should stay locked after only the School boss")
		return
	state.record_boss_win("court", 3)
	if not state.shop_race_unlocked():
		_fail("Hobby Shop Race should unlock after School and Sports Field bosses")
		return
	_ok("lock messages and Hobby Shop Race unlock after both bosses")

	var mask := CareerWalkMask.new()
	if not mask.load_mask():
		_fail("map_tokyo_walkmask.png should load from the asset manifest")
		return
	if mask.is_walkable(Vector2(0.50, 0.50)):
		_fail("walk mask should block off-road park pixels")
		return
	if mask.is_walkable(Vector2(0.40, 0.20)) or mask.is_walkable(Vector2(0.395, 0.18)):
		_fail("walk mask should block the Station building")
		return
	if mask.is_walkable(Vector2(0.145, 0.20)) or mask.is_walkable(Vector2(0.165, 0.495)):
		_fail("walk mask should block building footprints")
		return
	if not mask.is_walkable(Vector2(0.18, 0.30)):
		_fail("walk mask should allow the starting road")
		return
	for poi in ["garage", "school", "court", "shop"]:
		var loc_reach: Dictionary = CareerData.location_by_id(poi)
		var entrance_reach := Vector2(float(loc_reach.get("enter_x", 0.0)), float(loc_reach.get("enter_y", 0.0)))
		if not mask.is_reachable(Vector2(0.18, 0.30), entrance_reach):
			_fail("%s entrance should be reachable from the start along roads" % poi)
			return
	var blocked: Vector2 = mask.slide_move(Vector2(0.18, 0.30), Vector2(0.50, 0.50))
	if blocked.distance_to(Vector2(0.18, 0.30)) > 0.001:
		_fail("walk mask should keep the player on the road when the next step is blocked")
		return
	_ok("walk mask blocks off-road movement and allows roads")

	var map := CareerMap.new()
	root.add_child(map)
	map.bind_state(catalog, state)
	map.set_layout_vertical(false)
	for poi in ["garage", "school", "court", "shop"]:
		var loc: Dictionary = CareerData.location_by_id(poi)
		var entrance := Vector2(float(loc.get("enter_x", loc.get("x", 0.0))), float(loc.get("enter_y", loc.get("y", 0.0))))
		if not mask.is_walkable(entrance):
			_fail("%s entrance should sit on a walkable road pixel" % poi)
			map.queue_free()
			return
		map.debug_set_player_pos(entrance)
		if not map.prompt_visible_for(poi):
			_fail("enter prompt should appear at the %s entrance" % poi)
			map.queue_free()
			return
	if map.find_child("Marker_school", true, false) == null or map.find_child("Marker_court", true, false) == null:
		_fail("School and Sports Field markers should both exist")
		map.queue_free()
		return
	var school_marker: Control = map.find_child("Marker_school", true, false) as Control
	if school_marker != null and school_marker.modulate.a < 0.99:
		_fail("locked markers must stay fully opaque")
		map.queue_free()
		return
	map.queue_free()
	_ok("every POI enter prompt is reachable on the walk mask")

	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui_layout.json"))
	var baked: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui_layout.baked.json"))
	for screen_id in ["race_results_overlay", "career_shop_hub", "popup_career_lock", "popup_enter_confirm", "poi_fade"]:
		for source in [parsed, baked]:
			var found_land := false
			var found_port := false
			for raw in (source as Dictionary).get("screens", []):
				var entry: Dictionary = raw
				if str(entry.get("id", "")) != screen_id:
					continue
				if str(entry.get("orientation", "")) == "landscape":
					found_land = true
				if str(entry.get("orientation", "")) == "portrait":
					found_port = true
			if not found_land or not found_port:
				_fail("ui_layout should register %s in both orientations" % screen_id)
				return
	_ok("new ui_layout screens exist in landscape and portrait, including baked defaults")

	var catalog_track: RaceTrack = catalog.build_track(Catalog.DEFAULT_TRACK_ID)
	var view := TrackView.new()
	view.setup(catalog_track)
	root.add_child(view)
	if view.wall_chunk_count() < 20:
		_fail("fixed-edge rails should still spawn wall chunks")
		view.queue_free()
		return
	view.queue_free()
	_ok("elevated rail geometry uses fixed track-edge laterals")

	var clip_view := TrackView.new()
	clip_view.setup(catalog_track)
	root.add_child(clip_view)
	var far_plan: Dictionary = clip_view.clip_plan_for_car(Vector2(-4000, -4000), Rect2(Vector2(-4024, -4024), Vector2(48, 48)), false, 20)
	if bool(far_plan.get("enabled", true)) or bool(far_plan.get("fully_hidden", true)):
		_fail("car clip must stay off and never hide the car when no near rail overlaps")
		clip_view.queue_free()
		return
	var lane_iso: Vector2 = IsoMath.world_to_iso(catalog_track.world_position(2.0, catalog_track.lane_center(1)))
	var lane_plan: Dictionary = clip_view.clip_plan_for_car(lane_iso, Rect2(lane_iso - Vector2(24, 24), Vector2(48, 48)), false, 20)
	if bool(lane_plan.get("fully_hidden", false)):
		_fail("car clip must never fully hide a car")
		clip_view.queue_free()
		return
	clip_view.queue_free()
	_ok("car clip stays local and never fully hides a car")

