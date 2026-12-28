class_name TrackPreview
extends Control

## Top-down arcade preview drawn from RaceTrack samples. Presentation only.

var track: RaceTrack
var _min_xy: Vector2 = Vector2.ZERO
var _span: Vector2 = Vector2.ONE


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func setup(p_track: RaceTrack) -> void:
	track = p_track
	_compute_bounds()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.08, 0.10, 0.72), true)
	if track == null or track.total_length <= 0.0:
		return
	_compute_bounds()
	for lane in track.lane_count:
		_stroke_lane(lane, Color(0.55, 0.58, 0.62), 2.2)
	_stroke_tagged(true, Color(0.92, 0.86, 0.45), 3.4)
	_stroke_bumps()
	_stroke_banked()
	_draw_start_finish()
	_draw_outer_rails()


func _compute_bounds() -> void:
	if track == null:
		return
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
		s += 0.35
	var pad_world: float = track.half_width() + 0.8
	_min_xy = Vector2(min_x - pad_world, min_y - pad_world)
	_span = Vector2(maxf(max_x - min_x + pad_world * 2.0, 0.1), maxf(max_y - min_y + pad_world * 2.0, 0.1))


func _world_to_view(xy: Vector2) -> Vector2:
	var pad: float = 16.0
	var inner := Vector2(maxf(size.x - pad * 2.0, 8.0), maxf(size.y - pad * 2.0, 8.0))
	var scale: float = minf(inner.x / _span.x, inner.y / _span.y)
	var used := Vector2(_span.x * scale, _span.y * scale)
	var origin := Vector2(pad + (inner.x - used.x) * 0.5, pad + (inner.y - used.y) * 0.5)
	var nx: float = (xy.x - _min_xy.x) * scale
	var ny: float = used.y - (xy.y - _min_xy.y) * scale
	return origin + Vector2(nx, ny)


func _stroke_lane(lane: int, color: Color, width: float) -> void:
	var prev := Vector2.INF
	var s: float = 0.0
	while s <= track.total_length:
		var smp: TrackSample = track.sample_lane(minf(s, track.total_length), lane)
		var p: Vector2 = _world_to_view(Vector2(smp.position.x, smp.position.y))
		if prev != Vector2.INF:
			draw_line(prev, p, color, width, true)
		prev = p
		s += 0.22
	var close: TrackSample = track.sample_lane(0.0, lane)
	draw_line(prev, _world_to_view(Vector2(close.position.x, close.position.y)), color, width, true)


func _stroke_tagged(bridge: bool, color: Color, width: float) -> void:
	var prev := Vector2.INF
	var drawing := false
	var s: float = 0.0
	while s <= track.total_length:
		var smp: TrackSample = track.sample_lane(minf(s, track.total_length), track.overpass_lane)
		var match: bool = bridge and (smp.on_bridge or smp.on_ramp or smp.on_lane_changer)
		var p: Vector2 = _world_to_view(Vector2(smp.position.x, smp.position.y))
		if match:
			if drawing and prev != Vector2.INF:
				draw_line(prev, p, color, width, true)
			drawing = true
			prev = p
		else:
			drawing = false
			prev = Vector2.INF
		s += 0.16


func _stroke_bumps() -> void:
	var s: float = 0.0
	while s <= track.total_length:
		var smp: TrackSample = track.sample(minf(s, track.total_length))
		if smp.on_bump:
			var p: Vector2 = _world_to_view(Vector2(smp.position.x, smp.position.y))
			draw_circle(p, 3.4, Color(0.95, 0.72, 0.28, 0.95))
		s += 0.28


func _stroke_banked() -> void:
	var prev := Vector2.INF
	var drawing := false
	var s: float = 0.0
	while s <= track.total_length:
		var smp: TrackSample = track.sample(minf(s, track.total_length))
		var p: Vector2 = _world_to_view(Vector2(smp.position.x, smp.position.y))
		if smp.on_banked:
			if drawing and prev != Vector2.INF:
				draw_line(prev, p, Color(0.95, 0.42, 0.38), 4.0, true)
			drawing = true
			prev = p
		else:
			drawing = false
			prev = Vector2.INF
		s += 0.18


func _draw_start_finish() -> void:
	var smp: TrackSample = track.sample(0.0)
	var center: Vector2 = _world_to_view(Vector2(smp.position.x, smp.position.y))
	var left: TrackSample = track.sample_lane(0.0, 0)
	var right: TrackSample = track.sample_lane(0.0, track.lane_count - 1)
	var a: Vector2 = _world_to_view(Vector2(left.position.x, left.position.y))
	var b: Vector2 = _world_to_view(Vector2(right.position.x, right.position.y))
	draw_line(a, b, Color(0.96, 0.94, 0.86), 3.0, true)
	draw_circle(center, 4.0, Color(0.49, 0.86, 0.42))


func _draw_outer_rails() -> void:
	if track.lane_count <= 0:
		return
	_stroke_lane(0, Color(0.82, 0.84, 0.80, 0.55), 1.2)
	_stroke_lane(track.lane_count - 1, Color(0.82, 0.84, 0.80, 0.55), 1.2)
