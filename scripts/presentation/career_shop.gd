class_name CareerShop
extends CanvasLayer

signal back_pressed
signal layout_changed(vertical: bool)
signal purchased

var catalog: Catalog
var career: CareerState
var _root: Control
var _bg: TextureRect
var _header: PanelContainer
var _title: Label
var _subtitle: Label
var _layout_btn: Button
var _audio_btn: Button
var _scroll: ScrollContainer
var _list: VBoxContainer
var _back: Button
var _layout_locked: bool = false
var _vertical: bool = false
var _ui_scale: float = 1.0
var shop_filter: String = "all"


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()


func bind_state(p_catalog: Catalog, p_career: CareerState, p_filter: String = "all") -> void:
	catalog = p_catalog
	career = p_career
	shop_filter = p_filter
	_rebuild()
	_on_resize()


func is_vertical_layout() -> bool:
	return _vertical


func set_layout_vertical(vertical: bool) -> void:
	_layout_locked = true
	_vertical = vertical
	_on_resize()
	layout_changed.emit(_vertical)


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
	_title.text = "Career Shop"
	UiChrome.apply_label(_title, 24, UiChrome.CREAM, true)
	titles.add_child(_title)
	_subtitle = Label.new()
	_subtitle.name = "ShopCredits"
	UiChrome.apply_label(_subtitle, 14, UiChrome.ACCENT)
	titles.add_child(_subtitle)
	_layout_btn = Button.new()
	_layout_btn.name = "LayoutToggle"
	UiChrome.apply_button(_layout_btn, 15)
	_layout_btn.pressed.connect(func() -> void: set_layout_vertical(not _vertical))
	header_row.add_child(_layout_btn)
	_audio_btn = Button.new()
	_audio_btn.name = "AudioToggle"
	UiChrome.apply_button(_audio_btn, 15)
	_audio_btn.pressed.connect(func() -> void:
		UiChrome.toggle_audio()
		UiChrome.sync_audio_button(_audio_btn)
	)
	header_row.add_child(_audio_btn)

	_scroll = ScrollContainer.new()
	_scroll.name = "ShopScroll"
	_root.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "ShopList"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)
	_back = Button.new()
	_back.name = "BackFromShop"
	_back.text = "BACK"
	UiChrome.apply_button(_back, 15)
	_back.pressed.connect(func() -> void: back_pressed.emit())
	_root.add_child(_back)


func _rebuild() -> void:
	if _list == null or catalog == null or career == null:
		return
	for child in _list.get_children():
		child.queue_free()
	_subtitle.text = "Credits %d  ·  unlocked locations %d/4" % [career.credits, career.unlocked_locations]
	if shop_filter != "parts":
		_add_heading("Cars")
		for entry in CareerData.car_shop_entries():
			_add_car_row(entry)
	if shop_filter == "cars":
		return
	_add_heading("Parts")
	for cat_id in Catalog.CATEGORY_ORDER:
		var category: Dictionary = catalog.get_category(cat_id)
		var pezzi: Variant = category.get("pezzi", [])
		if typeof(pezzi) != TYPE_ARRAY:
			continue
		for item in pezzi:
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var part: Dictionary = item
			var part_id: String = str(part.get("id", "stock"))
			if part_id == "stock":
				continue
			_add_part_row(cat_id, part)


func _add_heading(text: String) -> void:
	var label := Label.new()
	label.text = text
	UiChrome.apply_label(label, 16, UiChrome.ACCENT, true)
	_list.add_child(label)


func _add_car_row(entry: Dictionary) -> void:
	var car_id: String = str(entry.get("id", ""))
	var owned: bool = career.owns_car(car_id)
	var locked: bool = int(entry.get("unlock_location", 1)) > career.unlocked_locations
	var price: int = int(entry.get("price", 0))
	_add_item_row(
		"Car_%s" % car_id,
		catalog.car_display_name(car_id),
		"%d CR" % price,
		owned,
		locked,
		func() -> void: _buy_car(car_id)
	)


func _add_part_row(category_id: String, part: Dictionary) -> void:
	var part_id: String = str(part.get("id", ""))
	var owned: bool = career.owns_part(category_id, part_id)
	var locked: bool = CareerData.part_unlock_location(part_id) > career.unlocked_locations
	_add_item_row(
		"Part_%s_%s" % [category_id, part_id],
		"%s  ·  %s" % [catalog.category_display_name(category_id), CareerData.part_display_name(category_id, part_id)],
		"%d CR" % int(part.get("costo", 0)),
		owned,
		locked,
		func() -> void: _buy_part(category_id, part_id)
	)


func _add_item_row(node_name: String, title: String, price: String, owned: bool, locked: bool, callback: Callable) -> void:
	var row := HBoxContainer.new()
	row.name = node_name
	row.add_theme_constant_override("separation", 8)
	_list.add_child(row)
	var label := Label.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text = "%s   %s" % [title, price]
	UiChrome.apply_label(label, 14, UiChrome.LOCKED if locked else UiChrome.CREAM)
	row.add_child(label)
	if owned or locked:
		var badge := TextureRect.new()
		badge.name = "ShopBadge"
		badge.custom_minimum_size = Vector2(120, 36)
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.texture = AssetsManifest.texture("ui_sign_out_of_stock" if owned else "ui_sign_coming_soon")
		row.add_child(badge)
		return
	var buy := Button.new()
	buy.name = "BuyButton"
	buy.text = "BUY"
	UiChrome.apply_button(buy, 14, true)
	buy.pressed.connect(callback)
	row.add_child(buy)


func _buy_car(car_id: String) -> void:
	var result: Dictionary = career.buy_car(car_id)
	if bool(result.get("ok", false)):
		UiChrome.play_ui("sfx_ui_equip")
		purchased.emit()
	_rebuild()


func _buy_part(category_id: String, part_id: String) -> void:
	var result: Dictionary = career.buy_part(catalog, category_id, part_id)
	if bool(result.get("ok", false)):
		UiChrome.play_ui("sfx_ui_equip")
		purchased.emit()
	_rebuild()


func _maybe_autolayout() -> void:
	if _layout_locked:
		return
	_vertical = UiChrome.is_portrait(get_viewport())


func _on_resize() -> void:
	if get_viewport() == null or _root == null:
		return
	_ui_scale = UiChrome.ui_scale(get_viewport())
	_maybe_autolayout()
	UiChrome.apply_menu_background(_bg, "bg_shop", _vertical)
	_layout_btn.text = "HUD: Portrait" if _vertical else "HUD: Landscape"
	UiChrome.sync_audio_button(_audio_btn)
	var size: Vector2 = get_viewport().get_visible_rect().size
	var pad: Vector4 = UiChrome.padded_margin(get_viewport(), _ui_scale)
	_header.position = Vector2(pad.x, pad.y)
	_header.size = Vector2(size.x - pad.x - pad.z, 0.0)
	_header.reset_size()
	var top: float = _header.position.y + _header.size.y + 8.0 * _ui_scale
	_scroll.position = Vector2(pad.x, top)
	_scroll.size = Vector2(size.x - pad.x - pad.z, size.y - top - pad.w - 56.0 * _ui_scale)
	_back.position = Vector2(pad.x, size.y - pad.w - 48.0 * _ui_scale)
	_back.size = Vector2(160.0 * _ui_scale, 44.0 * _ui_scale)
	UiChrome.apply_ui_layout("career_shop", self, _vertical)
