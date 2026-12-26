class_name AutoSetup
extends RefCounted

## Benchmark helper: builds representative loadouts and scores them with RaceSim.
## Lives outside sim/ and only reads deterministic race results.

const DEFAULT_SEED: int = 20261225
const MAX_TICKS: int = 60 * 180
const DEFAULT_ITERATIONS: int = 20


static func candidate_loadouts(catalog: Catalog, iterations: int) -> Array[Dictionary]:
	var wanted: int = clampi(iterations, 1, 24)
	var layouts: Array[String] = []
	for layout in catalog.layouts:
		layouts.append(str(layout.get("id", catalog.default_layout_id)))
	if layouts.is_empty():
		layouts.append(catalog.default_layout_id)
	var recipes: Array[Dictionary] = [
		{"id": "stock", "fill": "stock"},
		{"id": "v1", "fill": "v1"},
		{"id": "v2", "fill": "v2"},
		{"id": "speed_v3", "fill": "stock", "motore": "v3", "rapporti": "v3", "batteria": "v3", "trasmissione": "v3"},
		{"id": "speed_estrema", "fill": "stock", "motore": "estrema", "rapporti": "estrema", "batteria": "estrema", "trasmissione": "estrema"},
		{"id": "stable", "fill": "stock", "gomme": "estrema", "telaio": "estrema", "rulli": "estrema", "aero": "estrema"},
	]
	var out: Array[Dictionary] = []
	var idx: int = 0
	while out.size() < wanted:
		var layout_id: String = layouts[idx % layouts.size()]
		var recipe: Dictionary = recipes[int(idx / layouts.size()) % recipes.size()]
		var loadout: Dictionary = catalog.stock_loadout()
		var fill: String = str(recipe.get("fill", "stock"))
		for cat_id in Catalog.CATEGORY_ORDER:
			loadout[cat_id] = str(recipe.get(cat_id, fill))
		loadout["layout"] = layout_id
		loadout["id"] = "%s_%s" % [str(recipe.get("id", "setup")), layout_id]
		out.append(loadout)
		idx += 1
		if idx > 96:
			break
	return out


static func evaluate_loadout(catalog: Catalog, track: RaceTrack, loadout: Dictionary, seed: int) -> Dictionary:
	var setup: CarSetup = catalog.assemble_setup(loadout)
	setup.id = str(loadout.get("id", "setup"))
	setup.display_name = setup.id
	var config := RaceConfig.new()
	config.track_id = track.id
	config.seed = seed
	config.player_lane = track.player_lane
	config.setups = [setup]
	var sim := RaceSim.new()
	sim.start(config, track)
	for _i in MAX_TICKS:
		sim.step()
		if sim.race_over:
			break
	var car: CarState = sim.cars[0]
	return {
		"id": str(loadout.get("id", "setup")),
		"layout": str(loadout.get("layout", setup.layout_id)),
		"loadout": loadout.duplicate(true),
		"finished": car.finished,
		"finish_time": car.finish_time if car.finished else -1.0,
		"course_out_count": car.course_out_count,
		"peak_speed": car.peak_speed,
		"laps": car.lap,
		"ticks": sim.tick,
		"vel": setup.vel,
		"acc": setup.acc,
		"grip": setup.grip,
		"stab": setup.stab,
		"risk": setup.risk,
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
	for loadout in loadouts:
		var row: Dictionary = evaluate_loadout(catalog, track, loadout, seed)
		results.append(row)
		if is_better(row, best):
			best = row
	return {
		"track_id": track.id,
		"iterations": results.size(),
		"seed": seed,
		"setups_tested": results,
		"optimal_setup": best,
	}


static func summary_text(report: Dictionary) -> String:
	var best: Dictionary = report.get("optimal_setup", {})
	if best.is_empty():
		return "Nessun setup valutato."
	var lines: PackedStringArray = PackedStringArray()
	lines.append("Miglior setup: %s" % str(best.get("id", "")))
	lines.append("Telaio: %s" % str(best.get("layout", "")))
	if bool(best.get("finished", false)):
		lines.append("Tempo: %.2fs" % float(best.get("finish_time", 0.0)))
	else:
		lines.append("Tempo: non finito")
	lines.append("Course Out: %d" % int(best.get("course_out_count", 0)))
	lines.append("Velocità max: %.2f" % float(best.get("peak_speed", 0.0)))
	lines.append("")
	lines.append("Setup testati:")
	var rows: Array = report.get("setups_tested", [])
	var shown: int = mini(rows.size(), 8)
	for i in shown:
		var row: Dictionary = rows[i]
		var time_txt: String = "%.2fs" % float(row.get("finish_time", 0.0)) if bool(row.get("finished", false)) else "DNF"
		lines.append("%s  %s  CO %d" % [str(row.get("id", "")), time_txt, int(row.get("course_out_count", 0))])
	if rows.size() > shown:
		lines.append("… altri %d setup" % (rows.size() - shown))
	return "\n".join(lines)
