class_name TitleSplash
extends CanvasLayer

signal start_pressed

const SPLASH_PATH: String = "res://assets/menu_hub/title_splash.jpg"

var _root: Control
var _bg: TextureRect
var _prompt: Label
var _pulse_t: float = 0.0
var _started: bool = false


func reset_start() -> void:
	_started = false


func _ready() -> void:
	_build()
	set_process(true)
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	call_deferred("_on_resize")


func _build() -> void:
	_root = Control.new()
	_root.name = "SplashRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_gui_input)
	add_child(_root)

	_bg = TextureRect.new()
	_bg.name = "TitleSplash"
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bg.texture = UiChrome.load_menu_texture(SPLASH_PATH)
	_root.add_child(_bg)

	_prompt = Label.new()
	_prompt.name = "TapToStart"
	_prompt.text = "TAP TO START"
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiChrome.apply_label(_prompt, 28, UiChrome.CREAM, true)
	_prompt.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.08, 0.92))
	_prompt.add_theme_constant_override("outline_size", 8)
	_root.add_child(_prompt)


func _process(delta: float) -> void:
	_pulse_t += delta
	if _prompt == null:
		return
	var wave: float = 0.55 + 0.45 * (0.5 + 0.5 * sin(_pulse_t * 4.2))
	_prompt.modulate = Color(1.0, 1.0, 1.0, wave)


func _unhandled_input(event: InputEvent) -> void:
	if _started:
		return
	if event.is_action_pressed("ui_accept"):
		_emit_start()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_SPACE or key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
			_emit_start()


func _on_gui_input(event: InputEvent) -> void:
	if _started:
		return
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
			_emit_start()
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_emit_start()


func _emit_start() -> void:
	if _started:
		return
	_started = true
	var audio: Node = UiChrome.audio_node()
	if audio != null and audio.has_method("unlock"):
		audio.call("unlock")
	start_pressed.emit()


func _on_resize() -> void:
	if get_viewport() == null or _root == null:
		return
	var size: Vector2 = get_viewport().get_visible_rect().size
	var scale: float = UiChrome.ui_scale(get_viewport())
	var insets: Vector4 = UiChrome.safe_insets(get_viewport())
	if _prompt != null:
		_prompt.add_theme_font_size_override("font_size", int(round(28.0 * scale)))
		var prompt_h: float = 56.0 * scale
		_prompt.position = Vector2(insets.x, size.y - prompt_h - 28.0 * scale - insets.w)
		_prompt.size = Vector2(size.x - insets.x - insets.z, prompt_h)
	UiChrome.apply_ui_layout("splash", self, UiChrome.is_portrait(get_viewport()))
