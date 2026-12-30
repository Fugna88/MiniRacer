class_name DialogueOverlay
extends CanvasLayer

signal finished

var _root: Control
var _box: NinePatchRect
var _speaker: Label
var _body: Label
var _next: SheetAnim
var _lines: Array = []
var _index: int = 0
var _active: bool = false
var _career_state: CareerState
var _event_id: String = ""
var _ui_scale: float = 1.0


func _ready() -> void:
	layer = 20
	_build()
	visible = false
	get_viewport().size_changed.connect(_on_resize)
	set_process_unhandled_input(true)


func is_active() -> bool:
	return _active


func try_trigger(event_id: String, career_state: CareerState) -> void:
	_career_state = career_state
	_event_id = event_id
	if event_id.is_empty() or not CareerData.has_dialogue(event_id):
		_finish_now()
		return
	if career_state != null and career_state.has_seen_dialogue(event_id):
		_finish_now()
		return
	_lines = CareerData.dialogue_lines(event_id)
	if _lines.is_empty():
		_finish_now()
		return
	_index = 0
	_active = true
	visible = true
	_show_line()
	_on_resize()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_gui_input)
	add_child(_root)

	_box = NinePatchRect.new()
	_box.name = "DialogueBox"
	_box.texture = AssetsManifest.texture("ui_dialogue_box")
	_box.patch_margin_left = 16
	_box.patch_margin_top = 16
	_box.patch_margin_right = 16
	_box.patch_margin_bottom = 16
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_box)

	_speaker = Label.new()
	_speaker.name = "DialogueSpeaker"
	UiChrome.apply_label(_speaker, 16, UiChrome.ACCENT, true)
	_box.add_child(_speaker)

	_body = Label.new()
	_body.name = "DialogueText"
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiChrome.apply_label(_body, 16, UiChrome.CREAM)
	_box.add_child(_body)

	_next = SheetAnim.new()
	_next.name = "DialogueNext"
	_box.add_child(_next)
	_next.setup(AssetsManifest.texture("ui_dialogue_next"), 4, Vector2(32, 32))


func _show_line() -> void:
	if _index < 0 or _index >= _lines.size():
		_complete()
		return
	var line: Dictionary = {}
	if typeof(_lines[_index]) == TYPE_DICTIONARY:
		line = _lines[_index]
	_speaker.text = str(line.get("speaker", ""))
	_body.text = str(line.get("text", ""))
	UiChrome.play_ui("sfx_ui_prompt")


func _advance() -> void:
	if not _active:
		return
	_index += 1
	if _index >= _lines.size():
		_complete()
		return
	_show_line()


func _complete() -> void:
	if _career_state != null and not _event_id.is_empty():
		_career_state.mark_dialogue_seen(_event_id)
	_active = false
	visible = false
	finished.emit()


func _finish_now() -> void:
	_active = false
	visible = false
	finished.emit()


func _on_gui_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and event.pressed:
		_advance()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER)):
		_advance()
		get_viewport().set_input_as_handled()


func _on_resize() -> void:
	if _root == null or get_viewport() == null:
		return
	_ui_scale = UiChrome.ui_scale(get_viewport())
	var size: Vector2 = get_viewport().get_visible_rect().size
	var pad: Vector4 = UiChrome.padded_margin(get_viewport(), _ui_scale)
	var box_h: float = maxf(120.0 * _ui_scale, 108.0)
	_box.position = Vector2(pad.x, size.y - pad.w - box_h)
	_box.size = Vector2(size.x - pad.x - pad.z, box_h)
	_speaker.position = Vector2(18.0 * _ui_scale, 12.0 * _ui_scale)
	_speaker.size = Vector2(_box.size.x - 36.0 * _ui_scale, 24.0 * _ui_scale)
	_body.position = Vector2(18.0 * _ui_scale, 38.0 * _ui_scale)
	_body.size = Vector2(_box.size.x - 70.0 * _ui_scale, box_h - 52.0 * _ui_scale)
	_speaker.add_theme_font_size_override("font_size", int(round(16.0 * _ui_scale)))
	_body.add_theme_font_size_override("font_size", int(round(16.0 * _ui_scale)))
	var next_side: float = 32.0 * _ui_scale
	_next.position = Vector2(_box.size.x - next_side - 16.0 * _ui_scale, _box.size.y - next_side - 12.0 * _ui_scale)
	_next.size = Vector2(next_side, next_side)
	UiChrome.apply_ui_layout("dialogue", self, UiChrome.is_portrait(get_viewport()))
