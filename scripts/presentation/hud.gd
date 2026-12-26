class_name RaceHud
extends CanvasLayer

signal loadout_changed(loadout: Dictionary)
signal restart_pressed

var _lap: Label
var _speed: Label
var _time: Label
var _status: Label
var _stats: Label
var _title: Label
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
var _option_buttons: Dictionary = {}
var _category_labels: Array[Label] = []
var _category_list: VBoxContainer
var _catalog: Catalog
var _loadout: Dictionary = {}
var _open: bool = false
var _updating_ui: bool = false
var _ui_scale: float = 1.0


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	call_deferred("_on_resize")


func bind_catalog(catalog: Catalog, loadout: Dictionary) -> void:
	_catalog = catalog
	_loadout = loadout.duplicate(true)
	_rebuild_options()
	_refresh_stats()
	_on_resize()


func current_loadout() -> Dictionary:
	return _loadout.duplicate(true)


func update_from_snapshot(snap: Dictionary, player_index: int, laps_total: int, countdown: float) -> void:
	var cars: Array = snap.get("cars", [])
	if player_index < 0 or player_index >= cars.size():
		return
	var car: Dictionary = cars[player_index]
	var lap_shown: int = mini(int(car.get("lap", 0)) + (0 if bool(car.get("finished", false)) else 1), laps_total)
	if bool(car.get("finished", false)):
		lap_shown = laps_total
	_lap.text = "Giro %d/%d" % [lap_shown, laps_total]
	_speed.text = "Velocità %.1f" % float(car.get("speed", 0.0))
	_time.text = "Tempo %.2fs" % float(snap.get("time", 0.0))
	_battery.value = float(car.get("battery", 1.0)) * 100.0
	_stability.value = float(car.get("stability", 1.0)) * 100.0
	if countdown > 0.0:
		_status.text = "VIA TRA %d" % int(ceil(countdown))
		_status.modulate = Color(1.0, 0.92, 0.35)
	elif bool(car.get("course_out", false)):
		_status.text = "FUORI PISTA"
		_status.modulate = Color(1.0, 0.35, 0.28)
	elif bool(car.get("finished", false)):
		_status.text = "ARRIVO  %.2fs" % float(car.get("finish_time", 0.0))
		_status.modulate = Color(0.55, 1.0, 0.55)
	elif bool(car.get("on_underpass", false)):
		_status.text = "SOTTOPASSO"
		_status.modulate = Color(0.75, 0.85, 1.0)
	elif bool(car.get("on_bridge", false)):
		_status.text = "PONTE"
		_status.modulate = Color(0.95, 0.9, 0.55)
	elif float(car.get("stability", 1.0)) < 0.45:
		_status.text = "INSTABILE"
		_status.modulate = Color(1.0, 0.7, 0.25)
	else:
		_status.text = "IN GARA"
		_status.modulate = Color(0.85, 0.95, 0.9)


func _build() -> void:
	_top = PanelContainer.new()
	_top.name = "TopBar"
	_top.mouse_filter = Control.MOUSE_FILTER_STOP
	_top.add_theme_stylebox_override("panel", _panel_style())
	_root.add_child(_top)

	var top_box := VBoxContainer.new()
	_top.add_child(top_box)

	_title = Label.new()
	_title.text = "MiniRacer  ·  Block 1"
	_title.add_theme_font_size_override("font_size", 20)
	top_box.add_child(_title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	top_box.add_child(row)
	_lap = _make_label("Giro 1/3")
	_speed = _make_label("Velocità 0.0")
	_time = _make_label("Tempo 0.00s")
	_status = _make_label("IN GARA")
	row.add_child(_lap)
	row.add_child(_speed)
	row.add_child(_time)
	row.add_child(_status)

	_battery = _make_bar(Color(0.25, 0.75, 0.38))
	_stability = _make_bar(Color(0.35, 0.62, 0.95))
	top_box.add_child(_labeled_bar("Batteria", _battery))
	top_box.add_child(_labeled_bar("Stabilità", _stability))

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

	var shop := VBoxContainer.new()
	shop.add_theme_constant_override("separation", 6)
	_officina.add_child(shop)

	_shop_title = Label.new()
	_shop_title.text = "Setup / Officina"
	_shop_title.add_theme_font_size_override("font_size", 18)
	shop.add_child(_shop_title)

	_hint = Label.new()
	_hint.text = "Scegli Stock / V1 / V2 / V3 / Estrema. Ogni cambio riavvia la gara di prova."
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.add_theme_font_size_override("font_size", 12)
	shop.add_child(_hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shop.add_child(scroll)

	_category_list = VBoxContainer.new()
	_category_list.name = "CategoryList"
	_category_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_category_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_category_list)

	var bottom := PanelContainer.new()
	bottom.name = "BottomBar"
	bottom.mouse_filter = Control.MOUSE_FILTER_STOP
	bottom.add_theme_stylebox_override("panel", _panel_style())
	_root.add_child(bottom)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	bottom.add_child(buttons)

	_toggle = Button.new()
	_toggle.text = "Setup / Officina"
	_toggle.custom_minimum_size = Vector2(180, 44)
	_toggle.pressed.connect(_toggle_officina)
	buttons.add_child(_toggle)

	_restart = Button.new()
	_restart.text = "Riavvia"
	_restart.custom_minimum_size = Vector2(120, 44)
	_restart.pressed.connect(func() -> void: restart_pressed.emit())
	buttons.add_child(_restart)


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
	for cat_id in Catalog.CATEGORY_ORDER:
		var category: Dictionary = _catalog.get_category(cat_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var label := Label.new()
		label.text = str(category.get("nome", cat_id))
		label.custom_minimum_size = Vector2(132.0 * _ui_scale, 0)
		label.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
		row.add_child(label)
		var option := OptionButton.new()
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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


func _refresh_stats() -> void:
	if _catalog == null or _stats == null:
		return
	var setup: CarSetup = _catalog.assemble_setup(_loadout)
	_stats.text = "Vel %.0f   Acc %.0f   Grip %.0f   Stab %.0f   Risk %+.0f%%   Totale %d CR" % [
		setup.vel, setup.acc, setup.grip, setup.stab, setup.risk, setup.cost_cr
	]


func _toggle_officina() -> void:
	_open = not _open
	_officina.visible = _open
	_toggle.text = "Chiudi Officina" if _open else "Setup / Officina"
	_on_resize()


func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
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
	if caption == "Batteria":
		_battery_caption = label
	elif caption == "Stabilità":
		_stability_caption = label
	return row


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.08, 0.86)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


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
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var display: Vector2 = _display_size()
	if display.x <= 0.0 or vp.x <= 0.0:
		return 1.0
	# canvas_items stretch shrinks a wide viewport onto a phone; scale HUD back up.
	return clampf(vp.x / display.x, 1.0, 3.6)


func _is_compact() -> bool:
	return _display_size().x < 720.0 or get_viewport().get_visible_rect().size.x < 720.0


func _apply_ui_scale() -> void:
	var s: float = _ui_scale
	if _title != null:
		_title.add_theme_font_size_override("font_size", int(round(20.0 * s)))
	if _shop_title != null:
		_shop_title.add_theme_font_size_override("font_size", int(round(18.0 * s)))
	if _hint != null:
		_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hint.add_theme_font_size_override("font_size", int(round(12.0 * s)))
		if _is_compact():
			_hint.text = "Scegli Stock / V1 / V2 / V3 / Estrema.\nOgni cambio riavvia la gara di prova."
		else:
			_hint.text = "Scegli Stock / V1 / V2 / V3 / Estrema. Ogni cambio riavvia la gara di prova."
	if _stats != null:
		_stats.add_theme_font_size_override("font_size", int(round(13.0 * s)))
	for label in [_lap, _speed, _time, _status, _battery_caption, _stability_caption]:
		if label != null:
			label.add_theme_font_size_override("font_size", int(round(16.0 * s)))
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
	if _restart != null:
		_restart.add_theme_font_size_override("font_size", int(round(16.0 * s)))
	for label in _category_labels:
		if label != null:
			label.custom_minimum_size = Vector2(132.0 * s, 0.0)
			label.add_theme_font_size_override("font_size", int(round(14.0 * s)))
	for option in _option_buttons.values():
		if option != null:
			option.custom_minimum_size = Vector2(180.0 * s, 36.0 * s)
			option.add_theme_font_size_override("font_size", int(round(14.0 * s)))
			_scale_option_popup(option)


func _scale_option_popup(option: OptionButton) -> void:
	var popup: PopupMenu = option.get_popup()
	if popup == null:
		return
	var s: float = _ui_scale
	popup.add_theme_font_size_override("font_size", int(round(16.0 * s)))
	popup.add_theme_constant_override("v_separation", int(round(12.0 * s)))
	popup.add_theme_constant_override("item_start_padding", int(round(12.0 * s)))
	popup.add_theme_constant_override("item_end_padding", int(round(12.0 * s)))


func _on_resize() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	_ui_scale = _compute_ui_scale()
	_apply_ui_scale()
	var bottom: Control = _root.get_node("BottomBar")
	var margin: float = 10.0 * _ui_scale
	_top.position = Vector2(margin, margin)
	_top.custom_minimum_size = Vector2(minf(520.0 * _ui_scale, size.x - margin * 2.0), 0.0)
	_top.reset_size()
	bottom.size = Vector2(size.x - margin * 2.0, 60.0 * _ui_scale)
	bottom.position = Vector2(margin, size.y - bottom.size.y - margin)
	var compact: bool = _is_compact()
	_toggle.custom_minimum_size = Vector2((150.0 if compact else 180.0) * _ui_scale, 44.0 * _ui_scale)
	_restart.custom_minimum_size = Vector2(120.0 * _ui_scale, 44.0 * _ui_scale)
	if _open:
		var panel_w: float = size.x - margin * 2.0 if compact else minf(460.0 * _ui_scale, size.x - margin * 2.0)
		var panel_h: float = minf(size.y * (0.62 if compact else 0.70), size.y - 150.0 * _ui_scale)
		_officina.custom_minimum_size = Vector2(panel_w, 0.0)
		_officina.size = Vector2(panel_w, panel_h)
		if _hint != null:
			var hint_w: float = maxf(panel_w - 36.0 * _ui_scale, 80.0)
			_hint.custom_minimum_size = Vector2(hint_w, 0.0)
			_hint.size = Vector2(hint_w, _hint.size.y)
		if compact:
			_officina.position = Vector2(margin, size.y - bottom.size.y - panel_h - margin * 2.0)
		else:
			_officina.position = Vector2(size.x - panel_w - margin, margin)
	_stats.custom_minimum_size = Vector2(_top.size.x - 24.0 * _ui_scale, 0.0)
