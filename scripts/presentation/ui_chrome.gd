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


static func apply_label(label: Label, size: int, color: Color = CREAM) -> void:
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", size)


static func apply_button(button: Button, size: int, accent: bool = false) -> void:
	button.add_theme_color_override("font_color", CREAM)
	button.add_theme_color_override("font_hover_color", ACCENT)
	button.add_theme_color_override("font_pressed_color", ACCENT)
	button.add_theme_color_override("font_disabled_color", LOCKED)
	button.add_theme_font_size_override("font_size", size)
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


static func toggle_audio() -> void:
	var audio: Node = audio_node()
	if audio != null and audio.has_method("toggle_muted"):
		audio.call("toggle_muted")


static func load_menu_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var loaded: Resource = load(path)
		if loaded is Texture2D:
			return loaded as Texture2D
	if FileAccess.file_exists(path):
		var image := Image.new()
		var err: Error = image.load(path)
		if err == OK:
			return ImageTexture.create_from_image(image)
	return null


static func cover_draw_rect(view_size: Vector2, tex_size: Vector2) -> Rect2:
	if tex_size.x <= 0.0 or tex_size.y <= 0.0 or view_size.x <= 0.0 or view_size.y <= 0.0:
		return Rect2(Vector2.ZERO, view_size)
	var scale: float = maxf(view_size.x / tex_size.x, view_size.y / tex_size.y)
	var draw_size: Vector2 = tex_size * scale
	var origin: Vector2 = (view_size - draw_size) * 0.5
	return Rect2(origin, draw_size)


static func contain_draw_rect(view_size: Vector2, tex_size: Vector2) -> Rect2:
	if tex_size.x <= 0.0 or tex_size.y <= 0.0 or view_size.x <= 0.0 or view_size.y <= 0.0:
		return Rect2(Vector2.ZERO, view_size)
	var scale: float = minf(view_size.x / tex_size.x, view_size.y / tex_size.y)
	var draw_size: Vector2 = tex_size * scale
	var origin: Vector2 = (view_size - draw_size) * 0.5
	return Rect2(origin, draw_size)


static func make_cover_clip() -> Control:
	var clip := Control.new()
	clip.name = "CoverClip"
	clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return clip


static func make_cover_texture(path: String) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = "CoverTexture"
	rect.texture = load_menu_texture(path)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func apply_cover(rect: TextureRect, view_size: Vector2) -> Rect2:
	var tex_size := Vector2(640, 360)
	if rect != null and rect.texture != null:
		tex_size = Vector2(rect.texture.get_width(), rect.texture.get_height())
	var draw: Rect2 = cover_draw_rect(view_size, tex_size)
	if rect != null:
		rect.position = draw.position
		rect.size = draw.size
	return draw


static func play_bgm(method: String) -> void:
	var audio: Node = audio_node()
	if audio != null and audio.has_method(method):
		audio.call(method)


static func place_header_tools(
	header_row: HBoxContainer,
	tools_row: HBoxContainer,
	layout_btn: Button,
	audio_btn: Button,
	vertical: bool
) -> void:
	if header_row == null or tools_row == null or layout_btn == null or audio_btn == null:
		return
	var target: HBoxContainer = tools_row if vertical else header_row
	if layout_btn.get_parent() != target:
		layout_btn.reparent(target)
	if audio_btn.get_parent() != target:
		audio_btn.reparent(target)
	tools_row.visible = vertical
	layout_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if vertical else Control.SIZE_SHRINK_END
	audio_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if vertical else Control.SIZE_SHRINK_END
