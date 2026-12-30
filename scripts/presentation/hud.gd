class_name RaceHud
extends CanvasLayer

signal loadout_changed(loadout: Dictionary)
signal restart_pressed
signal layout_changed(vertical: bool)
signal menu_pressed

enum LayoutMode { HORIZONTAL, VERTICAL }

var _lap: Label
var _sector: Label
var _pos: Label
var _speed: Label
var _time: Label
var _status: Label
var _stats: Label
var _title: Label
var _car_badge: Label
var _car_thumb: TextureRect
var _shop_title: Label
var _hint: Label
var _battery: ProgressBar
var _stability: ProgressBar
var _battery_caption: Label
var _stability_caption: Label
var _root: Control
var _top: PanelContainer
var _officina: PanelContainer
var _toggle: Button
var _restart: Button
var _layout_btn: Button
var _menu_btn: Button
var _audio_btn: Button
var _metrics_row: GridContainer
var _buttons: GridContainer
var _option_buttons: Dictionary = {}
var _category_labels: Array[Label] = []
var _category_list: VBoxContainer
var _layout_option: OptionButton
var _layout_label: Label
var _catalog: Catalog
var _loadout: Dictionary = {}
var _open: bool = false
var _updating_ui: bool = false
var _ui_scale: float = 1.0
var _layout: int = LayoutMode.HORIZONTAL
var _layout_locked: bool = false
var _minimap: RaceMinimap
var _bottom: PanelContainer
var _shop_scroll: ScrollContainer
var _shop_box: VBoxContainer
var _last_lap_text: String = ""
var _last_sector_text: String = ""
var _last_pos_text: String = ""
var _last_speed_text: String = ""
var _last_time_text: String = ""
var _last_status_text: String = ""
var _last_battery: float = -1.0
var _last_stability: float = -1.0


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	call_deferred("_on_resize")


func set_career_mode(enabled: bool) -> void:
	if _toggle != null:
		_toggle.visible = not enabled
	if _restart != null:
		_restart.visible = not enabled
	if enabled and _officina != null:
		_open = false
		_officina.visible = false
	if _menu_btn != null and enabled:
		_menu_btn.text = "Career Map"


func bind_catalog(catalog: Catalog, loadout: Dictionary) -> void:
	_catalog = catalog
	_loadout = loadout.duplicate(true)
	_rebuild_options()
	_refresh_stats()
	_on_resize()


func bind_car(car: Dictionary, image_path: String) -> void:
	if _title != null:
		var car_name: String = str(car.get("nome", "")).strip_edges()
		if car_name.is_empty():
			_title.text = "MiniRacer  ·  Block 7"
		else:
			_title.text = "MiniRacer  ·  %s" % car_name
	if _car_badge != null:
		var categoria: String = str(car.get("categoria", "")).strip_edges()
		_car_badge.text = categoria if not categoria.is_empty() else "Workshop / Race"
		_car_badge.visible = true
	if _car_thumb != null:
		_car_thumb.texture = UiChrome.load_menu_texture(image_path)
		_car_thumb.visible = _car_thumb.texture != null


func bind_track(track: RaceTrack, car_color: Color) -> void:
	if _minimap == null:
		return
	_minimap.setup(track)
	_minimap.set_car_color(car_color)


func current_loadout() -> Dictionary:
	return _loadout.duplicate(true)


func is_vertical_layout() -> bool:
	return _layout == LayoutMode.VERTICAL


func set_layout_vertical(vertical: bool) -> void:
	_layout_locked = true
	_layout = LayoutMode.VERTICAL if vertical else LayoutMode.HORIZONTAL
	_refresh_layout_button()
	_on_resize()
	layout_changed.emit(is_vertical_layout())


func update_minimap(pos: Vector3) -> void:
	if _minimap != null:
		_minimap.set_car_world(pos)


func update_from_snapshot(snap: Dictionary, player_index: int, laps_total: int, countdown: float) -> void:
	var cars: Array = snap.get("cars", [])
	if player_index < 0 or player_index >= cars.size():
		return
	var car: Dictionary = cars[player_index]
	var lap_shown: int = mini(int(car.get("lap", 0)) + (0 if bool(car.get("finished", false)) else 1), laps_total)
	if bool(car.get("finished", false)):
		lap_shown = laps_total
	var sectors_total: int = int(snap.get("sectors_per_lap", 4))
	var sector_shown: int = clampi(int(car.get("sector", 1)), 1, sectors_total)
	var race_pos: int = int(car.get("race_pos", 1))
	var field: int = maxi(cars.size(), 1)
	_set_label(_lap, "Lap %d/%d" % [lap_shown, laps_total], "_last_lap_text")
	_set_label(_sector, "Sector %d/%d" % [sector_shown, sectors_total], "_last_sector_text")
	_set_label(_pos, "Pos: %d / %d" % [race_pos, field], "_last_pos_text")
	_set_label(_speed, "Speed %.1f" % float(car.get("speed", 0.0)), "_last_speed_text")
	_set_label(_time, "Time %.2fs" % float(snap.get("time", 0.0)), "_last_time_text")
	var battery: float = float(car.get("battery", 1.0)) * 100.0
	var stability: float = float(car.get("stability", 1.0)) * 100.0
	if absf(battery - _last_battery) >= 0.2:
		_battery.value = battery
		_last_battery = battery
	if absf(stability - _last_stability) >= 0.2:
		_stability.value = stability
		_last_stability = stability
	var status_text := "RACING"
	var status_color := Color(0.85, 0.95, 0.9)
	if countdown > 0.0:
		status_text = "START IN %d" % int(ceil(countdown))
		status_color = Color(1.0, 0.92, 0.35)
	elif bool(car.get("course_out", false)):
		status_text = "COURSE OUT  %.1fs" % maxf(float(car.get("course_out_timer", 0.0)), 0.0)
		status_color = Color(1.0, 0.35, 0.28)
	elif bool(car.get("retired_battery", false)) or str(car.get("dnf_reason", "")) == "retired_battery":
		status_text = "BATTERY OUT"
		status_color = Color(1.0, 0.45, 0.28)
	elif bool(car.get("retired", false)):
		status_text = "DNF"
		status_color = Color(1.0, 0.45, 0.28)
	elif bool(car.get("finished", false)):
		status_text = "FINISH  %.2fs" % float(car.get("finish_time", 0.0))
		status_color = Color(0.55, 1.0, 0.55)
	elif bool(car.get("coasting", false)):
		status_text = "COASTING"
		status_color = Color(1.0, 0.82, 0.35)
	elif bool(car.get("airborne", false)):
		status_text = "JUMP"
		status_color = Color(0.55, 0.85, 1.0)
	elif bool(car.get("landing", false)):
		status_text = "LANDING"
		status_color = Color(1.0, 0.82, 0.35)
	elif bool(car.get("on_underpass", false)):
		status_text = "UNDERPASS"
		status_color = Color(0.75, 0.85, 1.0)
	elif bool(car.get("on_lane_changer", false)):
		status_text = "LANE CHANGER"
		status_color = Color(0.75, 0.9, 1.0)
	elif bool(car.get("on_bridge", false)):
		status_text = "BRIDGE"
		status_color = Color(0.95, 0.9, 0.55)
	elif bool(car.get("on_bump", false)):
		status_text = "BUMP"
		status_color = Color(0.95, 0.82, 0.35)
	elif bool(car.get("on_banked", false)):
		status_text = "BANKED"
		status_color = Color(1.0, 0.55, 0.45)
	elif float(car.get("stability", 1.0)) < 0.45:
		status_text = "UNSTABLE"
		status_color = Color(1.0, 0.7, 0.25)
	if status_text != _last_status_text:
		_status.text = status_text
		_status.modulate = status_color
		_last_status_text = status_text
	if _minimap != null:
		_minimap.set_cars(cars)


func _set_label(label: Label, text: String, last_prop: String) -> void:
	if label == null:
		return
	if str(get(last_prop)) == text:
		return
	label.text = text
	set(last_prop, text)


func _build() -> void:
	_top = PanelContainer.new()
	_top.name = "TopBar"
	_top.mouse_filter = Control.MOUSE_FILTER_STOP
	_top.add_theme_stylebox_override("panel", _panel_style())
	_root.add_child(_top)

	var top_box := VBoxContainer.new()
	_top.add_child(top_box)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	top_box.add_child(title_row)
	_car_thumb = TextureRect.new()
	_car_thumb.name = "CarThumb"
	_car_thumb.custom_minimum_size = Vector2(42, 42)
	_car_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_car_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_car_thumb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_car_thumb.visible = false
	title_row.add_child(_car_thumb)
	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title_col)
	_title = Label.new()
	_title.name = "RaceTitle"
	_title.text = "MiniRacer  ·  Block 7"
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_color_override("font_color", UiChrome.CREAM)
	_title.add_theme_font_override("font", AssetsManifest.font_bold())
	title_col.add_child(_title)
	_car_badge = Label.new()
	_car_badge.name = "CarBadge"
	_car_badge.text = "Workshop / Race"
	_car_badge.add_theme_font_size_override("font_size", 12)
	_car_badge.add_theme_color_override("font_color", UiChrome.ACCENT)
	title_col.add_child(_car_badge)
	_audio_btn = Button.new()
	_audio_btn.name = "AudioToggle"
	_audio_btn.custom_minimum_size = Vector2(120, 36)
	_audio_btn.pressed.connect(_toggle_audio)
	title_row.add_child(_audio_btn)
	_refresh_audio_button()
	var audio: Node = UiChrome.audio_node()
	if audio != null and audio.has_signal("mute_changed"):
		audio.mute_changed.connect(_on_mute_changed)

	_metrics_row = GridContainer.new()
	_metrics_row.columns = 3
	_metrics_row.add_theme_constant_override("h_separation", 12)
	_metrics_row.add_theme_constant_override("v_separation", 4)
	top_box.add_child(_metrics_row)
	_lap = _make_label("Lap 1/3")
	_sector = _make_label("Sector 1/4")
	_pos = _make_label("Pos: 1 / 4")
	_speed = _make_label("Speed 0.0")
	_time = _make_label("Time 0.00s")
	_status = _make_label("RACING")
	_metrics_row.add_child(_lap)
	_metrics_row.add_child(_sector)
	_metrics_row.add_child(_pos)
	_metrics_row.add_child(_speed)
	_metrics_row.add_child(_time)
	_metrics_row.add_child(_status)

	_battery = _make_bar(Color(0.25, 0.75, 0.38))
	_stability = _make_bar(Color(0.35, 0.62, 0.95))
	top_box.add_child(_labeled_bar("Battery", _battery))
	top_box.add_child(_labeled_bar("Stability", _stability))

	_stats = Label.new()
	_stats.add_theme_font_size_override("font_size", 13)
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top_box.add_child(_stats)

	_officina = PanelContainer.new()
	_officina.name = "Officina"
	_officina.mouse_filter = Control.MOUSE_FILTER_STOP
	_officina.add_theme_stylebox_override("panel", _panel_style())
	_officina.visible = false
	_officina.clip_contents = true
	_root.add_child(_officina)

	_shop_box = VBoxContainer.new()
	_shop_box.add_theme_constant_override("separation", 6)
	_shop_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_officina.add_child(_shop_box)
	var shop: VBoxContainer = _shop_box

	_shop_title = Label.new()
	_shop_title.text = "Workshop / Race"
	_shop_title.add_theme_font_size_override("font_size", 18)
	shop.add_child(_shop_title)

	_hint = Label.new()
	_hint.text = "Choose Chassis Type and Stock / V1 / V2 / V3 / Extreme. Each change restarts the test race."
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.add_theme_font_size_override("font_size", 12)
	shop.add_child(_hint)

	_shop_scroll = ScrollContainer.new()
	_shop_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shop_scroll.custom_minimum_size = Vector2(0, 64)
	shop.add_child(_shop_scroll)
	var scroll: ScrollContainer = _shop_scroll

	_category_list = VBoxContainer.new()
	_category_list.name = "CategoryList"
	_category_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_category_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_category_list)

	_minimap = RaceMinimap.new()
	_minimap.name = "Minimap"
	_root.add_child(_minimap)

	_bottom = PanelContainer.new()
	_bottom.name = "BottomBar"
	_bottom.mouse_filter = Control.MOUSE_FILTER_STOP
	_bottom.add_theme_stylebox_override("panel", _panel_style())
	_root.add_child(_bottom)
	_buttons = GridContainer.new()
	_buttons.name = "Buttons"
	_buttons.columns = 4
	_buttons.add_theme_constant_override("h_separation", 10)
	_buttons.add_theme_constant_override("v_separation", 8)
	_bottom.add_child(_buttons)
	var buttons: GridContainer = _buttons

	_toggle = Button.new()
	_toggle.name = "SetupButton"
	_toggle.text = "Setup / Workshop"
	_toggle.custom_minimum_size = Vector2(180, 44)
	_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toggle.pressed.connect(_toggle_officina)
	buttons.add_child(_toggle)

	_restart = Button.new()
	_restart.name = "RestartButton"
	_restart.text = "Restart"
	_restart.custom_minimum_size = Vector2(120, 44)
	_restart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_restart.pressed.connect(func() -> void: restart_pressed.emit())
	buttons.add_child(_restart)

	_layout_btn = Button.new()
	_layout_btn.name = "LayoutToggle"
	_layout_btn.text = "HUD: Landscape"
	_layout_btn.custom_minimum_size = Vector2(132, 44)
	_layout_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layout_btn.pressed.connect(_toggle_layout)
	buttons.add_child(_layout_btn)

	_menu_btn = Button.new()
	_menu_btn.name = "MenuButton"
	_menu_btn.text = "Change Car/Track"
	_menu_btn.custom_minimum_size = Vector2(168, 44)
	_menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_btn.pressed.connect(func() -> void: menu_pressed.emit())
	buttons.add_child(_menu_btn)


func _rebuild_options() -> void:
	if _catalog == null:
		return
	if _category_list == null:
		return
	for child in _category_list.get_children():
		child.queue_free()
	_option_buttons.clear()
	_category_labels.clear()
	_updating_ui = true
	_add_layout_selector()
	for cat_id in Catalog.CATEGORY_ORDER:
		var category: Dictionary = _catalog.get_category(cat_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var label := Label.new()
		label.text = _catalog.category_display_name(cat_id)
		label.add_theme_font_override("font", AssetsManifest.font_regular())
		label.custom_minimum_size = Vector2(132.0 * _ui_scale, 0)
		label.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
		row.add_child(label)
		var option := OptionButton.new()
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.fit_to_longest_item = false
		option.clip_text = true
		option.custom_minimum_size = Vector2(180.0 * _ui_scale, 36.0 * _ui_scale)
		option.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
		_scale_option_popup(option)
		var selected_id: String = str(_loadout.get(cat_id, "stock"))
		var selected_idx: int = 0
		var pezzi: Variant = category.get("pezzi", [])
		if typeof(pezzi) == TYPE_ARRAY:
			var idx: int = 0
			for item in pezzi:
				if typeof(item) != TYPE_DICTIONARY:
					continue
				var part: Dictionary = item
				var caption := "Stock"
				if str(part.get("id", "stock")) != "stock":
					caption = "%s · %s" % [str(part.get("tier", "")), str(part.get("nome", ""))]
				option.add_item(caption)
				option.set_item_metadata(idx, str(part.get("id", "stock")))
				if str(part.get("id", "")) == selected_id:
					selected_idx = idx
				idx += 1
		option.select(selected_idx)
		var captured: String = cat_id
		option.item_selected.connect(func(index: int) -> void: _on_part_selected(captured, option, index))
		row.add_child(option)
		_category_list.add_child(row)
		_option_buttons[cat_id] = option
		_category_labels.append(label)
	_updating_ui = false


func _on_part_selected(category_id: String, option: OptionButton, index: int) -> void:
	if _updating_ui:
		return
	_loadout[category_id] = str(option.get_item_metadata(index))
	_refresh_stats()
	loadout_changed.emit(_loadout.duplicate(true))


func _add_layout_selector() -> void:
	if _catalog == null or _category_list == null:
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_layout_label = Label.new()
	_layout_label.text = "Chassis Type"
	_layout_label.custom_minimum_size = Vector2(132.0 * _ui_scale, 0)
	_layout_label.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	row.add_child(_layout_label)
	_layout_option = OptionButton.new()
	_layout_option.name = "LayoutSelector"
	_layout_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layout_option.fit_to_longest_item = false
	_layout_option.clip_text = true
	_layout_option.custom_minimum_size = Vector2(180.0 * _ui_scale, 36.0 * _ui_scale)
	_layout_option.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_scale_option_popup(_layout_option)
	var selected_id: String = str(_loadout.get("layout", _catalog.default_layout_id))
	var selected_idx: int = 0
	var idx: int = 0
	for layout in _catalog.layouts:
		_layout_option.add_item(_catalog.layout_display_name(str(layout.get("id", ""))))
		_layout_option.set_item_metadata(idx, str(layout.get("id", "")))
		if str(layout.get("id", "")) == selected_id:
			selected_idx = idx
		idx += 1
	_layout_option.select(selected_idx)
	_layout_option.item_selected.connect(_on_layout_selected)
	row.add_child(_layout_option)
	_category_list.add_child(row)
	_category_labels.append(_layout_label)


func _on_layout_selected(index: int) -> void:
	if _updating_ui or _layout_option == null:
		return
	_loadout["layout"] = str(_layout_option.get_item_metadata(index))
	_refresh_stats()
	loadout_changed.emit(_loadout.duplicate(true))


func _refresh_stats() -> void:
	if _catalog == null or _stats == null:
		return
	var setup: CarSetup = _catalog.assemble_setup(_loadout)
	_stats.text = "%s   Spd %.0f   Acc %.0f   Grip %.0f   Stab %.0f   Risk %+.0f%%   Total %d CR" % [
		_catalog.layout_display_name(setup.layout_id), setup.vel, setup.acc, setup.grip, setup.stab, setup.risk, setup.cost_cr
	]


func _toggle_officina() -> void:
	_open = not _open
	_officina.visible = _open
	_toggle.text = "Close Workshop" if _open else "Setup / Workshop"
	_on_resize()
	call_deferred("_on_resize")


func _toggle_layout() -> void:
	set_layout_vertical(_layout != LayoutMode.VERTICAL)


func _refresh_layout_button() -> void:
	if _layout_btn == null:
		return
	_layout_btn.text = "HUD: Portrait" if _layout == LayoutMode.VERTICAL else "HUD: Landscape"


func _toggle_audio() -> void:
	UiChrome.toggle_audio()
	_refresh_audio_button()


func _on_mute_changed(_muted: bool) -> void:
	_refresh_audio_button()


func _refresh_audio_button() -> void:
	UiChrome.sync_audio_button(_audio_btn)


func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", UiChrome.CREAM)
	label.add_theme_font_override("font", AssetsManifest.font_regular())
	return label


func _make_bar(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(160, 14)
	bar.modulate = color
	return bar


func _labeled_bar(caption: String, bar: ProgressBar) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size = Vector2(84, 0)
	row.add_child(label)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bar)
	if caption == "Battery":
		_battery_caption = label
	elif caption == "Stability":
		_stability_caption = label
	return row


func _panel_style() -> StyleBoxFlat:
	return UiChrome.hud_panel_style()


func _window_size() -> Vector2:
	var win: Vector2i = DisplayServer.window_get_size()
	if win.x > 0 and win.y > 0:
		return Vector2(win)
	return get_viewport().get_visible_rect().size


func _display_size() -> Vector2:
	if OS.has_feature("web"):
		var width_variant: Variant = JavaScriptBridge.eval("window.innerWidth", true)
		var height_variant: Variant = JavaScriptBridge.eval("window.innerHeight", true)
		var width: float = float(width_variant) if width_variant != null else 0.0
		var height: float = float(height_variant) if height_variant != null else 0.0
		if width > 0.0 and height > 0.0:
			return Vector2(width, height)
	return _window_size()


func _compute_ui_scale() -> float:
	if get_viewport() == null:
		return 1.0
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var display: Vector2 = _display_size()
	if display.x <= 0.0 or vp.x <= 0.0:
		return 1.0
	# canvas_items stretch shrinks a wide viewport onto a phone; scale HUD back up.
	return clampf(vp.x / display.x, 1.0, 3.6)


func _is_compact() -> bool:
	if get_viewport() == null:
		return _display_size().x < 720.0
	return _display_size().x < 720.0 or get_viewport().get_visible_rect().size.x < 720.0


func _apply_ui_scale() -> void:
	var s: float = _ui_scale
	if _title != null:
		_title.add_theme_font_size_override("font_size", int(round(20.0 * s)))
		_title.add_theme_color_override("font_color", UiChrome.CREAM)
	if _car_badge != null:
		_car_badge.add_theme_font_size_override("font_size", int(round(12.0 * s)))
		_car_badge.add_theme_color_override("font_color", UiChrome.ACCENT)
	if _car_thumb != null:
		_car_thumb.custom_minimum_size = Vector2(42.0 * s, 42.0 * s)
	if _shop_title != null:
		_shop_title.add_theme_font_size_override("font_size", int(round(18.0 * s)))
	if _hint != null:
		_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hint.add_theme_font_size_override("font_size", int(round(12.0 * s)))
		if _is_compact() or _layout == LayoutMode.VERTICAL:
			_hint.text = "Choose Chassis Type and Stock / V1 / V2 / V3 / Extreme.\nEach change restarts the test race."
		else:
			_hint.text = "Choose Chassis Type and Stock / V1 / V2 / V3 / Extreme.\nEach change restarts the test race."
	if _stats != null:
		_stats.add_theme_font_size_override("font_size", int(round(13.0 * s)))
	for label in [_lap, _sector, _pos, _speed, _time, _status, _battery_caption, _stability_caption]:
		if label != null:
			label.add_theme_font_size_override("font_size", int(round(16.0 * s)))
			label.add_theme_color_override("font_color", UiChrome.CREAM)
	if _battery_caption != null:
		_battery_caption.custom_minimum_size = Vector2(84.0 * s, 0.0)
	if _stability_caption != null:
		_stability_caption.custom_minimum_size = Vector2(84.0 * s, 0.0)
	if _battery != null:
		_battery.custom_minimum_size = Vector2(160.0 * s, 14.0 * s)
	if _stability != null:
		_stability.custom_minimum_size = Vector2(160.0 * s, 14.0 * s)
	if _toggle != null:
		_toggle.add_theme_font_size_override("font_size", int(round(16.0 * s)))
		_toggle.add_theme_font_override("font", AssetsManifest.font_bold())
	if _restart != null:
		_restart.add_theme_font_size_override("font_size", int(round(16.0 * s)))
		_restart.add_theme_font_override("font", AssetsManifest.font_bold())
	if _layout_btn != null:
		_layout_btn.add_theme_font_size_override("font_size", int(round(15.0 * s)))
		_layout_btn.add_theme_font_override("font", AssetsManifest.font_bold())
	if _menu_btn != null:
		_menu_btn.add_theme_font_size_override("font_size", int(round(15.0 * s)))
		_menu_btn.add_theme_font_override("font", AssetsManifest.font_bold())
		if _restart != null and not _restart.visible:
			_menu_btn.text = "Career Map"
		else:
			_menu_btn.text = "Menu" if (_is_compact() or _layout == LayoutMode.VERTICAL) else "Change Car/Track"
	if _audio_btn != null:
		_audio_btn.add_theme_font_size_override("font_size", int(round(14.0 * s)))
		_audio_btn.custom_minimum_size = Vector2(120.0 * s, 36.0 * s)
		_refresh_audio_button()
	for label in _category_labels:
		if label != null:
			label.custom_minimum_size = Vector2(132.0 * s, 0.0)
			label.add_theme_font_size_override("font_size", int(round(14.0 * s)))
	for option in _option_buttons.values():
		if option != null:
			option.custom_minimum_size = Vector2(180.0 * s, 36.0 * s)
			option.add_theme_font_size_override("font_size", int(round(14.0 * s)))
			_scale_option_popup(option)
	if _layout_option != null:
		_layout_option.custom_minimum_size = Vector2(180.0 * s, 36.0 * s)
		_layout_option.add_theme_font_size_override("font_size", int(round(14.0 * s)))
		_scale_option_popup(_layout_option)


func _scale_option_popup(option: OptionButton) -> void:
	var popup: PopupMenu = option.get_popup()
	if popup == null:
		return
	var s: float = _ui_scale
	popup.add_theme_font_size_override("font_size", int(round(16.0 * s)))
	popup.add_theme_constant_override("v_separation", int(round(12.0 * s)))
	popup.add_theme_constant_override("item_start_padding", int(round(12.0 * s)))
	popup.add_theme_constant_override("item_end_padding", int(round(12.0 * s)))


func _maybe_autolayout() -> void:
	if _layout_locked:
		return
	var display: Vector2 = _display_size()
	var vp: Vector2 = display
	if get_viewport() != null:
		vp = get_viewport().get_visible_rect().size
	var portrait: bool = display.y > display.x + 40.0 or vp.y > vp.x + 40.0
	_layout = LayoutMode.VERTICAL if portrait else LayoutMode.HORIZONTAL
	_refresh_layout_button()


func _on_resize() -> void:
	if get_viewport() == null:
		return
	var size: Vector2 = get_viewport().get_visible_rect().size
	_ui_scale = _compute_ui_scale()
	_maybe_autolayout()
	_apply_ui_scale()
	var pad: Vector4 = UiChrome.padded_margin(get_viewport(), _ui_scale)
	var margin: float = pad.x
	var vertical: bool = _layout == LayoutMode.VERTICAL
	var compact: bool = _is_compact() or vertical
	_top.position = Vector2(pad.x, pad.y)
	if vertical:
		_top.custom_minimum_size = Vector2(size.x - pad.x - pad.z, 0.0)
		_metrics_row.columns = 1
	else:
		_top.custom_minimum_size = Vector2(minf(720.0 * _ui_scale, size.x - pad.x - pad.z), 0.0)
		_metrics_row.columns = 3
	_top.reset_size()
	_top.size.x = minf(_top.size.x, size.x - pad.x - pad.z)
	_top.size.y = minf(_top.size.y, size.y - pad.y - pad.w)
	if _top.position.y + _top.size.y > size.y - pad.w:
		_top.position.y = maxf(pad.y, size.y - pad.w - _top.size.y)

	_buttons.columns = 1 if vertical else 4
	var button_h: float = 44.0 * _ui_scale
	var bottom_h: float = ((button_h * 4.0) + (8.0 * _ui_scale * 3.0) + (20.0 * _ui_scale)) if vertical else (button_h + 16.0 * _ui_scale)
	_bottom.custom_minimum_size = Vector2(size.x - pad.x - pad.z, bottom_h)
	_bottom.size = Vector2(size.x - pad.x - pad.z, bottom_h)
	_bottom.position = Vector2(pad.x, size.y - bottom_h - pad.w)
	_bottom.reset_size()
	_toggle.custom_minimum_size = Vector2((150.0 if compact else 180.0) * _ui_scale, button_h)
	_restart.custom_minimum_size = Vector2(120.0 * _ui_scale, button_h)
	_layout_btn.custom_minimum_size = Vector2((120.0 if compact else 132.0) * _ui_scale, button_h)
	if _menu_btn != null:
		_menu_btn.custom_minimum_size = Vector2((150.0 if compact else 168.0) * _ui_scale, button_h)

	var map_side: float = (112.0 if vertical or compact else 148.0) * minf(_ui_scale, 1.35)
	if _minimap != null:
		_minimap.apply_metrics(map_side)
		_minimap.position = Vector2(
			size.x - map_side - pad.z,
			size.y - _bottom.size.y - map_side - pad.w - margin
		)

	if _open:
		var panel_w: float = size.x - pad.x - pad.z if compact else minf(460.0 * _ui_scale, size.x - pad.x - pad.z)
		panel_w = minf(panel_w, size.x - pad.x - pad.z)
		var top_reserved: float = _top.position.y + maxf(_top.size.y, _top.get_combined_minimum_size().y) + margin
		var reserved_bottom: float = maxf(_bottom.size.y, bottom_h) + pad.w + margin
		var available_h: float = size.y - reserved_bottom - margin
		if compact:
			available_h = size.y - top_reserved - reserved_bottom
		available_h = maxf(available_h, 140.0 * _ui_scale)
		var panel_h: float = available_h
		_officina.custom_minimum_size = Vector2(panel_w, panel_h)
		_officina.size = Vector2(panel_w, panel_h)
		if _shop_box != null:
			_shop_box.custom_minimum_size = Vector2(maxf(panel_w - 24.0 * _ui_scale, 80.0), 0.0)
		if _shop_scroll != null:
			_shop_scroll.custom_minimum_size = Vector2(0.0, 64.0 * _ui_scale)
		if _hint != null:
			var hint_w: float = maxf(panel_w - 36.0 * _ui_scale, 80.0)
			_hint.custom_minimum_size = Vector2(hint_w, 0.0)
			_hint.size = Vector2(hint_w, _hint.size.y)
			_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if compact:
			_officina.position = Vector2(pad.x, top_reserved)
		else:
			_officina.position = Vector2(maxf(pad.x, size.x - panel_w - pad.z), pad.y)
		_officina.size = Vector2(panel_w, panel_h)
		_officina.set_deferred("size", Vector2(panel_w, panel_h))
		if _officina.position.x + panel_w > size.x - pad.z:
			_officina.position.x = maxf(pad.x, size.x - panel_w - pad.z)
	_stats.custom_minimum_size = Vector2(_top.size.x - 24.0 * _ui_scale, 0.0)
	UiChrome.apply_ui_layout("race_hud", self, _layout == LayoutMode.VERTICAL)
	if _open:
		UiChrome.apply_ui_layout("race_officina", self, _layout == LayoutMode.VERTICAL)
