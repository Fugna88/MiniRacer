class_name RaceHud
extends CanvasLayer

signal preset_selected(preset_id: String)
signal restart_pressed

var _lap: Label
var _speed: Label
var _time: Label
var _status: Label
var _setup: Label
var _battery: ProgressBar
var _stability: ProgressBar
var _root: Control
var _preset_buttons: Dictionary = {}
var _active_preset: String = "bilanciata"


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()


func set_active_preset(preset_id: String) -> void:
	_active_preset = preset_id
	for id in _preset_buttons.keys():
		var btn: Button = _preset_buttons[id]
		btn.modulate = Color(1.15, 1.15, 0.85) if str(id) == preset_id else Color.WHITE


func update_from_snapshot(snap: Dictionary, player_index: int, laps_total: int, countdown: float) -> void:
	var cars: Array = snap.get("cars", [])
	if player_index < 0 or player_index >= cars.size():
		return
	var car: Dictionary = cars[player_index]
	var lap_shown: int = mini(int(car.get("lap", 0)) + (0 if bool(car.get("finished", false)) else 1), laps_total)
	if bool(car.get("finished", false)):
		lap_shown = laps_total
	_lap.text = "Giro %d/%d" % [lap_shown, laps_total]
	_speed.text = "Velocità %.1f" % float(car.get("speed", 0.0))
	_time.text = "Tempo %.2fs" % float(snap.get("time", 0.0))
	_battery.value = float(car.get("battery", 1.0)) * 100.0
	_stability.value = float(car.get("stability", 1.0)) * 100.0
	var setup: Dictionary = car.get("setup", {})
	_setup.text = "P %.0f  A %.0f  Pe %.0f  G %.0f  R %.0f  T %.0f  Ra %.0f  B %.0f" % [
		float(setup.get("potenza", 0.0)),
		float(setup.get("accelerazione", 0.0)),
		float(setup.get("peso", 0.0)),
		float(setup.get("gomme", 0.0)),
		float(setup.get("rulli", 0.0)),
		float(setup.get("telaio", 0.0)),
		float(setup.get("rapporti", 0.0)),
		float(setup.get("batteria", 0.0)),
	]
	if countdown > 0.0:
		_status.text = "VIA TRA %d" % int(ceil(countdown))
		_status.modulate = Color(1.0, 0.92, 0.35)
	elif bool(car.get("course_out", false)):
		_status.text = "FUORI PISTA"
		_status.modulate = Color(1.0, 0.35, 0.28)
	elif bool(car.get("finished", false)):
		_status.text = "ARRIVO  %.2fs" % float(car.get("finish_time", 0.0))
		_status.modulate = Color(0.55, 1.0, 0.55)
	elif float(car.get("stability", 1.0)) < 0.45:
		_status.text = "INSTABILE"
		_status.modulate = Color(1.0, 0.7, 0.25)
	else:
		_status.text = "IN GARA"
		_status.modulate = Color(0.85, 0.95, 0.9)


func _build() -> void:
	var top := PanelContainer.new()
	top.name = "TopBar"
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	top.add_theme_stylebox_override("panel", _panel_style())
	_root.add_child(top)

	var top_box := VBoxContainer.new()
	top.add_child(top_box)

	var title := Label.new()
	title.text = "MiniRacer  v0.1"
	title.add_theme_font_size_override("font_size", 22)
	top_box.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	top_box.add_child(row)
	_lap = _make_label("Giro 1/3")
	_speed = _make_label("Velocità 0.0")
	_time = _make_label("Tempo 0.00s")
	_status = _make_label("IN GARA")
	row.add_child(_lap)
	row.add_child(_speed)
	row.add_child(_time)
	row.add_child(_status)

	_battery = _make_bar(Color(0.25, 0.75, 0.38))
	_stability = _make_bar(Color(0.35, 0.62, 0.95))
	top_box.add_child(_labeled_bar("Batteria", _battery))
	top_box.add_child(_labeled_bar("Stabilità", _stability))

	_setup = Label.new()
	_setup.add_theme_font_size_override("font_size", 13)
	_setup.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top_box.add_child(_setup)

	var bottom := PanelContainer.new()
	bottom.name = "BottomBar"
	bottom.mouse_filter = Control.MOUSE_FILTER_STOP
	bottom.add_theme_stylebox_override("panel", _panel_style())
	_root.add_child(bottom)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	bottom.add_child(buttons)

	_add_preset_button(buttons, "bilanciata", "Bilanciata")
	_add_preset_button(buttons, "alta_velocita", "Alta Velocità")
	_add_preset_button(buttons, "alta_stabilita", "Alta Stabilità")
	var restart := Button.new()
	restart.text = "Riavvia"
	restart.custom_minimum_size = Vector2(120, 44)
	restart.pressed.connect(func() -> void: restart_pressed.emit())
	buttons.add_child(restart)


func _add_preset_button(parent: HBoxContainer, preset_id: String, label: String) -> void:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(140, 44)
	btn.pressed.connect(func() -> void: preset_selected.emit(preset_id))
	parent.add_child(btn)
	_preset_buttons[preset_id] = btn


func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 18)
	return label


func _make_bar(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(180, 16)
	bar.modulate = color
	return bar


func _labeled_bar(caption: String, bar: ProgressBar) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size = Vector2(90, 0)
	row.add_child(label)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(bar)
	return row


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.08, 0.82)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func _on_resize() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var top: Control = _root.get_node("TopBar")
	var bottom: Control = _root.get_node("BottomBar")
	var margin: float = 10.0
	top.position = Vector2(margin, margin)
	top.size = Vector2(minf(460.0, size.x - margin * 2.0), 0.0)
	bottom.size = Vector2(size.x - margin * 2.0, 64.0)
	bottom.position = Vector2(margin, size.y - bottom.size.y - margin)
	var compact: bool = size.x < 720.0
	for id in _preset_buttons.keys():
		var btn: Button = _preset_buttons[id]
		btn.custom_minimum_size = Vector2(108.0 if compact else 140.0, 44.0)
