class_name MenuHub
extends CanvasLayer

signal cars_pressed
signal tracks_pressed
signal race_pressed
signal auto_setup_changed(enabled: bool)
signal apply_setup_pressed(loadout: Dictionary)
signal layout_changed(vertical: bool)

const BAND_SPECS: Array[Dictionary] = [
	{"name": "CarsButton", "label": "SELEZIONA AUTO", "file": "card_selezione_auto.png"},
	{"name": "TracksButton", "label": "SELEZIONA TRACCIATO", "file": "card_seleziona_pista.png"},
	{"name": "RaceButton", "label": "AVVIA GARA", "file": "card_gara.png"},
]

var catalog: Catalog
var selected_car_id: String = ""
var selected_track_id: String = ""
var auto_setup_enabled: bool = false
var car_ready: bool = false
var track_ready: bool = false
var _root: Control
var _bg: TextureRect
var _header: PanelContainer
var _title: Label
var _subtitle: Label
var _status: Label
var _layout_btn: Button
var _audio_btn: Button
var _bands: BoxContainer
var _cars_btn: Button
var _tracks_btn: Button
var _race_btn: Button
var _auto_btn: Button
var _result: Label
var _apply_btn: Button
var _footer: PanelContainer
var _cards: Dictionary = {}
var _card_hot: Dictionary = {}
var _best_loadout: Dictionary = {}
var _layout_locked: bool = false
var _vertical: bool = false
var _ui_scale: float = 1.0
var _running_benchmark: bool = false


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	call_deferred("_on_resize")


func bind_state(
	p_catalog: Catalog,
	car_id: String,
	track_id: String,
	auto_setup: bool,
	p_car_ready: bool = false,
	p_track_ready: bool = false
) -> void:
	catalog = p_catalog
	selected_car_id = car_id
	selected_track_id = track_id
	auto_setup_enabled = auto_setup
	car_ready = p_car_ready
	track_ready = p_track_ready
	_refresh_status()
	_refresh_auto_button()
	_refresh_bands()
	_on_resize()


func is_vertical_layout() -> bool:
	return _vertical


func set_layout_vertical(vertical: bool) -> void:
	_layout_locked = true
	_vertical = vertical
	_refresh_layout_button()
	_on_resize()
	layout_changed.emit(_vertical)


func race_unlocked() -> bool:
	return car_ready and track_ready and not _running_benchmark


func set_benchmark_running(running: bool) -> void:
	_running_benchmark = running
	_refresh_bands()
	if _race_btn != null and running:
		_set_card_label(_race_btn, "Auto-Setup in corso…")
		_race_btn.text = "Auto-Setup in corso…"


func show_benchmark_report(report: Dictionary) -> void:
	_best_loadout = {}
	var best: Dictionary = report.get("optimal_setup", {})
	if best.has("loadout") and typeof(best.get("loadout")) == TYPE_DICTIONARY:
		_best_loadout = (best.get("loadout") as Dictionary).duplicate(true)
	_result.text = AutoSetup.summary_text(report)
	_result.visible = true
	_apply_btn.visible = not _best_loadout.is_empty()
	set_benchmark_running(false)
	_on_resize()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_bg = UiChrome.make_cover_background(Catalog.MENU_HUB_DIR + "bg_main_menu.png")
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
	_title.text = "MiniRacer"
	UiChrome.apply_label(_title, 24)
	titles.add_child(_title)
	_subtitle = Label.new()
	_subtitle.text = "Arcade Hub"
	UiChrome.apply_label(_subtitle, 14, UiChrome.ACCENT)
	titles.add_child(_subtitle)
	_status = Label.new()
	_status.name = "HubStatus"
	UiChrome.apply_label(_status, 13, UiChrome.CREAM)
	titles.add_child(_status)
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

	_bands = BoxContainer.new()
	_bands.name = "ArcadeBands"
	_bands.add_theme_constant_override("separation", 10)
	_root.add_child(_bands)

	_cars_btn = _make_image_card(BAND_SPECS[0])
	_cars_btn.pressed.connect(func() -> void: cars_pressed.emit())
	_bands.add_child(_cars_btn)
	_tracks_btn = _make_image_card(BAND_SPECS[1])
	_tracks_btn.pressed.connect(func() -> void: tracks_pressed.emit())
	_bands.add_child(_tracks_btn)
	_race_btn = _make_image_card(BAND_SPECS[2])
	_race_btn.pressed.connect(_on_race_pressed)
	_bands.add_child(_race_btn)

	_footer = PanelContainer.new()
	_footer.name = "HubFooter"
	_footer.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_footer)
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	_footer.add_child(foot)
	_auto_btn = _make_hub_button("Auto-Setup: Off", "AutoSetupToggle")
	_auto_btn.pressed.connect(_toggle_auto_setup)
	foot.add_child(_auto_btn)
	_result = Label.new()
	_result.name = "AutoSetupSummary"
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result.visible = false
	UiChrome.apply_label(_result, 13)
	foot.add_child(_result)
	_apply_btn = _make_hub_button("Applica setup", "ApplySetupButton")
	_apply_btn.visible = false
	_apply_btn.pressed.connect(func() -> void:
		if not _best_loadout.is_empty():
			apply_setup_pressed.emit(_best_loadout.duplicate(true))
	)
	foot.add_child(_apply_btn)


func _make_image_card(spec: Dictionary) -> Button:
	var button := Button.new()
	button.name = str(spec.get("name", "HubCard"))
	button.text = str(spec.get("label", ""))
	button.clip_contents = true
	button.focus_mode = Control.FOCUS_ALL
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(148, 120)
	button.add_theme_color_override("font_color", Color(0, 0, 0, 0))
	button.add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
	button.add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))
	button.add_theme_color_override("font_disabled_color", Color(0, 0, 0, 0))
	button.add_theme_color_override("font_focus_color", Color(0, 0, 0, 0))
	_apply_card_style(button, false)

	var image := TextureRect.new()
	image.name = "CardImage"
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.set_anchors_preset(Control.PRESET_FULL_RECT)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.texture = UiChrome.load_menu_texture(Catalog.MENU_HUB_DIR + str(spec.get("file", "")))
	button.add_child(image)

	var dim := ColorRect.new()
	dim.name = "BandDim"
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.05, 0.07, 0.22)
	button.add_child(dim)

	var summary := Label.new()
	summary.name = "BandSummary"
	summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.set_anchors_preset(Control.PRESET_FULL_RECT)
	summary.offset_bottom = -36.0
	UiChrome.apply_label(summary, 15, UiChrome.CREAM)
	button.add_child(summary)

	var bar := ColorRect.new()
	bar.name = "CardBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.color = Color(UiChrome.BG.r, UiChrome.BG.g, UiChrome.BG.b, 0.82)
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -36.0
	button.add_child(bar)

	var caption := Label.new()
	caption.name = "CardLabel"
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.text = str(spec.get("label", ""))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiChrome.apply_label(caption, 14, UiChrome.CREAM)
	bar.add_child(caption)

	var lock := Label.new()
	lock.name = "LockBadge"
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock.text = "BLOCCATO"
	lock.visible = false
	lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock.set_anchors_preset(Control.PRESET_TOP_WIDE)
	lock.offset_top = 10.0
	lock.offset_bottom = 36.0
	UiChrome.apply_label(lock, 13, UiChrome.ACCENT)
	button.add_child(lock)

	var captured: Button = button
	button.mouse_entered.connect(func() -> void: _set_card_hot(captured, "hover", true))
	button.mouse_exited.connect(func() -> void: _set_card_hot(captured, "hover", false))
	button.focus_entered.connect(func() -> void: _set_card_hot(captured, "focus", true))
	button.focus_exited.connect(func() -> void: _set_card_hot(captured, "focus", false))
	button.button_down.connect(func() -> void: _set_card_hot(captured, "press", true))
	button.button_up.connect(func() -> void: _set_card_hot(captured, "press", false))
	_cards[button.name] = button
	_card_hot[button.name] = {"hover": false, "focus": false, "press": false}
	return button


func _on_race_pressed() -> void:
	if not race_unlocked():
		return
	race_pressed.emit()


func _set_card_label(button: Button, text: String) -> void:
	if button == null:
		return
	var caption: Label = button.find_child("CardLabel", true, false) as Label
	if caption != null:
		caption.text = text


func _set_band_summary(button: Button, text: String) -> void:
	if button == null:
		return
	var summary: Label = button.find_child("BandSummary", true, false) as Label
	if summary != null:
		summary.text = text


func _set_card_hot(button: Button, key: String, value: bool) -> void:
	if button == null or button.disabled:
		return
	var state: Dictionary = _card_hot.get(button.name, {"hover": false, "focus": false, "press": false})
	state[key] = value
	_card_hot[button.name] = state
	var highlight: bool = bool(state.get("hover", false)) or bool(state.get("focus", false)) or bool(state.get("press", false))
	_apply_card_style(button, highlight)
	var caption: Label = button.find_child("CardLabel", true, false) as Label
	if caption != null:
		caption.add_theme_color_override("font_color", UiChrome.ACCENT if highlight else UiChrome.CREAM)


func _apply_card_style(button: Button, highlight: bool) -> void:
	var style: StyleBoxFlat = UiChrome.image_card_style(highlight)
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", UiChrome.image_card_style(true))
	button.add_theme_stylebox_override("pressed", UiChrome.image_card_style(true))
	button.add_theme_stylebox_override("disabled", UiChrome.image_card_style(false))
	button.add_theme_stylebox_override("focus", UiChrome.image_card_style(true))


func _make_hub_button(text: String, node_name: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(220, 46)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiChrome.apply_button(button, 17)
	return button


func _toggle_auto_setup() -> void:
	auto_setup_enabled = not auto_setup_enabled
	_refresh_auto_button()
	auto_setup_changed.emit(auto_setup_enabled)


func _refresh_auto_button() -> void:
	if _auto_btn != null:
		_auto_btn.text = "Auto-Setup: On" if auto_setup_enabled else "Auto-Setup: Off"


func _refresh_status() -> void:
	if _status == null:
		return
	var car_txt := "Nessuna auto selezionata"
	var track_txt := "Nessun tracciato selezionato"
	if car_ready and catalog != null and not selected_car_id.is_empty():
		var car: Dictionary = catalog.get_car(selected_car_id)
		car_txt = str(car.get("nome", selected_car_id))
	if track_ready and catalog != null and not selected_track_id.is_empty():
		var track: Dictionary = catalog.get_track_entry(selected_track_id)
		track_txt = str(track.get("nome", selected_track_id))
	_status.text = "%s  ·  %s" % [car_txt, track_txt]


func _refresh_bands() -> void:
	var car_txt := "Nessuna auto selezionata"
	if car_ready and catalog != null and not selected_car_id.is_empty():
		var car: Dictionary = catalog.get_car(selected_car_id)
		car_txt = str(car.get("nome", selected_car_id))
	_set_band_summary(_cars_btn, car_txt)
	_set_card_label(_cars_btn, "SELEZIONA AUTO")
	if _cars_btn != null:
		_cars_btn.text = "SELEZIONA AUTO"

	var track_txt := "Nessun tracciato selezionato"
	if track_ready and catalog != null and not selected_track_id.is_empty():
		var track: Dictionary = catalog.get_track_entry(selected_track_id)
		track_txt = str(track.get("nome", selected_track_id))
	_set_band_summary(_tracks_btn, track_txt)
	_set_card_label(_tracks_btn, "SELEZIONA TRACCIATO")
	if _tracks_btn != null:
		_tracks_btn.text = "SELEZIONA TRACCIATO"

	var unlocked: bool = race_unlocked()
	if _race_btn != null:
		_race_btn.disabled = not unlocked
		_race_btn.text = "AVVIA GARA"
		_set_card_label(_race_btn, "AVVIA GARA" if not _running_benchmark else "Auto-Setup in corso…")
		var lock: Label = _race_btn.find_child("LockBadge", true, false) as Label
		if lock != null:
			lock.visible = not unlocked
		var dim: ColorRect = _race_btn.find_child("BandDim", true, false) as ColorRect
		if dim != null:
			dim.color = Color(0.03, 0.04, 0.05, 0.62 if not unlocked else 0.18)
		var image: TextureRect = _race_btn.find_child("CardImage", true, false) as TextureRect
		if image != null:
			image.modulate = Color(0.42, 0.42, 0.45, 0.9) if not unlocked else Color.WHITE
		if unlocked:
			_set_band_summary(_race_btn, "Pronto a partire")
		elif not car_ready and not track_ready:
			_set_band_summary(_race_btn, "Completa auto e tracciato")
		elif not car_ready:
			_set_band_summary(_race_btn, "Conferma auto in Officina")
		else:
			_set_band_summary(_race_btn, "Seleziona un tracciato")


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
	UiChrome.apply_menu_background(_bg, "bg_main_menu", _vertical)
	var size: Vector2 = get_viewport().get_visible_rect().size
	var pad: Vector4 = UiChrome.padded_margin(get_viewport(), _ui_scale)
	_title.add_theme_font_size_override("font_size", int(round(24.0 * _ui_scale)))
	_subtitle.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_status.add_theme_font_size_override("font_size", int(round(13.0 * _ui_scale)))
	_layout_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
	_audio_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
	_auto_btn.add_theme_font_size_override("font_size", int(round(17.0 * _ui_scale)))
	_apply_btn.add_theme_font_size_override("font_size", int(round(17.0 * _ui_scale)))
	_result.add_theme_font_size_override("font_size", int(round(13.0 * _ui_scale)))
	_header.position = Vector2(pad.x, pad.y)
	_header.size = Vector2(size.x - pad.x - pad.z, 0.0)
	_header.reset_size()

	_footer.size = Vector2(size.x - pad.x - pad.z, 0.0)
	_footer.reset_size()
	var footer_h: float = maxf(_footer.get_combined_minimum_size().y, 58.0 * _ui_scale)
	if _result != null and _result.visible:
		footer_h = maxf(footer_h, _footer.get_combined_minimum_size().y)
	_footer.size = Vector2(size.x - pad.x - pad.z, footer_h)
	_footer.position = Vector2(pad.x, size.y - footer_h - pad.w)

	var top: float = _header.position.y + _header.size.y + 10.0 * _ui_scale
	var bands_h: float = maxf(_footer.position.y - top - 10.0 * _ui_scale, 140.0 * _ui_scale)
	_bands.position = Vector2(pad.x, top)
	_bands.size = Vector2(size.x - pad.x - pad.z, bands_h)
	_bands.vertical = _vertical
	var band_w: float = (_bands.size.x - 20.0 * _ui_scale) / (1.0 if _vertical else 3.0)
	var band_h: float = (_bands.size.y - 20.0 * _ui_scale) / (3.0 if _vertical else 1.0)
	for card in _cards.values():
		if card == null:
			continue
		(card as Button).custom_minimum_size = Vector2(maxf(band_w, 120.0), maxf(band_h, 96.0))
		var caption: Label = (card as Node).find_child("CardLabel", true, false) as Label
		if caption != null:
			caption.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
		var summary: Label = (card as Node).find_child("BandSummary", true, false) as Label
		if summary != null:
			summary.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
		var bar: ColorRect = (card as Node).find_child("CardBar", true, false) as ColorRect
		if bar != null:
			bar.offset_top = -maxf(32.0 * _ui_scale, 28.0)
