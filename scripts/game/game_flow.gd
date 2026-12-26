extends Node

## Hub flow: Menu Hub → Officina / Selezione Auto / Seleziona Pista / Gara.

enum Screen { HUB, WORKSHOP, CARS, TRACKS, RACE }

var catalog: Catalog
var hub: MenuHub
var workshop: WorkshopMenu
var car_menu: CarSelectMenu
var track_menu: CityMapMenu
var race: Node2D

var selected_car_id: String = ""
var selected_track_id: String = ""
var loadout: Dictionary = {}
var auto_setup_enabled: bool = false
var screen: int = Screen.HUB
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
	selected_car_id = catalog.default_car_id
	selected_track_id = catalog.default_track_id
	loadout = catalog.loadout_for_car(selected_car_id)
	_show_hub()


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


func _show_hub() -> void:
	_teardown_race()
	_hide_submenus()
	screen = Screen.HUB
	if hub == null:
		hub = MenuHub.new()
		hub.name = "MenuHub"
		hub.workshop_pressed.connect(_show_workshop)
		hub.cars_pressed.connect(_show_cars)
		hub.tracks_pressed.connect(_show_tracks)
		hub.race_pressed.connect(_on_race_pressed)
		hub.auto_setup_changed.connect(_on_auto_setup_changed)
		hub.apply_setup_pressed.connect(_on_apply_setup)
		hub.layout_changed.connect(_on_layout_changed)
		add_child(hub)
	hub.visible = true
	hub.bind_state(catalog, selected_car_id, selected_track_id, auto_setup_enabled)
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
		workshop.back_pressed.connect(_show_hub)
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
		car_menu.car_confirmed.connect(_on_car_confirmed)
		car_menu.back_pressed.connect(_show_hub)
		car_menu.layout_changed.connect(_on_layout_changed)
		add_child(car_menu)
	car_menu.visible = true
	car_menu.bind_catalog(catalog, selected_car_id)
	if _layout_locked:
		car_menu.set_layout_vertical(_vertical)
	_play_menu_audio()


func _show_tracks() -> void:
	_teardown_race()
	_hide_submenus()
	screen = Screen.TRACKS
	if track_menu == null:
		track_menu = CityMapMenu.new()
		track_menu.name = "CityMap"
		track_menu.track_confirmed.connect(_on_track_confirmed)
		track_menu.back_pressed.connect(_show_hub)
		track_menu.layout_changed.connect(_on_layout_changed)
		add_child(track_menu)
	track_menu.visible = true
	track_menu.bind_catalog(catalog, selected_track_id)
	if _layout_locked:
		track_menu.set_layout_vertical(_vertical)
	_play_overworld_audio()


func _show_race() -> void:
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
		hub.bind_state(catalog, selected_car_id, selected_track_id, auto_setup_enabled)


func _on_car_confirmed(car_id: String) -> void:
	if car_id != selected_car_id:
		selected_car_id = car_id
		loadout = catalog.loadout_for_car(selected_car_id, loadout)
	elif str(loadout.get("car_id", "")) != selected_car_id:
		loadout = catalog.loadout_for_car(selected_car_id, loadout)
	_show_hub()


func _on_track_confirmed(track_id: String) -> void:
	if not catalog.is_track_playable(track_id):
		return
	selected_track_id = track_id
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
