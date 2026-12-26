class_name AutoSetupPanel
extends CanvasLayer

signal apply_pressed(loadout: Dictionary)
signal race_pressed
signal back_pressed
signal layout_changed(vertical: bool)

var catalog: Catalog
var track_id: String = ""
var car_id: String = ""
var iterations: int = AutoSetup.DEFAULT_ITERATIONS
var seed: int = AutoSetup.DEFAULT_SEED
var report: Dictionary = {}
var best_loadout: Dictionary = {}

var _root: Control
var _clip: Control
var _cover: TextureRect
var _header: PanelContainer
var _header_row: HBoxContainer
var _tools_row: HBoxContainer
var _title: Label
var _subtitle: Label
var _layout_btn: Button
var _audio_btn: Button
var _panel: PanelContainer
var _progress: Label
var _summary: Label
var _table: Label
var _apply: Button
var _race: Button
var _back: Button
var _running: bool = false
var _queue: Array[Dictionary] = []
var _results: Array[Dictionary] = []
var _best: Dictionary = {}
var _index: int = 0
var _layout_locked: bool = false
var _vertical: bool = false
var _ui_scale: float = 1.0


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	call_deferred("_on_resize")
	set_process(false)


func start_benchmark(p_catalog: Catalog, p_track_id: String, p_car_id: String, p_iterations: int = AutoSetup.DEFAULT_ITERATIONS) -> void:
	catalog = p_catalog
	track_id = p_track_id
	car_id = p_car_id
	iterations = AutoSetup.clamp_iterations(p_iterations)
	_queue = AutoSetup.representative_setups(catalog, iterations)
	_results.clear()
	_best = {}
	_index = 0
	_running = true
	report = {}
	best_loadout = {}
	_apply.disabled = true
	_race.disabled = true
	_progress.text = "Auto-Setup in corso: 0 / %d" % _queue.size()
	_summary.text = "Sto provando combinazioni di telaio e upgrade sulla pista selezionata."
	_table.text = ""
	set_process(true)
	_on_resize()


func is_vertical_layout() -> bool:
	return _vertical


func set_layout_vertical(vertical: bool) -> void:
	_layout_locked = true
	_vertical = vertical
	_refresh_layout_button()
	_on_resize()
	layout_changed.emit(_vertical)


func _process(_delta: float) -> void:
	if not _running or catalog == null:
		set_process(false)
		return
	if _index >= _queue.size():
		_finish()
		return
	var spec: Dictionary = _queue[_index]
	var loadout: Dictionary = {}
	var raw_loadout: Variant = spec.get("loadout", {})
	if typeof(raw_loadout) == TYPE_DICTIONARY:
		loadout = (raw_loadout as Dictionary).duplicate(true)
	if not car_id.is_empty():
		loadout["car_id"] = car_id
	var row: Dictionary = AutoSetup.run_one(catalog, track_id, loadout, seed)
	row["index"] = _index
	row["id"] = str(spec.get("id", "setup_%d" % _index))
	row["label"] = str(spec.get("label", row["id"]))
	_results.append(row)
	if AutoSetup.is_better(row, _best):
		_best = row
	_index += 1
	_progress.text = "Auto-Setup in corso: %d / %d" % [_index, _queue.size()]
	_refresh_table()


func _finish() -> void:
	_running = false
	set_process(false)
	report = AutoSetup.pack_report(track_id, iterations, seed, _results, _best)
	best_loadout = {}
	var raw: Variant = _best.get("loadout", {})
	if typeof(raw) == TYPE_DICTIONARY:
		best_loadout = (raw as Dictionary).duplicate(true)
	if not car_id.is_empty():
		best_loadout["car_id"] = car_id
	_apply.disabled = best_loadout.is_empty()
	_race.disabled = false
	_progress.text = "Auto-Setup completato: %d setup" % _results.size()
	if _best.is_empty():
		_summary.text = "Nessun setup valido."
	else:
		_summary.text = "Miglior setup: %s  ·  Tempo %.2fs  ·  Giro medio %.2fs  ·  Course Out %d" % [
			str(_best.get("label", "")),
			float(_best.get("finish_time", 0.0)),
			float(_best.get("lap_time", 0.0)),
			int(_best.get("course_out_count", 0)),
		]
	_refresh_table()


func _refresh_table() -> void:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("%-28s %8s %8s %4s" % ["Setup", "Tempo", "Giro", "CO"])
	var ranked: Array[Dictionary] = _results.duplicate()
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return AutoSetup.is_better(a, b))
	var shown: int = mini(ranked.size(), 8)
	for i in shown:
		var row: Dictionary = ranked[i]
		var mark: String = "*" if str(row.get("id", "")) == str(_best.get("id", "")) else " "
		var label: String = str(row.get("label", row.get("id", "")))
		if label.length() > 26:
			label = label.substr(0, 26)
		lines.append("%s%-27s %8.2f %8.2f %4d" % [
			mark,
			label,
			float(row.get("finish_time", 0.0)),
			float(row.get("lap_time", 0.0)),
			int(row.get("course_out_count", 0)),
		])
	_table.text = "\n".join(lines)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_clip = UiChrome.make_cover_clip()
	_root.add_child(_clip)
	_cover = UiChrome.make_cover_texture("res://assets/menu_hub/bg_garage_workshop.png")
	_clip.add_child(_cover)

	_header = PanelContainer.new()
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
	_title.text = "Auto-Setup"
	UiChrome.apply_label(_title, 24)
	titles.add_child(_title)
	_subtitle = Label.new()
	_subtitle.text = "Benchmark setup  ·  Block 9"
	UiChrome.apply_label(_subtitle, 14, UiChrome.ACCENT)
	titles.add_child(_subtitle)
	_layout_btn = Button.new()
	_layout_btn.name = "LayoutToggle"
	_layout_btn.custom_minimum_size = Vector2(132, 44)
	UiChrome.apply_button(_layout_btn, 15)
	_layout_btn.pressed.connect(func() -> void: set_layout_vertical(not _vertical))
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

	_panel = PanelContainer.new()
	_panel.name = "AutoSetupResults"
	_panel.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	_root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	_progress = Label.new()
	_progress.name = "AutoSetupProgress"
	UiChrome.apply_label(_progress, 14, UiChrome.ACCENT)
	box.add_child(_progress)
	_summary = Label.new()
	_summary.name = "AutoSetupSummary"
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiChrome.apply_label(_summary, 14)
	box.add_child(_summary)
	_table = Label.new()
	_table.name = "AutoSetupTable"
	_table.autowrap_mode = TextServer.AUTOWRAP_OFF
	UiChrome.apply_label(_table, 13)
	box.add_child(_table)
	_apply = Button.new()
	_apply.name = "ApplyBestSetup"
	_apply.text = "Applica setup"
	_apply.custom_minimum_size = Vector2(200, 48)
	UiChrome.apply_button(_apply, 16, true)
	_apply.disabled = true
	_apply.pressed.connect(func() -> void: apply_pressed.emit(best_loadout.duplicate(true)))
	box.add_child(_apply)
	_race = Button.new()
	_race.name = "RaceAfterSetup"
	_race.text = "Gara"
	_race.custom_minimum_size = Vector2(200, 48)
	UiChrome.apply_button(_race, 16, true)
	_race.disabled = true
	_race.pressed.connect(func() -> void: race_pressed.emit())
	box.add_child(_race)
	_back = Button.new()
	_back.name = "BackToHub"
	_back.text = "Menu Principale"
	_back.custom_minimum_size = Vector2(200, 48)
	UiChrome.apply_button(_back, 16)
	_back.pressed.connect(func() -> void: back_pressed.emit())
	box.add_child(_back)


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
	UiChrome.place_header_tools(_header_row, _tools_row, _layout_btn, _audio_btn, _vertical)
	var size: Vector2 = get_viewport().get_visible_rect().size
	UiChrome.apply_cover(_cover, size)
	var margin: float = 10.0 * _ui_scale
	_header.position = Vector2(margin, margin)
	_header.size = Vector2(size.x - margin * 2.0, 0.0)
	_header.reset_size()
	var top: float = _header.position.y + _header.size.y + margin
	_panel.position = Vector2(margin, top)
	_panel.size = Vector2(size.x - margin * 2.0, maxf(size.y - top - margin, 180.0))
