class_name CarSelectMenu
extends CanvasLayer

signal car_confirmed(car_id: String)
signal back_pressed
signal layout_changed(vertical: bool)

var catalog: Catalog
var selected_car_id: String = ""
var mode: String = "arcade"
var owned_car_ids: Array[String] = []
var _root: Control
var _bg: TextureRect
var _header: PanelContainer
var _title: Label
var _subtitle: Label
var _layout_btn: Button
var _audio_btn: Button
var _showcase: Control
var _car_image: TextureRect
var _arrow_left: Button
var _arrow_right: Button
var _arrow_left_anim: SheetAnim
var _arrow_right_anim: SheetAnim
var _side: PanelContainer
var _car_name: Label
var _chassis_badge: Label
var _stats: StatBars
var _confirm: Button
var _back: Button
var _layout_locked: bool = false
var _vertical: bool = false
var _ui_scale: float = 1.0
var _press_global: Vector2 = Vector2.ZERO
var _pressing: bool = false


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	call_deferred("_on_resize")
	set_process_unhandled_input(true)


func bind_catalog(p_catalog: Catalog, p_selected_id: String = "", p_mode: String = "arcade") -> void:
	catalog = p_catalog
	mode = p_mode if not p_mode.is_empty() else "arcade"
	selected_car_id = p_selected_id
	if selected_car_id.is_empty() and catalog != null:
		selected_car_id = catalog.default_car_id
	_refresh_car()
	_on_resize()


func bind_owned_cars(car_ids: Array[String]) -> void:
	owned_car_ids = car_ids.duplicate()
	if mode == "career" and not owned_car_ids.is_empty() and not owned_car_ids.has(selected_car_id):
		selected_car_id = owned_car_ids[0]
	_refresh_car()


func set_mode(p_mode: String) -> void:
	mode = p_mode if not p_mode.is_empty() else "arcade"
	_on_resize()


func is_vertical_layout() -> bool:
	return _vertical


func set_layout_vertical(vertical: bool) -> void:
	_layout_locked = true
	_vertical = vertical
	_refresh_layout_button()
	_on_resize()
	layout_changed.emit(_vertical)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_left"):
		_cycle(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_cycle(1)
		get_viewport().set_input_as_handled()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_bg = UiChrome.make_cover_background(AssetsManifest.path_for("bg_shop_pc"))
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
	_title.text = "Select Car"
	UiChrome.apply_label(_title, 24, UiChrome.CREAM, true)
	titles.add_child(_title)
	_subtitle = Label.new()
	_subtitle.name = "CarSelectSubtitle"
	_subtitle.text = "Hobby Shop  ·  9 HD cars"
	UiChrome.apply_label(_subtitle, 14, UiChrome.ACCENT)
	titles.add_child(_subtitle)
	_layout_btn = Button.new()
	_layout_btn.name = "LayoutToggle"
	_layout_btn.text = "HUD: Landscape"
	_layout_btn.custom_minimum_size = Vector2(148, 44)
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

	_showcase = Control.new()
	_showcase.name = "CarShowcase"
	_showcase.mouse_filter = Control.MOUSE_FILTER_STOP
	_showcase.gui_input.connect(_on_showcase_input)
	_root.add_child(_showcase)

	_car_image = TextureRect.new()
	_car_image.name = "CarHd"
	_car_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_car_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_car_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_car_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_showcase.add_child(_car_image)

	_arrow_left = _make_arrow_button("ArrowLeft")
	_arrow_left.pressed.connect(func() -> void: _cycle(-1))
	_showcase.add_child(_arrow_left)
	_arrow_left_anim = SheetAnim.new()
	_arrow_left_anim.name = "ArrowLeftAnim"
	_arrow_left.add_child(_arrow_left_anim)
	_arrow_left_anim.setup(AssetsManifest.texture("ui_arrow_left"))

	_arrow_right = _make_arrow_button("ArrowRight")
	_arrow_right.pressed.connect(func() -> void: _cycle(1))
	_showcase.add_child(_arrow_right)
	_arrow_right_anim = SheetAnim.new()
	_arrow_right_anim.name = "ArrowRightAnim"
	_arrow_right.add_child(_arrow_right_anim)
	_arrow_right_anim.setup(AssetsManifest.texture("ui_arrow_right"))

	_side = PanelContainer.new()
	_side.name = "StatPanel"
	_side.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_side)
	var side_box := VBoxContainer.new()
	side_box.add_theme_constant_override("separation", 8)
	_side.add_child(side_box)
	_car_name = Label.new()
	_car_name.name = "CarName"
	_car_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiChrome.apply_label(_car_name, 20, UiChrome.CREAM, true)
	side_box.add_child(_car_name)
	_chassis_badge = Label.new()
	_chassis_badge.name = "ChassisBadge"
	UiChrome.apply_label(_chassis_badge, 14, UiChrome.ACCENT)
	side_box.add_child(_chassis_badge)
	_stats = StatBars.new()
	_stats.name = "StatBars"
	_stats.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_box.add_child(_stats)
	_confirm = Button.new()
	_confirm.name = "ConfirmCar"
	_confirm.text = "GO TO WORKSHOP"
	_confirm.custom_minimum_size = Vector2(220, 48)
	UiChrome.apply_button(_confirm, 16, true)
	_confirm.pressed.connect(_on_confirm)
	side_box.add_child(_confirm)
	_back = Button.new()
	_back.name = "BackToHub"
	_back.text = "BACK"
	_back.custom_minimum_size = Vector2(180, 44)
	UiChrome.apply_button(_back, 15)
	_back.pressed.connect(func() -> void: back_pressed.emit())
	side_box.add_child(_back)


func _make_arrow_button(node_name: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.custom_minimum_size = Vector2(64, 64)
	button.flat = true
	button.focus_mode = Control.FOCUS_ALL
	return button


func _cycle(step: int) -> void:
	if catalog == null:
		return
	var ids: Array[String] = catalog.car_ids()
	if mode == "career" and not owned_car_ids.is_empty():
		ids = owned_car_ids.duplicate()
	if ids.is_empty():
		return
	var idx: int = ids.find(selected_car_id)
	if idx < 0:
		idx = 0
	idx = (idx + step + ids.size()) % ids.size()
	selected_car_id = ids[idx]
	UiChrome.play_ui("sfx_ui_arrow")
	_refresh_car()


func _refresh_car() -> void:
	if catalog == null:
		return
	if selected_car_id.is_empty():
		selected_car_id = catalog.default_car_id
	_car_image.texture = AssetsManifest.texture(catalog.car_cutout_key(selected_car_id))
	_car_name.text = catalog.car_display_name(selected_car_id)
	var layout_id: String = catalog.default_layout_for_car(selected_car_id)
	_chassis_badge.text = catalog.layout_display_name(layout_id)
	var loadout: Dictionary = catalog.loadout_for_car(selected_car_id)
	var current: Dictionary = catalog.display_stats(catalog.assemble_setup(loadout))
	var maximum: Dictionary = catalog.max_display_stats(selected_car_id, layout_id)
	_stats.set_stats(current, maximum)
	_confirm.disabled = selected_car_id.is_empty()
	_confirm.text = "CONFIRM CAR" if mode == "career" else "GO TO WORKSHOP"
	_subtitle.text = "Garage  ·  9 HD cars" if mode == "career" else "Hobby Shop  ·  9 HD cars"
	_title.text = "Select Car"


func _on_confirm() -> void:
	if selected_car_id.is_empty():
		return
	UiChrome.play_ui("sfx_ui_prompt")
	car_confirmed.emit(selected_car_id)


func _on_showcase_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse.pressed:
			_pressing = true
			_press_global = mouse.global_position
		elif _pressing:
			var delta: Vector2 = mouse.global_position - _press_global
			_pressing = false
			if absf(delta.x) > 48.0 and absf(delta.x) > absf(delta.y):
				_cycle(-1 if delta.x > 0.0 else 1)
			elif absf(delta.x) < 18.0 and absf(delta.y) < 18.0:
				var mid: float = _showcase.size.x * 0.5
				_cycle(-1 if mouse.position.x < mid else 1)


func _toggle_layout() -> void:
	set_layout_vertical(not _vertical)


func _toggle_audio() -> void:
	UiChrome.toggle_audio()
	UiChrome.sync_audio_button(_audio_btn)


func _on_mute_changed(_muted: bool) -> void:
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
	var bg_base: String = "bg_garage" if mode == "career" else "bg_shop"
	UiChrome.apply_menu_background(_bg, bg_base, _vertical)
	var size: Vector2 = get_viewport().get_visible_rect().size
	var pad: Vector4 = UiChrome.padded_margin(get_viewport(), _ui_scale)
	_title.add_theme_font_size_override("font_size", int(round(24.0 * _ui_scale)))
	_subtitle.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_car_name.add_theme_font_size_override("font_size", int(round(20.0 * _ui_scale)))
	_chassis_badge.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_layout_btn.custom_minimum_size = Vector2(148.0 * _ui_scale, 44.0 * _ui_scale)
	_audio_btn.custom_minimum_size = Vector2(120.0 * _ui_scale, 44.0 * _ui_scale)
	_confirm.custom_minimum_size = Vector2(0, 48.0 * _ui_scale)
	_back.custom_minimum_size = Vector2(0, 44.0 * _ui_scale)
	_stats.set_ui_scale(_ui_scale)
	UiChrome.sync_audio_button(_audio_btn)

	_header.position = Vector2(pad.x, pad.y)
	_header.size = Vector2(size.x - pad.x - pad.z, 0.0)
	_header.reset_size()
	var top: float = _header.position.y + _header.size.y + 8.0 * _ui_scale
	var body_h: float = maxf(size.y - top - pad.w, 180.0)
	if _vertical:
		var showcase_h: float = body_h * 0.58
		_showcase.position = Vector2(pad.x, top)
		_showcase.size = Vector2(size.x - pad.x - pad.z, showcase_h)
		_side.position = Vector2(pad.x, top + showcase_h + 8.0 * _ui_scale)
		_side.size = Vector2(size.x - pad.x - pad.z, maxf(size.y - _side.position.y - pad.w, 160.0))
	else:
		var showcase_w: float = (size.x - pad.x - pad.z) * 0.75
		_showcase.position = Vector2(pad.x, top)
		_showcase.size = Vector2(showcase_w, body_h)
		_side.position = Vector2(pad.x + showcase_w + 8.0 * _ui_scale, top)
		_side.size = Vector2(size.x - pad.z - _side.position.x, body_h)
	_side.reset_size()

	var arrow: float = maxf(56.0 * _ui_scale, 48.0)
	_arrow_left.position = Vector2(8.0 * _ui_scale, (_showcase.size.y - arrow) * 0.5)
	_arrow_left.size = Vector2(arrow, arrow)
	_arrow_right.position = Vector2(_showcase.size.x - arrow - 8.0 * _ui_scale, (_showcase.size.y - arrow) * 0.5)
	_arrow_right.size = Vector2(arrow, arrow)
	_arrow_left_anim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_arrow_right_anim.set_anchors_preset(Control.PRESET_FULL_RECT)
	var car_side: float = minf(_showcase.size.x - arrow * 2.2, _showcase.size.y * 0.92)
	_car_image.size = Vector2(car_side, car_side)
	_car_image.position = Vector2((_showcase.size.x - car_side) * 0.5, (_showcase.size.y - car_side) * 0.58)
	UiChrome.apply_ui_layout("car_select", self, _vertical)
