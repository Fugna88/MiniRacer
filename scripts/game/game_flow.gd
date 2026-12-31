extends Node

## Arcade flow: Splash → Mode Select → Arcade Hub → Auto / Officina / Tracciato / Gara.

enum Screen { SPLASH, MODE, HUB, WORKSHOP, CARS, TRACKS, RACE, CAREER_INTRO, CAREER_MAP, CAREER_LOCATION, CAREER_SHOP }

var catalog: Catalog
var splash: TitleSplash
var mode_select: ModeSelect
var hub: MenuHub
var workshop: WorkshopMenu
var car_menu: CarSelectMenu
var track_menu: TrackSelectMenu
var race: Node2D
var career: CareerState
var career_intro: CareerIntro
var career_map: CareerMap
var career_location: CareerLocation
var career_shop: CareerShop
var dialogue: DialogueOverlay
var _fade: ColorRect
var _fade_layer: CanvasLayer
var _fade_busy: bool = false
var _career_flow: bool = false
var _career_location_id: String = "garage"
var _career_race: Dictionary = {}
var _dialogue_queue: Array[String] = []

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
	if splash.has_method("reset_start"):
		splash.reset_start()
	splash.visible = true
	_play_menu_audio()


func starts_with_mode_select() -> bool:
	## Career/Arcade select is shown after the title splash on every launch.
	return true


func _show_mode_select() -> void:
	_teardown_race()
	_hide_submenus()
	screen = Screen.MODE
	_career_flow = false
	if mode_select == null:
		mode_select = ModeSelect.new()
		mode_select.name = "ModeSelect"
		mode_select.arcade_pressed.connect(_show_hub)
		mode_select.career_pressed.connect(_enter_career)
		mode_select.career_reset.connect(_on_career_reset)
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
	_career_flow = false
	if hub == null:
		hub = MenuHub.new()
		hub.name = "MenuHub"
		hub.cars_pressed.connect(_show_cars)
		hub.tracks_pressed.connect(_show_tracks)
		hub.race_pressed.connect(_on_race_pressed)
		hub.layout_changed.connect(_on_layout_changed)
		add_child(hub)
	hub.visible = true
	hub.bind_state(catalog, selected_car_id, selected_track_id, false, car_ready, track_ready)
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
		workshop.back_pressed.connect(_on_workshop_back)
		workshop.layout_changed.connect(_on_layout_changed)
		add_child(workshop)
	workshop.visible = true
	workshop.bind_catalog(catalog, loadout)
	workshop.bind_career(career if _career_flow else null)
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
		car_menu.back_pressed.connect(_on_cars_back)
		car_menu.layout_changed.connect(_on_layout_changed)
		add_child(car_menu)
	car_menu.visible = true
	var shown_id: String = pending_car_id if not pending_car_id.is_empty() else selected_car_id
	car_menu.bind_catalog(catalog, shown_id, "career" if _career_flow else "arcade")
	if _career_flow and career != null:
		car_menu.bind_owned_cars(career.owned_cars)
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
		hub.bind_state(catalog, selected_car_id, selected_track_id, false, car_ready, track_ready)


func _on_car_picked(car_id: String) -> void:
	if car_id.is_empty():
		return
	pending_car_id = car_id
	if _career_flow and career != null:
		loadout = career.setup_for_car(catalog, car_id)
	elif car_id != selected_car_id or str(loadout.get("car_id", "")) != car_id:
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
	if _career_flow and career != null:
		career.store_setup(selected_car_id, loadout)
		_show_career_location(_career_location_id)
		return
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
	if _career_flow:
		_show_career_map()
		return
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
	if career_intro != null:
		career_intro.visible = false
	if career_map != null:
		career_map.visible = false
	if career_location != null:
		career_location.visible = false
	if career_shop != null:
		career_shop.visible = false


func _play_menu_audio() -> void:
	var audio: Node = UiChrome.audio_node()
	if audio != null and audio.has_method("play_menu"):
		audio.call("play_menu")


func _on_workshop_back() -> void:
	if _career_flow:
		_show_career_cars()
		return
	_show_cars()


func _on_cars_back() -> void:
	if _career_flow:
		_show_career_location(_career_location_id)
		return
	_show_hub()


func _on_career_reset() -> void:
	career = CareerState.wipe()


func _enter_career() -> void:
	_career_flow = true
	career = CareerState.load_or_create()
	selected_car_id = career.active_car_id
	loadout = career.setup_for_car(catalog, selected_car_id)
	if not career.intro_seen:
		_show_career_intro()
		return
	_show_career_map()
	_queue_dialogue("career_start")


func _show_career_intro() -> void:
	_teardown_race()
	_hide_submenus()
	screen = Screen.CAREER_INTRO
	if career_intro == null:
		career_intro = CareerIntro.new()
		career_intro.name = "CareerIntro"
		career_intro.finished.connect(_on_intro_finished)
		career_intro.layout_changed.connect(_on_layout_changed)
		add_child(career_intro)
	career_intro.visible = true
	if _layout_locked:
		career_intro.set_layout_vertical(_vertical)
	career_intro.play()
	_play_menu_audio()


func _on_intro_finished() -> void:
	if career != null:
		career.mark_intro_seen()
	_show_career_map()
	_queue_dialogue("career_start")


func _show_career_map() -> void:
	_teardown_race()
	_hide_submenus()
	screen = Screen.CAREER_MAP
	if career_map == null:
		career_map = CareerMap.new()
		career_map.name = "CareerMap"
		career_map.location_entered.connect(_on_career_location_entered)
		career_map.garage_pressed.connect(_show_career_cars)
		career_map.shop_pressed.connect(_show_career_shop)
		career_map.back_pressed.connect(_leave_career)
		career_map.layout_changed.connect(_on_layout_changed)
		add_child(career_map)
	career_map.visible = true
	career_map.bind_state(catalog, career)
	if _layout_locked:
		career_map.set_layout_vertical(_vertical)
	_play_overworld_audio()
	_flush_dialogue()


func _leave_career() -> void:
	_career_flow = false
	_show_mode_select()


func _on_career_location_entered(location_id: String) -> void:
	_career_location_id = location_id
	_fade_into_location(location_id)


func _fade_into_location(location_id: String) -> void:
	if _fade_busy:
		return
	_fade_busy = true
	_ensure_fade()
	_fade_layer.visible = true
	_fade.color = Color(0, 0, 0, 0)
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.75)
	tween.tween_callback(func() -> void:
		_show_career_location(location_id)
		if location_id == "garage":
			_queue_dialogue("first_garage_visit")
		elif location_id == "shop":
			_queue_dialogue("first_shop_visit")
		_flush_dialogue()
	)
	tween.tween_property(_fade, "color:a", 0.0, 0.75)
	tween.tween_callback(func() -> void:
		_fade_busy = false
		if _fade_layer != null:
			_fade_layer.visible = false
	)


func _ensure_fade() -> void:
	if _fade_layer != null:
		return
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "PoiFade"
	_fade_layer.layer = 20
	add_child(_fade_layer)
	_fade = ColorRect.new()
	_fade.name = "FadeRect"
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade.color = Color(0, 0, 0, 0)
	_fade_layer.add_child(_fade)
	_fade_layer.visible = false


func _show_career_location(location_id: String) -> void:
	_teardown_race()
	_hide_submenus()
	screen = Screen.CAREER_LOCATION
	_career_location_id = location_id
	if career_location == null:
		career_location = CareerLocation.new()
		career_location.name = "CareerLocation"
		career_location.back_pressed.connect(_show_career_map)
		career_location.garage_cars_pressed.connect(_show_career_cars)
		career_location.workshop_pressed.connect(_show_career_workshop)
		career_location.shop_pressed.connect(_show_career_shop_cars)
		career_location.shop_upgrades_pressed.connect(_show_career_shop_upgrades)
		career_location.race_requested.connect(_on_career_race_requested)
		career_location.layout_changed.connect(_on_layout_changed)
		add_child(career_location)
	career_location.visible = true
	career_location.bind_state(catalog, career, location_id)
	if _layout_locked:
		career_location.set_layout_vertical(_vertical)
	_play_menu_audio()


func _show_career_cars() -> void:
	_career_flow = true
	_career_location_id = "garage"
	selected_car_id = career.active_car_id if career != null else selected_car_id
	_show_cars()


func _show_career_workshop() -> void:
	if career != null:
		selected_car_id = career.active_car_id
		loadout = career.setup_for_car(catalog, selected_car_id)
		pending_car_id = selected_car_id
	_show_workshop()


func _show_career_shop() -> void:
	_show_career_shop_filtered("all")


func _show_career_shop_cars() -> void:
	_show_career_shop_filtered("cars")


func _show_career_shop_upgrades() -> void:
	_show_career_shop_filtered("parts")


func _show_career_shop_filtered(filter: String) -> void:
	_teardown_race()
	_hide_submenus()
	screen = Screen.CAREER_SHOP
	if career_shop == null:
		career_shop = CareerShop.new()
		career_shop.name = "CareerShop"
		career_shop.back_pressed.connect(_on_shop_back)
		career_shop.layout_changed.connect(_on_layout_changed)
		add_child(career_shop)
	career_shop.visible = true
	career_shop.bind_state(catalog, career, filter)
	if _layout_locked:
		career_shop.set_layout_vertical(_vertical)
	_play_menu_audio()
	_queue_dialogue("first_shop_visit")
	_flush_dialogue()


func _on_shop_back() -> void:
	_show_career_location("shop")


func _on_career_race_requested(payload: Dictionary) -> void:
	_career_race = payload.duplicate(true)
	var kind: String = str(payload.get("kind", "single"))
	if kind == "boss":
		var location: Dictionary = CareerData.location_by_id(str(payload.get("location_id", "")))
		_queue_dialogue("loc%d_boss_intro" % int(location.get("index", 1)))
		_flush_dialogue()
		if dialogue != null and dialogue.is_active():
			if not dialogue.finished.is_connected(_start_career_race):
				dialogue.finished.connect(_start_career_race, CONNECT_ONE_SHOT)
			return
	_start_career_race()


func _start_career_race() -> void:
	_hide_submenus()
	screen = Screen.RACE
	_teardown_race()
	var packed: PackedScene = load("res://scenes/race.tscn")
	race = packed.instantiate()
	race.name = "Race"
	var car_id: String = str(_career_race.get("car_id", career.active_car_id if career != null else catalog.default_car_id))
	var track_id: String = str(_career_race.get("track_id", catalog.default_track_id))
	var race_loadout: Dictionary = _career_race.get("loadout", loadout)
	if race.has_method("prepare_session"):
		race.prepare_session(catalog, car_id, track_id, race_loadout, _vertical, _layout_locked, _career_race)
	add_child(race)
	if race.has_signal("menu_requested"):
		race.menu_requested.connect(_on_menu_requested)
	if race.has_signal("layout_changed"):
		race.layout_changed.connect(_on_layout_changed)
	if race.has_signal("race_finished"):
		race.race_finished.connect(_on_career_race_finished)


func _on_career_race_finished(result: Dictionary) -> void:
	var kind: String = str(result.get("kind", "single"))
	var location_id: String = str(result.get("location_id", _career_location_id))
	_teardown_race()
	_show_career_location(location_id)
	if career_location != null:
		career_location.apply_race_result(result)
	if kind == "boss" and bool(result.get("won", false)):
		var location: Dictionary = CareerData.location_by_id(location_id)
		var index: int = int(location.get("index", 1))
		_queue_dialogue("loc%d_boss_win" % index)
		if index < 4:
			_queue_dialogue("loc%d_unlock" % (index + 1))
		else:
			_queue_dialogue("career_champion")
		_flush_dialogue()


func _ensure_dialogue() -> void:
	if dialogue != null:
		return
	dialogue = DialogueOverlay.new()
	dialogue.name = "DialogueOverlay"
	add_child(dialogue)


func _queue_dialogue(event_id: String) -> void:
	if event_id.is_empty():
		return
	_dialogue_queue.append(event_id)


func _flush_dialogue() -> void:
	if _dialogue_queue.is_empty():
		return
	_ensure_dialogue()
	if dialogue.finished.is_connected(_on_dialogue_finished):
		dialogue.finished.disconnect(_on_dialogue_finished)
	dialogue.finished.connect(_on_dialogue_finished)
	var event_id: String = _dialogue_queue.pop_front()
	dialogue.try_trigger(event_id, career)


func _on_dialogue_finished() -> void:
	if dialogue != null and dialogue.finished.is_connected(_on_dialogue_finished):
		dialogue.finished.disconnect(_on_dialogue_finished)
	if not _dialogue_queue.is_empty():
		_flush_dialogue()


func _play_overworld_audio() -> void:
	var audio: Node = UiChrome.audio_node()
	if audio != null and audio.has_method("play_overworld"):
		audio.call("play_overworld")
	else:
		_play_menu_audio()
