extends SceneTree

## Headless Auto-Setup benchmark. Invokes sim/ directly and prints JSON to stdout.
## Run:
##   godot --headless --path . --script res://tools/auto_setup_runner.gd -- --track=circuito_4corsie --iterations=20

const JSON_BEGIN: String = "=== AUTO_SETUP_JSON_BEGIN ==="
const JSON_END: String = "=== AUTO_SETUP_JSON_END ==="


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args: Dictionary = _parse_args(OS.get_cmdline_user_args())
	var track_id: String = str(args.get("track", Catalog.DEFAULT_TRACK_ID))
	var iterations: int = int(args.get("iterations", AutoSetup.DEFAULT_ITERATIONS))
	var seed: int = int(args.get("seed", AutoSetup.DEFAULT_SEED))
	var catalog := Catalog.new()
	catalog.load_all()
	if not catalog.is_track_playable(track_id):
		_emit({
			"ok": false,
			"error": "unknown_or_unplayable_track",
			"track_id": track_id,
			"playable_tracks": catalog.playable_track_ids(),
		})
		quit(2)
		return
	printerr("Auto-Setup runner track=%s iterations=%d seed=%d" % [track_id, AutoSetup.clamp_iterations(iterations), seed])
	var report: Dictionary = AutoSetup.run_batch(catalog, track_id, iterations, seed)
	_emit(report)
	quit(0 if bool(report.get("ok", false)) else 1)


func _parse_args(argv: PackedStringArray) -> Dictionary:
	var parsed := {
		"track": Catalog.DEFAULT_TRACK_ID,
		"iterations": AutoSetup.DEFAULT_ITERATIONS,
		"seed": AutoSetup.DEFAULT_SEED,
	}
	var i: int = 0
	while i < argv.size():
		var token: String = str(argv[i])
		if token.begins_with("--track="):
			parsed["track"] = token.substr(8)
		elif token == "--track" and i + 1 < argv.size():
			i += 1
			parsed["track"] = str(argv[i])
		elif token.begins_with("--iterations="):
			parsed["iterations"] = int(token.substr(13))
		elif token == "--iterations" and i + 1 < argv.size():
			i += 1
			parsed["iterations"] = int(argv[i])
		elif token.begins_with("--seed="):
			parsed["seed"] = int(token.substr(7))
		elif token == "--seed" and i + 1 < argv.size():
			i += 1
			parsed["seed"] = int(argv[i])
		i += 1
	return parsed


func _emit(payload: Dictionary) -> void:
	print(JSON_BEGIN)
	print(JSON.stringify(payload, "\t"))
	print(JSON_END)
