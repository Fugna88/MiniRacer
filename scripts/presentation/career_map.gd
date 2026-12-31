class_name CareerMap
extends CanvasLayer

signal location_entered(location_id: String)
signal garage_pressed
signal shop_pressed
signal back_pressed
signal layout_changed(vertical: bool)

const WALK_SPEED: float = 0.18
const NEAR_DIST: float = 0.055
const MARKER_W: float = 108.0
const MARKER_H: float = 86.0
const TAIL_H: float = 16.0

var catalog: Catalog
var career: CareerState
var walk_mask: CareerWalkMask
var _root: Control
var _map_clip: Control
var _map: TextureRect
var _hud: PanelContainer
var _credits: Label
var _car: Label
var _progress: Label
var _garage_btn: Button
var _shop_btn: Button
var _back: Button
var _layout_btn: Button
var _audio_btn: Button
var _reset_btn: Button
var _reset_confirm: Button
var _markers: Dictionary = {}
var _player: TextureRect
var _prompt: TextureRect
var _player_pos: Vector2 = Vector2(0.18, 0.30)
var _facing: String = "down"
var _walk_t: float = 0.0
var _walk_frame: int = 0
var _near_id: String = ""
var _selected_id: String = ""
var _panning: bool = false
var _pan: Vector2 = Vector2.ZERO
var _press_pos: Vector2 = Vector2.ZERO
var _layout_locked: bool = false
var _vertical: bool = false
var _ui_scale: float = 1.0
var _map_size: Vector2 = Vector2(1280, 720)
var _reset_armed: bool = false
var _lock_layer: Control
var _lock_label: Label
var _lock_ok: Button
var _confirm_layer: Control
var _confirm_yes: Button
var _confirm_no: Button
var _pending_enter_id: String = ""


func _ready() -> void:
	_build()
	walk_mask = CareerWalkMask.new()
	walk_mask.load_mask()
	if walk_mask.loaded:
		_player_pos = walk_mask.nearest_walkable(_player_pos)
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	set_process(true)
	set_process_unhandled_input(true)


func bind_state(p_catalog: Catalog, p_career: CareerState) -> void:
	catalog = p_catalog
	career = p_career
	_refresh_hud()
	_refresh_markers()
	_on_resize()


func is_vertical_layout() -> bool:
	return _vertical


func set_layout_vertical(vertical: bool) -> void:
	_layout_locked = true
	_vertical = vertical
	_on_resize()
	layout_changed.emit(_vertical)


func marker_icon_key(location_id: String) -> String:
	var location: Dictionary = CareerData.location_by_id(location_id)
	return str(location.get("icon", ""))


func prompt_visible_for(location_id: String) -> bool:
	return _near_id == location_id and _prompt != null and _prompt.visible


func debug_set_player_pos(pos: Vector2) -> void:
	_player_pos = pos
	_update_near()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_map_clip = Control.new()
	_map_clip.name = "MapClip"
	_map_clip.clip_contents = true
	_map_clip.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_clip.gui_input.connect(_on_map_input)
	_root.add_child(_map_clip)

	_map = TextureRect.new()
	_map.name = "TokyoMap"
	_map.texture = AssetsManifest.texture("bg_map_tokyo")
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map.stretch_mode = TextureRect.STRETCH_SCALE
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_clip.add_child(_map)

	_player = TextureRect.new()
	_player.name = "PlayerWalker"
	_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_player.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_map.add_child(_player)

	_prompt = TextureRect.new()
	_prompt.name = "EntryPrompt"
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_prompt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_prompt.visible = false
	_map.add_child(_prompt)

	_hud = PanelContainer.new()
	_hud.name = "CareerHud"
	_hud.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_hud)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_hud.add_child(row)
	_credits = _hud_label("CreditsLabel")
	row.add_child(_credits)
	_car = _hud_label("ActiveCarLabel")
	row.add_child(_car)
	_progress = _hud_label("CareerProgress")
	row.add_child(_progress)
	_garage_btn = _hud_button("GarageShortcut", "GARAGE")
	_garage_btn.pressed.connect(func() -> void: garage_pressed.emit())
	row.add_child(_garage_btn)
	_shop_btn = _hud_button("ShopShortcut", "SHOP")
	_shop_btn.pressed.connect(func() -> void: shop_pressed.emit())
	row.add_child(_shop_btn)
	_reset_btn = _hud_button("ResetCareer", "RESET CAREER")
	_reset_btn.pressed.connect(_on_reset_pressed)
	row.add_child(_reset_btn)
	_reset_confirm = _hud_button("ResetCareerConfirm", "CONFIRM RESET")
	_reset_confirm.visible = false
	_reset_confirm.pressed.connect(_on_reset_confirm)
	row.add_child(_reset_confirm)
	_layout_btn = _hud_button("LayoutToggle", "HUD: Landscape")
	_layout_btn.pressed.connect(func() -> void: set_layout_vertical(not _vertical))
	row.add_child(_layout_btn)
	_audio_btn = _hud_button("AudioToggle", "Audio: On")
	_audio_btn.pressed.connect(_toggle_audio)
	row.add_child(_audio_btn)
	_back = _hud_button("BackToModes", "MODE SELECT")
	_back.pressed.connect(func() -> void: back_pressed.emit())
	row.add_child(_back)
	UiChrome.sync_audio_button(_audio_btn)

	for location in CareerData.locations():
		_markers[str(location.get("id", ""))] = _make_marker(location)

	_build_lock_popup()
	_build_confirm_popup()


func _build_lock_popup() -> void:
	_lock_layer = Control.new()
	_lock_layer.name = "LockPopup"
	_lock_layer.visible = false
	_lock_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lock_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_lock_layer)
	var dim := ColorRect.new()
	dim.name = "LockDim"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.55)
	_lock_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.name = "LockPanel"
	panel.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_lock_layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	_lock_label = Label.new()
	_lock_label.name = "LockMessage"
	_lock_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiChrome.apply_label(_lock_label, 16, UiChrome.CREAM, true)
	box.add_child(_lock_label)
	_lock_ok = Button.new()
	_lock_ok.name = "LockOk"
	_lock_ok.text = UiTexts.t("lock_ok")
	UiChrome.apply_button(_lock_ok, 15, true)
	_lock_ok.pressed.connect(func() -> void: _lock_layer.visible = false)
	box.add_child(_lock_ok)


func _build_confirm_popup() -> void:
	_confirm_layer = Control.new()
	_confirm_layer.name = "EnterConfirm"
	_confirm_layer.visible = false
	_confirm_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_confirm_layer)
	var dim := ColorRect.new()
	dim.name = "EnterDim"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.45)
	_confirm_layer.add_child(dim)
	var panel := PanelContainer.new()
	panel.name = "EnterPanel"
	panel.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_confirm_layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title := Label.new()
	title.name = "EnterTitle"
	title.text = UiTexts.t("enter_confirm_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiChrome.apply_label(title, 18, UiChrome.CREAM, true)
	box.add_child(title)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
	_confirm_yes = Button.new()
	_confirm_yes.name = "EnterYes"
	_confirm_yes.text = UiTexts.t("enter_confirm_yes")
	UiChrome.apply_button(_confirm_yes, 16, true)
	_confirm_yes.pressed.connect(_on_confirm_yes)
	buttons.add_child(_confirm_yes)
	_confirm_no = Button.new()
	_confirm_no.name = "EnterNo"
	_confirm_no.text = UiTexts.t("enter_confirm_no")
	UiChrome.apply_button(_confirm_no, 16)
	_confirm_no.pressed.connect(_on_confirm_no)
	buttons.add_child(_confirm_no)


func _hud_label(node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	UiChrome.apply_label(label, 14, UiChrome.CREAM, true)
	return label


func _hud_button(node_name: String, text: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	UiChrome.apply_button(button, 13)
	return button


func _make_marker(location: Dictionary) -> Control:
	var wrap := Control.new()
	wrap.name = "Marker_%s" % str(location.get("id", ""))
	wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	wrap.modulate = Color(1, 1, 1, 1)
	wrap.gui_input.connect(func(event: InputEvent) -> void: _on_marker_input(str(location.get("id", "")), event))
	_map.add_child(wrap)
	var bubble := NinePatchRect.new()
	bubble.name = "Bubble"
	bubble.texture = AssetsManifest.texture("ui_map_bubble")
	bubble.patch_margin_left = 12
	bubble.patch_margin_top = 12
	bubble.patch_margin_right = 12
	bubble.patch_margin_bottom = 12
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(bubble)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = AssetsManifest.texture(str(location.get("icon", "icon_home")))
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(icon)
	var label := Label.new()
	label.name = "Label"
	label.text = str(location.get("label", ""))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiChrome.apply_label(label, 13, UiChrome.CREAM, true)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(label)
	var tail := TextureRect.new()
	tail.name = "Tail"
	tail.texture = AssetsManifest.texture("ui_map_bubble_tail")
	tail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(tail)
	return wrap


func _refresh_hud() -> void:
	if career == null:
		return
	_credits.text = "Credits %d" % career.credits
	var car_name: String = career.active_car_id
	if catalog != null:
		car_name = catalog.car_display_name(career.active_car_id)
	_car.text = "Car  %s" % car_name
	_progress.text = "Bosses %d/4" % career.bosses_defeated()
	_layout_btn.text = "HUD: Portrait" if _vertical else "HUD: Landscape"
	UiChrome.sync_audio_button(_audio_btn)


func _refresh_markers() -> void:
	if career == null:
		return
	for location in CareerData.locations():
		var location_id: String = str(location.get("id", ""))
		var wrap: Control = _markers.get(location_id, null)
		if wrap == null:
			continue
		wrap.modulate = Color(1, 1, 1, 1)
		wrap.visible = true
		var unlocked: bool = career.is_poi_accessible(location_id)
		var label: Label = wrap.find_child("Label", true, false) as Label
		if label != null:
			label.text = str(location.get("label", "")) if unlocked else "%s  LOCKED" % str(location.get("label", ""))
		var icon: TextureRect = wrap.find_child("Icon", true, false) as TextureRect
		if icon != null:
			icon.texture = AssetsManifest.texture(str(location.get("icon", "icon_home")))
			icon.modulate = Color(1, 1, 1, 1)


func _process(delta: float) -> void:
	if not visible or career == null:
		return
	if _lock_layer != null and _lock_layer.visible:
		return
	if _confirm_layer != null and _confirm_layer.visible:
		return
	if not _vertical:
		_walk(delta)
	_update_near()
	_update_player_sprite(delta)
	_place_world()


func _walk(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		dir.y += 1.0
	if dir == Vector2.ZERO:
		_walk_frame = 0
		return
	dir = dir.normalized()
	if absf(dir.x) > absf(dir.y):
		_facing = "right" if dir.x > 0.0 else "left"
	else:
		_facing = "down" if dir.y > 0.0 else "up"
	var next: Vector2 = _player_pos + dir * WALK_SPEED * delta
	next.x = clampf(next.x, 0.04, 0.96)
	next.y = clampf(next.y, 0.08, 0.94)
	if walk_mask != null and walk_mask.loaded:
		next = walk_mask.slide_move(_player_pos, next)
	_player_pos = next
	_walk_t += delta
	_walk_frame = int(_walk_t * 8.0) % 4


func _entrance_of(location: Dictionary) -> Vector2:
	return Vector2(
		float(location.get("enter_x", location.get("x", 0.0))),
		float(location.get("enter_y", location.get("y", 0.0)))
	)


func _update_near() -> void:
	_near_id = ""
	if career == null:
		return
	var best: float = NEAR_DIST
	for location in CareerData.locations():
		var location_id: String = str(location.get("id", ""))
		var pos: Vector2 = _entrance_of(location)
		var dist: float = _player_pos.distance_to(pos)
		if dist <= best:
			best = dist
			_near_id = location_id
	if _vertical and not _selected_id.is_empty():
		_near_id = _selected_id
	_prompt.visible = not _near_id.is_empty()
	if _prompt.visible:
		_prompt.texture = AssetsManifest.texture("ui_entry_prompt_mobile" if _vertical else "ui_entry_prompt_pc")


func _update_player_sprite(_delta: float) -> void:
	_player.visible = not _vertical
	if _vertical:
		return
	var sheet: Texture2D = AssetsManifest.texture("player_walk_sheet")
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	var row: int = 0
	match _facing:
		"up":
			row = 1
		"left":
			row = 2
		"right":
			row = 3
		_:
			row = 0
	atlas.region = Rect2(float(_walk_frame) * 48.0, float(row) * 48.0, 48.0, 48.0)
	_player.texture = atlas


func _try_enter() -> void:
	if _near_id.is_empty() or career == null:
		return
	_attempt_enter(_near_id)


func _attempt_enter(location_id: String) -> void:
	if career == null or location_id.is_empty():
		return
	var location: Dictionary = CareerData.location_by_id(location_id)
	if location.is_empty():
		return
	if not career.is_poi_accessible(location_id):
		_show_lock(location_id)
		return
	UiChrome.play_ui("sfx_ui_prompt")
	location_entered.emit(location_id)


func _show_lock(location_id: String) -> void:
	if _lock_layer == null or career == null:
		return
	_lock_label.text = UiTexts.t(career.lock_message_id(location_id))
	_lock_layer.visible = true
	_place_popups()
	UiChrome.apply_ui_layout("popup_career_lock", self, _vertical)


func _show_enter_confirm(location_id: String) -> void:
	_pending_enter_id = location_id
	_selected_id = location_id
	_near_id = location_id
	if _confirm_layer != null:
		_confirm_layer.visible = true
		_place_popups()
		UiChrome.apply_ui_layout("popup_enter_confirm", self, _vertical)
	UiChrome.play_ui("sfx_ui_prompt")


func _on_confirm_yes() -> void:
	if _confirm_layer != null:
		_confirm_layer.visible = false
	var location_id: String = _pending_enter_id
	_pending_enter_id = ""
	_attempt_enter(location_id)


func _on_confirm_no() -> void:
	if _confirm_layer != null:
		_confirm_layer.visible = false
	_pending_enter_id = ""
	_selected_id = ""
	_near_id = ""


func _on_marker_input(location_id: String, event: InputEvent) -> void:
	var pressed: bool = false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed = true
	elif event is InputEventScreenTouch and event.pressed:
		pressed = true
	if not pressed or career == null:
		return
	var location: Dictionary = CareerData.location_by_id(location_id)
	if location.is_empty():
		return
	if _vertical:
		_show_enter_confirm(location_id)
	else:
		_player_pos = _entrance_of(location)
		if walk_mask != null and walk_mask.loaded:
			_player_pos = walk_mask.nearest_walkable(_player_pos)
		_near_id = location_id
		_attempt_enter(location_id)


func _on_map_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse.pressed:
			_panning = _vertical
			_press_pos = mouse.position
		else:
			if _vertical and _panning and mouse.position.distance_to(_press_pos) < 12.0 and not _near_id.is_empty():
				_show_enter_confirm(_near_id)
			_panning = false
	elif event is InputEventMouseMotion and _panning and _vertical:
		var motion := event as InputEventMouseMotion
		_pan += motion.relative
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_panning = true
			_press_pos = touch.position
		else:
			if _panning and touch.position.distance_to(_press_pos) < 16.0 and _vertical and not _near_id.is_empty():
				_show_enter_confirm(_near_id)
			_panning = false
	elif event is InputEventScreenDrag and _vertical:
		var drag := event as InputEventScreenDrag
		_pan += drag.relative


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _lock_layer != null and _lock_layer.visible:
		return
	if _confirm_layer != null and _confirm_layer.visible:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and event.keycode == KEY_SPACE):
		_try_enter()
		get_viewport().set_input_as_handled()


func _on_reset_pressed() -> void:
	_reset_armed = true
	_reset_confirm.visible = true
	_reset_btn.text = "RESET?"


func _on_reset_confirm() -> void:
	if career != null:
		career.reset_and_save()
	_reset_armed = false
	_reset_confirm.visible = false
	_reset_btn.text = "RESET CAREER"
	back_pressed.emit()


func _toggle_audio() -> void:
	UiChrome.toggle_audio()
	UiChrome.sync_audio_button(_audio_btn)


func _maybe_autolayout() -> void:
	if _layout_locked:
		return
	_vertical = UiChrome.is_portrait(get_viewport())


func _on_resize() -> void:
	if get_viewport() == null or _root == null:
		return
	_ui_scale = UiChrome.ui_scale(get_viewport())
	_maybe_autolayout()
	_refresh_hud()
	var size: Vector2 = get_viewport().get_visible_rect().size
	var pad: Vector4 = UiChrome.padded_margin(get_viewport(), _ui_scale)
	_hud.position = Vector2(pad.x, pad.y)
	_hud.size = Vector2(size.x - pad.x - pad.z, 0.0)
	_hud.reset_size()
	var top: float = _hud.position.y + _hud.size.y + 8.0 * _ui_scale
	_map_clip.position = Vector2(0, top)
	_map_clip.size = Vector2(size.x, size.y - top)
	_place_world()
	_place_popups()
	UiChrome.apply_ui_layout("career_map", self, _vertical)
	UiChrome.apply_ui_layout("popup_reset", self, _vertical)


func _place_popups() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280, 720)
	if _lock_layer != null:
		var panel: Control = _lock_layer.find_child("LockPanel", true, false) as Control
		if panel != null:
			panel.size = Vector2(minf(size.x * 0.8, 420.0), 140.0)
			panel.position = Vector2((size.x - panel.size.x) * 0.5, (size.y - panel.size.y) * 0.5)
	if _confirm_layer != null:
		var panel2: Control = _confirm_layer.find_child("EnterPanel", true, false) as Control
		if panel2 != null:
			panel2.size = Vector2(minf(size.x * 0.86, 380.0), 150.0)
			panel2.position = Vector2((size.x - panel2.size.x) * 0.5, (size.y - panel2.size.y) * 0.5)


func _place_world() -> void:
	if _map == null or _map_clip == null:
		return
	var view: Vector2 = _map_clip.size
	if view.x < 2.0 or view.y < 2.0:
		return
	var tex: Texture2D = _map.texture
	if tex != null:
		_map_size = Vector2(tex.get_width(), tex.get_height())
	var scale: float = maxf(view.x / _map_size.x, view.y / _map_size.y)
	if _vertical:
		scale = maxf(scale, view.y / _map_size.y)
	var drawn: Vector2 = _map_size * scale
	var origin: Vector2 = (view - drawn) * 0.5
	if _vertical:
		var min_pan := Vector2(minf(0.0, view.x - drawn.x), minf(0.0, view.y - drawn.y))
		_pan.x = clampf(_pan.x, min_pan.x - origin.x, -origin.x if drawn.x > view.x else 0.0)
		_pan.y = clampf(_pan.y, min_pan.y - origin.y, -origin.y if drawn.y > view.y else 0.0)
		origin += _pan
	_map.position = origin
	_map.size = drawn
	for location in CareerData.locations():
		var wrap: Control = _markers.get(str(location.get("id", "")), null)
		if wrap == null:
			continue
		var px: float = float(location.get("x", 0.0)) * drawn.x
		var py: float = float(location.get("y", 0.0)) * drawn.y
		# Tail tip sits on the POI anchor (garage tip touches the house / car point).
		wrap.position = Vector2(px - MARKER_W * 0.5, py - MARKER_H)
		wrap.size = Vector2(MARKER_W, MARKER_H)
		wrap.modulate = Color(1, 1, 1, 1)
		var bubble: NinePatchRect = wrap.find_child("Bubble", true, false) as NinePatchRect
		if bubble != null:
			bubble.position = Vector2(0, 0)
			bubble.size = Vector2(108, 52)
		var icon: TextureRect = wrap.find_child("Icon", true, false) as TextureRect
		if icon != null:
			icon.position = Vector2(8, 10)
			icon.size = Vector2(28, 28)
		var label: Label = wrap.find_child("Label", true, false) as Label
		if label != null:
			label.position = Vector2(34, 12)
			label.size = Vector2(70, 28)
		var tail: TextureRect = wrap.find_child("Tail", true, false) as TextureRect
		if tail != null:
			tail.position = Vector2(42, MARKER_H - TAIL_H)
			tail.size = Vector2(24, TAIL_H)
	var sprite_scale: float = maxf(scale * 1.15, 1.4)
	_player.size = Vector2(48, 48) * sprite_scale
	_player.position = Vector2(_player_pos.x * drawn.x - 24.0 * sprite_scale, _player_pos.y * drawn.y - 42.0 * sprite_scale)
	_prompt.size = Vector2(160, 40) * maxf(_ui_scale, 1.0)
	var prompt_anchor: Vector2 = _player_pos
	if not _near_id.is_empty():
		var near_loc: Dictionary = CareerData.location_by_id(_near_id)
		if not near_loc.is_empty() and _vertical:
			prompt_anchor = _entrance_of(near_loc)
	_prompt.position = Vector2(prompt_anchor.x * drawn.x - _prompt.size.x * 0.5, prompt_anchor.y * drawn.y - 42.0 * sprite_scale - _prompt.size.y - 8.0)
