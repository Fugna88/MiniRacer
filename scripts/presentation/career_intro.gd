class_name CareerIntro
extends CanvasLayer

signal finished
signal layout_changed(vertical: bool)

var _root: Control
var _bg: TextureRect
var _fade: ColorRect
var _skip: Button
var _hint: Label
var _step: int = 0
var _busy: bool = false
var _layout_locked: bool = false
var _vertical: bool = false
var _ui_scale: float = 1.0
var _tween: Tween


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	set_process_unhandled_input(true)
	call_deferred("play")


func is_vertical_layout() -> bool:
	return _vertical


func set_layout_vertical(vertical: bool) -> void:
	_layout_locked = true
	_vertical = vertical
	_on_resize()
	layout_changed.emit(_vertical)


func play() -> void:
	_step = 0
	_busy = true
	_fade.color = Color(0, 0, 0, 1)
	_bg.modulate = Color(1, 1, 1, 1)
	_apply_intro_bg(1)
	_tween_fade(0.0, 0.7, func() -> void:
		_busy = false
		_hint.text = "Tap to continue"
	)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_gui_input)
	add_child(_root)

	_bg = TextureRect.new()
	_bg.name = "IntroBackground"
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bg)

	_fade = ColorRect.new()
	_fade.name = "IntroFade"
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(0, 0, 0, 1)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade)

	_skip = Button.new()
	_skip.name = "SkipIntro"
	_skip.text = "SKIP"
	UiChrome.apply_button(_skip, 16, true)
	_skip.pressed.connect(_skip_intro)
	_root.add_child(_skip)

	_hint = Label.new()
	_hint.name = "IntroHint"
	_hint.text = ""
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiChrome.apply_label(_hint, 16, UiChrome.CREAM, true)
	_root.add_child(_hint)


func _apply_intro_bg(index: int) -> void:
	var key: String = AssetsManifest.bg_key("bg_career_intro_0%d" % index, _vertical)
	_bg.texture = AssetsManifest.texture(key)


func _advance() -> void:
	if _busy:
		return
	if _step == 0:
		_busy = true
		_hint.text = ""
		_tween_fade(1.0, 0.45, func() -> void:
			_step = 1
			_apply_intro_bg(2)
			_tween_fade(0.0, 0.55, func() -> void:
				_busy = false
				_hint.text = "Tap to continue"
			)
		)
		return
	_busy = true
	_hint.text = ""
	_tween_fade(1.0, 0.5, func() -> void:
		finished.emit()
	)


func _skip_intro() -> void:
	if _tween != null:
		_tween.kill()
	finished.emit()


func _tween_fade(target_alpha: float, duration: float, done: Callable) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_fade, "color:a", target_alpha, duration)
	_tween.finished.connect(done, CONNECT_ONE_SHOT)


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_advance()
	elif event is InputEventScreenTouch and event.pressed:
		_advance()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		_advance()
		get_viewport().set_input_as_handled()


func _maybe_autolayout() -> void:
	if _layout_locked:
		return
	_vertical = UiChrome.is_portrait(get_viewport())


func _on_resize() -> void:
	if get_viewport() == null or _root == null:
		return
	_ui_scale = UiChrome.ui_scale(get_viewport())
	_maybe_autolayout()
	_apply_intro_bg(2 if _step >= 1 else 1)
	var size: Vector2 = get_viewport().get_visible_rect().size
	var pad: Vector4 = UiChrome.padded_margin(get_viewport(), _ui_scale)
	_skip.position = Vector2(size.x - pad.z - 120.0 * _ui_scale, pad.y)
	_skip.size = Vector2(120.0 * _ui_scale, 44.0 * _ui_scale)
	_hint.position = Vector2(pad.x, size.y - pad.w - 36.0 * _ui_scale)
	_hint.size = Vector2(size.x - pad.x - pad.z, 28.0 * _ui_scale)
	UiChrome.apply_ui_layout("career_intro", self, _vertical)
