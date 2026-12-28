class_name SheetAnim
extends TextureRect

## Cycles a horizontal sprite sheet (arrows: 4 frames of 48x48).

var frame_count: int = 4
var frame_size: Vector2 = Vector2(48, 48)
var fps: float = 8.0
var _sheet: Texture2D
var _atlas: AtlasTexture
var _t: float = 0.0
var _frame: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(true)


func setup(sheet: Texture2D, frames: int = 4, size_px: Vector2 = Vector2(48, 48)) -> void:
	_sheet = sheet
	frame_count = maxi(frames, 1)
	frame_size = size_px
	_atlas = AtlasTexture.new()
	_atlas.atlas = _sheet
	_atlas.region = Rect2(Vector2.ZERO, frame_size)
	texture = _atlas
	_frame = 0
	_t = 0.0


func _process(delta: float) -> void:
	if _atlas == null or frame_count <= 1:
		return
	_t += delta
	var next: int = int(_t * fps) % frame_count
	if next == _frame:
		return
	_frame = next
	_atlas.region = Rect2(Vector2(float(_frame) * frame_size.x, 0.0), frame_size)
