class_name ModeSelect
extends CanvasLayer

signal arcade_pressed
signal career_pressed
signal career_reset
signal layout_changed(vertical: bool)

var _root: Control
var _bg: TextureRect
var _header: PanelContainer
var _title: Label
var _subtitle: Label
var _layout_btn: Button
var _audio_btn: Button
var _row: BoxContainer
var _career_btn: Button
var _arcade_btn: Button
var _reset_btn: Button
var _reset_confirm: Button
var _reset_armed: bool = false
var _layout_locked: bool = false
var _vertical: bool = false
var _ui_scale: float = 1.0


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	call_deferred("_on_resize")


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
	_subtitle.text = "Choose mode"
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

	_row = BoxContainer.new()
	_row.name = "ModeRow"
	_row.add_theme_constant_override("separation", 12)
	_root.add_child(_row)

	_career_btn = _make_mode_card("CareerButton", "CAREER", "card_officina.png", false)
	_career_btn.pressed.connect(func() -> void: career_pressed.emit())
	_row.add_child(_career_btn)

	_arcade_btn = _make_mode_card("ArcadeButton", "ARCADE", "card_gara.png", false)
	_arcade_btn.pressed.connect(func() -> void: arcade_pressed.emit())
	_row.add_child(_arcade_btn)

	_reset_btn = Button.new()
	_reset_btn.name = "ResetCareer"
	_reset_btn.text = "RESET CAREER"
	UiChrome.apply_button(_reset_btn, 14)
	_reset_btn.pressed.connect(_on_reset_pressed)
	_root.add_child(_reset_btn)
	_reset_confirm = Button.new()
	_reset_confirm.name = "ResetCareerConfirm"
	_reset_confirm.text = "CONFIRM RESET"
	_reset_confirm.visible = false
	UiChrome.apply_button(_reset_confirm, 14, true)
	_reset_confirm.pressed.connect(_on_reset_confirm)
	_root.add_child(_reset_confirm)


func _make_mode_card(node_name: String, label: String, file: String, locked: bool) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = label
	button.clip_contents = true
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(220, 180)
	button.add_theme_color_override("font_color", Color(0, 0, 0, 0))
	button.add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
	button.add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))
	button.add_theme_color_override("font_disabled_color", Color(0, 0, 0, 0))
	button.add_theme_color_override("font_focus_color", Color(0, 0, 0, 0))
	var style: StyleBoxFlat = UiChrome.image_card_style(false)
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", UiChrome.image_card_style(true))
	button.add_theme_stylebox_override("pressed", UiChrome.image_card_style(true))
	button.add_theme_stylebox_override("disabled", UiChrome.image_card_style(false))
	button.add_theme_stylebox_override("focus", UiChrome.image_card_style(true))

	var image := TextureRect.new()
	image.name = "CardImage"
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.set_anchors_preset(Control.PRESET_FULL_RECT)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.texture = UiChrome.load_menu_texture(Catalog.MENU_HUB_DIR + file)
	if locked:
		image.modulate = Color(0.45, 0.45, 0.48, 0.85)
	button.add_child(image)

	var dim := ColorRect.new()
	dim.name = "LockDim"
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.05, 0.07, 0.55 if locked else 0.18)
	button.add_child(dim)

	var caption := Label.new()
	caption.name = "CardLabel"
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.text = label
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiChrome.apply_label(caption, 26, UiChrome.LOCKED if locked else UiChrome.CREAM)
	button.add_child(caption)

	if locked:
		var badge := Label.new()
		badge.name = "ComingSoon"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.text = "COMING SOON"
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.set_anchors_preset(Control.PRESET_TOP_WIDE)
		badge.offset_top = 12.0
		badge.offset_bottom = 40.0
		UiChrome.apply_label(badge, 14, UiChrome.ACCENT)
		button.add_child(badge)
	return button


func _on_reset_pressed() -> void:
	_reset_armed = true
	_reset_btn.text = "RESET?"
	_reset_confirm.visible = true


func _on_reset_confirm() -> void:
	CareerState.wipe()
	_reset_armed = false
	_reset_btn.text = "RESET CAREER"
	_reset_confirm.visible = false
	career_reset.emit()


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
	_layout_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
	_audio_btn.add_theme_font_size_override("font_size", int(round(15.0 * _ui_scale)))
	_header.position = Vector2(pad.x, pad.y)
	_header.size = Vector2(size.x - pad.x - pad.z, 0.0)
	_header.reset_size()
	var top: float = _header.position.y + _header.size.y + 12.0 * _ui_scale
	var row_h: float = maxf(size.y - top - pad.w, 180.0 * _ui_scale)
	_row.position = Vector2(pad.x, top)
	_row.size = Vector2(size.x - pad.x - pad.z, maxf(row_h - 56.0 * _ui_scale, 140.0 * _ui_scale))
	if _reset_btn != null:
		_reset_btn.position = Vector2(pad.x, size.y - pad.w - 48.0 * _ui_scale)
		_reset_btn.size = Vector2(180.0 * _ui_scale, 44.0 * _ui_scale)
	if _reset_confirm != null:
		_reset_confirm.position = Vector2(pad.x + 190.0 * _ui_scale, size.y - pad.w - 48.0 * _ui_scale)
		_reset_confirm.size = Vector2(180.0 * _ui_scale, 44.0 * _ui_scale)
	if _vertical:
		_row.vertical = true
	else:
		_row.vertical = false
	for card in [_career_btn, _arcade_btn]:
		if card == null:
			continue
		card.custom_minimum_size = Vector2(160.0 * _ui_scale, 140.0 * _ui_scale)
		var caption: Label = card.find_child("CardLabel", true, false) as Label
		if caption != null:
			caption.add_theme_font_size_override("font_size", int(round(26.0 * _ui_scale)))
		var badge: Label = card.find_child("ComingSoon", true, false) as Label
		if badge != null:
			badge.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	UiChrome.apply_ui_layout("mode_select", self, _vertical)
	UiChrome.apply_ui_layout("popup_reset", self, _vertical)
