class_name TrackSelectMenu
extends CanvasLayer

signal track_confirmed(track_id: String)
signal back_pressed
signal layout_changed(vertical: bool)

const MAP_PATH: String = "res://assets/menu_hub/map_city.png"
const PIN_SIZE: float = 48.0
const PIN_SPECS: Array[Dictionary] = [
	{
		"track_id": "circuito_4corsie",
		"pin": "res://assets/menu_hub/pin_garage.png",
		"landmark": "Garage",
		"x": 20.5,
		"y": 64.0,
	},
	{
		"track_id": "pista_01_facile",
		"pin": "res://assets/menu_hub/pin_soggiorno.png",
		"landmark": "Soggiorno",
		"x": 18.0,
		"y": 20.0,
	},
	{
		"track_id": "pista_02_media",
		"pin": "res://assets/menu_hub/pin_basket.png",
		"landmark": "Campo da basket",
		"x": 74.5,
		"y": 74.0,
	},
	{
		"track_id": "pista_03_difficile",
		"pin": "res://assets/menu_hub/pin_scuola.png",
		"landmark": "Scuola",
		"x": 71.5,
		"y": 18.0,
	},
]

var catalog: Catalog
var selected_track_id: String = ""
var _root: Control
var _clip: Control
var _map_layer: Control
var _cover: TextureRect
var _header: PanelContainer
var _header_row: HBoxContainer
var _tools_row: HBoxContainer
var _title: Label
var _subtitle: Label
var _layout_btn: Button
var _audio_btn: Button
var _footer: PanelContainer
var _detail: Label
var _back: Button
var _confirm: Button
var _pins: Dictionary = {}
var _map_rect: Rect2 = Rect2()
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
	if catalog != null and not catalog.is_track_playable(selected_track_id):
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


func pin_percent(track_id: String) -> Vector2:
	for spec in PIN_SPECS:
		if str(spec.get("track_id", "")) == track_id:
			return Vector2(float(spec.get("x", 0.0)), float(spec.get("y", 0.0)))
	return Vector2.ZERO


func map_draw_rect() -> Rect2:
	return _map_rect


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_clip = UiChrome.make_cover_clip()
	_root.add_child(_clip)
	_map_layer = Control.new()
	_map_layer.name = "CityMap"
	_map_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_layer.clip_contents = true
	_map_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_map_layer)
	_cover = UiChrome.make_cover_texture(MAP_PATH)
	_cover.name = "MapCity"
	_map_layer.add_child(_cover)

	for spec in PIN_SPECS:
		var pin := TextureButton.new()
		var track_id: String = str(spec.get("track_id", ""))
		pin.name = "Pin_%s" % track_id
		pin.texture_normal = UiChrome.load_menu_texture(str(spec.get("pin", "")))
		pin.ignore_texture_size = true
		pin.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		pin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pin.custom_minimum_size = Vector2(PIN_SIZE, PIN_SIZE)
		pin.size = Vector2(PIN_SIZE, PIN_SIZE)
		pin.tooltip_text = str(spec.get("landmark", track_id))
		pin.pressed.connect(func() -> void: _select_track(track_id))
		_root.add_child(pin)
		_pins[track_id] = pin

	_header = PanelContainer.new()
	_header.name = "Header"
	_header.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_header)
	var header_box := VBoxContainer.new()
	_header.add_child(header_box)
	_header_row = HBoxContainer.new()
	_header_row.add_theme_constant_override("separation", 10)
	header_box.add_child(_header_row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_row.add_child(titles)
	_title = Label.new()
	_title.name = "Title"
	_title.text = "Seleziona Pista"
	UiChrome.apply_label(_title, 24)
	titles.add_child(_title)
	_subtitle = Label.new()
	_subtitle.text = "Mappa città  ·  tocca un pin"
	UiChrome.apply_label(_subtitle, 14, UiChrome.ACCENT)
	titles.add_child(_subtitle)
	_layout_btn = Button.new()
	_layout_btn.name = "LayoutToggle"
	_layout_btn.text = "HUD: Orizz."
	_layout_btn.custom_minimum_size = Vector2(132, 44)
	UiChrome.apply_button(_layout_btn, 15)
	_layout_btn.pressed.connect(_toggle_layout)
	_header_row.add_child(_layout_btn)
	_audio_btn = Button.new()
	_audio_btn.name = "AudioToggle"
	_audio_btn.custom_minimum_size = Vector2(120, 44)
	UiChrome.apply_button(_audio_btn, 15)
	_audio_btn.pressed.connect(_toggle_audio)
	_header_row.add_child(_audio_btn)
	_tools_row = HBoxContainer.new()
	_tools_row.add_theme_constant_override("separation", 10)
	_tools_row.visible = false
	header_box.add_child(_tools_row)
	UiChrome.sync_audio_button(_audio_btn)
	var audio: Node = UiChrome.audio_node()
	if audio != null and audio.has_signal("mute_changed"):
		audio.mute_changed.connect(_on_mute_changed)

	_footer = PanelContainer.new()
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
	var actions := BoxContainer.new()
	actions.name = "TrackActions"
	actions.add_theme_constant_override("separation", 10)
	footer_box.add_child(actions)
	_back = Button.new()
	_back.name = "BackToHub"
	_back.text = "Menu Principale"
	_back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back.custom_minimum_size = Vector2(160, 48)
	UiChrome.apply_button(_back, 16)
	_back.pressed.connect(func() -> void: back_pressed.emit())
	actions.add_child(_back)
	_confirm = Button.new()
	_confirm.name = "ConfirmTrack"
	_confirm.text = "Conferma Pista"
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm.custom_minimum_size = Vector2(180, 48)
	UiChrome.apply_button(_confirm, 16, true)
	_confirm.pressed.connect(_on_confirm)
	actions.add_child(_confirm)


func _select_track(track_id: String) -> void:
	if catalog == null or not catalog.is_track_playable(track_id):
		return
	selected_track_id = track_id
	_refresh_selection()


func _refresh_selection() -> void:
	for track_id in _pins.keys():
		var pin: TextureButton = _pins[track_id]
		if pin == null:
			continue
		var selected: bool = str(track_id) == selected_track_id
		pin.modulate = Color(1.15, 1.15, 1.05, 1.0) if selected else Color(1, 1, 1, 0.92)
		pin.scale = Vector2(1.18, 1.18) if selected else Vector2.ONE
	if catalog == null or _detail == null:
		return
	var entry: Dictionary = catalog.get_track_entry(selected_track_id)
	var landmark := ""
	for spec in PIN_SPECS:
		if str(spec.get("track_id", "")) == selected_track_id:
			landmark = str(spec.get("landmark", ""))
			break
	_detail.text = "%s  ·  %s  ·  %s" % [
		str(entry.get("nome", selected_track_id)),
		landmark,
		str(entry.get("badge", "")),
	]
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


func _place_pins() -> void:
	var pin_side: float = PIN_SIZE * (_ui_scale if _vertical else minf(_ui_scale, 1.6))
	for spec in PIN_SPECS:
		var track_id: String = str(spec.get("track_id", ""))
		var pin: TextureButton = _pins.get(track_id, null)
		if pin == null:
			continue
		pin.size = Vector2(pin_side, pin_side)
		pin.custom_minimum_size = pin.size
		pin.pivot_offset = Vector2(pin_side * 0.5, pin_side)
		var tip := Vector2(
			_map_rect.position.x + _map_rect.size.x * float(spec.get("x", 0.0)) / 100.0,
			_map_rect.position.y + _map_rect.size.y * float(spec.get("y", 0.0)) / 100.0
		)
		pin.position = tip - Vector2(pin_side * 0.5, pin_side)


func _on_resize() -> void:
	if get_viewport() == null or _root == null:
		return
	_ui_scale = UiChrome.ui_scale(get_viewport())
	_maybe_autolayout()
	UiChrome.place_header_tools(_header_row, _tools_row, _layout_btn, _audio_btn, _vertical)
	var size: Vector2 = get_viewport().get_visible_rect().size
	var margin: float = 10.0 * _ui_scale
	_title.add_theme_font_size_override("font_size", int(round(24.0 * _ui_scale)))
	_subtitle.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_detail.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_layout_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
	_back.add_theme_font_size_override("font_size", int(round(16.0 * _ui_scale)))
	_confirm.add_theme_font_size_override("font_size", int(round(16.0 * _ui_scale)))
	_layout_btn.custom_minimum_size = Vector2(132.0 * _ui_scale, 44.0 * _ui_scale)
	if _audio_btn != null:
		_audio_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
		_audio_btn.custom_minimum_size = Vector2(120.0 * _ui_scale, 44.0 * _ui_scale)
		UiChrome.sync_audio_button(_audio_btn)
	_back.custom_minimum_size = Vector2(140.0 * _ui_scale, 48.0 * _ui_scale)
	_confirm.custom_minimum_size = Vector2(180.0 * _ui_scale, 48.0 * _ui_scale)
	var actions: BoxContainer = _footer.find_child("TrackActions", true, false) as BoxContainer
	if actions != null:
		actions.vertical = _vertical

	_header.position = Vector2(margin, margin)
	_header.size = Vector2(size.x - margin * 2.0, 0.0)
	_header.reset_size()

	var footer_h: float = (168.0 if _vertical else 104.0) * _ui_scale
	_footer.custom_minimum_size = Vector2(size.x - margin * 2.0, footer_h)
	_footer.size = Vector2(size.x - margin * 2.0, footer_h)
	_footer.position = Vector2(margin, size.y - footer_h - margin)
	_footer.reset_size()

	var map_top: float = _header.position.y + maxf(_header.size.y, _header.get_combined_minimum_size().y) + margin
	var map_bottom: float = _footer.position.y - margin
	var map_area := Rect2(Vector2(0.0, map_top), Vector2(size.x, maxf(map_bottom - map_top, 80.0)))
	_map_layer.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_map_layer.position = map_area.position
	_map_layer.size = map_area.size
	var tex_size := Vector2(640, 360)
	if _cover.texture != null:
		tex_size = Vector2(_cover.texture.get_width(), _cover.texture.get_height())
	var local_cover: Rect2 = UiChrome.contain_draw_rect(map_area.size, tex_size) if _vertical else UiChrome.cover_draw_rect(map_area.size, tex_size)
	_cover.position = local_cover.position
	_cover.size = local_cover.size
	_map_rect = Rect2(map_area.position + local_cover.position, local_cover.size)
	_place_pins()
	_root.move_child(_header, _root.get_child_count() - 1)
	_root.move_child(_footer, _root.get_child_count() - 1)
