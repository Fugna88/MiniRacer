extends Node

## Arcade flow: Splash → Mode Select → Arcade Hub → Auto / Officina / Tracciato / Gara.

enum Screen { SPLASH, MODE, HUB, WORKSHOP, CARS, TRACKS, RACE }

var catalog: Catalog
var splash: TitleSplash
var mode_select: ModeSelect
var hub: MenuHub
var workshop: WorkshopMenu
var car_menu: CarSelectMenu
var track_menu: TrackSelectMenu
var race: Node2D

var selected_car_id: String = ""
var selected_track_id: String = ""
var pending_car_id: String = ""
var loadout: Dictionary = {}
var auto_setup_enabled: bool = false
var car_ready: bool = false
var track_ready: bool = false
var screen: int = Screen.SPLASH
var _vertical: bool = false
var _layout_locked: bool = false
var _benchmark_queue: Array[Dictionary] = []
var _benchmark_results: Array = []
var _benchmark_best: Dictionary = {}
var _benchmark_track_id: String = ""


func _ready() -> void:
	RenderingServer.set_default_clear_color(UiChrome.BG)
	catalog = Catalog.new()
	catalog.load_all()
	selected_car_id = ""
	selected_track_id = ""
	pending_car_id = ""
	loadout = catalog.stock_loadout()
	car_ready = false
	track_ready = false
	_show_splash()


func _process(_delta: float) -> void:
	if _benchmark_queue.is_empty():
		return
	var loadout_row: Dictionary = _benchmark_queue.pop_front()
	var track: RaceTrack = catalog.build_track(_benchmark_track_id)
	var row: Dictionary = AutoSetup.evaluate_loadout(catalog, track, loadout_row, AutoSetup.DEFAULT_SEED)
	_benchmark_results.append(row)
	if AutoSetup.is_better(row, _benchmark_best):
		_benchmark_best = row
	if hub != null:
		hub.set_benchmark_running(true)
	if _benchmark_queue.is_empty():
		_finish_benchmark()


func _show_splash() -> void:
	_teardown_race()
	_hide_submenus()
	screen = Screen.SPLASH
	if splash == null:
		splash = TitleSplash.new()
		splash.name = "TitleSplash"
		splash.start_pressed.connect(_show_mode_select)
		add_child(splash)
	splash.visible = true
	_play_menu_audio()


func _show_mode_select() -> void:
	_teardown_race()
	_hide_submenus()
	screen = Screen.MODE
	if mode_select == null:
		mode_select = ModeSelect.new()
		mode_select.name = "ModeSelect"
		mode_select.arcade_pressed.connect(_show_hub)
		mode_select.layout_changed.connect(_on_layout_changed)
		add_child(mode_select)
	mode_select.visible = true
	if _layout_locked:
		mode_select.set_layout_vertical(_vertical)
	_play_menu_audio()


func _show_hub() -> void:
	_teardown_race()
	_hide_submenus()
	screen = Screen.HUB
	if hub == null:
		hub = MenuHub.new()
		hub.name = "MenuHub"
		hub.cars_pressed.connect(_show_cars)
		hub.tracks_pressed.connect(_show_tracks)
		hub.race_pressed.connect(_on_race_pressed)
		hub.auto_setup_changed.connect(_on_auto_setup_changed)
		hub.apply_setup_pressed.connect(_on_apply_setup)
		hub.layout_changed.connect(_on_layout_changed)
		add_child(hub)
	hub.visible = true
	hub.bind_state(catalog, selected_car_id, selected_track_id, auto_setup_enabled, car_ready, track_ready)
	if _layout_locked:
		hub.set_layout_vertical(_vertical)
	_play_menu_audio()


func _show_workshop() -> void:
	_teardown_race()
	_hide_submenus()
	screen = Screen.WORKSHOP
	if workshop == null:
		workshop = WorkshopMenu.new()
		workshop.name = "Workshop"
		workshop.loadout_changed.connect(_on_session_changed)
		workshop.confirm_pressed.connect(_on_workshop_confirmed)
		workshop.back_pressed.connect(_show_cars)
		workshop.layout_changed.connect(_on_layout_changed)
		add_child(workshop)
	workshop.visible = true
	workshop.bind_catalog(catalog, loadout)
	if _layout_locked:
		workshop.set_layout_vertical(_vertical)
	_play_menu_audio()


func _show_cars() -> void:
	_teardown_race()
	_hide_submenus()
	screen = Screen.CARS
	if car_menu == null:
		car_menu = CarSelectMenu.new()
		car_menu.name = "CarSelect"
		car_menu.car_confirmed.connect(_on_car_picked)
		car_menu.back_pressed.connect(_show_hub)
		car_menu.layout_changed.connect(_on_layout_changed)
		add_child(car_menu)
	car_menu.visible = true
	var shown_id: String = pending_car_id if not pending_car_id.is_empty() else selected_car_id
	car_menu.bind_catalog(catalog, shown_id, "arcade")
	if _layout_locked:
		car_menu.set_layout_vertical(_vertical)
	_play_menu_audio()


func _show_tracks() -> void:
	_teardown_race()
	_hide_submenus()
	screen = Screen.TRACKS
	if track_menu == null:
		track_menu = TrackSelectMenu.new()
		track_menu.name = "TrackSelect"
		track_menu.track_confirmed.connect(_on_track_confirmed)
		track_menu.back_pressed.connect(_show_hub)
		track_menu.layout_changed.connect(_on_layout_changed)
		add_child(track_menu)
	track_menu.visible = true
	var shown_track: String = selected_track_id if track_ready else catalog.default_track_id
	track_menu.bind_catalog(catalog, shown_track)
	if _layout_locked:
		track_menu.set_layout_vertical(_vertical)
	_play_overworld_audio()


func _show_race() -> void:
	if not car_ready or not track_ready:
		_show_hub()
		return
	_hide_submenus()
	screen = Screen.RACE
	_teardown_race()
	var packed: PackedScene = load("res://scenes/race.tscn")
	race = packed.instantiate()
	race.name = "Race"
	if race.has_method("prepare_session"):
		race.prepare_session(catalog, selected_car_id, selected_track_id, loadout, _vertical, _layout_locked)
	add_child(race)
	if race.has_signal("menu_requested"):
		race.menu_requested.connect(_on_menu_requested)
	if race.has_signal("session_changed"):
		race.session_changed.connect(_on_session_changed)
	if race.has_signal("layout_changed"):
		race.layout_changed.connect(_on_layout_changed)


func _on_race_pressed() -> void:
	if not car_ready or not track_ready:
		return
	if auto_setup_enabled:
		_start_benchmark()
		return
	_show_race()


func _start_benchmark() -> void:
	_benchmark_track_id = selected_track_id
	_benchmark_queue = AutoSetup.candidate_loadouts(catalog, AutoSetup.DEFAULT_ITERATIONS)
	_benchmark_results.clear()
	_benchmark_best = {}
	if hub != null:
		hub.set_benchmark_running(true)


func _finish_benchmark() -> void:
	var report := {
		"track_id": _benchmark_track_id,
		"iterations": _benchmark_results.size(),
		"seed": AutoSetup.DEFAULT_SEED,
		"setups_tested": _benchmark_results.duplicate(true),
		"optimal_setup": _benchmark_best.duplicate(true),
	}
	if hub != null:
		hub.show_benchmark_report(report)


func _on_auto_setup_changed(enabled: bool) -> void:
	auto_setup_enabled = enabled


func _on_apply_setup(best_loadout: Dictionary) -> void:
	loadout = best_loadout.duplicate(true)
	if str(loadout.get("car_id", "")).is_empty():
		loadout["car_id"] = selected_car_id
	if hub != null:
		hub.bind_state(catalog, selected_car_id, selected_track_id, auto_setup_enabled, car_ready, track_ready)


func _on_car_picked(car_id: String) -> void:
	if car_id.is_empty():
		return
	pending_car_id = car_id
	if car_id != selected_car_id or str(loadout.get("car_id", "")) != car_id:
		loadout = catalog.loadout_for_car(car_id, loadout)
	_show_workshop()


func _on_workshop_confirmed() -> void:
	if pending_car_id.is_empty() and selected_car_id.is_empty():
		_show_hub()
		return
	if not pending_car_id.is_empty():
		selected_car_id = pending_car_id
	if str(loadout.get("car_id", "")) != selected_car_id:
		loadout = catalog.loadout_for_car(selected_car_id, loadout)
	car_ready = not selected_car_id.is_empty()
	pending_car_id = ""
	_show_hub()


func _on_track_confirmed(track_id: String) -> void:
	if not catalog.is_track_playable(track_id):
		return
	selected_track_id = track_id
	track_ready = true
	_show_hub()


func _on_menu_requested() -> void:
	if race != null:
		if race.has_method("current_loadout"):
			loadout = race.current_loadout()
		if race.has_method("is_vertical_layout"):
			_vertical = race.is_vertical_layout()
			_layout_locked = true
	_show_hub()


func _on_session_changed(new_loadout: Dictionary) -> void:
	loadout = new_loadout.duplicate(true)


func _on_layout_changed(vertical: bool) -> void:
	_vertical = vertical
	_layout_locked = true


func _teardown_race() -> void:
	if race != null:
		race.queue_free()
		race = null


func _hide_submenus() -> void:
	if splash != null:
		splash.visible = false
	if mode_select != null:
		mode_select.visible = false
	if hub != null:
		hub.visible = false
	if workshop != null:
		workshop.visible = false
	if car_menu != null:
		car_menu.visible = false
	if track_menu != null:
		track_menu.visible = false


func _play_menu_audio() -> void:
	var audio: Node = UiChrome.audio_node()
	if audio != null and audio.has_method("play_menu"):
		audio.call("play_menu")


func _play_overworld_audio() -> void:
	var audio: Node = UiChrome.audio_node()
	if audio != null and audio.has_method("play_overworld"):
		audio.call("play_overworld")
	else:
		_play_menu_audio()
