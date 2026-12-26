extends Node

## Hub flow: Menu Principale → Officina / Selezione Auto / Seleziona Pista / Gara.

enum Screen { HUB, WORKSHOP, CARS, TRACKS, AUTOSETUP, RACE }

var catalog: Catalog
var hub: MainMenuHub
var workshop: WorkshopMenu
var car_menu: CarSelectMenu
var track_menu: TrackSelectMenu
var auto_setup_panel: AutoSetupPanel
var race: Node2D

var selected_car_id: String = ""
var selected_track_id: String = ""
var loadout: Dictionary = {}
var auto_setup_enabled: bool = false
var screen: int = Screen.HUB
var _vertical: bool = false
var _layout_locked: bool = false


func _ready() -> void:
	RenderingServer.set_default_clear_color(UiChrome.BG)
	catalog = Catalog.new()
	catalog.load_all()
	selected_car_id = catalog.default_car_id
	selected_track_id = catalog.default_track_id
	loadout = catalog.loadout_for_car(selected_car_id)
	_show_hub()


func _hide_menus() -> void:
	if hub != null:
		hub.visible = false
	if workshop != null:
		workshop.visible = false
	if car_menu != null:
		car_menu.visible = false
	if track_menu != null:
		track_menu.visible = false
	if auto_setup_panel != null:
		auto_setup_panel.visible = false
		auto_setup_panel.set_process(false)


func _show_hub() -> void:
	_teardown_race()
	_hide_menus()
	screen = Screen.HUB
	if hub == null:
		hub = MainMenuHub.new()
		hub.name = "MainMenuHub"
		hub.officina_pressed.connect(_show_workshop)
		hub.car_select_pressed.connect(_show_cars)
		hub.track_select_pressed.connect(_show_tracks)
		hub.race_pressed.connect(_show_race)
		hub.auto_setup_pressed.connect(_show_auto_setup)
		hub.auto_setup_toggled.connect(_on_auto_setup_toggled)
		hub.layout_changed.connect(_on_layout_changed)
		add_child(hub)
	hub.visible = true
	hub.bind_session(catalog, selected_car_id, selected_track_id, auto_setup_enabled)
	if _layout_locked:
		hub.set_layout_vertical(_vertical)
	UiChrome.play_bgm("play_menu")


func _show_workshop() -> void:
	_teardown_race()
	_hide_menus()
	screen = Screen.WORKSHOP
	if workshop == null:
		workshop = WorkshopMenu.new()
		workshop.name = "Workshop"
		workshop.loadout_changed.connect(_on_session_changed)
		workshop.back_pressed.connect(_show_hub)
		workshop.layout_changed.connect(_on_layout_changed)
		add_child(workshop)
	workshop.visible = true
	workshop.bind_session(catalog, loadout, selected_car_id)
	if _layout_locked:
		workshop.set_layout_vertical(_vertical)
	UiChrome.play_bgm("play_menu")


func _show_cars() -> void:
	_teardown_race()
	_hide_menus()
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
	UiChrome.play_bgm("play_menu")


func _show_tracks() -> void:
	_teardown_race()
	_hide_menus()
	screen = Screen.TRACKS
	if track_menu == null:
		track_menu = TrackSelectMenu.new()
		track_menu.name = "TrackSelect"
		track_menu.track_confirmed.connect(_on_track_confirmed)
		track_menu.back_pressed.connect(_show_hub)
		track_menu.layout_changed.connect(_on_layout_changed)
		add_child(track_menu)
	track_menu.visible = true
	track_menu.bind_catalog(catalog, selected_track_id)
	if _layout_locked:
		track_menu.set_layout_vertical(_vertical)
	UiChrome.play_bgm("play_overworld")


func _show_auto_setup() -> void:
	if not auto_setup_enabled:
		return
	_teardown_race()
	_hide_menus()
	screen = Screen.AUTOSETUP
	if auto_setup_panel == null:
		auto_setup_panel = AutoSetupPanel.new()
		auto_setup_panel.name = "AutoSetup"
		auto_setup_panel.apply_pressed.connect(_on_auto_setup_applied)
		auto_setup_panel.race_pressed.connect(_show_race)
		auto_setup_panel.back_pressed.connect(_show_hub)
		auto_setup_panel.layout_changed.connect(_on_layout_changed)
		add_child(auto_setup_panel)
	auto_setup_panel.visible = true
	if _layout_locked:
		auto_setup_panel.set_layout_vertical(_vertical)
	auto_setup_panel.start_benchmark(catalog, selected_track_id, selected_car_id, AutoSetup.DEFAULT_ITERATIONS)
	UiChrome.play_bgm("play_menu")


func _show_race() -> void:
	_hide_menus()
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
	UiChrome.play_bgm("play_race")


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


func _on_auto_setup_toggled(enabled: bool) -> void:
	auto_setup_enabled = enabled


func _on_auto_setup_applied(new_loadout: Dictionary) -> void:
	if new_loadout.is_empty():
		return
	loadout = new_loadout.duplicate(true)
	if str(loadout.get("car_id", "")).is_empty():
		loadout["car_id"] = selected_car_id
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
