class_name MainMenuHub
extends CanvasLayer

signal officina_pressed
signal car_select_pressed
signal track_select_pressed
signal race_pressed
signal auto_setup_pressed
signal auto_setup_toggled(enabled: bool)
signal layout_changed(vertical: bool)

const BG_PATH: String = "res://assets/menu_hub/bg_main_menu.png"

var catalog: Catalog
var selected_car_id: String = ""
var selected_track_id: String = ""
var auto_setup_enabled: bool = false

var _root: Control
var _clip: Control
var _cover: TextureRect
var _header: PanelContainer
var _header_row: HBoxContainer
var _tools_row: HBoxContainer
var _title: Label
var _subtitle: Label
var _status: Label
var _layout_btn: Button
var _audio_btn: Button
var _panel: PanelContainer
var _officina: Button
var _cars: Button
var _tracks: Button
var _race: Button
var _auto_toggle: Button
var _auto_run: Button
var _layout_locked: bool = false
var _vertical: bool = false
var _ui_scale: float = 1.0


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	call_deferred("_on_resize")


func bind_session(
	p_catalog: Catalog,
	car_id: String,
	track_id: String,
	p_auto_setup: bool
) -> void:
	catalog = p_catalog
	selected_car_id = car_id
	selected_track_id = track_id
	auto_setup_enabled = p_auto_setup
	_refresh_status()
	_refresh_auto_setup()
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

	_clip = UiChrome.make_cover_clip()
	_root.add_child(_clip)
	_cover = UiChrome.make_cover_texture(BG_PATH)
	_clip.add_child(_cover)

	_header = PanelContainer.new()
	_header.name = "Header"
	_header.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_header)
	var header_box := VBoxContainer.new()
	header_box.add_theme_constant_override("separation", 4)
	_header.add_child(header_box)
	_header_row = HBoxContainer.new()
	_header_row.add_theme_constant_override("separation", 10)
	header_box.add_child(_header_row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_row.add_child(titles)
	_title = Label.new()
	_title.name = "Title"
	_title.text = "MiniRacer"
	UiChrome.apply_label(_title, 26)
	titles.add_child(_title)
	_subtitle = Label.new()
	_subtitle.text = "Menu Principale  ·  Block 8"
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
	_status = Label.new()
	_status.name = "HubStatus"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiChrome.apply_label(_status, 14)
	header_box.add_child(_status)

	_panel = PanelContainer.new()
	_panel.name = "HubButtons"
	_panel.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)

	_officina = _make_hub_button("OfficinaButton", "Officina", false)
	_officina.pressed.connect(func() -> void: officina_pressed.emit())
	box.add_child(_officina)
	_cars = _make_hub_button("SelezioneAutoButton", "Selezione Auto", false)
	_cars.pressed.connect(func() -> void: car_select_pressed.emit())
	box.add_child(_cars)
	_tracks = _make_hub_button("SelezionaPistaButton", "Seleziona Pista", false)
	_tracks.pressed.connect(func() -> void: track_select_pressed.emit())
	box.add_child(_tracks)
	_race = _make_hub_button("GaraButton", "Gara", true)
	_race.pressed.connect(func() -> void: race_pressed.emit())
	box.add_child(_race)

	_auto_toggle = Button.new()
	_auto_toggle.name = "AutoSetupToggle"
	_auto_toggle.text = "Auto-Setup: Off"
	_auto_toggle.custom_minimum_size = Vector2(180, 44)
	_auto_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiChrome.apply_button(_auto_toggle, 15)
	_auto_toggle.pressed.connect(_on_auto_pressed)
	box.add_child(_auto_toggle)
	_auto_run = Button.new()
	_auto_run.name = "AutoSetupRunButton"
	_auto_run.text = "Avvia Auto-Setup"
	_auto_run.custom_minimum_size = Vector2(220, 44)
	UiChrome.apply_button(_auto_run, 15, true)
	_auto_run.pressed.connect(func() -> void: auto_setup_pressed.emit())
	box.add_child(_auto_run)
	_refresh_auto_setup()


func _make_hub_button(node_name: String, caption: String, accent: bool) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.custom_minimum_size = Vector2(240, 52)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiChrome.apply_button(button, 18, accent)
	return button


func _refresh_status() -> void:
	if _status == null:
		return
	var car_name: String = selected_car_id
	var track_name: String = selected_track_id
	if catalog != null:
		car_name = str(catalog.get_car(selected_car_id).get("nome", selected_car_id))
		track_name = str(catalog.get_track_entry(selected_track_id).get("nome", selected_track_id))
	_status.text = "Auto: %s    Pista: %s" % [car_name, track_name]


func _refresh_auto_setup() -> void:
	if _auto_toggle != null:
		_auto_toggle.text = "Auto-Setup: On" if auto_setup_enabled else "Auto-Setup: Off"
	if _auto_run != null:
		_auto_run.visible = auto_setup_enabled
		_auto_run.disabled = not auto_setup_enabled


func _on_auto_pressed() -> void:
	auto_setup_enabled = not auto_setup_enabled
	_refresh_auto_setup()
	auto_setup_toggled.emit(auto_setup_enabled)
	_on_resize()


func _toggle_layout() -> void:
	set_layout_vertical(not _vertical)


func _toggle_audio() -> void:
	UiChrome.toggle_audio()
	UiChrome.sync_audio_button(_audio_btn)


func _on_mute_changed(_muted: bool) -> void:
	UiChrome.sync_audio_button(_audio_btn)


func _place_header_tools() -> void:
	if _header_row == null or _tools_row == null or _layout_btn == null or _audio_btn == null:
		return
	var target: HBoxContainer = _tools_row if _vertical else _header_row
	if _layout_btn.get_parent() != target:
		_layout_btn.reparent(target)
	if _audio_btn.get_parent() != target:
		_audio_btn.reparent(target)
	_tools_row.visible = _vertical
	_layout_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _vertical else Control.SIZE_SHRINK_END
	_audio_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if _vertical else Control.SIZE_SHRINK_END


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
	_place_header_tools()
	var size: Vector2 = get_viewport().get_visible_rect().size
	UiChrome.apply_cover(_cover, size)
	var margin: float = 10.0 * _ui_scale
	_title.add_theme_font_size_override("font_size", int(round(26.0 * _ui_scale)))
	_subtitle.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_status.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_layout_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
	_layout_btn.custom_minimum_size = Vector2(132.0 * _ui_scale, 44.0 * _ui_scale)
	if _audio_btn != null:
		_audio_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
		_audio_btn.custom_minimum_size = Vector2(120.0 * _ui_scale, 44.0 * _ui_scale)
		UiChrome.sync_audio_button(_audio_btn)

	_header.position = Vector2(margin, margin)
	_header.size = Vector2(size.x - margin * 2.0, 0.0)
	_header.reset_size()

	var button_h: float = 52.0 * _ui_scale
	for button in [_officina, _cars, _tracks, _race]:
		if button != null:
			button.add_theme_font_size_override("font_size", int(round(18.0 * _ui_scale)))
			button.custom_minimum_size = Vector2(220.0 * _ui_scale, button_h)
	if _auto_toggle != null:
		_auto_toggle.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
		_auto_toggle.custom_minimum_size = Vector2(180.0 * _ui_scale, 44.0 * _ui_scale)
	if _auto_run != null:
		_auto_run.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
		_auto_run.custom_minimum_size = Vector2(220.0 * _ui_scale, 44.0 * _ui_scale)

	var panel_w: float = minf(420.0 * _ui_scale, size.x - margin * 2.0) if not _vertical else (size.x - margin * 2.0)
	_panel.custom_minimum_size = Vector2(panel_w, 0.0)
	_panel.size = Vector2(panel_w, 0.0)
	_panel.reset_size()
	var panel_h: float = maxf(_panel.size.y, _panel.get_combined_minimum_size().y)
	_panel.size = Vector2(panel_w, panel_h)
	if _vertical:
		_panel.position = Vector2(margin, size.y - panel_h - margin)
	else:
		_panel.position = Vector2(margin, maxf(_header.position.y + _header.size.y + margin, size.y - panel_h - margin))
