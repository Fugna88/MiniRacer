class_name RaceMinimap
extends Control

## Compact overhead map: static track texture plus live 16-dir car sprites.

const MAP_W: int = 148
const MAP_H: int = 148
const PAD: float = 10.0
const MAX_DOTS: int = 4

var track: RaceTrack
var _bg: TextureRect
var _markers: Array[Control] = []
var _outlines: Array[ColorRect] = []
var _sprites: Array[TextureRect] = []
var _pips: Array[ColorRect] = []
var _car_color: Color = Color(0.84, 0.16, 0.16)
var _min_xy: Vector2 = Vector2.ZERO
var _span: Vector2 = Vector2.ONE
var _built: bool = false
var _last_dots: Array[Vector2] = []
var _frame_cache: Dictionary = {}
var _marker_side: float = 16.0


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
	_set_marker_color(0, _car_color)


func setup(p_track: RaceTrack) -> void:
	track = p_track
	_bake_background()
	_built = true


func set_car_color(color: Color) -> void:
	_car_color = color
	_ensure_dots(1)
	if not _markers.is_empty():
		_set_marker_color(0, color)


func set_car_world(pos: Vector3) -> void:
	set_cars([{"position": pos, "color_hex": _car_color.to_html(false), "heading": 0.0}])


func set_cars(cars: Array) -> void:
	if not _built:
		return
	_ensure_dots(maxi(cars.size(), 1))
	var sx: float = size.x / float(MAP_W) if size.x > 1.0 else 1.0
	var sy: float = size.y / float(MAP_H) if size.y > 1.0 else 1.0
	for i in _markers.size():
		var marker: Control = _markers[i]
		if i >= cars.size():
			marker.visible = false
			continue
		var car: Dictionary = cars[i]
		marker.visible = true
		var color := Color.html(str(car.get("color_hex", "#ffffff")))
		_set_marker_color(i, color)
		_apply_marker_sprite(i, car)
		var pos: Vector3 = car.get("position", Vector3.ZERO)
		var p: Vector2 = _world_to_map(Vector2(pos.x, pos.y))
		p = Vector2(p.x * sx, p.y * sy)
		if i < _last_dots.size() and p.distance_squared_to(_last_dots[i]) < 0.20:
			continue
		if i < _last_dots.size():
			_last_dots[i] = p
		marker.position = p - marker.size * 0.5


func apply_metrics(side: float) -> void:
	custom_minimum_size = Vector2(side, side)
	size = Vector2(side, side)
	if _bg != null:
		_bg.position = Vector2.ZERO
		_bg.size = Vector2(side, side)
	for i in _last_dots.size():
		_last_dots[i] = Vector2(-999, -999)
	var scale: float = side / float(MAP_W)
	_marker_side = 14.0 * maxf(scale, 0.85)
	for i in _markers.size():
		_layout_marker(i)


func dot_count() -> int:
	var n := 0
	for marker in _markers:
		if marker.visible:
			n += 1
	return n


func _ensure_dots(count: int) -> void:
	var want: int = clampi(count, 1, MAX_DOTS)
	while _markers.size() < want:
		var idx: int = _markers.size()
		var marker := Control.new()
		marker.name = "CarMarker%d" % idx
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(marker)

		var outline := ColorRect.new()
		outline.name = "Outline"
		outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marker.add_child(outline)

		var sprite := TextureRect.new()
		sprite.name = "Sprite"
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_SCALE
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		marker.add_child(sprite)

		var pip := ColorRect.new()
		pip.name = "Pip"
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marker.add_child(pip)

		_markers.append(marker)
		_outlines.append(outline)
		_sprites.append(sprite)
		_pips.append(pip)
		_last_dots.append(Vector2(-999, -999))
		_layout_marker(idx)
		_set_marker_color(idx, _car_color)
	for i in _markers.size():
		_markers[i].visible = i < want


func _layout_marker(index: int) -> void:
	if index < 0 or index >= _markers.size():
		return
	var side: float = _marker_side if index == 0 else _marker_side * 0.88
	var marker: Control = _markers[index]
	marker.size = Vector2(side, side)
	_outlines[index].position = Vector2.ZERO
	_outlines[index].size = Vector2(side, side)
	var inset: float = 1.5
	_sprites[index].position = Vector2(inset, inset)
	_sprites[index].size = Vector2(maxf(side - inset * 2.0, 4.0), maxf(side - inset * 2.0, 4.0))
	var pip_side: float = maxf(side * 0.28, 4.0)
	_pips[index].size = Vector2(pip_side, pip_side)
	_pips[index].position = Vector2(side - pip_side, 0.0)
	var tiny: bool = side < 12.0
	_sprites[index].visible = not tiny
	_pips[index].visible = true


func _set_marker_color(index: int, color: Color) -> void:
	if index < 0 or index >= _markers.size():
		return
	_outlines[index].color = Color(color.r, color.g, color.b, 0.92)
	_pips[index].color = color


func _apply_marker_sprite(index: int, car: Dictionary) -> void:
	var model_id: String = str(car.get("model_id", ""))
	var frames: Array[Texture2D] = _frames_for(model_id)
	var heading: float = float(car.get("heading", 0.0))
	var frame_idx: int = SpriteFactory.minimap_heading_to_frame(heading)
	if frames.is_empty() or frame_idx < 0 or frame_idx >= frames.size():
		_sprites[index].texture = null
		_sprites[index].visible = false
		return
	_sprites[index].texture = frames[frame_idx]
	_sprites[index].visible = _marker_side >= 12.0


func _frames_for(model_id: String) -> Array[Texture2D]:
	if model_id.is_empty():
		var empty: Array[Texture2D] = []
		return empty
	if _frame_cache.has(model_id):
		return _frame_cache[model_id]
	var frames: Array[Texture2D] = SpriteFactory.load_minimap_frames(model_id)
	_frame_cache[model_id] = frames
	return frames


func _bake_background() -> void:
	if track == null:
		return
	_compute_bounds()
	var img := Image.create_empty(MAP_W, MAP_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.07, 0.10, 0.09, 0.88))
	for lane in track.lane_count:
		_stroke_lane(img, lane, Color(0.42, 0.44, 0.48), 3)
	_stroke_lane_tagged(img, track.overpass_lane, true, Color(0.86, 0.88, 0.92), 4)
	_stroke_bumps(img)
	_stroke_banked(img)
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
	var ny: float = used.y - (xy.y - _min_xy.y) * scale
	return origin + Vector2(nx, ny)


func _stroke_lane(img: Image, lane: int, color: Color, radius: int) -> void:
	var prev: Vector2 = Vector2.INF
	var s: float = 0.0
	while s <= track.total_length:
		var smp: TrackSample = track.sample_lane(minf(s, track.total_length), lane)
		var p: Vector2 = _world_to_map(Vector2(smp.position.x, smp.position.y))
		if prev != Vector2.INF:
			_draw_line(img, prev, p, color, radius)
		prev = p
		s += 0.18
	var close: TrackSample = track.sample_lane(0.0, lane)
	_draw_line(img, prev, _world_to_map(Vector2(close.position.x, close.position.y)), color, radius)


func _stroke_lane_tagged(img: Image, lane: int, bridge: bool, color: Color, radius: int) -> void:
	var prev: Vector2 = Vector2.INF
	var drawing := false
	var s: float = 0.0
	while s <= track.total_length:
		var smp: TrackSample = track.sample_lane(minf(s, track.total_length), lane)
		var match: bool = bridge and (smp.on_bridge or smp.on_ramp)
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


func _stroke_bumps(img: Image) -> void:
	for bump in track.bumps:
		var mid: float = (float(bump["s0"]) + float(bump["s1"])) * 0.5
		var smp: TrackSample = track.sample(mid)
		var inner: Vector3 = track.world_position(mid, track.lane_center(0) + track.lane_width * 0.4)
		var outer: Vector3 = track.world_position(mid, track.lane_center(track.lane_count - 1) - track.lane_width * 0.4)
		_draw_line(
			img,
			_world_to_map(Vector2(inner.x, inner.y)),
			_world_to_map(Vector2(outer.x, outer.y)),
			Color(0.92, 0.78, 0.22),
			2
		)
		var _unused: TrackSample = smp


func _stroke_banked(img: Image) -> void:
	var ranges: Array[Vector2] = track.banked_ranges
	if ranges.is_empty() and track.banked_curve_s1 > track.banked_curve_s0:
		ranges = [Vector2(track.banked_curve_s0, track.banked_curve_s1)]
	for banked_range in ranges:
		var prev: Vector2 = Vector2.INF
		var s: float = banked_range.x
		while s <= banked_range.y:
			var smp: TrackSample = track.sample_lane(s, track.lane_count - 1)
			var p: Vector2 = _world_to_map(Vector2(smp.position.x, smp.position.y))
			if prev != Vector2.INF:
				_draw_line(img, prev, p, Color(0.86, 0.28, 0.28), 3)
			prev = p
			s += 0.16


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
