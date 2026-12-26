class_name TrackPaint
extends RefCounted

## Shared isometric drawing helpers for the 4-lane Mini4WD circuit.


static func lane_surface_color(smp: TrackSample, lane: int) -> Color:
	var base := Color(0.30, 0.31, 0.34)
	if smp.color_tag == "blu" or (smp.on_curve and smp.heading > 0.4 and smp.heading < 2.8 and smp.position.y > 1.0):
		base = Color(0.16, 0.38, 0.72)
	elif smp.color_tag == "rosso" or (smp.on_curve and smp.position.y < -1.0):
		base = Color(0.72, 0.16, 0.18)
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
	var shade: float = 0.035 * float(lane)
	return Color(clampf(base.r + shade, 0.0, 1.0), clampf(base.g + shade, 0.0, 1.0), clampf(base.b + shade, 0.0, 1.0))


static func wall_color(smp: TrackSample, outer: bool) -> Color:
	if smp.color_tag == "blu" or (smp.on_curve and smp.position.y > 1.2):
		return Color(0.18, 0.42, 0.82) if outer else Color(0.22, 0.48, 0.86)
	if smp.color_tag == "rosso" or (smp.on_curve and smp.position.y < -1.2):
		return Color(0.78, 0.18, 0.20) if outer else Color(0.84, 0.24, 0.24)
	if smp.segment_type == "ponte" or smp.on_bridge or smp.on_ramp:
		return Color(0.90, 0.91, 0.93) if outer else Color(0.82, 0.84, 0.87)
	return Color(0.93, 0.93, 0.91) if outer else Color(0.78, 0.79, 0.80)


static func draw_lane_ribbon(canvas: CanvasItem, track: RaceTrack, a: TrackSample, b: TrackSample) -> void:
	for lane in track.lane_count:
		var center: float = track.lane_center(lane)
		var half: float = track.lane_width * 0.5
		var a_l: Vector2 = IsoMath.world_to_iso(IsoMath.offset_point(a.position, a.tangent, center + half))
		var a_r: Vector2 = IsoMath.world_to_iso(IsoMath.offset_point(a.position, a.tangent, center - half))
		var b_l: Vector2 = IsoMath.world_to_iso(IsoMath.offset_point(b.position, b.tangent, center + half))
		var b_r: Vector2 = IsoMath.world_to_iso(IsoMath.offset_point(b.position, b.tangent, center - half))
		canvas.draw_colored_polygon(PackedVector2Array([a_l, a_r, b_r, b_l]), lane_surface_color(a, lane))
		canvas.draw_line(a_l, b_l, Color(0.95, 0.95, 0.92, 0.70), 2.0)
		canvas.draw_line(a_r, b_r, Color(0.95, 0.95, 0.92, 0.70), 2.0)


static func wall_laterals(track: RaceTrack) -> Array[Dictionary]:
	var walls: Array[Dictionary] = []
	var outer_pos: float = track.lane_center(track.lane_count - 1) + track.lane_width * 0.5 + track.wall_thickness * 0.5
	var outer_neg: float = track.lane_center(0) - track.lane_width * 0.5 - track.wall_thickness * 0.5
	walls.append({"lateral": outer_pos, "outer": true})
	walls.append({"lateral": outer_neg, "outer": true})
	for i in range(track.lane_count - 1):
		var mid: float = (track.lane_center(i) + track.lane_center(i + 1)) * 0.5
		walls.append({"lateral": mid, "outer": false})
	return walls


static func draw_wall_crowns(canvas: CanvasItem, track: RaceTrack, samples: Array[TrackSample], elevated: bool) -> void:
	var h: float = wall_draw_height(track)
	for wall in wall_laterals(track):
		var lateral: float = float(wall["lateral"])
		var outer: bool = bool(wall["outer"])
		var prev: Vector2 = Vector2.INF
		for smp in samples:
			var is_elev: bool = smp.position.z > 0.05
			if elevated != is_elev:
				prev = Vector2.INF
				continue
			var top: Vector3 = IsoMath.offset_point(smp.position, smp.tangent, lateral)
			top.z += h
			var iso: Vector2 = IsoMath.world_to_iso(top)
			var color: Color = wall_color(smp, outer).lightened(0.16)
			if prev != Vector2.INF:
				canvas.draw_line(prev, iso, color, 3.2 if outer else 2.4)
			prev = iso


static func draw_walls(canvas: CanvasItem, track: RaceTrack, a: TrackSample, b: TrackSample) -> void:
	var h: float = wall_draw_height(track)
	# Keep spondine close to the logical gap so a Mini4WD-scale car still has lane clearance.
	var thick: float = wall_draw_thickness(track)
	for wall in wall_laterals(track):
		var lateral: float = float(wall["lateral"])
		var outer: bool = bool(wall["outer"])
		draw_wall_segment(canvas, a, b, lateral, thick, h, wall_color(a, outer))


static func wall_draw_thickness(track: RaceTrack) -> float:
	return maxf(track.wall_thickness, 0.07)


static func wall_draw_height(track: RaceTrack) -> float:
	# Visual spondine stay below the cabin so the near rail only covers wheels/side.
	return minf(track.wall_height, 0.085)


static func draw_bridge_volume(canvas: CanvasItem, track: RaceTrack, a: TrackSample, b: TrackSample) -> void:
	# Deck underside / fascia so the overpass reads as a solid elevated slab.
	var half: float = track.half_width()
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
	canvas.draw_colored_polygon(
		PackedVector2Array([
			IsoMath.world_to_iso(a_l),
			IsoMath.world_to_iso(a_lb),
			IsoMath.world_to_iso(b_lb),
			IsoMath.world_to_iso(b_l),
		]),
		Color(0.55, 0.57, 0.60)
	)
	canvas.draw_colored_polygon(
		PackedVector2Array([
			IsoMath.world_to_iso(a_r),
			IsoMath.world_to_iso(a_rb),
			IsoMath.world_to_iso(b_rb),
			IsoMath.world_to_iso(b_r),
		]),
		Color(0.48, 0.50, 0.54)
	)


static func draw_underpass_portal(canvas: CanvasItem, track: RaceTrack, a: TrackSample, b: TrackSample) -> void:
	# Dark opening under the deck so the lower 4-lane track reads as a sottopasso.
	var half: float = track.half_width() - 0.02
	var a_l := IsoMath.offset_point(Vector3(a.position.x, a.position.y, 0.02), a.tangent, half)
	var a_r := IsoMath.offset_point(Vector3(a.position.x, a.position.y, 0.02), a.tangent, -half)
	var b_l := IsoMath.offset_point(Vector3(b.position.x, b.position.y, 0.02), b.tangent, half)
	var b_r := IsoMath.offset_point(Vector3(b.position.x, b.position.y, 0.02), b.tangent, -half)
	canvas.draw_colored_polygon(
		PackedVector2Array([
			IsoMath.world_to_iso(a_l),
			IsoMath.world_to_iso(a_r),
			IsoMath.world_to_iso(b_r),
			IsoMath.world_to_iso(b_l),
		]),
		Color(0.05, 0.06, 0.07, 0.55)
	)
	# Near abutment: drop from deck edge toward the ground so the car disappears into the opening.
	var z_a: float = a.position.z
	var z_b: float = b.position.z
	for lateral in [half, -half]:
		var top_a: Vector3 = IsoMath.offset_point(a.position, a.tangent, lateral)
		var top_b: Vector3 = IsoMath.offset_point(b.position, b.tangent, lateral)
		var bot_a := Vector3(top_a.x, top_a.y, 0.08)
		var bot_b := Vector3(top_b.x, top_b.y, 0.08)
		canvas.draw_colored_polygon(
			PackedVector2Array([
				IsoMath.world_to_iso(bot_a),
				IsoMath.world_to_iso(bot_b),
				IsoMath.world_to_iso(Vector3(top_b.x, top_b.y, z_b - 0.12)),
				IsoMath.world_to_iso(Vector3(top_a.x, top_a.y, z_a - 0.12)),
			]),
			Color(0.42, 0.44, 0.47, 0.92)
		)


static func draw_bridge_shadow(canvas: CanvasItem, track: RaceTrack, a: TrackSample, b: TrackSample) -> void:
	var half: float = track.half_width() + 0.04
	var shift := Vector2(0.10, -0.08)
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
	canvas.draw_colored_polygon(
		PackedVector2Array([
			IsoMath.world_to_iso(a_l),
			IsoMath.world_to_iso(a_r),
			IsoMath.world_to_iso(b_r),
			IsoMath.world_to_iso(b_l),
		]),
		Color(0.02, 0.03, 0.04, 0.38)
	)


static func draw_pillar(canvas: CanvasItem, track: RaceTrack, smp: TrackSample) -> void:
	var half: float = track.half_width() - 0.04
	for lateral in [half, -half]:
		var top: Vector3 = IsoMath.offset_point(smp.position, smp.tangent, lateral)
		var bot := Vector3(top.x, top.y, 0.0)
		var iso_top: Vector2 = IsoMath.world_to_iso(top)
		var iso_bot: Vector2 = IsoMath.world_to_iso(bot)
		canvas.draw_line(iso_bot, iso_top, Color(0.62, 0.64, 0.67), 5.0)
		canvas.draw_circle(iso_bot, 3.2, Color(0.35, 0.36, 0.38))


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
	var a_out_t := Vector3(a_out.x, a_out.y, a_out.z + height)
	var a_in_t := Vector3(a_in.x, a_in.y, a_in.z + height)
	var b_out_t := Vector3(b_out.x, b_out.y, b_out.z + height)
	var b_in_t := Vector3(b_in.x, b_in.y, b_in.z + height)
	var iso_a_out: Vector2 = IsoMath.world_to_iso(a_out)
	var iso_b_out: Vector2 = IsoMath.world_to_iso(b_out)
	var iso_a_in: Vector2 = IsoMath.world_to_iso(a_in)
	var iso_b_in: Vector2 = IsoMath.world_to_iso(b_in)
	# Draw the camera-facing vertical face (larger screen Y) plus a clean top cap.
	var use_out: bool = (iso_a_out.y + iso_b_out.y) >= (iso_a_in.y + iso_b_in.y)
	var base_a: Vector3 = a_out if use_out else a_in
	var base_b: Vector3 = b_out if use_out else b_in
	var top_a: Vector3 = a_out_t if use_out else a_in_t
	var top_b: Vector3 = b_out_t if use_out else b_in_t
	canvas.draw_colored_polygon(
		PackedVector2Array([
			IsoMath.world_to_iso(base_a),
			IsoMath.world_to_iso(base_b),
			IsoMath.world_to_iso(top_b),
			IsoMath.world_to_iso(top_a),
		]),
		color.darkened(0.16)
	)
	canvas.draw_colored_polygon(
		PackedVector2Array([
			IsoMath.world_to_iso(a_out_t),
			IsoMath.world_to_iso(a_in_t),
			IsoMath.world_to_iso(b_in_t),
			IsoMath.world_to_iso(b_out_t),
		]),
		color.lightened(0.10)
	)
	canvas.draw_line(IsoMath.world_to_iso(a_out_t), IsoMath.world_to_iso(b_out_t), color.lightened(0.18), 2.4)
	canvas.draw_line(IsoMath.world_to_iso(a_in_t), IsoMath.world_to_iso(b_in_t), color.lightened(0.12), 2.0)
