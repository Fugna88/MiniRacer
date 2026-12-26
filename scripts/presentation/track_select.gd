class_name TrackSelectMenu
extends CanvasLayer

signal track_confirmed(track_id: String)
signal back_pressed
signal layout_changed(vertical: bool)

var catalog: Catalog
var selected_track_id: String = ""
var _root: Control
var _bg: ColorRect
var _header: PanelContainer
var _title: Label
var _subtitle: Label
var _layout_btn: Button
var _audio_btn: Button
var _scroll: ScrollContainer
var _list: VBoxContainer
var _footer: PanelContainer
var _detail: Label
var _note: Label
var _back: Button
var _confirm: Button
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
	if selected_track_id.is_empty() and catalog != null:
		selected_track_id = catalog.default_track_id
	if catalog != null and not catalog.is_track_playable(selected_track_id):
		selected_track_id = catalog.default_track_id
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

	_bg = ColorRect.new()
	_bg.color = UiChrome.BG
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bg)

	_header = PanelContainer.new()
	_header.name = "Header"
	_header.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_header)
	var header_box := VBoxContainer.new()
	_header.add_child(header_box)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	header_box.add_child(header_row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(titles)
	_title = Label.new()
	_title.name = "Title"
	_title.text = "Scegli Pista"
	UiChrome.apply_label(_title, 24)
	titles.add_child(_title)
	_subtitle = Label.new()
	_subtitle.text = "Selezione Pista  ·  Block 7"
	UiChrome.apply_label(_subtitle, 14, UiChrome.ACCENT)
	titles.add_child(_subtitle)
	_layout_btn = Button.new()
	_layout_btn.name = "LayoutToggle"
	_layout_btn.text = "HUD: Orizz."
	_layout_btn.custom_minimum_size = Vector2(132, 44)
	_layout_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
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
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "TrackList"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 12)
	_scroll.add_child(_list)
	_note = Label.new()
	_note.name = "TrackMenuNote"
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiChrome.apply_label(_note, 13, UiChrome.MUTED)
	_list.add_child(_note)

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
	_back.name = "BackToCars"
	_back.text = "Scegli Auto"
	_back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back.custom_minimum_size = Vector2(160, 48)
	UiChrome.apply_button(_back, 16)
	_back.pressed.connect(func() -> void: back_pressed.emit())
	actions.add_child(_back)
	_confirm = Button.new()
	_confirm.name = "ConfirmTrack"
	_confirm.text = "Officina / Gara"
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm.custom_minimum_size = Vector2(180, 48)
	UiChrome.apply_button(_confirm, 16, true)
	_confirm.pressed.connect(_on_confirm)
	actions.add_child(_confirm)


func _rebuild_cards() -> void:
	if _list == null or catalog == null:
		return
	for child in _list.get_children():
		if child == _note:
			continue
		child.queue_free()
	_cards.clear()
	for entry in catalog.track_menu:
		var track_id: String = str(entry.get("id", ""))
		var card := _make_card(entry)
		_list.add_child(card)
		_cards[track_id] = card
	if _note != null:
		_note.text = catalog.track_menu_note
		_note.visible = not catalog.track_menu_note.is_empty()
		_list.move_child(_note, _list.get_child_count() - 1)


func _make_card(entry: Dictionary) -> PanelContainer:
	var track_id: String = str(entry.get("id", ""))
	var playable: bool = bool(entry.get("giocabile", false))
	var card := PanelContainer.new()
	card.name = "TrackCard_%s" % track_id
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_theme_stylebox_override("panel", UiChrome.panel_style(track_id == selected_track_id, not playable))
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 8)
	box.add_child(top)
	var name_label := Label.new()
	name_label.name = "TrackName"
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.text = str(entry.get("nome", track_id))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiChrome.apply_label(name_label, 18, UiChrome.CREAM if playable else UiChrome.LOCKED)
	top.add_child(name_label)
	var badge := Label.new()
	badge.name = "TrackBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.text = str(entry.get("badge", "Giocabile" if playable else "In arrivo (Tile Modulari)"))
	UiChrome.apply_label(badge, 13, UiChrome.ACCENT if playable else UiChrome.MUTED)
	top.add_child(badge)

	var desc := Label.new()
	desc.name = "TrackDesc"
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc.text = str(entry.get("descrizione", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiChrome.apply_label(desc, 13, UiChrome.CREAM if playable else UiChrome.MUTED)
	box.add_child(desc)

	var specs: Variant = entry.get("specs", [])
	if typeof(specs) == TYPE_ARRAY and not (specs as Array).is_empty():
		var spec_label := Label.new()
		spec_label.name = "TrackSpecs"
		var bits: PackedStringArray = PackedStringArray()
		for spec in specs:
			bits.append(str(spec))
		spec_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spec_label.text = "  ·  ".join(bits)
		spec_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiChrome.apply_label(spec_label, 13, UiChrome.ACCENT if playable else UiChrome.LOCKED)
		box.add_child(spec_label)

	if playable:
		card.gui_input.connect(func(event: InputEvent) -> void: _on_card_input(track_id, event))
	else:
		card.modulate = Color(0.78, 0.78, 0.78, 1.0)
	return card


func _on_card_input(track_id: String, event: InputEvent) -> void:
	# Godot 4 Web emulates mouse from touch. Handle mouse only so tap tracking
	# stays in one global viewport coordinate space.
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


func _tap_slop_px() -> float:
	return maxf(28.0, 28.0 * _ui_scale)


func _scroll_slop_px() -> float:
	return maxf(18.0, 18.0 * _ui_scale)


func _begin_press(track_id: String, global_pos: Vector2) -> void:
	_press_track_id = track_id
	_press_global = global_pos
	_press_scroll_y = float(_scroll.scroll_vertical) if _scroll != null else 0.0
	_press_dragged = false


func _track_press(global_pos: Vector2) -> void:
	if _press_track_id.is_empty():
		return
	if _press_global.distance_to(global_pos) > _tap_slop_px():
		_press_dragged = true
	if _scroll != null and absf(float(_scroll.scroll_vertical) - _press_scroll_y) > _scroll_slop_px():
		_press_dragged = true


func _end_press(track_id: String, global_pos: Vector2) -> void:
	_track_press(global_pos)
	var scrolled: bool = _scroll != null and absf(float(_scroll.scroll_vertical) - _press_scroll_y) > _scroll_slop_px()
	if _press_track_id == track_id and not _press_dragged and not scrolled:
		_select_track(track_id)
	_press_track_id = ""
	_press_dragged = false


func _select_track(track_id: String) -> void:
	if catalog == null or not catalog.is_track_playable(track_id):
		return
	selected_track_id = track_id
	_refresh_selection()


func _refresh_selection() -> void:
	for track_id in _cards.keys():
		var card: PanelContainer = _cards[track_id]
		var playable: bool = catalog != null and catalog.is_track_playable(str(track_id))
		if card != null:
			card.add_theme_stylebox_override(
				"panel",
				UiChrome.panel_style(str(track_id) == selected_track_id, not playable)
			)
	if catalog == null or _detail == null:
		return
	var entry: Dictionary = catalog.get_track_entry(selected_track_id)
	_detail.text = "%s  ·  %s" % [str(entry.get("nome", selected_track_id)), str(entry.get("badge", ""))]
	_confirm.disabled = not catalog.is_track_playable(selected_track_id)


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


func _on_resize() -> void:
	if get_viewport() == null or _root == null:
		return
	_ui_scale = UiChrome.ui_scale(get_viewport())
	_maybe_autolayout()
	var size: Vector2 = get_viewport().get_visible_rect().size
	var margin: float = 10.0 * _ui_scale
	_title.add_theme_font_size_override("font_size", int(round(24.0 * _ui_scale)))
	_subtitle.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	_detail.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
	if _note != null:
		_note.add_theme_font_size_override("font_size", int(round(13.0 * _ui_scale)))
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

	_scroll.position = Vector2(margin, _header.position.y + _header.size.y + margin)
	_scroll.size = Vector2(
		size.x - margin * 2.0,
		maxf(_footer.position.y - _scroll.position.y - margin, 80.0)
	)
	_list.custom_minimum_size = Vector2(_scroll.size.x - 8.0, 0.0)
	for card in _cards.values():
		if card == null:
			continue
		(card as Control).custom_minimum_size = Vector2(_scroll.size.x - 12.0, 92.0 * _ui_scale)
		var name_label: Label = (card as Node).find_child("TrackName", true, false) as Label
		var badge: Label = (card as Node).find_child("TrackBadge", true, false) as Label
		var desc: Label = (card as Node).find_child("TrackDesc", true, false) as Label
		var specs: Label = (card as Node).find_child("TrackSpecs", true, false) as Label
		if name_label != null:
			name_label.add_theme_font_size_override("font_size", int(round(18.0 * _ui_scale)))
		if badge != null:
			badge.add_theme_font_size_override("font_size", int(round(13.0 * _ui_scale)))
		if desc != null:
			desc.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
		if specs != null:
			specs.add_theme_font_size_override("font_size", int(round(14.0 * _ui_scale)))
