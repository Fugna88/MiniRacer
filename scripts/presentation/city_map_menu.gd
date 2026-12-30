class_name CityMapMenu
extends CanvasLayer

signal track_confirmed(track_id: String)
signal back_pressed
signal layout_changed(vertical: bool)

const MAP_SIZE_LANDSCAPE := Vector2(640, 360)
const MAP_SIZE_PORTRAIT := Vector2(360, 640)
const MAP_SIZE := MAP_SIZE_LANDSCAPE
const PIN_SIZE := Vector2(48, 48)
const LOCATIONS: Array[Dictionary] = [
	{
		"id": "garage",
		"label": "Garage",
		"file": "pin_garage.png",
		"x": 0.205,
		"y": 0.640,
		"px": 0.345,
		"py": 0.505,
		"track_ids": ["circuito_4corsie"],
	},
	{
		"id": "soggiorno",
		"label": "Soggiorno",
		"file": "pin_soggiorno.png",
		"x": 0.180,
		"y": 0.200,
		"px": 0.360,
		"py": 0.405,
		"track_ids": ["pista_01_facile"],
	},
	{
		"id": "basket",
		"label": "Campo da basket",
		"file": "pin_basket.png",
		"x": 0.745,
		"y": 0.740,
		"px": 0.640,
		"py": 0.540,
		"track_ids": ["pista_02_media"],
	},
	{
		"id": "scuola",
		"label": "Scuola",
		"file": "pin_scuola.png",
		"x": 0.715,
		"y": 0.180,
		"px": 0.620,
		"py": 0.405,
		"track_ids": ["pista_03_difficile"],
	},
]
const PINS: Array[Dictionary] = [
	{"track_id": "circuito_4corsie", "file": "pin_garage.png", "x": 0.205, "y": 0.640, "label": "Garage"},
	{"track_id": "pista_01_facile", "file": "pin_soggiorno.png", "x": 0.180, "y": 0.200, "label": "Soggiorno"},
	{"track_id": "pista_02_media", "file": "pin_basket.png", "x": 0.745, "y": 0.740, "label": "Campo da basket"},
	{"track_id": "pista_03_difficile", "file": "pin_scuola.png", "x": 0.715, "y": 0.180, "label": "Scuola"},
]

var catalog: Catalog
var selected_track_id: String = ""
var selected_location_id: String = ""
var _root: Control
var _bg: TextureRect
var _header: PanelContainer
var _title: Label
var _subtitle: Label
var _layout_btn: Button
var _audio_btn: Button
var _pin_layer: Control
var _pins: Dictionary = {}
var _footer: PanelContainer
var _location_label: Label
var _track_row: HBoxContainer
var _detail: Label
var _back: Button
var _confirm: Button
var _track_buttons: Dictionary = {}
var _layout_locked: bool = false
var _vertical: bool = false
var _ui_scale: float = 1.0


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	call_deferred("_on_resize")


func bind_catalog(p_catalog: Catalog, p_selected_id: String = "") -> void:
	catalog = p_catalog
	selected_track_id = p_selected_id
	if selected_track_id.is_empty() and catalog != null:
		selected_track_id = catalog.default_track_id
	selected_location_id = _location_id_for_track(selected_track_id)
	_rebuild_track_buttons()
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


func pin_anchor(track_id: String) -> Vector2:
	var location: Dictionary = _location_for_track(track_id)
	if location.is_empty():
		return Vector2.ZERO
	if _vertical:
		return Vector2(float(location.get("px", 0.0)), float(location.get("py", 0.0)))
	return Vector2(float(location.get("x", 0.0)), float(location.get("y", 0.0)))


func location_track_ids(location_id: String) -> Array[String]:
	var ids: Array[String] = []
	for location in LOCATIONS:
		if str(location.get("id", "")) != location_id:
			continue
		var raw: Variant = location.get("track_ids", [])
		if typeof(raw) != TYPE_ARRAY:
			return ids
		for item in raw:
			ids.append(str(item))
		return ids
	return ids


func _map_size() -> Vector2:
	return MAP_SIZE_PORTRAIT if _vertical else MAP_SIZE_LANDSCAPE


func _location_for_track(track_id: String) -> Dictionary:
	for location in LOCATIONS:
		var raw: Variant = location.get("track_ids", [])
		if typeof(raw) != TYPE_ARRAY:
			continue
		for item in raw:
			if str(item) == track_id:
				return location
	return {}


func _location_id_for_track(track_id: String) -> String:
	return str(_location_for_track(track_id).get("id", ""))


func _location_by_id(location_id: String) -> Dictionary:
	for location in LOCATIONS:
		if str(location.get("id", "")) == location_id:
			return location
	return {}


func _first_playable_track(location: Dictionary) -> String:
	var raw: Variant = location.get("track_ids", [])
	if typeof(raw) != TYPE_ARRAY:
		return ""
	for item in raw:
		var track_id: String = str(item)
		if catalog == null or catalog.is_track_playable(track_id):
			return track_id
	if (raw as Array).is_empty():
		return ""
	return str((raw as Array)[0])


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_bg = UiChrome.make_cover_background(Catalog.MENU_HUB_DIR + "map_city.png")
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
	_title.text = "Seleziona Pista"
	UiChrome.apply_label(_title, 24)
	titles.add_child(_title)
	_subtitle = Label.new()
	_subtitle.text = "Mappa città  ·  4 luoghi"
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

	_footer = PanelContainer.new()
	_footer.name = "Footer"
	_footer.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_footer)
	var footer_box := VBoxContainer.new()
	footer_box.add_theme_constant_override("separation", 8)
	_footer.add_child(footer_box)
	_location_label = Label.new()
	_location_label.name = "LocationName"
	UiChrome.apply_label(_location_label, 16, UiChrome.ACCENT)
	footer_box.add_child(_location_label)
	_track_row = HBoxContainer.new()
	_track_row.name = "TrackSelector"
	_track_row.add_theme_constant_override("separation", 8)
	footer_box.add_child(_track_row)
	_detail = Label.new()
	_detail.name = "TrackDetail"
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiChrome.apply_label(_detail, 14)
	footer_box.add_child(_detail)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	footer_box.add_child(actions)
	_back = Button.new()
	_back.name = "BackToHub"
	_back.text = "Arcade Hub"
	_back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiChrome.apply_button(_back, 16)
	_back.pressed.connect(func() -> void: back_pressed.emit())
	actions.add_child(_back)
	_confirm = Button.new()
	_confirm.name = "ConfirmTrack"
	_confirm.text = "Usa questa pista"
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiChrome.apply_button(_confirm, 16, true)
	_confirm.pressed.connect(_on_confirm)
	actions.add_child(_confirm)

	_pin_layer = Control.new()
	_pin_layer.name = "PinLayer"
	_pin_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pin_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_pin_layer)
	for location in LOCATIONS:
		var pin := TextureButton.new()
		var track_ids: Array = location.get("track_ids", [])
		var pin_key: String = str(track_ids[0]) if not track_ids.is_empty() else str(location.get("id", ""))
		var location_id_for_name: String = str(location.get("id", pin_key))
		pin.name = "Pin_%s" % location_id_for_name
		pin.texture_normal = UiChrome.load_menu_texture(Catalog.MENU_HUB_DIR + str(location.get("file", "")))
		pin.ignore_texture_size = true
		pin.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		pin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pin.custom_minimum_size = PIN_SIZE
		pin.size = PIN_SIZE
		var location_id: String = str(location.get("id", ""))
		pin.pressed.connect(func() -> void: _select_location(location_id))
		_pin_layer.add_child(pin)
		_pins[pin_key] = pin
		_pins[location_id] = pin


func _select_location(location_id: String) -> void:
	var location: Dictionary = _location_by_id(location_id)
	if location.is_empty():
		return
	selected_location_id = location_id
	var track_ids: Array[String] = location_track_ids(location_id)
	if not track_ids.has(selected_track_id):
		selected_track_id = _first_playable_track(location)
	_rebuild_track_buttons()
	_refresh_selection()


func _select_track(track_id: String) -> void:
	if catalog != null and not catalog.is_track_playable(track_id):
		return
	selected_track_id = track_id
	selected_location_id = _location_id_for_track(track_id)
	_rebuild_track_buttons()
	_refresh_selection()


func _rebuild_track_buttons() -> void:
	if _track_row == null:
		return
	for child in _track_row.get_children():
		child.queue_free()
	_track_buttons.clear()
	var track_ids: Array[String] = location_track_ids(selected_location_id)
	var idx: int = 1
	for track_id in track_ids:
		var button := Button.new()
		button.name = "TrackChoice_%d" % idx
		button.text = str(idx)
		button.custom_minimum_size = Vector2(44, 40)
		UiChrome.apply_button(button, 16, track_id == selected_track_id)
		var captured: String = track_id
		button.pressed.connect(func() -> void: _select_track(captured))
		if catalog != null and not catalog.is_track_playable(track_id):
			button.disabled = true
		_track_row.add_child(button)
		_track_buttons[track_id] = button
		idx += 1


func _refresh_selection() -> void:
	var selected_location: Dictionary = _location_for_track(selected_track_id)
	var selected_pin_key: String = ""
	var selected_ids: Array = selected_location.get("track_ids", [])
	if not selected_ids.is_empty():
		selected_pin_key = str(selected_ids[0])
	for pin_key in _pins.keys():
		var pin: TextureButton = _pins[pin_key]
		if pin != null:
			pin.modulate = Color(1.15, 1.15, 0.85) if str(pin_key) == selected_pin_key or str(pin_key) == selected_location_id else Color.WHITE
	if _location_label != null:
		_location_label.text = str(selected_location.get("label", "Luogo"))
	for track_id in _track_buttons.keys():
		var button: Button = _track_buttons[track_id]
		if button != null:
			UiChrome.apply_button(button, 16, str(track_id) == selected_track_id)
	if catalog == null or _detail == null:
		return
	var entry: Dictionary = catalog.get_track_entry(selected_track_id)
	var track_name: String = str(entry.get("nome", selected_track_id))
	var badge: String = str(entry.get("badge", ""))
	if badge.is_empty() or track_name.findn(badge) >= 0:
		_detail.text = track_name
	else:
		_detail.text = "%s  ·  %s" % [track_name, badge]
	_confirm.disabled = catalog == null or not catalog.is_track_playable(selected_track_id)


func _on_confirm() -> void:
	if catalog == null or not catalog.is_track_playable(selected_track_id):
		return
	track_confirmed.emit(selected_track_id)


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
	UiChrome.apply_menu_background(_bg, "map_city", _vertical)
	var size: Vector2 = get_viewport().get_visible_rect().size
	var pad: Vector4 = UiChrome.padded_margin(get_viewport(), _ui_scale)
	_title.add_theme_font_size_override("font_size", int(round(24.0 * _ui_scale)))
	_subtitle.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_layout_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
	_audio_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
	_location_label.add_theme_font_size_override("font_size", int(round(16.0 * _ui_scale)))
	_detail.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_back.add_theme_font_size_override("font_size", int(round(16.0 * _ui_scale)))
	_confirm.add_theme_font_size_override("font_size", int(round(16.0 * _ui_scale)))
	_header.position = Vector2(pad.x, pad.y)
	_header.size = Vector2(0.0, 0.0)
	_header.reset_size()
	_footer.custom_minimum_size = Vector2(size.x - pad.x - pad.z, 0.0)
	_footer.size = Vector2(size.x - pad.x - pad.z, 0.0)
	_footer.reset_size()
	var footer_h: float = maxf(_footer.get_combined_minimum_size().y, 132.0 * _ui_scale)
	_footer.size = Vector2(size.x - pad.x - pad.z, footer_h)
	_footer.position = Vector2(pad.x, size.y - footer_h - pad.w)
	_place_pins(size)
	UiChrome.apply_ui_layout("city_map", self, _vertical)


func _place_pins(view_size: Vector2) -> void:
	var map_size: Vector2 = _map_size()
	var cover: Rect2 = UiChrome.cover_rect(view_size, map_size)
	var map_scale: float = cover.size.x / maxf(map_size.x, 1.0)
	var pin_side: float = PIN_SIZE.x * map_scale
	var min_tap: float = 44.0 * maxf(_ui_scale, 1.0)
	var max_tap: float = minf(view_size.x, view_size.y) * 0.16
	pin_side = clampf(pin_side, min_tap, maxf(max_tap, min_tap))
	var pin_size := Vector2(pin_side, pin_side)
	for location in LOCATIONS:
		var track_ids: Array = location.get("track_ids", [])
		var pin_key: String = str(track_ids[0]) if not track_ids.is_empty() else str(location.get("id", ""))
		var pin: TextureButton = _pins.get(pin_key) as TextureButton
		if pin == null:
			continue
		pin.size = pin_size
		pin.custom_minimum_size = pin_size
		var nx: float = float(location.get("px" if _vertical else "x", 0.0))
		var ny: float = float(location.get("py" if _vertical else "y", 0.0))
		var tip := Vector2(
			cover.position.x + nx * cover.size.x,
			cover.position.y + ny * cover.size.y
		)
		# Pin art is anchored at the tip, bottom-center of the icon.
		pin.position = tip - Vector2(pin_size.x * 0.5, pin_size.y)
