class_name SpriteFactory
extends RefCounted

## Loads 16-direction Mini4WD sheets and keeps the shared ground-shadow texture.
## Iso sheets face screen-space headings; minimap sheets face top-down world headings.

const ANGLE_COUNT: int = 16
const SHEET_FRAME: int = 48
const ISO_DIR: String = "res://assets/cars/ingame_iso/"
const MINIMAP_DIR: String = "res://assets/cars/minimap/"
const CAR_LENGTH: float = 0.50
const CAR_WIDTH: float = 0.328
const CAR_HEIGHT: float = 0.088

static var _sheet_cache: Dictionary = {}
static var _frame_cache: Dictionary = {}


static func display_scale() -> float:
	return 1.0


static func visual_car_width() -> float:
	return CAR_WIDTH


static func visual_car_length() -> float:
	return CAR_LENGTH


static func iso_sheet_path(car_id: String) -> String:
	return ISO_DIR + car_id + "_sheet.png"


static func minimap_sheet_path(car_id: String) -> String:
	return MINIMAP_DIR + car_id + "_sheet.png"


static func load_iso_frames(car_id: String) -> Array[Texture2D]:
	return _load_sheet_frames(iso_sheet_path(car_id))


static func load_minimap_frames(car_id: String) -> Array[Texture2D]:
	return _load_sheet_frames(minimap_sheet_path(car_id))


static func make_shadow_texture() -> Texture2D:
	var size: int = 48
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx: float = 23.5
	var cy: float = 23.5
	for y in size:
		for x in size:
			var nx: float = (float(x) - cx) / 18.0
			var ny: float = (float(y) - cy) / 9.0
			var d: float = nx * nx + ny * ny
			if d <= 1.0:
				var alpha: float = (1.0 - d) * 0.72
				img.set_pixel(x, y, Color(0.02, 0.03, 0.04, alpha))
	return ImageTexture.create_from_image(img)


static func heading_to_frame(heading: float) -> int:
	var wrapped: float = fposmod(heading, TAU)
	var idx: int = int(round(wrapped / TAU * float(ANGLE_COUNT))) % ANGLE_COUNT
	return idx


static func screen_heading_to_frame(world_heading: float) -> int:
	return heading_to_frame(IsoMath.heading_to_iso_angle(world_heading))


static func minimap_heading_to_frame(world_heading: float) -> int:
	# World heading is Y-up / CCW; the top-down sheet is clockwise from East.
	return heading_to_frame(-world_heading)


static func _load_sheet_frames(path: String) -> Array[Texture2D]:
	if _frame_cache.has(path):
		return _frame_cache[path]
	var sheet: Texture2D = _load_sheet(path)
	var frames: Array[Texture2D] = []
	if sheet == null:
		_frame_cache[path] = frames
		return frames
	for i in ANGLE_COUNT:
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(float(i * SHEET_FRAME), 0.0, float(SHEET_FRAME), float(SHEET_FRAME))
		atlas.filter_clip = true
		frames.append(atlas)
	_frame_cache[path] = frames
	return frames


static func _load_sheet(path: String) -> Texture2D:
	if _sheet_cache.has(path):
		return _sheet_cache[path]
	var tex: Texture2D = UiChrome.load_menu_texture(path)
	_sheet_cache[path] = tex
	return tex
