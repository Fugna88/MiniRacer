class_name AutoSetup
extends RefCounted

## Benchmark helper: builds representative loadouts and scores them with RaceSim.
## Lives outside sim/ and only reads deterministic race results.
## Slot budget and chassisCompat are enforced: invalid setups are never raced.

const DEFAULT_SEED: int = 20261225
const DEFAULT_ITERATIONS: int = 20


static func max_ticks() -> int:
	PhysicsConfig.ensure_loaded()
	var dt: float = maxf(PhysicsConfig.fixed_dt_seconds, 0.0001)
	return int(ceil(PhysicsConfig.max_race_time_seconds / dt))


static func candidate_loadouts(catalog: Catalog, iterations: int) -> Array[Dictionary]:
	var wanted: int = clampi(iterations, 1, 24)
	var car_id: String = catalog.default_car_id
	var layouts: Array[String] = catalog.compatible_layout_ids(car_id)
	if layouts.is_empty():
		layouts.append(catalog.default_layout_id)
	var recipes: Array[Dictionary] = [
		{"id": "stock", "fill": "stock"},
		{"id": "speed", "motore": "v3", "rapporti": "v2", "batteria": "v1"},
		{"id": "speed_pack", "motore": "v3", "batteria": "v1", "rulli": "v1"},
		{"id": "speed_light", "motore": "v2", "rapporti": "v3", "rulli": "v1"},
		{"id": "efficiency", "rulli": "v2", "trasmissione": "v2", "batteria": "v1"},
		{"id": "endurance", "batteria": "v3", "rulli": "v2", "trasmissione": "v1"},
		{"id": "stable", "gomme": "v2", "telaio": "v2", "rulli": "v2"},
		{"id": "technical", "gomme": "v3", "rulli": "v2", "aero": "v1"},
		{"id": "accel", "rapporti": "v1", "motore": "v2", "trasmissione": "v2"},
		{"id": "sprint", "motore": "v2", "rapporti": "v2", "rulli": "v1"},
	]
	var out: Array[Dictionary] = []
	var idx: int = 0
	while out.size() < wanted:
		var layout_id: String = layouts[idx % layouts.size()]
		var recipe: Dictionary = recipes[int(idx / layouts.size()) % recipes.size()]
		var loadout: Dictionary = catalog.loadout_for_car(car_id)
		var fill: String = str(recipe.get("fill", "stock"))
		for cat_id in Catalog.CATEGORY_ORDER:
			loadout[cat_id] = str(recipe.get(cat_id, fill))
		loadout["layout"] = layout_id
		loadout["car_id"] = car_id
		loadout = catalog.sanitize_loadout(loadout)
		if not bool(catalog.validate_loadout(loadout).get("ok", false)):
			idx += 1
			if idx > 96:
				break
			continue
		loadout["id"] = "%s_%s" % [str(recipe.get("id", "setup")), layout_id]
		out.append(loadout)
		idx += 1
		if idx > 96:
			break
	return out


static func evaluate_loadout(catalog: Catalog, track: RaceTrack, loadout: Dictionary, seed: int) -> Dictionary:
	var checked: Dictionary = catalog.sanitize_loadout(loadout)
	var report: Dictionary = catalog.validate_loadout(checked)
	var setup: CarSetup = catalog.assemble_setup(checked)
	setup.id = str(loadout.get("id", "setup"))
	setup.display_name = setup.id
	var config := RaceConfig.new()
	config.track_id = track.id
	config.seed = seed
	config.player_lane = track.player_lane
	config.setups = [setup]
	var sim := RaceSim.new()
	sim.start(config, track)
	var ticks: int = max_ticks()
	for _i in ticks:
		sim.step()
		if sim.race_over:
			break
	var car: CarState = sim.cars[0]
	return {
		"id": str(loadout.get("id", "setup")),
		"layout": str(checked.get("layout", setup.layout_id)),
		"loadout": checked.duplicate(true),
		"finished": car.finished,
		"finish_time": car.finish_time if car.finished else -1.0,
		"course_out_count": car.course_out_count,
		"peak_speed": car.peak_speed,
		"laps": car.lap,
		"ticks": sim.tick,
		"battery": car.battery,
		"battery_pct": car.battery * 100.0,
		"retired": car.retired,
		"dnf_reason": car.dnf_reason,
		"coasting": car.coasting,
		"slots_used": int(report.get("slots_used", setup.slots_used)),
		"slots_total": int(report.get("slots_total", setup.slots_total)),
		"setup_valid": bool(report.get("ok", false)),
		"vel": setup.vel,
		"acc": setup.acc,
		"grip": setup.grip,
		"stab": setup.stab,
		"risk": setup.risk,
		"speed": setup.speed,
		"acceleration": setup.acceleration,
		"weight": setup.weight,
		"stability": setup.stability,
		"efficiency": setup.efficiency,
	}


static func is_better(candidate: Dictionary, current: Dictionary) -> bool:
	if current.is_empty():
		return true
	var cand_finished: bool = bool(candidate.get("finished", false))
	var curr_finished: bool = bool(current.get("finished", false))
	if cand_finished != curr_finished:
		return cand_finished
	if cand_finished and curr_finished:
		var cand_time: float = float(candidate.get("finish_time", INF))
		var curr_time: float = float(current.get("finish_time", INF))
		if absf(cand_time - curr_time) > 0.0001:
			return cand_time < curr_time
	var cand_out: int = int(candidate.get("course_out_count", 0))
	var curr_out: int = int(current.get("course_out_count", 0))
	if cand_out != curr_out:
		return cand_out < curr_out
	return float(candidate.get("peak_speed", 0.0)) > float(current.get("peak_speed", 0.0))


static func run_benchmark(catalog: Catalog, track_id: String, iterations: int, seed: int = DEFAULT_SEED) -> Dictionary:
	var track: RaceTrack = catalog.build_track(track_id)
	var loadouts: Array[Dictionary] = candidate_loadouts(catalog, iterations)
	var results: Array = []
	var best: Dictionary = {}
	var dnf_count: int = 0
	var course_out_total: int = 0
	for loadout in loadouts:
		var row: Dictionary = evaluate_loadout(catalog, track, loadout, seed)
		results.append(row)
		if not bool(row.get("finished", false)):
			dnf_count += 1
		course_out_total += int(row.get("course_out_count", 0))
		if is_better(row, best):
			best = row
	return {
		"track_id": track.id,
		"iterations": results.size(),
		"seed": seed,
		"dnf_count": dnf_count,
		"course_out_total": course_out_total,
		"setups_tested": results,
		"optimal_setup": best,
	}


static func summary_text(report: Dictionary) -> String:
	var best: Dictionary = report.get("optimal_setup", {})
	if best.is_empty():
		return "No setup evaluated."
	var lines: PackedStringArray = PackedStringArray()
	lines.append("Best setup: %s" % str(best.get("id", "")))
	lines.append("Chassis: %s" % str(best.get("layout", "")))
	if bool(best.get("finished", false)):
		lines.append("Time: %.2fs" % float(best.get("finish_time", 0.0)))
	else:
		lines.append("Time: DNF")
	lines.append("Battery: %.1f%%" % float(best.get("battery_pct", 0.0)))
	lines.append("Slots: %d / %d" % [int(best.get("slots_used", 0)), int(best.get("slots_total", 0))])
	lines.append("Course Out: %d" % int(best.get("course_out_count", 0)))
	lines.append("Top speed: %.2f" % float(best.get("peak_speed", 0.0)))
	lines.append("")
	lines.append("Setups tested:")
	var rows: Array = report.get("setups_tested", [])
	var shown: int = mini(rows.size(), 8)
	for i in shown:
		var row: Dictionary = rows[i]
		var time_txt: String = "%.2fs" % float(row.get("finish_time", 0.0)) if bool(row.get("finished", false)) else "DNF"
		lines.append("%s  %s  bat %.0f%%  CO %d" % [
			str(row.get("id", "")), time_txt, float(row.get("battery_pct", 0.0)), int(row.get("course_out_count", 0))
		])
	if rows.size() > shown:
		lines.append("… %d more setups" % (rows.size() - shown))
	return "\n".join(lines)
