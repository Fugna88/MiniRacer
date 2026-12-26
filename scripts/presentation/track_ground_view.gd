class_name TrackGroundView
extends Node2D

## Static ground lanes, infield and start line. Geometry is precomputed once.

var track: RaceTrack
var samples: Array[TrackSample] = []
var _lane_quads: Array[Dictionary] = []
var _infield_lobes: Array[PackedVector2Array] = []
var _start_line: PackedVector2Array = PackedVector2Array()
var _built: bool = false


func setup(p_track: RaceTrack, p_samples: Array[TrackSample]) -> void:
	track = p_track
	samples = p_samples
	_precompute()
	queue_redraw()


func _precompute() -> void:
	_lane_quads.clear()
	_infield_lobes.clear()
	_start_line = PackedVector2Array()
	if track == null or samples.size() < 2:
		_built = false
		return
	_infield_lobes.append(_lobe_points(Vector2(4.0, 3.8), 2.55))
	_infield_lobes.append(_lobe_points(Vector2(-4.0, -3.8), 2.55))
	for i in range(samples.size() - 1):
		var a: TrackSample = samples[i]
		var b: TrackSample = samples[i + 1]
		if a.position.z > 0.06 and b.position.z > 0.06:
			continue
		for lane in track.lane_count:
			_lane_quads.append(_lane_quad(a, b, lane))
	var smp: TrackSample = track.sample(0.0)
	var half: float = track.half_width()
	_start_line.append(IsoMath.world_to_iso(IsoMath.offset_point(smp.position, smp.tangent, half, 0.02)))
	_start_line.append(IsoMath.world_to_iso(IsoMath.offset_point(smp.position, smp.tangent, -half, 0.02)))
	_built = true


func _draw() -> void:
	if not _built:
		return
	for lobe in _infield_lobes:
		draw_colored_polygon(lobe, Color(0.17, 0.40, 0.23))
	for quad in _lane_quads:
		draw_colored_polygon(quad["pts"], quad["color"])
		draw_line(quad["a_l"], quad["b_l"], Color(0.95, 0.95, 0.92, 0.70), 2.0)
		draw_line(quad["a_r"], quad["b_r"], Color(0.95, 0.95, 0.92, 0.70), 2.0)
	if _start_line.size() >= 2:
		draw_line(_start_line[0], _start_line[1], Color(0.95, 0.95, 0.2), 3.0)


func _lane_quad(a: TrackSample, b: TrackSample, lane: int) -> Dictionary:
	var center: float = track.lane_center(lane)
	var half: float = track.lane_width * 0.5
	var a_l: Vector2 = IsoMath.world_to_iso(IsoMath.offset_point(a.position, a.tangent, center + half))
	var a_r: Vector2 = IsoMath.world_to_iso(IsoMath.offset_point(a.position, a.tangent, center - half))
	var b_l: Vector2 = IsoMath.world_to_iso(IsoMath.offset_point(b.position, b.tangent, center + half))
	var b_r: Vector2 = IsoMath.world_to_iso(IsoMath.offset_point(b.position, b.tangent, center - half))
	return {
		"pts": PackedVector2Array([a_l, a_r, b_r, b_l]),
		"color": TrackPaint.lane_surface_color(a, lane),
		"a_l": a_l,
		"b_l": b_l,
		"a_r": a_r,
		"b_r": b_r,
	}


func _lobe_points(center: Vector2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 28:
		var ang: float = TAU * float(i) / 28.0
		var p := Vector3(center.x + cos(ang) * radius, center.y + sin(ang) * radius * 0.92, 0.0)
		pts.append(IsoMath.world_to_iso(p))
	return pts
