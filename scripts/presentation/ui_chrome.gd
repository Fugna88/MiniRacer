class_name UiChrome
extends RefCounted

## Shared MiniRacer HUD palette, panel chrome and responsive layout helpers.

const BG := Color("#0E1218")
const CREAM := Color("#F6F0DC")
const ACCENT := Color("#7DDB6A")
const MUTED := Color(0.72, 0.70, 0.62)
const LOCKED := Color(0.42, 0.44, 0.46)
const PANEL_BORDER := Color(0.28, 0.34, 0.30, 0.95)
const CARD_BG := Color(0.09, 0.12, 0.16, 0.96)


static func panel_style(selected: bool = false, locked: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = CARD_BG if not locked else Color(0.07, 0.08, 0.10, 0.92)
	style.border_color = ACCENT if selected else PANEL_BORDER
	style.border_width_left = 2 if selected else 1
	style.border_width_top = 2 if selected else 1
	style.border_width_right = 2 if selected else 1
	style.border_width_bottom = 2 if selected else 1
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


static func hud_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(BG.r, BG.g, BG.b, 0.90)
	style.border_color = PANEL_BORDER
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


static func button_style(accent: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.20, 0.16, 1.0) if accent else Color(0.12, 0.15, 0.18, 1.0)
	style.border_color = ACCENT if accent else PANEL_BORDER
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


static func apply_label(label: Label, size: int, color: Color = CREAM, heading: bool = false) -> void:
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_font_override("font", AssetsManifest.font_bold() if heading or size >= 18 else AssetsManifest.font_regular())


static func apply_button(button: Button, size: int, accent: bool = false) -> void:
	button.add_theme_color_override("font_color", CREAM)
	button.add_theme_color_override("font_hover_color", ACCENT)
	button.add_theme_color_override("font_pressed_color", ACCENT)
	button.add_theme_color_override("font_disabled_color", LOCKED)
	button.add_theme_font_size_override("font_size", size)
	button.add_theme_font_override("font", AssetsManifest.font_bold())
	button.add_theme_stylebox_override("normal", button_style(accent))
	button.add_theme_stylebox_override("hover", button_style(true))
	button.add_theme_stylebox_override("pressed", button_style(true))
	button.add_theme_stylebox_override("disabled", button_style(false))
	button.add_theme_stylebox_override("focus", button_style(accent))


static func window_size() -> Vector2:
	var win: Vector2i = DisplayServer.window_get_size()
	if win.x > 0 and win.y > 0:
		return Vector2(win)
	return Vector2(1280, 720)


static func display_size(viewport: Viewport) -> Vector2:
	if OS.has_feature("web"):
		var width_variant: Variant = JavaScriptBridge.eval("window.innerWidth", true)
		var height_variant: Variant = JavaScriptBridge.eval("window.innerHeight", true)
		var width: float = float(width_variant) if width_variant != null else 0.0
		var height: float = float(height_variant) if height_variant != null else 0.0
		if width > 0.0 and height > 0.0:
			return Vector2(width, height)
	if viewport != null:
		var vp: Vector2 = viewport.get_visible_rect().size
		if vp.x > 0.0 and vp.y > 0.0:
			return vp
	return window_size()


static func ui_scale(viewport: Viewport) -> float:
	if viewport == null:
		return 1.0
	var vp: Vector2 = viewport.get_visible_rect().size
	var display: Vector2 = display_size(viewport)
	if display.x <= 0.0 or vp.x <= 0.0:
		return 1.0
	return clampf(vp.x / display.x, 1.0, 3.6)


static func is_portrait(viewport: Viewport) -> bool:
	var display: Vector2 = display_size(viewport)
	var vp: Vector2 = display
	if viewport != null:
		vp = viewport.get_visible_rect().size
	return display.y > display.x + 40.0 or vp.y > vp.x + 40.0


static func safe_insets(viewport: Viewport) -> Vector4:
	## left, top, right, bottom padding in viewport pixels.
	if viewport == null:
		return Vector4.ZERO
	var win: Vector2i = DisplayServer.window_get_size()
	if win.x <= 0 or win.y <= 0:
		return Vector4.ZERO
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return Vector4.ZERO
	var left: float = maxf(float(safe.position.x), 0.0)
	var top: float = maxf(float(safe.position.y), 0.0)
	var right: float = maxf(float(win.x - safe.end.x), 0.0)
	var bottom: float = maxf(float(win.y - safe.end.y), 0.0)
	var vp: Vector2 = viewport.get_visible_rect().size
	var sx: float = vp.x / float(win.x) if win.x > 0 else 1.0
	var sy: float = vp.y / float(win.y) if win.y > 0 else 1.0
	return Vector4(left * sx, top * sy, right * sx, bottom * sy)


static func padded_margin(viewport: Viewport, ui_scale: float, base: float = 10.0) -> Vector4:
	var insets: Vector4 = safe_insets(viewport)
	var m: float = base * ui_scale
	return Vector4(m + insets.x, m + insets.y, m + insets.z, m + insets.w)


static func ui_layout_node() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("UILayout")


static func apply_ui_layout(screen_id: String, host: Node, vertical: bool) -> void:
	var layout: Node = ui_layout_node()
	if layout != null and layout.has_method("apply_screen"):
		layout.call("apply_screen", screen_id, host, vertical)


static func audio_node() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("GameAudio")


static func sync_audio_button(button: Button) -> void:
	if button == null:
		return
	var audio: Node = audio_node()
	if audio != null and audio.has_method("mute_button_text"):
		button.text = str(audio.call("mute_button_text"))
	else:
		button.text = "Audio: On"


static func play_ui(key: String) -> void:
	var audio: Node = audio_node()
	if audio != null and audio.has_method("play_ui"):
		audio.call("play_ui", key)


static func toggle_audio() -> void:
	var audio: Node = audio_node()
	if audio != null and audio.has_method("toggle_muted"):
		audio.call("toggle_muted")


static func cover_rect(view_size: Vector2, tex_size: Vector2) -> Rect2:
	if view_size.x <= 1.0 or view_size.y <= 1.0 or tex_size.x <= 1.0 or tex_size.y <= 1.0:
		return Rect2(Vector2.ZERO, view_size)
	var scale: float = maxf(view_size.x / tex_size.x, view_size.y / tex_size.y)
	var drawn: Vector2 = tex_size * scale
	var origin: Vector2 = (view_size - drawn) * 0.5
	return Rect2(origin, drawn)


static func make_cover_background(path: String) -> TextureRect:
	var bg := TextureRect.new()
	bg.name = "CoverBackground"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.texture = load_menu_texture(path)
	return bg


static func load_menu_texture(path: String) -> Texture2D:
	if path.is_empty():
		return AssetsManifest.placeholder_texture()
	var tex: Texture2D = AssetsManifest.load_texture_path(path)
	if tex != null:
		return tex
	if not path.begins_with("res://"):
		tex = AssetsManifest.texture(path)
		if tex != null:
			return tex
	push_warning("Missing menu texture, using placeholder: %s" % path)
	return AssetsManifest.placeholder_texture()


static func menu_background_path(base_name: String, portrait: bool) -> String:
	var key: String = background_key(base_name, portrait)
	var manifest_path: String = AssetsManifest.path_for(key)
	if not manifest_path.is_empty():
		return manifest_path
	if portrait:
		return "res://assets/menu_hub/%s_portrait.png" % base_name
	return "res://assets/menu_hub/%s.png" % base_name


static func background_key(base_name: String, portrait: bool) -> String:
	match base_name:
		"bg_main_menu", "main_menu":
			return AssetsManifest.bg_key("bg_main_menu", portrait)
		"bg_hobby_shop", "bg_shop", "shop":
			return AssetsManifest.bg_key("bg_shop", portrait)
		"bg_garage_workshop", "bg_garage", "garage":
			return AssetsManifest.bg_key("bg_garage", portrait)
		"map_city", "map_tokyo":
			return "bg_map_tokyo"
		"career_intro_01":
			return AssetsManifest.bg_key("bg_career_intro_01", portrait)
		"career_intro_02":
			return AssetsManifest.bg_key("bg_career_intro_02", portrait)
		_:
			return AssetsManifest.bg_key(base_name, portrait)


static func apply_menu_background(bg: TextureRect, base_name: String, portrait: bool) -> void:
	if bg == null:
		return
	bg.texture = AssetsManifest.texture(background_key(base_name, portrait))
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


static func apply_option_button(option: OptionButton, size: int = 14) -> void:
	if option == null:
		return
	option.add_theme_font_override("font", AssetsManifest.font_regular())
	option.add_theme_font_size_override("font_size", size)
	option.add_theme_color_override("font_color", CREAM)


static func image_card_style(highlight: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.09, 0.18)
	style.border_color = ACCENT if highlight else PANEL_BORDER
	style.border_width_left = 3 if highlight else 2
	style.border_width_top = 3 if highlight else 2
	style.border_width_right = 3 if highlight else 2
	style.border_width_bottom = 3 if highlight else 2
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 0
	style.content_margin_right = 0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style
