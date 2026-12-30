class_name RaceResultsOverlay
extends CanvasLayer

signal continue_pressed
signal restart_pressed
signal menu_pressed

const FASTEST_COLOR := Color("#F2C14E")

var _root: Control
var _panel: PanelContainer
var _car_image: TextureRect
var _position: Label
var _title: Label
var _table_caption: Label
var _table: GridContainer
var _fastest: Label
var _continue: Button
var _restart: Button
var _menu: Button
var _vertical: bool = false
var _career_mode: bool = false


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()


func bind_result(
	won: bool,
	race_pos: int,
	car_id: String,
	catalog: Catalog,
	lap_times: Array,
	car_names: Array,
	fastest: Dictionary,
	career_mode: bool,
	vertical: bool
) -> void:
	_career_mode = career_mode
	_vertical = vertical
	_title.text = UiTexts.t("race_results_title_win" if won else "race_results_title_over")
	_title.add_theme_color_override("font_color", UiChrome.ACCENT if won else UiChrome.CREAM)
	_position.text = "%s  %d" % [UiTexts.t("race_results_position"), race_pos]
	var hd_key: String = "car_01_hd"
	if catalog != null:
		hd_key = catalog.car_hd_key(car_id)
	_car_image.texture = AssetsManifest.texture(hd_key)
	_rebuild_table(lap_times, car_names, fastest)
	_continue.visible = career_mode
	_restart.visible = not career_mode
	_menu.visible = not career_mode
	_on_resize()


func _build() -> void:
	layer = 12
	_root = Control.new()
	_root.name = "ResultRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_panel = PanelContainer.new()
	_panel.name = "ResultPanel"
	_panel.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_panel)

	var box := VBoxContainer.new()
	box.name = "ResultBody"
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)

	_title = Label.new()
	_title.name = "ResultTitle"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiChrome.apply_label(_title, 22, UiChrome.ACCENT, true)
	box.add_child(_title)

	_car_image = TextureRect.new()
	_car_image.name = "ResultCarHd"
	_car_image.custom_minimum_size = Vector2(220, 140)
	_car_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_car_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_car_image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.add_child(_car_image)

	_position = Label.new()
	_position.name = "ResultPosition"
	_position.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiChrome.apply_label(_position, 36, UiChrome.ACCENT, true)
	box.add_child(_position)

	_table_caption = Label.new()
	_table_caption.name = "ResultLapCaption"
	_table_caption.text = UiTexts.t("race_results_lap_table")
	_table_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiChrome.apply_label(_table_caption, 14, UiChrome.CREAM, true)
	box.add_child(_table_caption)

	_table = GridContainer.new()
	_table.name = "ResultLapTable"
	_table.columns = 2
	box.add_child(_table)

	_fastest = Label.new()
	_fastest.name = "ResultFastest"
	_fastest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiChrome.apply_label(_fastest, 13, FASTEST_COLOR, true)
	box.add_child(_fastest)

	_continue = Button.new()
	_continue.name = "CareerContinue"
	_continue.text = UiTexts.t("race_results_continue")
	UiChrome.apply_button(_continue, 16, true)
	_continue.pressed.connect(func() -> void: continue_pressed.emit())
	box.add_child(_continue)

	_restart = Button.new()
	_restart.name = "RaceRestart"
	_restart.text = UiTexts.t("race_results_restart")
	UiChrome.apply_button(_restart, 16, true)
	_restart.pressed.connect(func() -> void: restart_pressed.emit())
	box.add_child(_restart)

	_menu = Button.new()
	_menu.name = "RaceMenu"
	_menu.text = UiTexts.t("race_results_menu")
	UiChrome.apply_button(_menu, 15)
	_menu.pressed.connect(func() -> void: menu_pressed.emit())
	box.add_child(_menu)


func _rebuild_table(lap_times: Array, car_names: Array, fastest: Dictionary) -> void:
	for child in _table.get_children():
		child.queue_free()
	var laps: int = 1
	for row in lap_times:
		if typeof(row) == TYPE_ARRAY:
			laps = maxi(laps, (row as Array).size())
	_table.columns = laps + 1
	_table.add_child(_cell(UiTexts.t("race_results_car_header"), false, true))
	for lap_i in laps:
		_table.add_child(_cell("%s %d" % [UiTexts.t("race_results_lap_header"), lap_i + 1], false, true))
	var fast_car: int = int(fastest.get("car", -1))
	var fast_lap: int = int(fastest.get("lap", -1))
	for car_i in lap_times.size():
		var name_txt: String = str(car_names[car_i]) if car_i < car_names.size() else "Car %d" % (car_i + 1)
		_table.add_child(_cell(name_txt, false, true))
		var row: Array = lap_times[car_i] if typeof(lap_times[car_i]) == TYPE_ARRAY else []
		for lap_i in laps:
			var text := "—"
			var highlight := false
			if lap_i < row.size():
				text = "%.2fs" % float(row[lap_i])
				highlight = car_i == fast_car and lap_i == fast_lap
			_table.add_child(_cell(text, highlight, false))
	var fast_time: float = float(fastest.get("time", -1.0))
	if fast_car >= 0 and fast_time > 0.0:
		var who: String = str(car_names[fast_car]) if fast_car < car_names.size() else "Car %d" % (fast_car + 1)
		_fastest.text = "%s  %s  %.2fs" % [UiTexts.t("race_results_fastest"), who, fast_time]
	else:
		_fastest.text = UiTexts.t("race_results_fastest")


func _cell(text: String, highlight: bool, header: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var color: Color = FASTEST_COLOR if highlight else (UiChrome.ACCENT if header else UiChrome.CREAM)
	UiChrome.apply_label(label, 13 if not header else 12, color, header or highlight)
	return label


func _on_resize() -> void:
	if get_viewport() == null or _panel == null:
		return
	_vertical = UiChrome.is_portrait(get_viewport())
	var view: Vector2 = get_viewport().get_visible_rect().size
	var panel_w: float = minf(view.x * 0.92, 720.0 if not _vertical else view.x * 0.94)
	var panel_h: float = minf(view.y * 0.92, 640.0 if not _vertical else view.y * 0.94)
	_panel.position = Vector2((view.x - panel_w) * 0.5, (view.y - panel_h) * 0.5)
	_panel.size = Vector2(panel_w, panel_h)
	UiChrome.apply_ui_layout("race_results_overlay", self, _vertical)
	UiChrome.apply_ui_layout("race_results", self, _vertical)
