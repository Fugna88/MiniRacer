class_name CityMapMenu
extends CanvasLayer

signal track_confirmed(track_id: String)
signal back_pressed
signal layout_changed(vertical: bool)

const MAP_SIZE := Vector2(640, 360)
const PIN_SIZE := Vector2(48, 48)
const PINS: Array[Dictionary] = [
	{"track_id": "circuito_4corsie", "file": "pin_garage.png", "x": 0.205, "y": 0.640, "label": "Garage"},
	{"track_id": "pista_01_facile", "file": "pin_soggiorno.png", "x": 0.180, "y": 0.200, "label": "Soggiorno"},
	{"track_id": "pista_02_media", "file": "pin_basket.png", "x": 0.745, "y": 0.740, "label": "Campo da basket"},
	{"track_id": "pista_03_difficile", "file": "pin_scuola.png", "x": 0.715, "y": 0.180, "label": "Scuola"},
]

var catalog: Catalog
var selected_track_id: String = ""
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
var _detail: Label
var _back: Button
var _confirm: Button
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
	for pin in PINS:
		if str(pin.get("track_id", "")) == track_id:
			return Vector2(float(pin.get("x", 0.0)), float(pin.get("y", 0.0)))
	return Vector2.ZERO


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
	_subtitle.text = "Mappa città  ·  4 circuiti"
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
	_back.text = "Menu Hub"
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
	for spec in PINS:
		var pin := TextureButton.new()
		pin.name = "Pin_%s" % str(spec.get("track_id", ""))
		pin.texture_normal = UiChrome.load_menu_texture(Catalog.MENU_HUB_DIR + str(spec.get("file", "")))
		pin.ignore_texture_size = true
		pin.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		pin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pin.custom_minimum_size = PIN_SIZE
		pin.size = PIN_SIZE
		var track_id: String = str(spec.get("track_id", ""))
		pin.pressed.connect(func() -> void: _select_track(track_id))
		_pin_layer.add_child(pin)
		_pins[track_id] = pin


func _select_track(track_id: String) -> void:
	if catalog != null and not catalog.is_track_playable(track_id):
		return
	selected_track_id = track_id
	_refresh_selection()


func _refresh_selection() -> void:
	for track_id in _pins.keys():
		var pin: TextureButton = _pins[track_id]
		if pin != null:
			pin.modulate = Color(1.15, 1.15, 0.85) if str(track_id) == selected_track_id else Color.WHITE
	if catalog == null or _detail == null:
		return
	var entry: Dictionary = catalog.get_track_entry(selected_track_id)
	_detail.text = "%s  ·  %s" % [str(entry.get("nome", selected_track_id)), str(entry.get("badge", ""))]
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
	var size: Vector2 = get_viewport().get_visible_rect().size
	var margin: float = 10.0 * _ui_scale
	_header.position = Vector2(margin, margin)
	_header.size = Vector2(0.0, 0.0)
	_header.reset_size()
	var footer_h: float = 108.0 * _ui_scale
	_footer.size = Vector2(size.x - margin * 2.0, footer_h)
	_footer.position = Vector2(margin, size.y - footer_h - margin)
	_place_pins(size)


func _place_pins(view_size: Vector2) -> void:
	var cover: Rect2 = UiChrome.cover_rect(view_size, MAP_SIZE)
	var pin_scale: float = clampf(cover.size.x / MAP_SIZE.x, 0.85, 1.8)
	var pin_size: Vector2 = PIN_SIZE * pin_scale
	for spec in PINS:
		var track_id: String = str(spec.get("track_id", ""))
		var pin: TextureButton = _pins.get(track_id) as TextureButton
		if pin == null:
			continue
		pin.size = pin_size
		var tip := Vector2(
			cover.position.x + float(spec.get("x", 0.0)) * cover.size.x,
			cover.position.y + float(spec.get("y", 0.0)) * cover.size.y
		)
		# Pin art is anchored at the tip, bottom-center of the 48x48 icon.
		pin.position = tip - Vector2(pin_size.x * 0.5, pin_size.y)
