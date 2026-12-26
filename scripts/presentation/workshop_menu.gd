class_name WorkshopMenu
extends CanvasLayer

signal loadout_changed(loadout: Dictionary)
signal confirm_pressed
signal back_pressed
signal layout_changed(vertical: bool)

var catalog: Catalog
var loadout: Dictionary = {}
var _root: Control
var _bg: TextureRect
var _header: PanelContainer
var _title: Label
var _subtitle: Label
var _layout_btn: Button
var _audio_btn: Button
var _panel: PanelContainer
var _scroll: ScrollContainer
var _list: VBoxContainer
var _stats: Label
var _back: Button
var _confirm: Button
var _layout_option: OptionButton
var _option_buttons: Dictionary = {}
var _layout_locked: bool = false
var _vertical: bool = false
var _ui_scale: float = 1.0
var _updating_ui: bool = false


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	call_deferred("_on_resize")


func bind_catalog(p_catalog: Catalog, p_loadout: Dictionary) -> void:
	catalog = p_catalog
	loadout = p_loadout.duplicate(true)
	_rebuild_options()
	_refresh_stats()
	_on_resize()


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


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_bg = UiChrome.make_cover_background(Catalog.MENU_HUB_DIR + "bg_garage_workshop.png")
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
	_title.text = "Officina"
	UiChrome.apply_label(_title, 24)
	titles.add_child(_title)
	_subtitle = Label.new()
	_subtitle.text = "Garage  ·  Tipo Telaio e upgrade"
	UiChrome.apply_label(_subtitle, 14, UiChrome.ACCENT)
	titles.add_child(_subtitle)
	_layout_btn = Button.new()
	_layout_btn.name = "LayoutToggle"
	_layout_btn.text = "HUD: Orizz."
	UiChrome.apply_button(_layout_btn, 15)
	_layout_btn.pressed.connect(_toggle_layout)
	header_row.add_child(_layout_btn)
	_audio_btn = Button.new()
	_audio_btn.name = "AudioToggle"
	UiChrome.apply_button(_audio_btn, 15)
	_audio_btn.pressed.connect(_toggle_audio)
	header_row.add_child(_audio_btn)
	UiChrome.sync_audio_button(_audio_btn)

	_panel = PanelContainer.new()
	_panel.name = "WorkshopPanel"
	_panel.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	_stats = Label.new()
	_stats.name = "WorkshopStats"
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiChrome.apply_label(_stats, 14)
	box.add_child(_stats)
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
	_confirm.text = "CONFERMA SETUP"
	UiChrome.apply_button(_confirm, 16, true)
	_confirm.pressed.connect(func() -> void:
		loadout_changed.emit(loadout.duplicate(true))
		confirm_pressed.emit()
	)
	box.add_child(_confirm)
	_back = Button.new()
	_back.name = "BackToCars"
	_back.text = "Selezione Auto"
	UiChrome.apply_button(_back, 16)
	_back.pressed.connect(func() -> void:
		back_pressed.emit()
	)
	box.add_child(_back)


func _rebuild_options() -> void:
	if catalog == null or _list == null:
		return
	for child in _list.get_children():
		child.queue_free()
	_option_buttons.clear()
	_updating_ui = true
	_add_layout_selector()
	for cat_id in Catalog.CATEGORY_ORDER:
		var category: Dictionary = catalog.get_category(cat_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var label := Label.new()
		label.text = str(category.get("nome", cat_id))
		label.custom_minimum_size = Vector2(132, 0)
		UiChrome.apply_label(label, 14)
		row.add_child(label)
		var option := OptionButton.new()
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.fit_to_longest_item = false
		option.clip_text = true
		var selected_id: String = str(loadout.get(cat_id, "stock"))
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
		_list.add_child(row)
		_option_buttons[cat_id] = option
	_updating_ui = false


func _add_layout_selector() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var label := Label.new()
	label.text = "Tipo Telaio"
	label.custom_minimum_size = Vector2(132, 0)
	UiChrome.apply_label(label, 14)
	row.add_child(label)
	_layout_option = OptionButton.new()
	_layout_option.name = "LayoutSelector"
	_layout_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var selected_id: String = str(loadout.get("layout", catalog.default_layout_id))
	var selected_idx: int = 0
	var idx: int = 0
	for layout in catalog.layouts:
		_layout_option.add_item(str(layout.get("nome", layout.get("id", ""))))
		_layout_option.set_item_metadata(idx, str(layout.get("id", "")))
		if str(layout.get("id", "")) == selected_id:
			selected_idx = idx
		idx += 1
	_layout_option.select(selected_idx)
	_layout_option.item_selected.connect(_on_layout_selected)
	row.add_child(_layout_option)
	_list.add_child(row)


func _on_part_selected(category_id: String, option: OptionButton, index: int) -> void:
	if _updating_ui:
		return
	loadout[category_id] = str(option.get_item_metadata(index))
	_refresh_stats()
	loadout_changed.emit(loadout.duplicate(true))


func _on_layout_selected(index: int) -> void:
	if _updating_ui or _layout_option == null:
		return
	loadout["layout"] = str(_layout_option.get_item_metadata(index))
	_refresh_stats()
	loadout_changed.emit(loadout.duplicate(true))


func _refresh_stats() -> void:
	if catalog == null or _stats == null:
		return
	var setup: CarSetup = catalog.assemble_setup(loadout)
	_stats.text = "%s   Vel %.0f   Acc %.0f   Grip %.0f   Stab %.0f   Risk %+.0f%%   Totale %d CR" % [
		setup.layout_name, setup.vel, setup.acc, setup.grip, setup.stab, setup.risk, setup.cost_cr
	]


func _toggle_layout() -> void:
	set_layout_vertical(not _vertical)


func _toggle_audio() -> void:
	UiChrome.toggle_audio()
	UiChrome.sync_audio_button(_audio_btn)


func _refresh_layout_button() -> void:
	if _layout_btn != null:
		_layout_btn.text = "HUD: Vert." if _vertical else "HUD: Orizz."


func _maybe_autolayout() -> void:
	if _layout_locked:
		return
	_vertical = UiChrome.is_portrait(get_viewport())
	_refresh_layout_button()


func _on_resize() -> void:
	if get_viewport() == null or _root == null:
		return
	_ui_scale = UiChrome.ui_scale(get_viewport())
	_maybe_autolayout()
	UiChrome.apply_menu_background(_bg, "bg_garage_workshop", _vertical)
	_title.add_theme_font_size_override("font_size", int(round(24.0 * _ui_scale)))
	_subtitle.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_stats.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_layout_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
	_audio_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
	var size: Vector2 = get_viewport().get_visible_rect().size
	var pad: Vector4 = UiChrome.padded_margin(get_viewport(), _ui_scale)
	_header.position = Vector2(pad.x, pad.y)
	_header.size = Vector2(size.x - pad.x - pad.z, 0.0)
	_header.reset_size()
	var top: float = _header.position.y + maxf(_header.size.y, 64.0) + pad.x
	_panel.position = Vector2(pad.x, top)
	_panel.size = Vector2(size.x - pad.x - pad.z, maxf(size.y - top - pad.w, 180.0))
	_back.custom_minimum_size = Vector2(180.0 * _ui_scale, 44.0 * _ui_scale)
	if _confirm != null:
		_confirm.custom_minimum_size = Vector2(220.0 * _ui_scale, 48.0 * _ui_scale)
		_confirm.add_theme_font_size_override("font_size", int(round(16.0 * _ui_scale)))
