class_name CareerWalkMask
extends RefCounted

## Editable Tokyo road mask. White = walkable, black = blocked.

const MASK_KEY: String = "map_tokyo_walkmask"
const FALLBACK_PATH: String = "res://assets/map/map_tokyo_walkmask.png"
const WALK_LUMA: float = 0.55

var image: Image
var width: int = 0
var height: int = 0
var loaded: bool = false


func load_mask() -> bool:
	loaded = false
	image = null
	width = 0
	height = 0
	var path: String = AssetsManifest.path_for(MASK_KEY)
	if path.is_empty():
		path = FALLBACK_PATH
	var tex: Texture2D = AssetsManifest.load_texture_path(path)
	if tex != null:
		image = tex.get_image()
	if image == null and FileAccess.file_exists(path):
		image = Image.new()
		if image.load(path) != OK:
			image = null
	if image == null:
		return false
	width = image.get_width()
	height = image.get_height()
	loaded = width > 1 and height > 1
	return loaded


func is_walkable(norm: Vector2) -> bool:
	if not loaded or image == null:
		return true
	var x: int = clampi(int(round(norm.x * float(width - 1))), 0, width - 1)
	var y: int = clampi(int(round(norm.y * float(height - 1))), 0, height - 1)
	var c: Color = image.get_pixel(x, y)
	return c.get_luminance() >= WALK_LUMA and c.a >= 0.5


func slide_move(from: Vector2, to: Vector2) -> Vector2:
	if is_walkable(to):
		return to
	var only_x := Vector2(to.x, from.y)
	if is_walkable(only_x):
		return only_x
	var only_y := Vector2(from.x, to.y)
	if is_walkable(only_y):
		return only_y
	return from


func is_reachable(from_norm: Vector2, to_norm: Vector2) -> bool:
	if not loaded or image == null:
		return false
	if not is_walkable(from_norm) or not is_walkable(to_norm):
		return false
	var start := Vector2i(
		clampi(int(round(from_norm.x * float(width - 1))), 0, width - 1),
		clampi(int(round(from_norm.y * float(height - 1))), 0, height - 1)
	)
	var goal := Vector2i(
		clampi(int(round(to_norm.x * float(width - 1))), 0, width - 1),
		clampi(int(round(to_norm.y * float(height - 1))), 0, height - 1)
	)
	var seen: Dictionary = {}
	var queue: Array[Vector2i] = [start]
	seen[start] = true
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if cur == goal:
			return true
		for offset in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + offset
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= width or nxt.y >= height:
				continue
			if seen.has(nxt):
				continue
			var sample := Vector2(float(nxt.x) / float(width - 1), float(nxt.y) / float(height - 1))
			if not is_walkable(sample):
				continue
			seen[nxt] = true
			queue.append(nxt)
	return false


func nearest_walkable(norm: Vector2, max_radius: int = 48) -> Vector2:
	if is_walkable(norm):
		return norm
	if not loaded:
		return norm
	var cx: int = clampi(int(round(norm.x * float(width - 1))), 0, width - 1)
	var cy: int = clampi(int(round(norm.y * float(height - 1))), 0, height - 1)
	for radius in range(1, max_radius + 1):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if abs(dx) != radius and abs(dy) != radius:
					continue
				var x: int = cx + dx
				var y: int = cy + dy
				if x < 0 or y < 0 or x >= width or y >= height:
					continue
				var candidate := Vector2(float(x) / float(width - 1), float(y) / float(height - 1))
				if is_walkable(candidate):
					return candidate
	return norm
