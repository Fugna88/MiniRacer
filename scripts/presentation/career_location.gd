class_name CareerLocation
extends CanvasLayer

signal back_pressed
signal garage_cars_pressed
signal workshop_pressed
signal shop_pressed
signal race_requested(payload: Dictionary)
signal layout_changed(vertical: bool)
signal shop_upgrades_pressed

var catalog: Catalog
var career: CareerState
var location_id: String = "garage"
var _root: Control
var _bg: TextureRect
var _header: PanelContainer
var _title: Label
var _subtitle: Label
var _layout_btn: Button
var _audio_btn: Button
var _body: VBoxContainer
var _status: Label
var _back: Button
var _layout_locked: bool = false
var _vertical: bool = false
var _ui_scale: float = 1.0
var tournament_active: bool = false
var tournament_index: int = 0
var tournament_wins: int = 0
var tournament_points: int = 0
var _shop_races_open: bool = false


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()


func bind_state(p_catalog: Catalog, p_career: CareerState, p_location_id: String) -> void:
	catalog = p_catalog
	career = p_career
	location_id = p_location_id
	_shop_races_open = false
	_rebuild()
	_on_resize()


func is_vertical_layout() -> bool:
	return _vertical


func set_layout_vertical(vertical: bool) -> void:
	_layout_locked = true
	_vertical = vertical
	_on_resize()
	layout_changed.emit(_vertical)


func apply_race_result(result: Dictionary) -> void:
	if career == null:
		return
	var kind: String = str(result.get("kind", "single"))
	var won: bool = bool(result.get("won", false))
	var track_id: String = str(result.get("track_id", ""))
	if kind == "single":
		var payout: int = career.record_single_result(track_id, won)
		_status.text = "Single race  ·  %s  ·  +%d CR" % ["WIN" if won else "FINISH", payout]
	elif kind == "tournament":
		if won:
			tournament_wins += 1
			tournament_points += 3
		else:
			tournament_points += 1
		tournament_index += 1
		var tracks: Array[String] = CareerData.location_tracks(location_id)
		if tournament_index >= tracks.size():
			tournament_active = false
			if tournament_wins >= 2:
				var bonus: int = career.record_tournament_win(location_id)
				_status.text = "Tournament complete  ·  %d/3 wins  ·  +%d CR  ·  Boss unlocked" % [tournament_wins, bonus]
			else:
				_status.text = "Tournament complete  ·  %d/3 wins  ·  need 2 wins to unlock the Boss" % tournament_wins
			tournament_index = 0
			tournament_wins = 0
			tournament_points = 0
		else:
			_status.text = "Tournament %d/3  ·  wins %d  ·  next race ready" % [tournament_index, tournament_wins]
			_start_tournament_race()
			return
	elif kind == "boss":
		if won:
			var location: Dictionary = CareerData.location_by_id(location_id)
			var payout_boss: int = career.record_boss_win(location_id, int(location.get("index", 1)))
			_status.text = "Boss defeated  ·  +%d CR" % payout_boss
		else:
			_status.text = "Boss race lost. Tune the car and try again."
	_rebuild()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_bg = UiChrome.make_cover_background(AssetsManifest.path_for("bg_garage_pc"))
	_root.add_child(_bg)

	_header = PanelContainer.new()
	_header.name = "Header"
	_header.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_header)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	_header.add_child(header_row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(titles)
	_title = Label.new()
	_title.name = "Title"
	UiChrome.apply_label(_title, 24, UiChrome.CREAM, true)
	titles.add_child(_title)
	_subtitle = Label.new()
	UiChrome.apply_label(_subtitle, 14, UiChrome.ACCENT)
	titles.add_child(_subtitle)
	_layout_btn = Button.new()
	_layout_btn.name = "LayoutToggle"
	UiChrome.apply_button(_layout_btn, 15)
	_layout_btn.pressed.connect(func() -> void: set_layout_vertical(not _vertical))
	header_row.add_child(_layout_btn)
	_audio_btn = Button.new()
	_audio_btn.name = "AudioToggle"
	UiChrome.apply_button(_audio_btn, 15)
	_audio_btn.pressed.connect(func() -> void:
		UiChrome.toggle_audio()
		UiChrome.sync_audio_button(_audio_btn)
	)
	header_row.add_child(_audio_btn)

	_body = VBoxContainer.new()
	_body.name = "LocationBody"
	_body.add_theme_constant_override("separation", 8)
	_root.add_child(_body)
	_status = Label.new()
	_status.name = "LocationStatus"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiChrome.apply_label(_status, 14, UiChrome.CREAM)
	_body.add_child(_status)
	_back = Button.new()
	_back.name = "BackToMap"
	_back.text = "BACK TO MAP"
	UiChrome.apply_button(_back, 15)
	_back.pressed.connect(func() -> void: back_pressed.emit())
	_root.add_child(_back)


func _rebuild() -> void:
	if _body == null:
		return
	for child in _body.get_children():
		if child != _status:
			child.queue_free()
	var location: Dictionary = CareerData.location_by_id(location_id)
	_title.text = str(location.get("label", location_id.capitalize()))
	var credits: int = career.credits if career != null else 0
	_subtitle.text = "Career  ·  %d CR  ·  Bosses %d/4" % [credits, career.bosses_defeated() if career != null else 0]
	if location_id == "garage":
		_add_action("SelectCar", "SELECT CAR", func() -> void: garage_cars_pressed.emit())
		_add_action("OpenWorkshop", "WORKSHOP", func() -> void: workshop_pressed.emit())
	if location_id == "shop" and not _shop_races_open:
		_rebuild_shop_hub()
		return
	_add_section("Single Races")
	for track_id in CareerData.location_tracks(location_id):
		var captured: String = track_id
		var wins: int = 0
		if career != null:
			wins = int(career.single_wins.get(track_id, 0))
		var caption: String = catalog.track_display_name(track_id) if catalog != null else track_id
		_add_action("Single_%s" % track_id, "RACE  %s   wins %d" % [caption, wins], func() -> void: _start_single(captured))
	var tourney_done: bool = career != null and career.is_tournament_won(location_id)
	_add_action("StartTournament", "TOURNAMENT 3/3%s" % ("  ·  CLEARED" if tourney_done else ""), func() -> void: _start_tournament())
	var boss: Dictionary = CareerData.boss_for_location(int(location.get("index", 1)))
	var boss_ready: bool = career != null and career.is_boss_unlocked(location_id)
	var boss_label: String = "BOSS  %s" % str(boss.get("boss_name", "Boss"))
	if not boss_ready:
		boss_label += "  ·  LOCKED"
	elif career.is_boss_won(location_id):
		boss_label += "  ·  DEFEATED"
	var boss_btn: Button = _add_action("StartBoss", boss_label, func() -> void: _start_boss())
	boss_btn.disabled = not boss_ready
	if _status.text.is_empty():
		_status.text = "Pick a single race, run the 3-track tournament, or challenge the Boss."


func _rebuild_shop_hub() -> void:
	_title.text = UiTexts.t("shop_hub_title", "Hobby Shop")
	_add_action("BuyCar", UiTexts.t("shop_hub_buy_car"), func() -> void: shop_pressed.emit())
	_add_action("BuyUpgrades", UiTexts.t("shop_hub_buy_upgrades"), func() -> void: shop_upgrades_pressed.emit())
	var race_btn: Button = _add_action("ShopRace", UiTexts.t("shop_hub_race"), func() -> void: _on_shop_race())
	race_btn.disabled = false
	if _status.text.is_empty():
		_status.text = UiTexts.t("shop_hub_title", "Hobby Shop")
	_back.text = UiTexts.t("shop_hub_back", "BACK TO MAP")


func _on_shop_race() -> void:
	if career == null or not career.shop_race_unlocked():
		_status.text = UiTexts.t("shop_hub_race_locked")
		return
	_shop_races_open = true
	_rebuild()


func _add_section(text: String) -> void:
	var label := Label.new()
	label.text = text
	UiChrome.apply_label(label, 16, UiChrome.ACCENT, true)
	_body.add_child(label)


func _add_action(node_name: String, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(0, 44)
	UiChrome.apply_button(button, 15, true)
	button.pressed.connect(callback)
	_body.add_child(button)
	return button


func _player_payload(kind: String, track_id: String) -> Dictionary:
	var loadout: Dictionary = career.setup_for_car(catalog, career.active_car_id)
	return {
		"kind": kind,
		"location_id": location_id,
		"track_id": track_id,
		"car_id": career.active_car_id,
		"loadout": loadout,
	}


func _start_single(track_id: String) -> void:
	race_requested.emit(_player_payload("single", track_id))


func _start_tournament() -> void:
	tournament_active = true
	tournament_index = 0
	tournament_wins = 0
	tournament_points = 0
	_start_tournament_race()


func _start_tournament_race() -> void:
	var tracks: Array[String] = CareerData.location_tracks(location_id)
	if tournament_index >= tracks.size():
		return
	race_requested.emit(_player_payload("tournament", tracks[tournament_index]))


func _start_boss() -> void:
	var location: Dictionary = CareerData.location_by_id(location_id)
	var boss: Dictionary = CareerData.boss_for_location(int(location.get("index", 1)))
	var payload: Dictionary = _player_payload("boss", str(boss.get("track", "")))
	payload["boss"] = boss
	race_requested.emit(payload)


func _maybe_autolayout() -> void:
	if _layout_locked:
		return
	_vertical = UiChrome.is_portrait(get_viewport())


func _on_resize() -> void:
	if get_viewport() == null or _root == null:
		return
	_ui_scale = UiChrome.ui_scale(get_viewport())
	_maybe_autolayout()
	UiChrome.apply_menu_background(_bg, "bg_shop" if location_id == "shop" else "bg_garage", _vertical)
	_layout_btn.text = "HUD: Portrait" if _vertical else "HUD: Landscape"
	UiChrome.sync_audio_button(_audio_btn)
	var size: Vector2 = get_viewport().get_visible_rect().size
	var pad: Vector4 = UiChrome.padded_margin(get_viewport(), _ui_scale)
	_header.position = Vector2(pad.x, pad.y)
	_header.size = Vector2(size.x - pad.x - pad.z, 0.0)
	_header.reset_size()
	var top: float = _header.position.y + _header.size.y + 10.0 * _ui_scale
	_body.position = Vector2(pad.x, top)
	_body.size = Vector2(size.x - pad.x - pad.z, size.y - top - pad.w - 56.0 * _ui_scale)
	_back.position = Vector2(pad.x, size.y - pad.w - 48.0 * _ui_scale)
	_back.size = Vector2(200.0 * _ui_scale, 44.0 * _ui_scale)
	if location_id == "shop" and not _shop_races_open:
		UiChrome.apply_ui_layout("career_shop_hub", self, _vertical)
	else:
		UiChrome.apply_ui_layout("career_location_%s" % location_id, self, _vertical)
