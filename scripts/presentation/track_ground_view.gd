class_name TrackGroundView
extends Node2D

## Static ground lanes, oval infield, bumps and start line. Geometry is precomputed once.

var track: RaceTrack
var samples: Array[TrackSample] = []
var _lane_quads: Array[Dictionary] = []
var _bump_stripes: Array[PackedVector2Array] = []
var _infield: PackedVector2Array = PackedVector2Array()
var _start_line: PackedVector2Array = PackedVector2Array()
var _built: bool = false


func setup(p_track: RaceTrack, p_samples: Array[TrackSample]) -> void:
	track = p_track
	samples = p_samples
	_precompute()
	set_process(false)
	queue_redraw()


func _precompute() -> void:
	_lane_quads.clear()
	_bump_stripes.clear()
	_infield = PackedVector2Array()
	_start_line = PackedVector2Array()
	if track == null or samples.size() < 2:
		_built = false
		return
	_infield = _infield_polygon()
	for lane in track.lane_count:
		var lane_samples: Array[TrackSample] = track.sample_lane_polyline(lane, 0.10)
		for i in range(lane_samples.size() - 1):
			var a: TrackSample = lane_samples[i]
			var b: TrackSample = lane_samples[i + 1]
			if _skip_overpass_deck(a, b):
				continue
			_lane_quads.append(_lane_quad(a, b, lane))
			if a.on_bump:
				_bump_stripes.append(_bump_stripe(a, lane))
	_lane_quads.sort_custom(func(qa: Dictionary, qb: Dictionary) -> bool:
		return float(qa.get("depth", 0.0)) < float(qb.get("depth", 0.0))
	)
	var smp: TrackSample = track.sample(0.0)
	var inner: float = track.lane_center(0) + track.lane_width * 0.5 + track.wall_thickness
	var outer: float = track.lane_center(track.lane_count - 1) - track.lane_width * 0.5 - track.wall_thickness
	_start_line.append(IsoMath.world_to_iso(IsoMath.offset_point(smp.position, smp.tangent, inner, 0.02)))
	_start_line.append(IsoMath.world_to_iso(IsoMath.offset_point(smp.position, smp.tangent, outer, 0.02)))
	_built = true


func _skip_overpass_deck(a: TrackSample, b: TrackSample) -> bool:
	# Keep ramp feet stitched; hide only the high deck that the bridge layer redraws.
	var a_deck: bool = a.on_bridge and a.position.z >= track.bridge_height * 0.62
	var b_deck: bool = b.on_bridge and b.position.z >= track.bridge_height * 0.62
	return a_deck or b_deck


func _draw() -> void:
	if not _built:
		return
	if _infield.size() >= 3:
		draw_colored_polygon(_infield, Color(0.17, 0.40, 0.23))
	for quad in _lane_quads:
		var pts: PackedVector2Array = quad["pts"]
		TrackPaint.draw_quad_tris(self, pts, quad["color"])
		draw_line(quad["a_l"], quad["b_l"], Color(0.95, 0.95, 0.92, 0.70), 1.35)
		draw_line(quad["a_r"], quad["b_r"], Color(0.95, 0.95, 0.92, 0.70), 1.35)
	for stripe in _bump_stripes:
		if stripe.size() >= 2:
			draw_line(stripe[0], stripe[1], Color(0.95, 0.86, 0.28, 0.88), 2.0)
	if _start_line.size() >= 2:
		draw_line(_start_line[0], _start_line[1], Color(0.95, 0.95, 0.2), 2.4)


func _lane_quad(a: TrackSample, b: TrackSample, lane: int) -> Dictionary:
	var a_l_w: Vector3 = track.lane_edge_point(a.s, lane, 1.0)
	var a_r_w: Vector3 = track.lane_edge_point(a.s, lane, -1.0)
	var b_l_w: Vector3 = track.lane_edge_point(b.s, lane, 1.0)
	var b_r_w: Vector3 = track.lane_edge_point(b.s, lane, -1.0)
	var a_l: Vector2 = IsoMath.world_to_iso(a_l_w)
	var a_r: Vector2 = IsoMath.world_to_iso(a_r_w)
	var b_l: Vector2 = IsoMath.world_to_iso(b_l_w)
	var b_r: Vector2 = IsoMath.world_to_iso(b_r_w)
	var depth: float = (a_l.y + a_r.y + b_l.y + b_r.y) * 0.25
	var z_avg: float = (a_l_w.z + a_r_w.z + b_l_w.z + b_r_w.z) * 0.25
	return {
		"pts": PackedVector2Array([a_l, a_r, b_r, b_l]),
		"color": TrackPaint.lane_surface_color(a, lane),
		"a_l": a_l,
		"b_l": b_l,
		"a_r": a_r,
		"b_r": b_r,
		"depth": depth + z_avg * 8.0,
	}


func _bump_stripe(a: TrackSample, lane: int) -> PackedVector2Array:
	var half: float = track.lane_width * 0.42
	var left: Vector2 = IsoMath.world_to_iso(IsoMath.offset_point(a.position, a.tangent, half))
	var right: Vector2 = IsoMath.world_to_iso(IsoMath.offset_point(a.position, a.tangent, -half))
	var _lane: int = lane
	return PackedVector2Array([left, right])


func _infield_polygon() -> PackedVector2Array:
	var pts := PackedVector2Array()
	var inner_lat: float = track.lane_center(0) + track.lane_width * 0.5 + track.wall_thickness + 0.04
	var s: float = 0.0
	while s < track.total_length:
		var smp: TrackSample = track.sample(s)
		var edge: Vector3 = IsoMath.offset_point(smp.position, smp.tangent, inner_lat, 0.0)
		pts.append(IsoMath.world_to_iso(edge))
		s += 0.22
	return pts
