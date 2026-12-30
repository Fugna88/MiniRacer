class_name TrackPaint
extends RefCounted

## Shared isometric drawing helpers for the 4-lane Mini4WD circuit.


static func lane_surface_color(smp: TrackSample, lane: int) -> Color:
	var base := Color(0.30, 0.31, 0.34)
	if smp.color_tag == "blu" or (smp.on_curve and not smp.on_banked):
		base = Color(0.16, 0.38, 0.72)
	elif smp.color_tag == "rosso" or smp.on_banked:
		base = Color(0.72, 0.16, 0.18)
	elif smp.on_bump:
		base = Color(0.46, 0.42, 0.28)
	elif smp.on_lane_changer:
		base = Color(0.62, 0.70, 0.78)
	elif smp.segment_type == "ponte" or smp.on_bridge:
		base = Color(0.78, 0.80, 0.84)
	elif smp.on_ramp:
		base = Color(0.70, 0.72, 0.76)
	elif smp.on_underpass:
		base = Color(0.24, 0.25, 0.28)
	elif smp.on_curve:
		base = Color(0.34, 0.35, 0.40)
	if smp.on_banked:
		# Inner-to-outer shading: outer lane reads higher and brighter.
		var lift: float = 0.045 * float(lane)
		base = Color(
			clampf(base.r + lift, 0.0, 1.0),
			clampf(base.g + lift * 0.55, 0.0, 1.0),
			clampf(base.b + lift * 0.35, 0.0, 1.0)
		)
	var shade: float = 0.035 * float(lane)
	return Color(clampf(base.r + shade, 0.0, 1.0), clampf(base.g + shade, 0.0, 1.0), clampf(base.b + shade, 0.0, 1.0))


static func wall_color(smp: TrackSample, outer: bool) -> Color:
	if smp.color_tag == "blu" or (smp.on_curve and not smp.on_banked):
		return Color(0.18, 0.42, 0.82) if outer else Color(0.22, 0.48, 0.86)
	if smp.color_tag == "rosso" or smp.on_banked:
		return Color(0.78, 0.18, 0.20) if outer else Color(0.84, 0.24, 0.24)
	if smp.segment_type == "ponte" or smp.on_bridge or smp.on_ramp:
		return Color(0.90, 0.91, 0.93) if outer else Color(0.82, 0.84, 0.87)
	if smp.on_bump:
		return Color(0.86, 0.78, 0.42) if outer else Color(0.74, 0.68, 0.38)
	return Color(0.93, 0.93, 0.91) if outer else Color(0.78, 0.79, 0.80)


static func wall_laterals(track: RaceTrack) -> Array[Dictionary]:
	var walls: Array[Dictionary] = []
	var inner_edge: float = track.lane_center(0) + track.lane_width * 0.5 + track.wall_thickness * 0.5
	var outer_edge: float = track.lane_center(track.lane_count - 1) - track.lane_width * 0.5 - track.wall_thickness * 0.5
	walls.append({"lateral": inner_edge, "outer": true, "lane": 0, "side": 1.0})
	walls.append({"lateral": outer_edge, "outer": true, "lane": track.lane_count - 1, "side": -1.0})
	for i in range(track.lane_count - 1):
		var mid: float = (track.lane_center(i) + track.lane_center(i + 1)) * 0.5
		walls.append({"lateral": mid, "outer": false, "lane": i, "side": -1.0})
	return walls


static func _can_fill(pts: PackedVector2Array) -> bool:
	if pts.size() < 3:
		return false
	return not Geometry2D.triangulate_polygon(pts).is_empty()


static func wall_draw_thickness(_track: RaceTrack) -> float:
	# Visual Mini4WD rails stay slender; physics thickness lives in sim/.
	return 0.028


static func wall_draw_height(track: RaceTrack) -> float:
	return minf(track.wall_height, 0.085)


static func banked_wall_height(track: RaceTrack, smp: TrackSample, outer: bool) -> float:
	var h: float = wall_draw_height(track)
	if smp.on_banked and outer:
		return h + 0.045
	if smp.on_banked:
		return h + 0.018
	return h


static func draw_wall_segment(
	canvas: CanvasItem,
	a: TrackSample,
	b: TrackSample,
	lateral: float,
	thick: float,
	height: float,
	color: Color
) -> void:
	var a_out: Vector3 = IsoMath.offset_point(a.position, a.tangent, lateral + thick * 0.5)
	var a_in: Vector3 = IsoMath.offset_point(a.position, a.tangent, lateral - thick * 0.5)
	var b_out: Vector3 = IsoMath.offset_point(b.position, b.tangent, lateral + thick * 0.5)
	var b_in: Vector3 = IsoMath.offset_point(b.position, b.tangent, lateral - thick * 0.5)
	# Keep wall feet stitched to banked / ramped lane edges.
	var a_out_t := Vector3(a_out.x, a_out.y, a_out.z + height)
	var a_in_t := Vector3(a_in.x, a_in.y, a_in.z + height)
	var b_out_t := Vector3(b_out.x, b_out.y, b_out.z + height)
	var b_in_t := Vector3(b_in.x, b_in.y, b_in.z + height)
	var iso_a_out: Vector2 = IsoMath.world_to_iso(a_out)
	var iso_b_out: Vector2 = IsoMath.world_to_iso(b_out)
	var iso_a_in: Vector2 = IsoMath.world_to_iso(a_in)
	var iso_b_in: Vector2 = IsoMath.world_to_iso(b_in)
	if iso_a_out.distance_squared_to(iso_b_out) < 0.04 or iso_a_in.distance_squared_to(iso_b_in) < 0.04:
		return
	var use_out: bool = (iso_a_out.y + iso_b_out.y) >= (iso_a_in.y + iso_b_in.y)
	var base_a: Vector3 = a_out if use_out else a_in
	var base_b: Vector3 = b_out if use_out else b_in
	var top_a: Vector3 = a_out_t if use_out else a_in_t
	var top_b: Vector3 = b_out_t if use_out else b_in_t
	var face := PackedVector2Array([
		IsoMath.world_to_iso(base_a),
		IsoMath.world_to_iso(base_b),
		IsoMath.world_to_iso(top_b),
		IsoMath.world_to_iso(top_a),
	])
	var cap := PackedVector2Array([
		IsoMath.world_to_iso(a_out_t),
		IsoMath.world_to_iso(a_in_t),
		IsoMath.world_to_iso(b_in_t),
		IsoMath.world_to_iso(b_out_t),
	])
	_draw_quad_tris(canvas, face, color.darkened(0.16))
	_draw_quad_tris(canvas, cap, color.lightened(0.10))
	canvas.draw_line(IsoMath.world_to_iso(a_out_t), IsoMath.world_to_iso(b_out_t), color.lightened(0.18), 1.15)
	canvas.draw_line(IsoMath.world_to_iso(a_in_t), IsoMath.world_to_iso(b_in_t), color.lightened(0.12), 0.95)


static func wall_point(track: RaceTrack, smp: TrackSample, lateral_from_lane: float, extra_z: float = 0.0) -> Vector3:
	var left: Vector2 = IsoMath.left_normal(smp.tangent)
	var z: float = smp.position.z
	if track != null:
		z = track.lane_height_at(smp.s, smp.lane, smp.lateral + lateral_from_lane)
	return Vector3(
		smp.position.x + left.x * lateral_from_lane,
		smp.position.y + left.y * lateral_from_lane,
		z + extra_z
	)


static func ground_rail_laterals(track: RaceTrack) -> Array[Dictionary]:
	## Fixed track-edge laterals. Lane centers shift in the changer; rails must not.
	var walls: Array[Dictionary] = []
	if track == null:
		return walls
	var half: float = track.lane_width * 0.5 + track.wall_thickness * 0.5
	var inner_edge: float = track.lane_center(0) + half
	var outer_edge: float = track.lane_center(track.lane_count - 1) - half
	walls.append({"lateral": inner_edge, "outer": true, "lane": 0})
	walls.append({"lateral": outer_edge, "outer": true, "lane": track.lane_count - 1})
	for i in range(track.lane_count - 1):
		var mid: float = (track.lane_center(i) + track.lane_center(i + 1)) * 0.5
		walls.append({"lateral": mid, "outer": false, "lane": i})
	return walls


static func centerline_rail_point(track: RaceTrack, s: float, lateral: float, extra_z: float = 0.0, elevated: bool = false) -> Vector3:
	## Place a rail on the centerline normal so ramps keep a straight edge.
	var smp: TrackSample = track.sample(s)
	var left: Vector2 = IsoMath.left_normal(smp.tangent)
	var z: float = 0.0
	if elevated:
		var over_lat: float = track.lane_lateral_at(s, track.overpass_lane)
		z = track.lane_height_at(s, track.overpass_lane, over_lat)
	else:
		# Ground / banked height only: never lift outer rails onto the overpass deck.
		var ground: Vector3 = track.world_position(s, lateral)
		z = ground.z
	return Vector3(
		smp.position.x + left.x * lateral,
		smp.position.y + left.y * lateral,
		z + extra_z
	)


static func overpass_rail_laterals(track: RaceTrack, s: float) -> Array[float]:
	var half: float = track.lane_width * 0.5 + track.wall_thickness * 0.5
	var mid: float = track.lane_lateral_at(s, track.overpass_lane)
	return [mid + half, mid - half]


static func draw_quad_tris(canvas: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	_draw_quad_tris(canvas, pts, color)


static func _draw_quad_tris(canvas: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	if pts.size() < 3:
		return
	if pts.size() == 4:
		_draw_tri_if_valid(canvas, PackedVector2Array([pts[0], pts[1], pts[2]]), color)
		_draw_tri_if_valid(canvas, PackedVector2Array([pts[0], pts[2], pts[3]]), color)
		return
	if _can_fill(pts):
		canvas.draw_colored_polygon(pts, color)


static func _draw_tri_if_valid(canvas: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	if pts.size() < 3:
		return
	var area: float = absf((pts[1] - pts[0]).cross(pts[2] - pts[0]))
	if area < 0.35:
		return
	if Geometry2D.triangulate_polygon(pts).is_empty():
		return
	canvas.draw_colored_polygon(pts, color)
