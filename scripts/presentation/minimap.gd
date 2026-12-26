class_name RaceMinimap
extends Control

## Compact overhead map: static track texture plus live car-color dots.

const MAP_W: int = 148
const MAP_H: int = 148
const PAD: float = 10.0
const MAX_DOTS: int = 4

var track: RaceTrack
var _bg: TextureRect
var _dots: Array[ColorRect] = []
var _car_color: Color = Color(0.84, 0.16, 0.16)
var _min_xy: Vector2 = Vector2.ZERO
var _span: Vector2 = Vector2.ONE
var _built: bool = false
var _last_dots: Array[Vector2] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(MAP_W, MAP_H)
	_bg = TextureRect.new()
	_bg.name = "TrackBg"
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_bg.size = Vector2(MAP_W, MAP_H)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_bg)
	_ensure_dots(1)
	_dots[0].color = _car_color


func setup(p_track: RaceTrack) -> void:
	track = p_track
	_bake_background()
	_built = true


func set_car_color(color: Color) -> void:
	_car_color = color
	_ensure_dots(1)
	if not _dots.is_empty():
		_dots[0].color = color


func set_car_world(pos: Vector3) -> void:
	set_cars([{"position": pos, "color_hex": _car_color.to_html(false)}])


func set_cars(cars: Array) -> void:
	if not _built:
		return
	_ensure_dots(maxi(cars.size(), 1))
	var sx: float = size.x / float(MAP_W) if size.x > 1.0 else 1.0
	var sy: float = size.y / float(MAP_H) if size.y > 1.0 else 1.0
	for i in _dots.size():
		var dot: ColorRect = _dots[i]
		if i >= cars.size():
			dot.visible = false
			continue
		var car: Dictionary = cars[i]
		dot.visible = true
		dot.color = Color.html(str(car.get("color_hex", "#ffffff")))
		var pos: Vector3 = car.get("position", Vector3.ZERO)
		var p: Vector2 = _world_to_map(Vector2(pos.x, pos.y))
		p = Vector2(p.x * sx, p.y * sy)
		if i < _last_dots.size() and p.distance_squared_to(_last_dots[i]) < 0.20:
			continue
		if i < _last_dots.size():
			_last_dots[i] = p
		dot.position = p - dot.size * 0.5


func apply_metrics(side: float) -> void:
	custom_minimum_size = Vector2(side, side)
	size = Vector2(side, side)
	if _bg != null:
		_bg.position = Vector2.ZERO
		_bg.size = Vector2(side, side)
	for i in _last_dots.size():
		_last_dots[i] = Vector2(-999, -999)
	var scale: float = side / float(MAP_W)
	for i in _dots.size():
		var side_dot: float = (9.0 if i == 0 else 7.0) * maxf(scale, 0.85)
		_dots[i].size = Vector2(side_dot, side_dot)


func dot_count() -> int:
	var n := 0
	for dot in _dots:
		if dot.visible:
			n += 1
	return n


func _ensure_dots(count: int) -> void:
	var want: int = clampi(count, 1, MAX_DOTS)
	while _dots.size() < want:
		var dot := ColorRect.new()
		dot.name = "CarDot%d" % _dots.size()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.size = Vector2(8, 8)
		dot.color = _car_color
		add_child(dot)
		_dots.append(dot)
		_last_dots.append(Vector2(-999, -999))
	for i in _dots.size():
		_dots[i].visible = i < want


func _bake_background() -> void:
	if track == null:
		return
	_compute_bounds()
	var img := Image.create_empty(MAP_W, MAP_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.07, 0.10, 0.09, 0.88))
	_stroke_loop(img, 0.0, Color(0.55, 0.57, 0.60), 7)
	_stroke_loop(img, 0.0, Color(0.28, 0.29, 0.32), 5)
	_stroke_tagged(img, true, false, Color(0.18, 0.19, 0.22), 6)
	_stroke_tagged(img, false, true, Color(0.86, 0.88, 0.92), 6)
	_draw_border(img, Color(0.78, 0.82, 0.76, 0.95))
	_bg.texture = ImageTexture.create_from_image(img)


func _compute_bounds() -> void:
	var min_x: float = INF
	var min_y: float = INF
	var max_x: float = -INF
	var max_y: float = -INF
	var s: float = 0.0
	while s < track.total_length:
		var smp: TrackSample = track.sample(s)
		min_x = minf(min_x, smp.position.x)
		min_y = minf(min_y, smp.position.y)
		max_x = maxf(max_x, smp.position.x)
		max_y = maxf(max_y, smp.position.y)
		s += 0.25
	var pad_world: float = track.half_width() + 0.6
	min_x -= pad_world
	min_y -= pad_world
	max_x += pad_world
	max_y += pad_world
	_min_xy = Vector2(min_x, min_y)
	_span = Vector2(maxf(max_x - min_x, 0.1), maxf(max_y - min_y, 0.1))


func _world_to_map(xy: Vector2) -> Vector2:
	var inner_w: float = float(MAP_W) - PAD * 2.0
	var inner_h: float = float(MAP_H) - PAD * 2.0
	var scale: float = minf(inner_w / _span.x, inner_h / _span.y)
	var used := Vector2(_span.x * scale, _span.y * scale)
	var origin := Vector2(
		PAD + (inner_w - used.x) * 0.5,
		PAD + (inner_h - used.y) * 0.5
	)
	var nx: float = (xy.x - _min_xy.x) * scale
	# Overhead: +Y world goes up on the map.
	var ny: float = used.y - (xy.y - _min_xy.y) * scale
	return origin + Vector2(nx, ny)


func _stroke_loop(img: Image, _lateral: float, color: Color, radius: int) -> void:
	var prev: Vector2 = Vector2.INF
	var s: float = 0.0
	while s <= track.total_length:
		var smp: TrackSample = track.sample(s)
		var p: Vector2 = _world_to_map(Vector2(smp.position.x, smp.position.y))
		if prev != Vector2.INF:
			_draw_line(img, prev, p, color, radius)
		prev = p
		s += 0.18
	var close: TrackSample = track.sample(0.0)
	_draw_line(img, prev, _world_to_map(Vector2(close.position.x, close.position.y)), color, radius)


func _stroke_tagged(img: Image, under: bool, bridge: bool, color: Color, radius: int) -> void:
	var prev: Vector2 = Vector2.INF
	var drawing := false
	var s: float = 0.0
	while s <= track.total_length:
		var smp: TrackSample = track.sample(minf(s, track.total_length))
		var match: bool = (under and smp.on_underpass) or (bridge and smp.segment_type == "ponte")
		var p: Vector2 = _world_to_map(Vector2(smp.position.x, smp.position.y))
		if match:
			if drawing and prev != Vector2.INF:
				_draw_line(img, prev, p, color, radius)
			drawing = true
			prev = p
		else:
			drawing = false
			prev = Vector2.INF
		s += 0.12


func _draw_border(img: Image, color: Color) -> void:
	for x in MAP_W:
		img.set_pixel(x, 0, color)
		img.set_pixel(x, MAP_H - 1, color)
	for y in MAP_H:
		img.set_pixel(0, y, color)
		img.set_pixel(MAP_W - 1, y, color)


func _draw_line(img: Image, a: Vector2, b: Vector2, color: Color, radius: int) -> void:
	var steps: int = maxi(int(ceil(a.distance_to(b))), 1)
	for i in steps + 1:
		var t: float = float(i) / float(steps)
		var p: Vector2 = a.lerp(b, t)
		_stamp(img, p, color, radius)


func _stamp(img: Image, p: Vector2, color: Color, radius: int) -> void:
	var cx: int = int(round(p.x))
	var cy: int = int(round(p.y))
	for y in range(cy - radius, cy + radius + 1):
		for x in range(cx - radius, cx + radius + 1):
			if x < 1 or y < 1 or x >= MAP_W - 1 or y >= MAP_H - 1:
				continue
			var dx: int = x - cx
			var dy: int = y - cy
			if dx * dx + dy * dy <= radius * radius:
				img.set_pixel(x, y, color)
