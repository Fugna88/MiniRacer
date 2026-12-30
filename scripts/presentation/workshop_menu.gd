class_name WorkshopMenu
extends CanvasLayer

signal loadout_changed(loadout: Dictionary)
signal confirm_pressed
signal back_pressed
signal layout_changed(vertical: bool)

const HIGHLIGHT_CATEGORIES: Array[String] = ["motore", "rapporti", "trasmissione", "gomme", "rulli", "telaio"]

var catalog: Catalog
var loadout: Dictionary = {}
var selected_category: String = "motore"
var career_mode: bool = false
var career_state: CareerState
var body_on: bool = true
var _root: Control
var _bg: TextureRect
var _header: PanelContainer
var _title: Label
var _subtitle: Label
var _layout_btn: Button
var _audio_btn: Button
var _bench: Control
var _chassis: TextureRect
var _highlight: TextureRect
var _body: TextureRect
var _body_btn: Button
var _panel: PanelContainer
var _scroll: ScrollContainer
var _list: VBoxContainer
var _stats: StatBars
var _slots: Label
var _compat: Label
var _back: Button
var _confirm: Button
var _layout_option: OptionButton
var _option_buttons: Dictionary = {}
var _category_buttons: Dictionary = {}
var _layout_locked: bool = false
var _vertical: bool = false
var _ui_scale: float = 1.0
var _updating_ui: bool = false
var _prev_stats: Dictionary = {}
var _spec: Dictionary = {}


func _ready() -> void:
	_load_spec()
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	call_deferred("_on_resize")


func bind_catalog(p_catalog: Catalog, p_loadout: Dictionary) -> void:
	catalog = p_catalog
	loadout = catalog.sanitize_loadout(p_loadout)
	_prev_stats = {}
	_rebuild_options()
	_refresh_visuals()
	_refresh_stats()
	_on_resize()


func bind_career(p_career: CareerState) -> void:
	career_mode = p_career != null
	career_state = p_career
	_rebuild_options()
	_refresh_stats()


func current_loadout() -> Dictionary:
	return loadout.duplicate(true)


func is_vertical_layout() -> bool:
	return _vertical


func set_layout_vertical(vertical: bool) -> void:
	_layout_locked = true
	_vertical = vertical
	_refresh_layout_button()
	_on_resize()
	layout_changed.emit(_vertical)


func _load_spec() -> void:
	_spec = {}
	var path: String = AssetsManifest.path_for("workshop_layer_spec")
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) == TYPE_DICTIONARY:
		_spec = parsed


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
	_title.text = "Workshop"
	UiChrome.apply_label(_title, 24, UiChrome.CREAM, true)
	titles.add_child(_title)
	_subtitle = Label.new()
	_subtitle.text = "Garage  ·  Chassis and upgrades"
	UiChrome.apply_label(_subtitle, 14, UiChrome.ACCENT)
	titles.add_child(_subtitle)
	_layout_btn = Button.new()
	_layout_btn.name = "LayoutToggle"
	_layout_btn.text = "HUD: Landscape"
	UiChrome.apply_button(_layout_btn, 15)
	_layout_btn.pressed.connect(_toggle_layout)
	header_row.add_child(_layout_btn)
	_audio_btn = Button.new()
	_audio_btn.name = "AudioToggle"
	UiChrome.apply_button(_audio_btn, 15)
	_audio_btn.pressed.connect(_toggle_audio)
	header_row.add_child(_audio_btn)
	UiChrome.sync_audio_button(_audio_btn)

	_bench = Control.new()
	_bench.name = "Workbench"
	_bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bench)
	_chassis = _layer_rect("ChassisBase")
	_highlight = _layer_rect("ComponentHighlight")
	_body = _layer_rect("BodyShell")
	_bench.add_child(_chassis)
	_bench.add_child(_highlight)
	_bench.add_child(_body)

	_body_btn = Button.new()
	_body_btn.name = "BodyToggle"
	_body_btn.text = "BODY: ON"
	UiChrome.apply_button(_body_btn, 15, true)
	_body_btn.pressed.connect(_toggle_body)
	_root.add_child(_body_btn)

	_panel = PanelContainer.new()
	_panel.name = "WorkshopPanel"
	_panel.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	_stats = StatBars.new()
	_stats.name = "WorkshopStats"
	box.add_child(_stats)
	_slots = Label.new()
	_slots.name = "WorkshopSlots"
	_slots.text = "Slots: 0 / 5"
	UiChrome.apply_label(_slots, 14, UiChrome.ACCENT)
	box.add_child(_slots)
	_compat = Label.new()
	_compat.name = "WorkshopCompat"
	_compat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiChrome.apply_label(_compat, 13)
	box.add_child(_compat)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "WorkshopList"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)
	_confirm = Button.new()
	_confirm.name = "ConfirmSetup"
	_confirm.text = "CONFIRM SETUP"
	UiChrome.apply_button(_confirm, 16, true)
	_confirm.pressed.connect(func() -> void:
		if catalog != null and not bool(catalog.validate_loadout(loadout).get("ok", false)):
			return
		UiChrome.play_ui("sfx_ui_prompt")
		loadout_changed.emit(loadout.duplicate(true))
		confirm_pressed.emit()
	)
	box.add_child(_confirm)
	_back = Button.new()
	_back.name = "BackToCars"
	_back.text = "BACK"
	UiChrome.apply_button(_back, 16)
	_back.pressed.connect(func() -> void: back_pressed.emit())
	box.add_child(_back)


func _layer_rect(node_name: String) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = node_name
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return rect


func _rebuild_options() -> void:
	if catalog == null or _list == null:
		return
	for child in _list.get_children():
		child.queue_free()
	_option_buttons.clear()
	_category_buttons.clear()
	_updating_ui = true
	_add_layout_selector()
	for cat_id in Catalog.CATEGORY_ORDER:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var pick := Button.new()
		pick.name = "Category_%s" % cat_id
		pick.text = catalog.category_display_name(cat_id)
		pick.custom_minimum_size = Vector2(132, 40)
		UiChrome.apply_button(pick, 13, cat_id == selected_category)
		var captured_cat: String = cat_id
		pick.pressed.connect(func() -> void: _select_category(captured_cat))
		row.add_child(pick)
		_category_buttons[cat_id] = pick
		var option := OptionButton.new()
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.fit_to_longest_item = false
		option.clip_text = true
		UiChrome.apply_option_button(option, 14)
		var selected_id: String = str(loadout.get(cat_id, "stock"))
		var selected_idx: int = 0
		var category: Dictionary = catalog.get_category(cat_id)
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
				var car_id: String = str(loadout.get("car_id", ""))
				var chassis: String = catalog.chassis_code_for_car(car_id) if not car_id.is_empty() else catalog.chassis_code_for_layout(str(loadout.get("layout", catalog.default_layout_id)))
				if str(part.get("id", "stock")) != "stock" and not catalog.is_part_compatible(part, chassis):
					caption += " · incompatible"
				if career_mode and career_state != null and str(part.get("id", "stock")) != "stock" and not career_state.owns_part(cat_id, str(part.get("id", ""))):
					caption += " · not owned"
				option.add_item(caption)
				option.set_item_metadata(idx, str(part.get("id", "stock")))
				if str(part.get("id", "")) == selected_id:
					selected_idx = idx
				idx += 1
		option.select(selected_idx)
		option.item_selected.connect(func(index: int) -> void: _on_part_selected(captured_cat, option, index))
		row.add_child(option)
		_list.add_child(row)
		_option_buttons[cat_id] = option
	_updating_ui = false


func _add_layout_selector() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label := Label.new()
	label.text = "Chassis Type"
	label.custom_minimum_size = Vector2(132, 0)
	UiChrome.apply_label(label, 14)
	row.add_child(label)
	_layout_option = OptionButton.new()
	_layout_option.name = "LayoutSelector"
	_layout_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiChrome.apply_option_button(_layout_option, 14)
	var selected_id: String = str(loadout.get("layout", catalog.default_layout_id))
	var selected_idx: int = 0
	var idx: int = 0
	var car_id: String = str(loadout.get("car_id", ""))
	var allowed_layouts: Array[String] = []
	if not car_id.is_empty():
		allowed_layouts = catalog.compatible_layout_ids(car_id)
	for layout in catalog.layouts:
		var layout_id: String = str(layout.get("id", ""))
		if not allowed_layouts.is_empty() and not allowed_layouts.has(layout_id):
			continue
		_layout_option.add_item(catalog.layout_display_name(layout_id))
		_layout_option.set_item_metadata(idx, layout_id)
		if layout_id == selected_id:
			selected_idx = idx
		idx += 1
	_layout_option.select(selected_idx)
	_layout_option.item_selected.connect(_on_layout_selected)
	row.add_child(_layout_option)
	_list.add_child(row)


func _select_category(category_id: String) -> void:
	selected_category = category_id
	for cat_id in _category_buttons.keys():
		var button: Button = _category_buttons[cat_id]
		if button != null:
			UiChrome.apply_button(button, 13, str(cat_id) == selected_category)
	_refresh_visuals()


func _on_part_selected(category_id: String, option: OptionButton, index: int) -> void:
	if _updating_ui:
		return
	selected_category = category_id
	var previous: String = str(loadout.get(category_id, "stock"))
	var next_part: String = str(option.get_item_metadata(index))
	if career_mode and career_state != null and not career_state.owns_part(category_id, next_part):
		_updating_ui = true
		_rebuild_options()
		_updating_ui = false
		return
	loadout[category_id] = next_part
	var report: Dictionary = catalog.validate_loadout(loadout)
	if not bool(report.get("ok", false)):
		loadout[category_id] = previous
		_updating_ui = true
		_rebuild_options()
		_updating_ui = false
		_refresh_stats()
		return
	UiChrome.play_ui("sfx_ui_equip")
	_refresh_visuals()
	_refresh_stats()
	loadout_changed.emit(loadout.duplicate(true))


func _on_layout_selected(index: int) -> void:
	if _updating_ui or _layout_option == null:
		return
	var previous_layout: String = str(loadout.get("layout", catalog.default_layout_id))
	loadout["layout"] = str(_layout_option.get_item_metadata(index))
	if not bool(catalog.validate_loadout(loadout).get("ok", false)):
		loadout["layout"] = previous_layout
		_refresh_stats()
		return
	selected_category = "telaio"
	UiChrome.play_ui("sfx_ui_equip")
	_refresh_visuals()
	_refresh_stats()
	loadout_changed.emit(loadout.duplicate(true))


func _toggle_body() -> void:
	body_on = not body_on
	_body_btn.text = "BODY: ON" if body_on else "BODY: OFF"
	UiChrome.play_ui("sfx_ui_arrow")
	_refresh_visuals()


func _refresh_visuals() -> void:
	if catalog == null:
		return
	var layout_id: String = str(loadout.get("layout", catalog.default_layout_id))
	var car_id: String = str(loadout.get("car_id", catalog.default_car_id))
	var fm: bool = layout_id.begins_with("anteriore_")
	_chassis.texture = AssetsManifest.texture(catalog.chassis_key_for_layout(layout_id))
	_chassis.flip_h = false
	var highlight_key: String = catalog.highlight_key_for_category(selected_category)
	_highlight.visible = not highlight_key.is_empty()
	if _highlight.visible:
		_highlight.texture = AssetsManifest.texture(highlight_key)
		_highlight.flip_h = fm
		_chassis.modulate = Color(0.42, 0.42, 0.45, 1.0)
	else:
		_chassis.modulate = Color.WHITE
	_body.texture = AssetsManifest.texture(catalog.car_cutout_key(car_id))
	_body.visible = body_on
	_body.modulate = Color(1, 1, 1, 0.92 if _highlight.visible else 1.0)
	_place_car()


func _refresh_stats() -> void:
	if catalog == null or _stats == null:
		return
	var setup: CarSetup = catalog.assemble_setup(loadout)
	var current: Dictionary = catalog.display_stats(setup)
	var car_id: String = str(loadout.get("car_id", catalog.default_car_id))
	var maximum: Dictionary = catalog.max_display_stats(car_id, str(loadout.get("layout", catalog.default_layout_id)))
	_stats.set_stats(current, maximum, _prev_stats)
	_prev_stats = current.duplicate(true)
	var report: Dictionary = catalog.validate_loadout(loadout)
	if _slots != null:
		_slots.text = "Slots: %d / %d" % [int(report.get("slots_used", 0)), int(report.get("slots_total", 5))]
	if _compat != null:
		var errors: Array = report.get("errors", [])
		if bool(report.get("ok", false)):
			_compat.text = "Chassis %s · setup valid" % str(report.get("chassis", ""))
		else:
			_compat.text = "Invalid setup: %s" % ", ".join(PackedStringArray(errors))
	if _confirm != null:
		_confirm.disabled = not bool(report.get("ok", false))


func _toggle_layout() -> void:
	set_layout_vertical(not _vertical)


func _toggle_audio() -> void:
	UiChrome.toggle_audio()
	UiChrome.sync_audio_button(_audio_btn)


func _refresh_layout_button() -> void:
	if _layout_btn != null:
		_layout_btn.text = "HUD: Portrait" if _vertical else "HUD: Landscape"


func _maybe_autolayout() -> void:
	if _layout_locked:
		return
	_vertical = UiChrome.is_portrait(get_viewport())
	_refresh_layout_button()


func _bench_pivot() -> Vector2:
	var key: String = "garage_9x16_normalized_pivot" if _vertical else "garage_16x9_normalized_pivot"
	var placement: Variant = _spec.get("recommended_bench_placement", {})
	if typeof(placement) == TYPE_DICTIONARY:
		var raw: Variant = (placement as Dictionary).get(key, [])
		if typeof(raw) == TYPE_ARRAY and (raw as Array).size() >= 2:
			return Vector2(float(raw[0]), float(raw[1]))
	return Vector2(0.50, 0.54) if _vertical else Vector2(0.36, 0.72)


func _place_car() -> void:
	if _bg == null or _chassis == null:
		return
	var view: Vector2 = get_viewport().get_visible_rect().size
	var tex_size := Vector2(1280, 720) if not _vertical else Vector2(720, 1280)
	if _bg.texture != null:
		tex_size = Vector2(_bg.texture.get_width(), _bg.texture.get_height())
	var cover: Rect2 = UiChrome.cover_rect(view, tex_size)
	var pivot_n: Vector2 = _bench_pivot()
	var pivot_px := Vector2(cover.position.x + pivot_n.x * cover.size.x, cover.position.y + pivot_n.y * cover.size.y)
	var spec_pivot := Vector2(256, 420)
	var raw_pivot: Variant = _spec.get("pivot", [256, 420])
	if typeof(raw_pivot) == TYPE_ARRAY and (raw_pivot as Array).size() >= 2:
		spec_pivot = Vector2(float(raw_pivot[0]), float(raw_pivot[1]))
	var side: float = clampf(minf(view.x, view.y) * (0.42 if _vertical else 0.46), 180.0, 420.0)
	var scale: float = side / 512.0
	var origin: Vector2 = pivot_px - spec_pivot * scale
	for layer in [_chassis, _highlight, _body]:
		if layer == null:
			continue
		layer.position = origin
		layer.size = Vector2(side, side)
	if _body_btn != null:
		_body_btn.position = Vector2(origin.x, origin.y + side + 8.0)
		_body_btn.custom_minimum_size = Vector2(maxf(side * 0.55, 140.0), 44.0 * _ui_scale)
		_body_btn.size = _body_btn.custom_minimum_size


func _on_resize() -> void:
	if get_viewport() == null or _root == null:
		return
	_ui_scale = UiChrome.ui_scale(get_viewport())
	_maybe_autolayout()
	UiChrome.apply_menu_background(_bg, "bg_garage", _vertical)
	_title.add_theme_font_size_override("font_size", int(round(24.0 * _ui_scale)))
	_subtitle.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_layout_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
	_audio_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
	_stats.set_ui_scale(_ui_scale)
	var size: Vector2 = get_viewport().get_visible_rect().size
	var pad: Vector4 = UiChrome.padded_margin(get_viewport(), _ui_scale)
	_header.position = Vector2(pad.x, pad.y)
	_header.size = Vector2(size.x - pad.x - pad.z, 0.0)
	_header.reset_size()
	var top: float = _header.position.y + maxf(_header.size.y, 64.0) + pad.x
	if _vertical:
		_panel.position = Vector2(pad.x, size.y * 0.52)
		_panel.size = Vector2(size.x - pad.x - pad.z, maxf(size.y - _panel.position.y - pad.w, 180.0))
	else:
		_panel.position = Vector2(size.x * 0.52, top)
		_panel.size = Vector2(size.x - _panel.position.x - pad.z, maxf(size.y - top - pad.w, 180.0))
	_back.custom_minimum_size = Vector2(180.0 * _ui_scale, 44.0 * _ui_scale)
	_confirm.custom_minimum_size = Vector2(220.0 * _ui_scale, 48.0 * _ui_scale)
	_refresh_visuals()
	UiChrome.apply_ui_layout("workshop", self, _vertical)
