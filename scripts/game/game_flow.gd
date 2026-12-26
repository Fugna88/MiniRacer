extends Node

## Pre-race flow: Scegli Auto → Scegli Pista → Officina / Gara.

enum Screen { CARS, TRACKS, RACE }

var catalog: Catalog
var car_menu: CarSelectMenu
var track_menu: TrackSelectMenu
var race: Node2D

var selected_car_id: String = ""
var selected_track_id: String = ""
var loadout: Dictionary = {}
var screen: int = Screen.CARS
var _vertical: bool = false
var _layout_locked: bool = false


func _ready() -> void:
	RenderingServer.set_default_clear_color(UiChrome.BG)
	catalog = Catalog.new()
	catalog.load_all()
	selected_car_id = catalog.default_car_id
	selected_track_id = catalog.default_track_id
	loadout = catalog.loadout_for_car(selected_car_id)
	_play_menu_audio()
	_show_cars()


func _show_cars() -> void:
	_teardown_race()
	_teardown_track_menu()
	screen = Screen.CARS
	if car_menu == null:
		car_menu = CarSelectMenu.new()
		car_menu.name = "CarSelect"
		car_menu.car_confirmed.connect(_on_car_confirmed)
		car_menu.layout_changed.connect(_on_layout_changed)
		add_child(car_menu)
	car_menu.visible = true
	car_menu.bind_catalog(catalog, selected_car_id)
	if _layout_locked:
		car_menu.set_layout_vertical(_vertical)
	_play_menu_audio()


func _show_tracks() -> void:
	_teardown_race()
	if car_menu != null:
		car_menu.visible = false
	screen = Screen.TRACKS
	if track_menu == null:
		track_menu = TrackSelectMenu.new()
		track_menu.name = "TrackSelect"
		track_menu.track_confirmed.connect(_on_track_confirmed)
		track_menu.back_pressed.connect(_show_cars)
		track_menu.layout_changed.connect(_on_layout_changed)
		add_child(track_menu)
	track_menu.visible = true
	track_menu.bind_catalog(catalog, selected_track_id)
	if _layout_locked:
		track_menu.set_layout_vertical(_vertical)
	_play_menu_audio()


func _show_race() -> void:
	if car_menu != null:
		car_menu.visible = false
	if track_menu != null:
		track_menu.visible = false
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


func _on_car_confirmed(car_id: String) -> void:
	if car_id != selected_car_id:
		selected_car_id = car_id
		loadout = catalog.loadout_for_car(selected_car_id, loadout)
	elif str(loadout.get("car_id", "")) != selected_car_id:
		loadout = catalog.loadout_for_car(selected_car_id, loadout)
	_show_tracks()


func _on_track_confirmed(track_id: String) -> void:
	if not catalog.is_track_playable(track_id):
		return
	selected_track_id = track_id
	_show_race()


func _on_menu_requested() -> void:
	if race != null:
		if race.has_method("current_loadout"):
			loadout = race.current_loadout()
		if race.has_method("is_vertical_layout"):
			_vertical = race.is_vertical_layout()
			_layout_locked = true
	_show_cars()


func _on_session_changed(new_loadout: Dictionary) -> void:
	loadout = new_loadout.duplicate(true)


func _on_layout_changed(vertical: bool) -> void:
	_vertical = vertical
	_layout_locked = true


func _teardown_race() -> void:
	if race != null:
		race.queue_free()
		race = null


func _teardown_track_menu() -> void:
	if track_menu != null:
		track_menu.visible = false


func _play_menu_audio() -> void:
	var audio: Node = UiChrome.audio_node()
	if audio != null and audio.has_method("play_menu"):
		audio.call("play_menu")
