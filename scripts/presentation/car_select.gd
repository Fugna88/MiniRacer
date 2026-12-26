class_name CarSelectMenu
extends CanvasLayer

signal car_confirmed(car_id: String)
signal back_pressed
signal layout_changed(vertical: bool)

var catalog: Catalog
var selected_car_id: String = ""
var _root: Control
var _bg: TextureRect
var _back: Button
var _header: PanelContainer
var _title: Label
var _subtitle: Label
var _layout_btn: Button
var _audio_btn: Button
var _scroll: ScrollContainer
var _grid: GridContainer
var _footer: PanelContainer
var _detail: Label
var _confirm: Button
var _cards: Dictionary = {}
var _layout_locked: bool = false
var _vertical: bool = false
var _ui_scale: float = 1.0
var _press_car_id: String = ""
var _press_global: Vector2 = Vector2.ZERO
var _press_scroll_y: float = 0.0
var _press_dragged: bool = false


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	call_deferred("_on_resize")


func bind_catalog(p_catalog: Catalog, p_selected_id: String = "") -> void:
	catalog = p_catalog
	selected_car_id = p_selected_id
	_rebuild_cards()
	_refresh_selection()
	_on_resize()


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

	_bg = UiChrome.make_cover_background(Catalog.MENU_HUB_DIR + "bg_hobby_shop.png")
	_root.add_child(_bg)

	_header = PanelContainer.new()
	_header.name = "Header"
	_header.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_header)
	var header_box := VBoxContainer.new()
	header_box.add_theme_constant_override("separation", 4)
	_header.add_child(header_box)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	header_box.add_child(header_row)

	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(titles)
	_title = Label.new()
	_title.name = "Title"
	_title.text = "Selezione Auto"
	UiChrome.apply_label(_title, 24)
	titles.add_child(_title)
	_subtitle = Label.new()
	_subtitle.name = "CarSelectSubtitle"
	_subtitle.text = "Hobby Shop · 9 vetture HD (scorri per vederle tutte)"
	UiChrome.apply_label(_subtitle, 14, UiChrome.ACCENT)
	titles.add_child(_subtitle)

	_layout_btn = Button.new()
	_layout_btn.name = "LayoutToggle"
	_layout_btn.text = "HUD: Orizz."
	_layout_btn.custom_minimum_size = Vector2(132, 44)
	UiChrome.apply_button(_layout_btn, 15)
	_layout_btn.pressed.connect(_toggle_layout)
	header_row.add_child(_layout_btn)

	_audio_btn = Button.new()
	_audio_btn.name = "AudioToggle"
	_audio_btn.custom_minimum_size = Vector2(120, 44)
	UiChrome.apply_button(_audio_btn, 15)
	_audio_btn.pressed.connect(_toggle_audio)
	header_row.add_child(_audio_btn)
	UiChrome.sync_audio_button(_audio_btn)
	var audio: Node = UiChrome.audio_node()
	if audio != null and audio.has_signal("mute_changed"):
		audio.mute_changed.connect(_on_mute_changed)

	_scroll = ScrollContainer.new()
	_scroll.name = "CarScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.name = "CarGrid"
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_scroll.add_child(_grid)

	_footer = PanelContainer.new()
	_footer.name = "Footer"
	_footer.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_footer)
	var footer_box := VBoxContainer.new()
	footer_box.add_theme_constant_override("separation", 8)
	_footer.add_child(footer_box)
	_detail = Label.new()
	_detail.name = "CarDetail"
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiChrome.apply_label(_detail, 14)
	footer_box.add_child(_detail)
	_confirm = Button.new()
	_confirm.name = "ConfirmCar"
	_confirm.text = "VAI IN OFFICINA"
	_confirm.custom_minimum_size = Vector2(220, 48)
	UiChrome.apply_button(_confirm, 16, true)
	_confirm.pressed.connect(_on_confirm)
	footer_box.add_child(_confirm)
	_back = Button.new()
	_back.name = "BackToHub"
	_back.text = "Arcade Hub"
	_back.custom_minimum_size = Vector2(180, 44)
	UiChrome.apply_button(_back, 15)
	_back.pressed.connect(func() -> void: back_pressed.emit())
	footer_box.add_child(_back)


func _rebuild_cards() -> void:
	if _grid == null or catalog == null:
		return
	for child in _grid.get_children():
		child.queue_free()
	_cards.clear()
	for car in catalog.cars:
		var car_id: String = str(car.get("id", ""))
		var card := _make_card(car)
		_grid.add_child(card)
		_cards[car_id] = card


func _make_card(car: Dictionary) -> PanelContainer:
	var car_id: String = str(car.get("id", ""))
	var card := PanelContainer.new()
	card.name = "CarCard_%s" % car_id
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_theme_stylebox_override("panel", UiChrome.panel_style(car_id == selected_car_id))
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)

	var image := TextureRect.new()
	image.name = "CarImage"
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	image.custom_minimum_size = Vector2(180, 140)
	image.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	image.texture = UiChrome.load_menu_texture(catalog.car_image_path(car_id))
	box.add_child(image)

	var name_label := Label.new()
	name_label.name = "CarName"
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.text = str(car.get("nome", car_id))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiChrome.apply_label(name_label, 15)
	box.add_child(name_label)

	var cat := Label.new()
	cat.name = "CarCategory"
	cat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cat.text = str(car.get("categoria", ""))
	cat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiChrome.apply_label(cat, 12, UiChrome.ACCENT)
	box.add_child(cat)

	var layout: Dictionary = catalog.get_layout(str(car.get("layout_default", "")))
	var telaio := Label.new()
	telaio.name = "CarLayout"
	telaio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	telaio.text = "Telaio: %s" % str(layout.get("nome", car.get("layout_default", "")))
	telaio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiChrome.apply_label(telaio, 12, UiChrome.MUTED)
	box.add_child(telaio)

	card.gui_input.connect(func(event: InputEvent) -> void: _on_card_input(car_id, event))
	return card


func _on_card_input(car_id: String, event: InputEvent) -> void:
	# Godot 4 Web emulates mouse from touch. Handle mouse only so tap tracking
	# stays in one global viewport coordinate space.
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse.pressed:
			_begin_press(car_id, mouse.global_position)
		else:
			_end_press(car_id, mouse.global_position)
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _press_car_id == car_id and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_track_press(motion.global_position)


func _tap_slop_px() -> float:
	return maxf(28.0, 28.0 * _ui_scale)


func _scroll_slop_px() -> float:
	return maxf(18.0, 18.0 * _ui_scale)


func _begin_press(car_id: String, global_pos: Vector2) -> void:
	_press_car_id = car_id
	_press_global = global_pos
	_press_scroll_y = float(_scroll.scroll_vertical) if _scroll != null else 0.0
	_press_dragged = false


func _track_press(global_pos: Vector2) -> void:
	if _press_car_id.is_empty():
		return
	if _press_global.distance_to(global_pos) > _tap_slop_px():
		_press_dragged = true
	if _scroll != null and absf(float(_scroll.scroll_vertical) - _press_scroll_y) > _scroll_slop_px():
		_press_dragged = true


func _end_press(car_id: String, global_pos: Vector2) -> void:
	_track_press(global_pos)
	var scrolled: bool = _scroll != null and absf(float(_scroll.scroll_vertical) - _press_scroll_y) > _scroll_slop_px()
	if _press_car_id == car_id and not _press_dragged and not scrolled:
		_select_car(car_id)
	_press_car_id = ""
	_press_dragged = false


func _select_car(car_id: String) -> void:
	selected_car_id = car_id
	_refresh_selection()


func _refresh_selection() -> void:
	for car_id in _cards.keys():
		var card: PanelContainer = _cards[car_id]
		if card != null:
			card.add_theme_stylebox_override("panel", UiChrome.panel_style(str(car_id) == selected_car_id))
	if catalog == null or _detail == null:
		return
	if selected_car_id.is_empty():
		_detail.text = "Scegli una vettura, poi vai in Officina"
		_confirm.disabled = true
		return
	var car: Dictionary = catalog.get_car(selected_car_id)
	var layout: Dictionary = catalog.get_layout(catalog.default_layout_for_car(selected_car_id))
	_detail.text = "%s  ·  %s  ·  Tipo Telaio predefinito: %s" % [
		str(car.get("nome", selected_car_id)),
		str(car.get("categoria", "")),
		str(layout.get("nome", "")),
	]
	_confirm.disabled = selected_car_id.is_empty()


func _on_confirm() -> void:
	if selected_car_id.is_empty():
		return
	car_confirmed.emit(selected_car_id)


func _toggle_layout() -> void:
	set_layout_vertical(not _vertical)


func _toggle_audio() -> void:
	UiChrome.toggle_audio()
	UiChrome.sync_audio_button(_audio_btn)


func _on_mute_changed(_muted: bool) -> void:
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
	UiChrome.apply_menu_background(_bg, "bg_hobby_shop", _vertical)
	var size: Vector2 = get_viewport().get_visible_rect().size
	var pad: Vector4 = UiChrome.padded_margin(get_viewport(), _ui_scale)
	var margin: float = pad.x
	_title.add_theme_font_size_override("font_size", int(round(24.0 * _ui_scale)))
	_subtitle.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_detail.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_layout_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
	_confirm.add_theme_font_size_override("font_size", int(round(16.0 * _ui_scale)))
	_layout_btn.custom_minimum_size = Vector2(132.0 * _ui_scale, 44.0 * _ui_scale)
	if _audio_btn != null:
		_audio_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
		_audio_btn.custom_minimum_size = Vector2(120.0 * _ui_scale, 44.0 * _ui_scale)
		UiChrome.sync_audio_button(_audio_btn)
	_confirm.custom_minimum_size = Vector2((size.x - margin * 4.0) if _vertical else 240.0 * _ui_scale, 48.0 * _ui_scale)

	_header.position = Vector2(pad.x, pad.y)
	_header.size = Vector2(size.x - pad.x - pad.z, 0.0)
	_header.reset_size()

	var footer_h: float = (162.0 if _vertical else 140.0) * _ui_scale
	_footer.custom_minimum_size = Vector2(size.x - pad.x - pad.z, footer_h)
	_footer.size = Vector2(size.x - pad.x - pad.z, footer_h)
	_footer.position = Vector2(pad.x, size.y - footer_h - pad.w)
	_footer.reset_size()

	_scroll.position = Vector2(pad.x, _header.position.y + _header.size.y + margin)
	_scroll.size = Vector2(
		size.x - pad.x - pad.z,
		maxf(_footer.position.y - _scroll.position.y - margin, 80.0)
	)
	if _vertical:
		_grid.columns = 2 if size.x >= 340.0 else 1
	else:
		_grid.columns = 2 if size.x < 980.0 else 3
	var card_w: float = (_scroll.size.x - 16.0 * _ui_scale) / float(_grid.columns) - 8.0
	var image_h: float
	if _vertical:
		image_h = (108.0 if _grid.columns >= 2 else 132.0) * minf(_ui_scale, 1.35)
	else:
		image_h = 150.0 * minf(_ui_scale, 1.55)
	for card in _cards.values():
		if card == null:
			continue
		(card as Control).custom_minimum_size = Vector2(maxf(card_w, 140.0), 0.0)
		var image: TextureRect = (card as Node).find_child("CarImage", true, false) as TextureRect
		if image != null:
			image.custom_minimum_size = Vector2(maxf(card_w - 24.0, 100.0), image_h)
		var name_label: Label = (card as Node).find_child("CarName", true, false) as Label
		var cat_label: Label = (card as Node).find_child("CarCategory", true, false) as Label
		var layout_label: Label = (card as Node).find_child("CarLayout", true, false) as Label
		if name_label != null:
			name_label.add_theme_font_size_override("font_size", int(round((14.0 if _vertical else 16.0) * _ui_scale)))
		if cat_label != null:
			cat_label.add_theme_font_size_override("font_size", int(round(12.0 * _ui_scale)))
		if layout_label != null:
			layout_label.add_theme_font_size_override("font_size", int(round(12.0 * _ui_scale)))
