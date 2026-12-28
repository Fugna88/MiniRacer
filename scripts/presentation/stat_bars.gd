class_name StatBars
extends VBoxContainer

## Five MiniRacer stat bars: current fill, optional delta, and a max-potential ghost.

const STAT_ORDER: Array[String] = ["speed", "acceleration", "weight", "stability", "efficiency"]
const STAT_LABELS: Dictionary = {
	"speed": "Speed",
	"acceleration": "Acceleration",
	"weight": "Weight",
	"stability": "Stability",
	"efficiency": "Efficiency",
}
const STAT_COLORS: Dictionary = {
	"speed": Color("#F0C14A"),
	"acceleration": Color("#7DDB6A"),
	"weight": Color("#E08A4A"),
	"stability": Color("#62D8F0"),
	"efficiency": Color("#C9A0FF"),
}

var _rows: Dictionary = {}
var _ui_scale: float = 1.0


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_build()


func set_ui_scale(scale: float) -> void:
	_ui_scale = scale
	add_theme_constant_override("separation", int(round(8.0 * scale)))
	for key in _rows.keys():
		var row: Dictionary = _rows[key]
		var label: Label = row.get("label")
		var value: Label = row.get("value")
		var bar: Control = row.get("bar")
		if label != null:
			label.add_theme_font_size_override("font_size", int(round(13.0 * scale)))
		if value != null:
			value.add_theme_font_size_override("font_size", int(round(13.0 * scale)))
		if bar != null:
			bar.custom_minimum_size = Vector2(0, 22.0 * scale)


func set_stats(current: Dictionary, maximum: Dictionary = {}, previous: Dictionary = {}) -> void:
	if _rows.is_empty():
		_build()
	for key in STAT_ORDER:
		var row: Dictionary = _rows.get(key, {})
		var bar: Control = row.get("bar")
		var value: Label = row.get("value")
		var cur: float = clampf(float(current.get(key, 0.0)), 0.0, 100.0)
		var mx: float = clampf(float(maximum.get(key, cur)), 0.0, 100.0)
		var prev: float = float(previous.get(key, cur))
		if bar != null and bar.has_method("set_values"):
			bar.call("set_values", cur, mx, prev, STAT_COLORS.get(key, UiChrome.ACCENT))
		if value != null:
			var delta: float = cur - prev
			if previous.is_empty() or absf(delta) < 0.05:
				value.text = "%d" % int(round(cur))
			else:
				value.text = "%d  %+d" % [int(round(cur)), int(round(delta))]


func _build() -> void:
	for child in get_children():
		child.queue_free()
	_rows.clear()
	for key in STAT_ORDER:
		var wrap := VBoxContainer.new()
		wrap.add_theme_constant_override("separation", 2)
		add_child(wrap)
		var header := HBoxContainer.new()
		wrap.add_child(header)
		var label := Label.new()
		label.name = "StatLabel_%s" % key
		label.text = str(STAT_LABELS.get(key, key))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiChrome.apply_label(label, 13)
		header.add_child(label)
		var value := Label.new()
		value.name = "StatValue_%s" % key
		value.text = "0"
		UiChrome.apply_label(value, 13, UiChrome.ACCENT)
		header.add_child(value)
		var bar := StatBarRow.new()
		bar.name = "StatBar_%s" % key
		bar.custom_minimum_size = Vector2(0, 22)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wrap.add_child(bar)
		_rows[key] = {"label": label, "value": value, "bar": bar}


class StatBarRow:
	extends Control

	var current: float = 0.0
	var maximum: float = 0.0
	var previous: float = 0.0
	var tint: Color = Color.WHITE
	var _bg: TextureRect
	var _ghost: TextureRect
	var _fill: TextureRect
	var _frame: TextureRect

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bg = _layer("Bg", AssetsManifest.texture("ui_statbar_bg"), Color.WHITE)
		_ghost = _layer("Ghost", AssetsManifest.texture("ui_statbar_max_ghost"), Color(1, 1, 1, 0.45))
		_fill = _layer("Fill", AssetsManifest.texture("ui_statbar_fill_white"), tint)
		_frame = _layer("Frame", AssetsManifest.texture("ui_statbar_frame"), Color.WHITE)
		resized.connect(_refresh)
		_refresh()

	func set_values(p_current: float, p_maximum: float, p_previous: float, p_tint: Color) -> void:
		current = p_current
		maximum = p_maximum
		previous = p_previous
		tint = p_tint
		_refresh()

	func _layer(node_name: String, tex: Texture2D, color: Color) -> TextureRect:
		var rect := TextureRect.new()
		rect.name = node_name
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.texture = tex
		rect.modulate = color
		add_child(rect)
		return rect

	func _refresh() -> void:
		if _bg == null:
			return
		var w: float = size.x
		var h: float = size.y
		_place(_bg, w)
		_place(_frame, w)
		_place(_ghost, w * clampf(maximum / 100.0, 0.0, 1.0))
		_place(_fill, w * clampf(current / 100.0, 0.0, 1.0))
		if _fill != null:
			_fill.modulate = tint
		if _ghost != null:
			_ghost.modulate = Color(1, 1, 1, 0.42)

	func _place(rect: TextureRect, width: float) -> void:
		if rect == null:
			return
		rect.position = Vector2.ZERO
		rect.size = Vector2(maxf(width, 0.0), size.y)
