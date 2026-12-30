class_name TrackSelectMenu
extends CanvasLayer

signal track_confirmed(track_id: String)
signal back_pressed
signal layout_changed(vertical: bool)

var catalog: Catalog
var selected_track_id: String = ""
var selected_location_id: String = "garage"
var _root: Control
var _bg: TextureRect
var _header: PanelContainer
var _title: Label
var _subtitle: Label
var _layout_btn: Button
var _audio_btn: Button
var _showcase: Control
var _location_row: HBoxContainer
var _location_icon: TextureRect
var _location_name: Label
var _arrow_left: Button
var _arrow_right: Button
var _preview: TrackPreview
var _side: PanelContainer
var _scroll: ScrollContainer
var _list: VBoxContainer
var _confirm: Button
var _back: Button
var _location_buttons: Dictionary = {}
var _cards: Dictionary = {}
var _layout_locked: bool = false
var _vertical: bool = false
var _ui_scale: float = 1.0
var _press_track_id: String = ""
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
	selected_track_id = p_selected_id
	if catalog != null:
		if selected_track_id.is_empty() or not catalog.arcade_track_ids().has(selected_track_id):
			var arcade: Array[String] = catalog.arcade_track_ids()
			selected_track_id = arcade[0] if not arcade.is_empty() else catalog.default_track_id
		selected_location_id = str(catalog.get_track_entry(selected_track_id).get("location", "garage"))
	_rebuild_list()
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

	_bg = UiChrome.make_cover_background(AssetsManifest.path_for("bg_map_tokyo"))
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
	_title.text = "Select Track"
	UiChrome.apply_label(_title, 24, UiChrome.CREAM, true)
	titles.add_child(_title)
	_subtitle = Label.new()
	_subtitle.name = "TrackSelectSubtitle"
	_subtitle.text = "Arcade  ·  4 locations  ·  12 tracks"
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

	_showcase = Control.new()
	_showcase.name = "LocationShowcase"
	_root.add_child(_showcase)
	_location_row = HBoxContainer.new()
	_location_row.name = "LocationTabs"
	_location_row.add_theme_constant_override("separation", 8)
	_showcase.add_child(_location_row)
	_arrow_left = Button.new()
	_arrow_left.name = "LocationPrev"
	_arrow_left.text = "<"
	_arrow_left.custom_minimum_size = Vector2(48, 48)
	UiChrome.apply_button(_arrow_left, 18)
	_arrow_left.pressed.connect(func() -> void: _cycle_location(-1))
	_location_row.add_child(_arrow_left)
	_location_icon = TextureRect.new()
	_location_icon.name = "LocationIcon"
	_location_icon.custom_minimum_size = Vector2(32, 32)
	_location_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_location_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_location_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_location_row.add_child(_location_icon)
	_location_name = Label.new()
	_location_name.name = "LocationName"
	_location_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiChrome.apply_label(_location_name, 18, UiChrome.CREAM, true)
	_location_row.add_child(_location_name)
	_arrow_right = Button.new()
	_arrow_right.name = "LocationNext"
	_arrow_right.text = ">"
	_arrow_right.custom_minimum_size = Vector2(48, 48)
	UiChrome.apply_button(_arrow_right, 18)
	_arrow_right.pressed.connect(func() -> void: _cycle_location(1))
	_location_row.add_child(_arrow_right)

	for location in Catalog.ARCADE_LOCATIONS:
		var button := Button.new()
		var location_id: String = str(location.get("id", ""))
		button.name = "LocationTab_%s" % location_id
		button.text = str(location.get("label", location_id))
		button.custom_minimum_size = Vector2(88, 44)
		UiChrome.apply_button(button, 13)
		var captured: String = location_id
		button.pressed.connect(func() -> void: _select_location(captured))
		_showcase.add_child(button)
		_location_buttons[location_id] = button

	_preview = TrackPreview.new()
	_preview.name = "TrackPreview"
	_showcase.add_child(_preview)

	_side = PanelContainer.new()
	_side.name = "TrackListPanel"
	_side.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_side)
	var side_box := VBoxContainer.new()
	side_box.add_theme_constant_override("separation", 8)
	_side.add_child(side_box)
	_scroll = ScrollContainer.new()
	_scroll.name = "TrackScroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_box.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "TrackList"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)
	_confirm = Button.new()
	_confirm.name = "ConfirmTrack"
	_confirm.text = "CONFIRM TRACK"
	_confirm.custom_minimum_size = Vector2(180, 48)
	UiChrome.apply_button(_confirm, 16, true)
	_confirm.pressed.connect(_on_confirm)
	side_box.add_child(_confirm)
	_back = Button.new()
	_back.name = "BackToHub"
	_back.text = "BACK"
	UiChrome.apply_button(_back, 16)
	_back.pressed.connect(func() -> void: back_pressed.emit())
	side_box.add_child(_back)


func _rebuild_list() -> void:
	if _list == null or catalog == null:
		return
	for child in _list.get_children():
		child.queue_free()
	_cards.clear()
	for track_id in catalog.arcade_tracks_for_location(selected_location_id):
		var card := _make_card(track_id)
		_list.add_child(card)
		_cards[track_id] = card


func _make_card(track_id: String) -> PanelContainer:
	var entry: Dictionary = catalog.get_track_entry(track_id)
	var card := PanelContainer.new()
	card.name = "TrackCard_%s" % track_id
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_theme_stylebox_override("panel", UiChrome.panel_style(track_id == selected_track_id))
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var name_label := Label.new()
	name_label.name = "TrackName"
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.text = catalog.track_display_name(track_id)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiChrome.apply_label(name_label, 16, UiChrome.CREAM, true)
	box.add_child(name_label)
	var badge := Label.new()
	badge.name = "TrackBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.text = str(entry.get("badge", ""))
	UiChrome.apply_label(badge, 13, UiChrome.ACCENT)
	box.add_child(badge)
	var reward := Label.new()
	reward.name = "TrackReward"
	reward.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reward.text = str(entry.get("reward", entry.get("descrizione", "")))
	reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiChrome.apply_label(reward, 13, UiChrome.MUTED)
	box.add_child(reward)
	card.gui_input.connect(func(event: InputEvent) -> void: _on_card_input(track_id, event))
	return card


func _on_card_input(track_id: String, event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse.pressed:
			_begin_press(track_id, mouse.global_position)
		else:
			_end_press(track_id, mouse.global_position)
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _press_track_id == track_id and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_track_press(motion.global_position)


func _begin_press(track_id: String, global_pos: Vector2) -> void:
	_press_track_id = track_id
	_press_global = global_pos
	_press_scroll_y = float(_scroll.scroll_vertical) if _scroll != null else 0.0
	_press_dragged = false


func _track_press(global_pos: Vector2) -> void:
	if _press_track_id.is_empty():
		return
	if _press_global.distance_to(global_pos) > maxf(28.0, 28.0 * _ui_scale):
		_press_dragged = true
	if _scroll != null and absf(float(_scroll.scroll_vertical) - _press_scroll_y) > maxf(18.0, 18.0 * _ui_scale):
		_press_dragged = true


func _end_press(track_id: String, global_pos: Vector2) -> void:
	_track_press(global_pos)
	var scrolled: bool = _scroll != null and absf(float(_scroll.scroll_vertical) - _press_scroll_y) > 18.0
	if _press_track_id == track_id and not _press_dragged and not scrolled:
		_select_track(track_id)
	_press_track_id = ""
	_press_dragged = false


func _select_location(location_id: String) -> void:
	selected_location_id = location_id
	var ids: Array[String] = catalog.arcade_tracks_for_location(location_id) if catalog != null else []
	if not ids.has(selected_track_id) and not ids.is_empty():
		selected_track_id = ids[0]
	UiChrome.play_ui("sfx_ui_arrow")
	_rebuild_list()
	_refresh_selection()
	_on_resize()


func _cycle_location(step: int) -> void:
	var ids: Array[String] = []
	for location in Catalog.ARCADE_LOCATIONS:
		ids.append(str(location.get("id", "")))
	if ids.is_empty():
		return
	var idx: int = ids.find(selected_location_id)
	if idx < 0:
		idx = 0
	idx = (idx + step + ids.size()) % ids.size()
	_select_location(ids[idx])


func _select_track(track_id: String) -> void:
	if catalog == null or not catalog.is_track_playable(track_id):
		return
	selected_track_id = track_id
	selected_location_id = str(catalog.get_track_entry(track_id).get("location", selected_location_id))
	UiChrome.play_ui("sfx_ui_arrow")
	_refresh_selection()


func _refresh_selection() -> void:
	for track_id in _cards.keys():
		var card: PanelContainer = _cards[track_id]
		if card != null:
			card.add_theme_stylebox_override("panel", UiChrome.panel_style(str(track_id) == selected_track_id))
	for location_id in _location_buttons.keys():
		var button: Button = _location_buttons[location_id]
		if button != null:
			UiChrome.apply_button(button, 13, str(location_id) == selected_location_id)
	var location: Dictionary = {}
	for item in Catalog.ARCADE_LOCATIONS:
		if str(item.get("id", "")) == selected_location_id:
			location = item
			break
	_location_name.text = str(location.get("label", selected_location_id))
	_location_icon.texture = AssetsManifest.texture(str(location.get("icon", "icon_home")))
	if catalog != null and not selected_track_id.is_empty():
		_preview.setup(catalog.build_track(selected_track_id))
	_confirm.disabled = catalog == null or not catalog.is_track_playable(selected_track_id)


func _on_confirm() -> void:
	if catalog == null or not catalog.is_track_playable(selected_track_id):
		return
	UiChrome.play_ui("sfx_ui_prompt")
	track_confirmed.emit(selected_track_id)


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
	UiChrome.apply_menu_background(_bg, "map_tokyo", _vertical)
	var size: Vector2 = get_viewport().get_visible_rect().size
	var pad: Vector4 = UiChrome.padded_margin(get_viewport(), _ui_scale)
	_header.position = Vector2(pad.x, pad.y)
	_header.size = Vector2(size.x - pad.x - pad.z, 0.0)
	_header.reset_size()
	var top: float = _header.position.y + _header.size.y + 8.0 * _ui_scale
	var body_h: float = maxf(size.y - top - pad.w, 180.0)
	if _vertical:
		var showcase_h: float = body_h * 0.52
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

	_location_row.position = Vector2(0, 0)
	_location_row.size = Vector2(_showcase.size.x, 48.0 * _ui_scale)
	var tab_y: float = 52.0 * _ui_scale
	var tab_w: float = (_showcase.size.x - 18.0) / 4.0
	var i: int = 0
	for location in Catalog.ARCADE_LOCATIONS:
		var button: Button = _location_buttons.get(str(location.get("id", ""))) as Button
		if button == null:
			continue
		button.position = Vector2(float(i) * (tab_w + 6.0), tab_y)
		button.size = Vector2(tab_w, 40.0 * _ui_scale)
		i += 1
	_preview.position = Vector2(0, tab_y + 48.0 * _ui_scale)
	_preview.size = Vector2(_showcase.size.x, maxf(_showcase.size.y - _preview.position.y, 80.0))
	_preview.queue_redraw()
	for card in _cards.values():
		if card != null:
			(card as Control).custom_minimum_size = Vector2(_side.size.x - 28.0, 84.0 * _ui_scale)
	UiChrome.apply_ui_layout("track_select", self, _vertical)
