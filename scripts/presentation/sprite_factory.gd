class_name SpriteFactory
extends RefCounted

## Generates multi-angle fake-3D pixel-art Mini4WD sprites at runtime.
## No external art files are required.

const ANGLE_COUNT: int = 16
const SPRITE_SIZE: int = 64
const SPRITE_SCALE: float = 3.4


static func make_car_frames(body: Color) -> Array[Texture2D]:
	var frames: Array[Texture2D] = []
	for i in ANGLE_COUNT:
		var heading: float = float(i) * TAU / float(ANGLE_COUNT)
		var img: Image = _draw_car(heading, body)
		frames.append(ImageTexture.create_from_image(img))
	return frames


static func make_shadow_texture() -> Texture2D:
	var size: int = 32
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx: float = 15.5
	var cy: float = 15.5
	for y in size:
		for x in size:
			var nx: float = (float(x) - cx) / 12.0
			var ny: float = (float(y) - cy) / 6.5
			var d: float = nx * nx + ny * ny
			if d <= 1.0:
				var alpha: float = (1.0 - d) * 0.55
				img.set_pixel(x, y, Color(0.02, 0.03, 0.04, alpha))
	return ImageTexture.create_from_image(img)


static func heading_to_frame(heading: float) -> int:
	var wrapped: float = fposmod(heading, TAU)
	var idx: int = int(round(wrapped / TAU * float(ANGLE_COUNT))) % ANGLE_COUNT
	return idx


static func _draw_car(heading: float, body: Color) -> Image:
	var img := Image.create_empty(SPRITE_SIZE, SPRITE_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx: float = 31.5
	var cy: float = 38.0
	var dark: Color = body.darkened(0.35)
	var light: Color = body.lightened(0.22)
	var cabin: Color = Color(0.86, 0.90, 0.93)
	var wheel: Color = Color(0.12, 0.12, 0.13)
	var hub: Color = Color(0.62, 0.64, 0.66)
	var roller: Color = Color(0.75, 0.18, 0.16)

	# Wheels first so the body sits on top.
	_draw_wheel(img, heading, cx, cy, 0.11, 0.075, wheel, hub)
	_draw_wheel(img, heading, cx, cy, 0.11, -0.075, wheel, hub)
	_draw_wheel(img, heading, cx, cy, -0.11, 0.075, wheel, hub)
	_draw_wheel(img, heading, cx, cy, -0.11, -0.075, wheel, hub)

	_draw_box(img, heading, cx, cy, Vector3(0.0, 0.0, 0.018), Vector3(0.30, 0.145, 0.055), dark, body, light)
	_draw_box(img, heading, cx, cy, Vector3(-0.02, 0.0, 0.055), Vector3(0.13, 0.10, 0.040), cabin.darkened(0.25), cabin, cabin.lightened(0.08))
	_draw_box(img, heading, cx, cy, Vector3(0.12, 0.0, 0.028), Vector3(0.06, 0.12, 0.028), dark, light, body.lightened(0.1))

	# Front rollers.
	_plot_local(img, heading, cx, cy, Vector3(0.16, 0.08, 0.02), roller)
	_plot_local(img, heading, cx, cy, Vector3(0.16, -0.08, 0.02), roller)
	return img


static func _draw_wheel(img: Image, heading: float, cx: float, cy: float, lx: float, ly: float, wheel: Color, hub: Color) -> void:
	var p: Vector2 = _project_local(heading, cx, cy, Vector3(lx, ly, 0.012))
	_fill_ellipse(img, p, 5.4, 3.6, wheel)
	_fill_ellipse(img, p, 2.2, 1.5, hub)


static func _draw_box(
	img: Image,
	heading: float,
	cx: float,
	cy: float,
	center: Vector3,
	size: Vector3,
	side: Color,
	top: Color,
	front: Color
) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z
	var b00 := Vector3(center.x - hx, center.y - hy, center.z)
	var b10 := Vector3(center.x + hx, center.y - hy, center.z)
	var b11 := Vector3(center.x + hx, center.y + hy, center.z)
	var b01 := Vector3(center.x - hx, center.y + hy, center.z)
	var t00 := Vector3(center.x - hx, center.y - hy, center.z + hz)
	var t10 := Vector3(center.x + hx, center.y - hy, center.z + hz)
	var t11 := Vector3(center.x + hx, center.y + hy, center.z + hz)
	var t01 := Vector3(center.x - hx, center.y + hy, center.z + hz)

	var pb00: Vector2 = _project_local(heading, cx, cy, b00)
	var pb10: Vector2 = _project_local(heading, cx, cy, b10)
	var pb11: Vector2 = _project_local(heading, cx, cy, b11)
	var pb01: Vector2 = _project_local(heading, cx, cy, b01)
	var pt00: Vector2 = _project_local(heading, cx, cy, t00)
	var pt10: Vector2 = _project_local(heading, cx, cy, t10)
	var pt11: Vector2 = _project_local(heading, cx, cy, t11)
	var pt01: Vector2 = _project_local(heading, cx, cy, t01)

	_fill_quad(img, pb00, pb10, pt10, pt00, side)
	_fill_quad(img, pb10, pb11, pt11, pt10, front)
	_fill_quad(img, pb11, pb01, pt01, pt11, side.darkened(0.08))
	_fill_quad(img, pb01, pb00, pt00, pt01, front.darkened(0.12))
	_fill_quad(img, pt00, pt10, pt11, pt01, top)


static func _project_local(heading: float, cx: float, cy: float, local: Vector3) -> Vector2:
	var c: float = cos(heading)
	var s: float = sin(heading)
	var wx: float = local.x * c - local.y * s
	var wy: float = local.x * s + local.y * c
	var iso: Vector2 = IsoMath.world_to_iso(Vector3(wx, wy, local.z))
	# Sprite-local scale: world meters to pixels inside the canvas.
	return Vector2(cx + iso.x * SPRITE_SCALE, cy + iso.y * SPRITE_SCALE)


static func _plot_local(img: Image, heading: float, cx: float, cy: float, local: Vector3, color: Color) -> void:
	var p: Vector2 = _project_local(heading, cx, cy, local)
	_set_px(img, int(round(p.x)), int(round(p.y)), color)
	_set_px(img, int(round(p.x)) + 1, int(round(p.y)), color)


static func _fill_quad(img: Image, a: Vector2, b: Vector2, c: Vector2, d: Vector2, color: Color) -> void:
	_fill_tri(img, a, b, c, color)
	_fill_tri(img, a, c, d, color)


static func _fill_tri(img: Image, a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	var min_x: int = int(floor(minf(a.x, minf(b.x, c.x))))
	var max_x: int = int(ceil(maxf(a.x, maxf(b.x, c.x))))
	var min_y: int = int(floor(minf(a.y, minf(b.y, c.y))))
	var max_y: int = int(ceil(maxf(a.y, maxf(b.y, c.y))))
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			if _point_in_tri(Vector2(float(x) + 0.5, float(y) + 0.5), a, b, c):
				_set_px(img, x, y, color)


static func _point_in_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var v0: Vector2 = c - a
	var v1: Vector2 = b - a
	var v2: Vector2 = p - a
	var dot00: float = v0.dot(v0)
	var dot01: float = v0.dot(v1)
	var dot02: float = v0.dot(v2)
	var dot11: float = v1.dot(v1)
	var dot12: float = v1.dot(v2)
	var denom: float = dot00 * dot11 - dot01 * dot01
	if absf(denom) < 0.00001:
		return false
	var inv: float = 1.0 / denom
	var u: float = (dot11 * dot02 - dot01 * dot12) * inv
	var v: float = (dot00 * dot12 - dot01 * dot02) * inv
	return u >= 0.0 and v >= 0.0 and (u + v) <= 1.0


static func _fill_ellipse(img: Image, center: Vector2, rx: float, ry: float, color: Color) -> void:
	var min_x: int = int(floor(center.x - rx))
	var max_x: int = int(ceil(center.x + rx))
	var min_y: int = int(floor(center.y - ry))
	var max_y: int = int(ceil(center.y + ry))
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var nx: float = (float(x) + 0.5 - center.x) / rx
			var ny: float = (float(y) + 0.5 - center.y) / ry
			if nx * nx + ny * ny <= 1.0:
				_set_px(img, x, y, color)


static func _set_px(img: Image, x: int, y: int, color: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	img.set_pixel(x, y, color)
