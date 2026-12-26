extends SceneTree

## Headless Auto-Setup benchmark runner.
## godot --headless --path . --script res://tools/auto_setup_runner.gd -- --track=circuito_4corsie --iterations=20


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
		track_id = catalog.default_track_id
	var report: Dictionary = AutoSetup.run_benchmark(catalog, track_id, iterations, seed)
	print(JSON.stringify(report))
	quit(0)


func _parse_args(raw: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	for item in raw:
		var text: String = str(item)
		if not text.begins_with("--"):
			continue
		var body: String = text.substr(2)
		var eq: int = body.find("=")
		if eq < 0:
			out[body] = true
			continue
		out[body.substr(0, eq)] = body.substr(eq + 1)
	return out
