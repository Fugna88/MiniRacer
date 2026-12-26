class_name TrackBridgeView
extends Node2D

## Diagonal overpass for the inner-lane changer, plus shadow. Walls are separate z-sorted chunks.

var track: RaceTrack
var samples: Array[TrackSample] = []
var shadow_pass: bool = false
var _shadow_quads: Array[PackedVector2Array] = []
var _deck_quads: Array[Dictionary] = []
var _volume_quads: Array[Dictionary] = []
var _portal_quads: Array[PackedVector2Array] = []
var _abutment_quads: Array[PackedVector2Array] = []
var _pillars: Array[Dictionary] = []
var _built: bool = false
var _lane_samples: Array[TrackSample] = []


func setup(p_track: RaceTrack, p_samples: Array[TrackSample], p_shadow_pass: bool) -> void:
	track = p_track
	samples = p_samples
	shadow_pass = p_shadow_pass
	_precompute()
	queue_redraw()


func _precompute() -> void:
	_shadow_quads.clear()
	_deck_quads.clear()
	_volume_quads.clear()
	_portal_quads.clear()
	_abutment_quads.clear()
	_pillars.clear()
	_lane_samples.clear()
	if track == null:
		_built = false
		return
	_lane_samples = track.sample_lane_polyline(track.overpass_lane, 0.10)
	if _lane_samples.size() < 2:
		_built = false
		return
	if shadow_pass:
		_precompute_shadows()
	else:
		_precompute_bridge()
	_built = true


func _precompute_shadows() -> void:
	var half: float = track.lane_width * 0.5 + 0.08
	var shift := Vector2(0.10, -0.08)
	for i in range(_lane_samples.size() - 1):
		var a: TrackSample = _lane_samples[i]
		var b: TrackSample = _lane_samples[i + 1]
		if a.position.z < 0.16 and b.position.z < 0.16:
			continue
		var a_l := IsoMath.offset_point(Vector3(a.position.x, a.position.y, 0.0), a.tangent, half)
		var a_r := IsoMath.offset_point(Vector3(a.position.x, a.position.y, 0.0), a.tangent, -half)
		var b_l := IsoMath.offset_point(Vector3(b.position.x, b.position.y, 0.0), b.tangent, half)
		var b_r := IsoMath.offset_point(Vector3(b.position.x, b.position.y, 0.0), b.tangent, -half)
		a_l.x += shift.x
		a_l.y += shift.y
		a_r.x += shift.x
		a_r.y += shift.y
		b_l.x += shift.x
		b_l.y += shift.y
		b_r.x += shift.x
		b_r.y += shift.y
		_shadow_quads.append(PackedVector2Array([
			IsoMath.world_to_iso(a_l),
			IsoMath.world_to_iso(a_r),
			IsoMath.world_to_iso(b_r),
			IsoMath.world_to_iso(b_l),
		]))


func _precompute_bridge() -> void:
	var drew_pillar := false
	var last_bridge: TrackSample = null
	for i in range(_lane_samples.size() - 1):
		var a: TrackSample = _lane_samples[i]
		var b: TrackSample = _lane_samples[i + 1]
		if a.position.z < 0.04 and b.position.z < 0.04:
			continue
		_volume_quads.append_array(_volume_for(a, b))
		if a.position.z >= track.bridge_height * 0.72:
			_portal_quads.append(_portal_opening(a, b))
			_abutment_quads.append_array(_portal_abutments(a, b))
		_deck_quads.append(_lane_quad(a, b, track.overpass_lane))
		if not drew_pillar and a.on_bridge:
			_pillars.append_array(_pillar_lines(a))
			drew_pillar = true
		if a.on_bridge:
			last_bridge = a
	if last_bridge != null:
		_pillars.append_array(_pillar_lines(last_bridge))


func _draw() -> void:
	if not _built:
		return
	if shadow_pass:
		for quad in _shadow_quads:
			if _can_fill(quad):
				draw_colored_polygon(quad, Color(0.02, 0.03, 0.04, 0.38))
		return
	for item in _volume_quads:
		if _can_fill(item["pts"]):
			draw_colored_polygon(item["pts"], item["color"])
	for quad in _portal_quads:
		if _can_fill(quad):
			draw_colored_polygon(quad, Color(0.05, 0.06, 0.07, 0.55))
	for quad in _abutment_quads:
		if _can_fill(quad):
			draw_colored_polygon(quad, Color(0.42, 0.44, 0.47, 0.92))
	for quad in _deck_quads:
		if _can_fill(quad["pts"]):
			draw_colored_polygon(quad["pts"], quad["color"])
		draw_line(quad["a_l"], quad["b_l"], Color(0.95, 0.95, 0.92, 0.70), 2.0)
		draw_line(quad["a_r"], quad["b_r"], Color(0.95, 0.95, 0.92, 0.70), 2.0)
	for pillar in _pillars:
		draw_line(pillar["bot"], pillar["top"], Color(0.62, 0.64, 0.67), 5.0)
		draw_circle(pillar["bot"], 3.2, Color(0.35, 0.36, 0.38))


func occlusion_polygon() -> PackedVector2Array:
	var poly := PackedVector2Array()
	if track == null:
		return poly
	var left_pts: Array[Vector2] = []
	var right_pts: Array[Vector2] = []
	var half: float = track.lane_width * 0.5 + 0.16
	for smp in _lane_samples:
		if smp.position.z < track.bridge_height * 0.42:
			continue
		var ground := Vector3(smp.position.x, smp.position.y, 0.0)
		left_pts.append(IsoMath.world_to_iso(IsoMath.offset_point(ground, smp.tangent, half)))
		right_pts.append(IsoMath.world_to_iso(IsoMath.offset_point(ground, smp.tangent, -half)))
	for p in left_pts:
		poly.append(p)
	for i in range(right_pts.size() - 1, -1, -1):
		poly.append(right_pts[i])
	return poly


func _can_fill(pts: PackedVector2Array) -> bool:
	if pts.size() < 3:
		return false
	return not Geometry2D.triangulate_polygon(pts).is_empty()


func _lane_quad(a: TrackSample, b: TrackSample, lane: int) -> Dictionary:
	var a_l: Vector2 = IsoMath.world_to_iso(track.lane_edge_point(a.s, lane, 1.0))
	var a_r: Vector2 = IsoMath.world_to_iso(track.lane_edge_point(a.s, lane, -1.0))
	var b_l: Vector2 = IsoMath.world_to_iso(track.lane_edge_point(b.s, lane, 1.0))
	var b_r: Vector2 = IsoMath.world_to_iso(track.lane_edge_point(b.s, lane, -1.0))
	return {
		"pts": PackedVector2Array([a_l, a_r, b_r, b_l]),
		"color": TrackPaint.lane_surface_color(a, lane),
		"a_l": a_l,
		"b_l": b_l,
		"a_r": a_r,
		"b_r": b_r,
	}


func _volume_for(a: TrackSample, b: TrackSample) -> Array[Dictionary]:
	var half: float = track.lane_width * 0.5 + track.wall_thickness
	var z_top_a: float = a.position.z
	var z_top_b: float = b.position.z
	var thick: float = 0.14
	var a_l := IsoMath.offset_point(a.position, a.tangent, half)
	var a_r := IsoMath.offset_point(a.position, a.tangent, -half)
	var b_l := IsoMath.offset_point(b.position, b.tangent, half)
	var b_r := IsoMath.offset_point(b.position, b.tangent, -half)
	var a_lb := Vector3(a_l.x, a_l.y, z_top_a - thick)
	var a_rb := Vector3(a_r.x, a_r.y, z_top_a - thick)
	var b_lb := Vector3(b_l.x, b_l.y, z_top_b - thick)
	var b_rb := Vector3(b_r.x, b_r.y, z_top_b - thick)
	var out: Array[Dictionary] = []
	out.append({
		"pts": PackedVector2Array([
			IsoMath.world_to_iso(a_l),
			IsoMath.world_to_iso(a_lb),
			IsoMath.world_to_iso(b_lb),
			IsoMath.world_to_iso(b_l),
		]),
		"color": Color(0.55, 0.57, 0.60),
	})
	out.append({
		"pts": PackedVector2Array([
			IsoMath.world_to_iso(a_r),
			IsoMath.world_to_iso(a_rb),
			IsoMath.world_to_iso(b_rb),
			IsoMath.world_to_iso(b_r),
		]),
		"color": Color(0.48, 0.50, 0.54),
	})
	out.append({
		"pts": PackedVector2Array([
			IsoMath.world_to_iso(a_lb),
			IsoMath.world_to_iso(a_rb),
			IsoMath.world_to_iso(b_rb),
			IsoMath.world_to_iso(b_lb),
		]),
		"color": Color(0.36, 0.38, 0.41),
	})
	return out


func _portal_opening(a: TrackSample, b: TrackSample) -> PackedVector2Array:
	var half: float = track.half_width() - 0.02
	var base_a: TrackSample = track.sample(a.s)
	var base_b: TrackSample = track.sample(b.s)
	var a_l := IsoMath.offset_point(Vector3(base_a.position.x, base_a.position.y, 0.02), base_a.tangent, half)
	var a_r := IsoMath.offset_point(Vector3(base_a.position.x, base_a.position.y, 0.02), base_a.tangent, -half)
	var b_l := IsoMath.offset_point(Vector3(base_b.position.x, base_b.position.y, 0.02), base_b.tangent, half)
	var b_r := IsoMath.offset_point(Vector3(base_b.position.x, base_b.position.y, 0.02), base_b.tangent, -half)
	return PackedVector2Array([
		IsoMath.world_to_iso(a_l),
		IsoMath.world_to_iso(a_r),
		IsoMath.world_to_iso(b_r),
		IsoMath.world_to_iso(b_l),
	])


func _portal_abutments(a: TrackSample, b: TrackSample) -> Array[PackedVector2Array]:
	var half: float = track.lane_width * 0.5 + 0.04
	var z_a: float = a.position.z
	var z_b: float = b.position.z
	var out: Array[PackedVector2Array] = []
	for lateral in [half, -half]:
		var top_a: Vector3 = IsoMath.offset_point(a.position, a.tangent, lateral)
		var top_b: Vector3 = IsoMath.offset_point(b.position, b.tangent, lateral)
		var bot_a := Vector3(top_a.x, top_a.y, 0.08)
		var bot_b := Vector3(top_b.x, top_b.y, 0.08)
		out.append(PackedVector2Array([
			IsoMath.world_to_iso(bot_a),
			IsoMath.world_to_iso(bot_b),
			IsoMath.world_to_iso(Vector3(top_b.x, top_b.y, z_b - 0.10)),
			IsoMath.world_to_iso(Vector3(top_a.x, top_a.y, z_a - 0.10)),
		]))
	return out


func _pillar_lines(smp: TrackSample) -> Array[Dictionary]:
	var half: float = track.lane_width * 0.5
	var out: Array[Dictionary] = []
	for lateral in [half, -half]:
		var top: Vector3 = IsoMath.offset_point(smp.position, smp.tangent, lateral)
		var bot := Vector3(top.x, top.y, 0.0)
		out.append({
			"top": IsoMath.world_to_iso(top),
			"bot": IsoMath.world_to_iso(bot),
		})
	return out
