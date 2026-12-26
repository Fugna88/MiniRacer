class_name AutoSetup
extends RefCounted

## Headless setup search that calls sim/ without modifying it.
## Ranks representative drivetrain + upgrade combinations by finish time and Course Outs.

const DEFAULT_ITERATIONS: int = 20
const MIN_ITERATIONS: int = 1
const MAX_ITERATIONS: int = 24
const DEFAULT_SEED: int = 20261226
const MAX_TICKS: int = 60 * 180
const LAYOUT_IDS: Array[String] = [
	"posteriore_rwd",
	"posteriore_4wd",
	"anteriore_fwd",
	"anteriore_4wd",
]
const UNIFORM_TIERS: Array[String] = ["stock", "estrema", "v2", "v3", "v1"]


static func clamp_iterations(count: int) -> int:
	return clampi(count, MIN_ITERATIONS, MAX_ITERATIONS)


static func tier_label(tier: String) -> String:
	match tier:
		"stock":
			return "Stock"
		"v1":
			return "V1"
		"v2":
			return "V2"
		"v3":
			return "V3"
		"estrema":
			return "Estrema"
		_:
			return tier


static func uniform_loadout(catalog: Catalog, layout_id: String, tier: String) -> Dictionary:
	var loadout: Dictionary = catalog.stock_loadout()
	for cat_id in Catalog.CATEGORY_ORDER:
		loadout[cat_id] = tier
	loadout["layout"] = layout_id
	return loadout


static func speed_loadout(catalog: Catalog, layout_id: String) -> Dictionary:
	var loadout: Dictionary = catalog.stock_loadout()
	loadout["motore"] = "v3"
	loadout["rapporti"] = "v3"
	loadout["trasmissione"] = "v3"
	loadout["batteria"] = "v3"
	loadout["layout"] = layout_id
	return loadout


static func representative_setups(catalog: Catalog, iterations: int = DEFAULT_ITERATIONS) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for tier in UNIFORM_TIERS:
		for layout_id in LAYOUT_IDS:
			pool.append({
				"id": "%s_%s" % [tier, layout_id],
				"label": "%s · %s" % [tier_label(tier), catalog.get_layout(layout_id).get("nome", layout_id)],
				"loadout": uniform_loadout(catalog, layout_id, tier),
			})
	for layout_id in LAYOUT_IDS:
		pool.append({
			"id": "speed_%s" % layout_id,
			"label": "Velocità V3 · %s" % str(catalog.get_layout(layout_id).get("nome", layout_id)),
			"loadout": speed_loadout(catalog, layout_id),
		})
	var count: int = clamp_iterations(iterations)
	var chosen: Array[Dictionary] = []
	for i in mini(count, pool.size()):
		chosen.append(pool[i])
	return chosen


static func run_one(
	catalog: Catalog,
	track_id: String,
	loadout: Dictionary,
	seed: int,
	max_ticks: int = MAX_TICKS
) -> Dictionary:
	var track: RaceTrack = catalog.build_track(track_id)
	var setup: CarSetup = catalog.assemble_setup(loadout)
	setup.id = "autosetup"
	setup.display_name = "Auto-Setup"
	var config := RaceConfig.new()
	config.track_id = track.id
	config.seed = seed
	config.player_index = 0
	config.player_lane = track.player_lane
	config.setups = [setup]
	config.lanes = [track.player_lane]
	var sim := RaceSim.new()
	sim.start(config, track)
	var lap_times: Array[float] = []
	var last_lap: int = 0
	var lap_started: float = 0.0
	var ticks: int = 0
	while ticks < max_ticks and not sim.race_over:
		sim.step()
		ticks += 1
		var car: CarState = sim.cars[0]
		if car.lap > last_lap:
			lap_times.append(sim.time - lap_started)
			lap_started = sim.time
			last_lap = car.lap
	var car_end: CarState = sim.cars[0]
	var finished: bool = car_end.finished
	var finish_time: float = car_end.finish_time if finished else sim.time
	var laps_done: int = car_end.lap if finished else maxi(car_end.lap, 0)
	var avg_lap: float = 0.0
	if not lap_times.is_empty():
		var total_laps: float = 0.0
		for lap_time in lap_times:
			total_laps += lap_time
		avg_lap = total_laps / float(lap_times.size())
	elif laps_done > 0:
		avg_lap = finish_time / float(laps_done)
	return {
		"finished": finished,
		"finish_time": finish_time,
		"lap_time": avg_lap,
		"lap_times": lap_times,
		"course_out_count": car_end.course_out_count,
		"peak_speed": car_end.peak_speed,
		"laps": laps_done,
		"ticks": ticks,
		"timed_out": not finished,
		"layout": str(loadout.get("layout", catalog.default_layout_id)),
		"loadout": loadout.duplicate(true),
		"vel": setup.vel,
		"acc": setup.acc,
		"grip": setup.grip,
		"stab": setup.stab,
		"risk": setup.risk,
		"cost_cr": setup.cost_cr,
	}


static func is_better(candidate: Dictionary, incumbent: Dictionary) -> bool:
	if incumbent.is_empty():
		return true
	var cand_finished: bool = bool(candidate.get("finished", false))
	var best_finished: bool = bool(incumbent.get("finished", false))
	if cand_finished != best_finished:
		return cand_finished
	var cand_time: float = float(candidate.get("finish_time", 1.0e9))
	var best_time: float = float(incumbent.get("finish_time", 1.0e9))
	if absf(cand_time - best_time) > 0.0005:
		return cand_time < best_time
	var cand_out: int = int(candidate.get("course_out_count", 0))
	var best_out: int = int(incumbent.get("course_out_count", 0))
	if cand_out != best_out:
		return cand_out < best_out
	return float(candidate.get("lap_time", 1.0e9)) < float(incumbent.get("lap_time", 1.0e9))


static func run_batch(
	catalog: Catalog,
	track_id: String,
	iterations: int = DEFAULT_ITERATIONS,
	seed: int = DEFAULT_SEED
) -> Dictionary:
	var setups: Array[Dictionary] = representative_setups(catalog, iterations)
	var results: Array[Dictionary] = []
	var best: Dictionary = {}
	var index: int = 0
	for spec in setups:
		var loadout: Dictionary = spec.get("loadout", {})
		var row: Dictionary = run_one(catalog, track_id, loadout, seed)
		row["index"] = index
		row["id"] = str(spec.get("id", "setup_%d" % index))
		row["label"] = str(spec.get("label", row["id"]))
		results.append(row)
		if is_better(row, best):
			best = row
		index += 1
	return pack_report(track_id, iterations, seed, results, best)


static func pack_report(
	track_id: String,
	iterations: int,
	seed: int,
	results: Array[Dictionary],
	best: Dictionary
) -> Dictionary:
	var packed_results: Array = []
	for row in results:
		packed_results.append(_json_row(row))
	return {
		"ok": not results.is_empty() and not best.is_empty(),
		"track_id": track_id,
		"iterations": results.size(),
		"requested_iterations": clamp_iterations(iterations),
		"seed": seed,
		"setups_tested": packed_results,
		"optimal_setup": _json_row(best) if not best.is_empty() else {},
	}


static func _json_row(row: Dictionary) -> Dictionary:
	var lap_times: Array = []
	var raw_laps: Variant = row.get("lap_times", [])
	if typeof(raw_laps) == TYPE_ARRAY:
		for item in raw_laps:
			lap_times.append(snappedf(float(item), 0.001))
	var loadout: Dictionary = {}
	var raw_loadout: Variant = row.get("loadout", {})
	if typeof(raw_loadout) == TYPE_DICTIONARY:
		loadout = (raw_loadout as Dictionary).duplicate(true)
	return {
		"index": int(row.get("index", 0)),
		"id": str(row.get("id", "")),
		"label": str(row.get("label", "")),
		"layout": str(row.get("layout", "")),
		"loadout": loadout,
		"finished": bool(row.get("finished", false)),
		"finish_time": snappedf(float(row.get("finish_time", 0.0)), 0.001),
		"lap_time": snappedf(float(row.get("lap_time", 0.0)), 0.001),
		"lap_times": lap_times,
		"course_out_count": int(row.get("course_out_count", 0)),
		"peak_speed": snappedf(float(row.get("peak_speed", 0.0)), 0.001),
		"laps": int(row.get("laps", 0)),
		"ticks": int(row.get("ticks", 0)),
		"timed_out": bool(row.get("timed_out", false)),
		"vel": snappedf(float(row.get("vel", 0.0)), 0.01),
		"acc": snappedf(float(row.get("acc", 0.0)), 0.01),
		"grip": snappedf(float(row.get("grip", 0.0)), 0.01),
		"stab": snappedf(float(row.get("stab", 0.0)), 0.01),
		"risk": snappedf(float(row.get("risk", 0.0)), 0.01),
		"cost_cr": int(row.get("cost_cr", 0)),
	}
