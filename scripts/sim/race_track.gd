class_name RaceTrack
extends RefCounted

## Logical closed-loop 4-lane track in 3D (x, y ground, z elevation).
## Geometry is fully data-driven: oval segments, lane changer, bumps and banking
## come from JSON presets. Presentation projects these coordinates.

var id: String = ""
var display_name: String = ""
var lane_count: int = 4
var lane_width: float = 0.42
var wall_thickness: float = 0.05
var wall_height: float = 0.22
var bridge_height: float = 0.38
var player_lane: int = 1
var inner_lane: int = 0
var laps: int = 3
var sectors_per_lap: int = 4
var total_length: float = 0.0
var start_pos: Vector2 = Vector2.ZERO
var start_heading: float = 0.0
var segments: Array[Dictionary] = []
var crossover_xy: Vector2 = Vector2.ZERO
var has_crossover: bool = false
var lane_changer_s0: float = 0.0
var lane_changer_s1: float = 0.0
var climb_crest_s: float = 0.0
var descent_crest_s: float = 0.0
var max_ramp_slope: float = 0.0
var overpass_lane: int = 0
var changer_ramp: float = 2.55
var changer_bridge_u0: float = 0.28
var changer_bridge_u1: float = 0.72
var lane_map: Array[int] = [3, 0, 1, 2]
var bumps: Array[Dictionary] = []
var bump_crest_s: Array[float] = []
var banked_curve_s0: float = 0.0
var banked_curve_s1: float = 0.0
var flat_curve_s0: float = 0.0
var flat_curve_s1: float = 0.0
var banked_ranges: Array[Vector2] = []


static func from_dict(data: Dictionary) -> RaceTrack:
	var track := RaceTrack.new()
	track.id = str(data.get("id", "circuito_4corsie"))
	track.display_name = str(data.get("nome", track.id))
	track.lane_count = int(data.get("corsie", 4))
	track.lane_width = float(data.get("larghezza_corsia", 0.42))
	track.wall_thickness = float(data.get("spessore_spondina", 0.05))
	track.wall_height = float(data.get("altezza_spondina", 0.22))
	track.bridge_height = float(data.get("altezza_ponte", 0.38))
	track.player_lane = int(data.get("corsia_giocatore", 1))
	track.inner_lane = int(data.get("corsia_interna", 0))
	track.laps = int(data.get("giri", 3))
	track.sectors_per_lap = int(data.get("settori_per_giro", 4))
	var origin: Variant = data.get("origine", [0.0, 0.0])
	if typeof(origin) == TYPE_ARRAY and (origin as Array).size() >= 2:
		track.start_pos = Vector2(float(origin[0]), float(origin[1]))
	track.start_heading = float(data.get("heading_iniziale", 0.0))
	track._read_lane_map(data.get("cambio_corsia_mappa", [3, 0, 1, 2]))
	track._build(data.get("segmenti", []))
	track._locate_features()
	track._detect_crossover()
	return track


func total_width() -> float:
	return float(lane_count) * lane_width + float(lane_count + 1) * wall_thickness


func half_width() -> float:
	return total_width() * 0.5


func lane_pitch() -> float:
	return lane_width + wall_thickness


func lane_center(lane: int) -> float:
	# Lane 0 is the inner lane (positive left-normal on a CCW oval).
	var clamped: int = clampi(lane, 0, maxi(lane_count - 1, 0))
	var mid: float = float(lane_count - 1) * 0.5
	return (mid - float(clamped)) * lane_pitch()


func lane_half_usable() -> float:
	return maxf(lane_width * 0.5 - 0.03, 0.08)


func next_lane(lane: int) -> int:
	if lane_count <= 0:
		return 0
	var clamped: int = clampi(lane, 0, lane_count - 1)
	if clamped < lane_map.size():
		return clampi(lane_map[clamped], 0, lane_count - 1)
	if clamped == inner_lane:
		return lane_count - 1
	return clamped - 1


func wrap_s(s: float) -> float:
	if total_length <= 0.0:
		return 0.0
	var wrapped: float = fmod(s, total_length)
	if wrapped < 0.0:
		wrapped += total_length
	return wrapped


func height_at(s: float) -> float:
	return sample(s).position.z


func slope_at(s: float) -> float:
	return sample(s).slope


func sample(s: float) -> TrackSample:
	return _sample_centerline(s)


func sample_lane(s: float, lane: int) -> TrackSample:
	var wrapped: float = wrap_s(s)
	var base: TrackSample = _sample_centerline(wrapped)
	var clamped: int = clampi(lane, 0, maxi(lane_count - 1, 0))
	var lat: float = lane_lateral_at(wrapped, clamped)
	var z: float = lane_height_at(wrapped, clamped, lat)
	var ahead: float = wrap_s(wrapped + 0.06)
	var lat_ahead: float = lane_lateral_at(ahead, clamped)
	var z_ahead: float = lane_height_at(ahead, clamped, lat_ahead)
	var behind: float = wrap_s(wrapped - 0.06)
	var lat_behind: float = lane_lateral_at(behind, clamped)
	var z_behind: float = lane_height_at(behind, clamped, lat_behind)
	var p0: Vector3 = _offset_center(base, lat, z)
	var base_ahead: TrackSample = _sample_centerline(ahead)
	var p1: Vector3 = _offset_center(base_ahead, lat_ahead, z_ahead)
	var delta := Vector2(p1.x - p0.x, p1.y - p0.y)
	var out := TrackSample.new()
	out.s = wrapped
	out.lane = clamped
	out.lateral = lat
	out.position = p0
	out.segment_type = base.segment_type
	out.color_tag = base.color_tag
	out.bank = base.bank
	out.on_curve = base.on_curve
	out.on_banked = base.on_banked
	out.on_bump = base.on_bump
	out.on_lane_changer = base.on_lane_changer
	out.curvature = base.curvature
	if delta.length_squared() > 0.000001:
		out.tangent = delta.normalized()
		out.heading = out.tangent.angle()
	else:
		out.tangent = base.tangent
		out.heading = base.heading
	var ds: float = 0.12
	out.slope = (z_ahead - z_behind) / ds
	out.vertical_curvature = (z_ahead - 2.0 * z + z_behind) / (0.06 * 0.06)
	var on_overpass: bool = _lane_uses_overpass(wrapped, clamped)
	out.on_ramp = on_overpass and z > 0.04 and z < bridge_height * 0.92
	out.on_bridge = on_overpass and z >= bridge_height * 0.55
	out.ramp_crest = on_overpass and out.vertical_curvature < -0.035 and absf(out.slope) <= 0.08
	if base.on_bump and out.vertical_curvature < -0.04:
		out.ramp_crest = true
	out.level = 1 if out.position.z >= bridge_height * 0.45 else 0
	out.on_underpass = base.on_lane_changer and not on_overpass
	return out


func lane_lateral_at(s: float, lane: int) -> float:
	var wrapped: float = wrap_s(s)
	var from_c: float = lane_center(lane)
	if not _in_lane_changer(wrapped):
		return from_c
	var to_c: float = lane_center(next_lane(lane))
	var u: float = _changer_u(wrapped)
	var shift: float = _smooth01(u)
	return lerpf(from_c, to_c, shift)


func lane_height_at(s: float, lane: int, lateral: float = INF) -> float:
	var wrapped: float = wrap_s(s)
	var lat: float = lateral if lateral != INF else lane_lateral_at(wrapped, lane)
	var z: float = _bump_height(wrapped)
	z += _bank_height(wrapped, lat)
	if _lane_uses_overpass(wrapped, lane):
		z = maxf(z, _overpass_height(wrapped))
	return z


func world_position(s: float, lateral: float) -> Vector3:
	var smp: TrackSample = _sample_centerline(s)
	var z: float = smp.position.z + _bank_height(smp.s, lateral)
	return _offset_center(smp, lateral, z)


func lane_edge_point(s: float, lane: int, side: float, extra_z: float = 0.0) -> Vector3:
	var wrapped: float = wrap_s(s)
	var lat: float = lane_lateral_at(wrapped, lane) + side * lane_width * 0.5
	var z: float = lane_height_at(wrapped, lane, lat) + extra_z
	var smp: TrackSample = _sample_centerline(wrapped)
	return _offset_center(smp, lat, z)


func car_world_position(s: float, lane: int, lateral: float) -> Vector3:
	var wrapped: float = wrap_s(s)
	var z: float = lane_height_at(wrapped, lane, lateral)
	var smp: TrackSample = _sample_centerline(wrapped)
	return _offset_center(smp, lateral, z)


func car_surface_sample(s: float, lane: int, lateral: float) -> TrackSample:
	var lane_smp: TrackSample = sample_lane(s, lane)
	var wrapped: float = wrap_s(s)
	var z: float = lane_height_at(wrapped, lane, lateral)
	var base: TrackSample = _sample_centerline(wrapped)
	lane_smp.position = _offset_center(base, lateral, z)
	lane_smp.lateral = lateral
	return lane_smp


func project_xy(xy: Vector2, s_hint: float, search_back: float = 0.8, search_ahead: float = 10.0) -> Dictionary:
	var best_s: float = wrap_s(s_hint)
	var best_d: float = INF
	var step: float = 0.08
	var s: float = s_hint - search_back
	var end_s: float = s_hint + search_ahead
	while s <= end_s:
		var smp: TrackSample = _sample_centerline(s)
		var d: float = Vector2(smp.position.x, smp.position.y).distance_squared_to(xy)
		if d < best_d:
			best_d = d
			best_s = smp.s
		s += step
	var refine: float = best_s - 0.10
	var refine_end: float = best_s + 0.10
	while refine <= refine_end:
		var smp_r: TrackSample = _sample_centerline(refine)
		var d_r: float = Vector2(smp_r.position.x, smp_r.position.y).distance_squared_to(xy)
		if d_r < best_d:
			best_d = d_r
			best_s = smp_r.s
		refine += 0.02
	var landed: TrackSample = _sample_centerline(best_s)
	var left := Vector2(-landed.tangent.y, landed.tangent.x)
	var lateral: float = (xy - Vector2(landed.position.x, landed.position.y)).dot(left)
	return {
		"s": best_s,
		"lateral": lateral,
		"sample": landed,
		"distance": sqrt(best_d),
	}


func sample_polyline(step: float) -> Array[TrackSample]:
	var points: Array[TrackSample] = []
	if total_length <= 0.0:
		return points
	var ds: float = maxf(step, 0.05)
	var s: float = 0.0
	while s < total_length:
		points.append(_sample_centerline(s))
		s += ds
	points.append(_sample_centerline(0.0))
	return points


func sample_lane_polyline(lane: int, step: float) -> Array[TrackSample]:
	var points: Array[TrackSample] = []
	if total_length <= 0.0:
		return points
	var ds: float = maxf(step, 0.05)
	var s: float = 0.0
	while s < total_length:
		points.append(sample_lane(s, lane))
		s += ds
	points.append(sample_lane(0.0, lane))
	return points


func is_under_bridge_xy(pos: Vector3, margin: float = 0.35) -> bool:
	if not has_crossover:
		return false
	if pos.z > bridge_height * 0.35:
		return false
	var reach: float = lane_width * 0.85 + margin
	var projected: Dictionary = project_xy(Vector2(pos.x, pos.y), (lane_changer_s0 + lane_changer_s1) * 0.5, 6.0, 6.0)
	var s_hit: float = float(projected["s"])
	if s_hit < lane_changer_s0 or s_hit > lane_changer_s1:
		return false
	var deck: Vector3 = car_world_position(s_hit, overpass_lane, lane_lateral_at(s_hit, overpass_lane))
	if deck.z < bridge_height * 0.42:
		return false
	var dx: float = pos.x - deck.x
	var dy: float = pos.y - deck.y
	return dx * dx + dy * dy <= reach * reach


func nearest_lane(s: float, lateral: float) -> int:
	var best: int = 0
	var best_d: float = INF
	for lane in lane_count:
		var d: float = absf(lateral - lane_lateral_at(s, lane))
		if d < best_d:
			best_d = d
			best = lane
	return best


func _sample_centerline(s: float) -> TrackSample:
	var out := TrackSample.new()
	if segments.is_empty() or total_length <= 0.0:
		return out
	var wrapped: float = wrap_s(s)
	out.s = wrapped
	var remaining: float = wrapped
	var seg: Dictionary = segments[0]
	var seg_s0: float = 0.0
	for i in segments.size():
		var candidate: Dictionary = segments[i]
		var length: float = float(candidate["lunghezza"])
		if remaining <= length or i == segments.size() - 1:
			seg = candidate
			break
		remaining -= length
		seg_s0 += length
	var length_seg: float = maxf(float(seg["lunghezza"]), 0.0001)
	var t: float = clampf(remaining / length_seg, 0.0, 1.0)
	var start: Vector2 = seg["start_pos"]
	var heading0: float = float(seg["start_heading"])
	var tipo: String = str(seg["tipo"])
	out.segment_type = tipo
	out.color_tag = str(seg.get("colore", ""))
	out.bank = deg_to_rad(float(seg.get("bank_gradi", 0.0)))
	out.on_curve = tipo == "curva"
	out.on_banked = out.on_curve and absf(out.bank) > 0.02
	out.on_lane_changer = bool(seg.get("cambia_corsia", false))
	out.on_bump = _bump_at(wrapped)["active"]

	if tipo == "curva":
		var radius: float = float(seg["raggio"])
		var angle: float = float(seg["angolo"])
		var heading: float = heading0 + angle * t
		var turn_sign: float = 1.0 if angle >= 0.0 else -1.0
		var center: Vector2 = start + _left_normal(heading0) * radius * turn_sign
		var pos2: Vector2 = center - _left_normal(heading) * radius * turn_sign
		out.position = Vector3(pos2.x, pos2.y, 0.0)
		out.heading = heading
		out.tangent = Vector2(cos(heading), sin(heading))
		out.curvature = turn_sign / maxf(radius, 0.05)
		out.slope = 0.0
		out.vertical_curvature = 0.0
	else:
		var dist: float = length_seg * t
		var pos_s: Vector2 = start + Vector2(cos(heading0), sin(heading0)) * dist
		var bump: Dictionary = _bump_at(wrapped)
		var z: float = float(bump["z"])
		out.position = Vector3(pos_s.x, pos_s.y, z)
		out.heading = heading0
		out.tangent = Vector2(cos(heading0), sin(heading0))
		out.curvature = 0.0
		out.slope = float(bump["slope"])
		out.vertical_curvature = float(bump["vcurv"])
		out.ramp_crest = bool(bump["crest"])
		if out.on_lane_changer:
			out.segment_type = "cambio_corsia"
	out.level = 0
	return out


func _offset_center(smp: TrackSample, lateral: float, z: float) -> Vector3:
	var left := Vector2(-smp.tangent.y, smp.tangent.x)
	return Vector3(
		smp.position.x + left.x * lateral,
		smp.position.y + left.y * lateral,
		z
	)


func _in_lane_changer(s: float) -> bool:
	return lane_changer_s1 > lane_changer_s0 and s >= lane_changer_s0 and s <= lane_changer_s1


func _changer_u(s: float) -> float:
	var span: float = maxf(lane_changer_s1 - lane_changer_s0, 0.2)
	return clampf((s - lane_changer_s0) / span, 0.0, 1.0)


func _smooth01(u: float) -> float:
	var t: float = clampf(u, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _lane_uses_overpass(s: float, lane: int) -> bool:
	if not _in_lane_changer(s):
		return false
	return lane == overpass_lane


func _overpass_height(s: float) -> float:
	if not _in_lane_changer(s):
		return 0.0
	var u: float = _changer_u(s)
	var ramp_u: float = clampf(changer_ramp / maxf(lane_changer_s1 - lane_changer_s0, 0.2), 0.12, 0.42)
	if u <= ramp_u:
		return _cosine_ramp(0.0, bridge_height, u / ramp_u)
	if u >= 1.0 - ramp_u:
		return _cosine_ramp(bridge_height, 0.0, (u - (1.0 - ramp_u)) / ramp_u)
	return bridge_height


func _cosine_ramp(z0: float, z1: float, t: float) -> float:
	var u: float = clampf(t, 0.0, 1.0)
	return z0 + (z1 - z0) * (0.5 - 0.5 * cos(PI * u))


func _bump_height(s: float) -> float:
	return float(_bump_at(s)["z"])


func _bump_at(s: float) -> Dictionary:
	var wrapped: float = wrap_s(s)
	for bump in bumps:
		var s0: float = float(bump["s0"])
		var s1: float = float(bump["s1"])
		if wrapped < s0 or wrapped > s1:
			continue
		var length: float = maxf(s1 - s0, 0.05)
		var u: float = clampf((wrapped - s0) / length, 0.0, 1.0)
		var h: float = float(bump["altezza"])
		var z: float = h * (0.5 - 0.5 * cos(TAU * u))
		var slope: float = h * (PI / length) * sin(TAU * u)
		var vcurv: float = h * (TAU * PI / (length * length)) * cos(TAU * u)
		return {
			"active": true,
			"z": z,
			"slope": slope,
			"vcurv": vcurv,
			"crest": u > 0.42 and u < 0.58,
		}
	return {"active": false, "z": 0.0, "slope": 0.0, "vcurv": 0.0, "crest": false}


func bank_at(s: float) -> float:
	var wrapped: float = wrap_s(s)
	var remaining: float = wrapped
	for seg in segments:
		var length: float = float(seg["lunghezza"])
		if remaining <= length:
			return deg_to_rad(float(seg.get("bank_gradi", 0.0)))
		remaining -= length
	return 0.0


func _bank_height(s: float, lateral: float) -> float:
	var smp_bank: float = bank_at(s)
	if absf(smp_bank) < 0.001:
		return 0.0
	# Outer lane sits higher: inner lane has positive lateral on this CCW oval.
	var outer_amount: float = -lateral
	return outer_amount * sin(smp_bank)


func _detect_crossover() -> void:
	has_crossover = lane_changer_s1 > lane_changer_s0
	crossover_xy = Vector2.ZERO
	if not has_crossover:
		return
	var mid_s: float = (lane_changer_s0 + lane_changer_s1) * 0.5
	var smp: TrackSample = sample_lane(mid_s, overpass_lane)
	crossover_xy = Vector2(smp.position.x, smp.position.y)


func _locate_features() -> void:
	lane_changer_s0 = 0.0
	lane_changer_s1 = 0.0
	climb_crest_s = 0.0
	descent_crest_s = 0.0
	max_ramp_slope = 0.0
	banked_curve_s0 = 0.0
	banked_curve_s1 = 0.0
	flat_curve_s0 = 0.0
	flat_curve_s1 = 0.0
	banked_ranges.clear()
	bump_crest_s.clear()
	var cursor: float = 0.0
	for seg in segments:
		var length: float = float(seg["lunghezza"])
		var tipo: String = str(seg["tipo"])
		if bool(seg.get("cambia_corsia", false)):
			lane_changer_s0 = cursor
			lane_changer_s1 = cursor + length
			var ramp_u: float = clampf(changer_ramp / maxf(length, 0.2), 0.12, 0.42)
			climb_crest_s = cursor + length * ramp_u
			descent_crest_s = cursor + length * (1.0 - ramp_u)
			max_ramp_slope = bridge_height * (PI / (2.0 * maxf(changer_ramp, 0.2)))
		if tipo == "curva":
			var bank: float = float(seg.get("bank_gradi", 0.0))
			if absf(bank) > 1.0:
				banked_curve_s0 = cursor
				banked_curve_s1 = cursor + length
				banked_ranges.append(Vector2(cursor, cursor + length))
			else:
				flat_curve_s0 = cursor
				flat_curve_s1 = cursor + length
		cursor += length
	for bump in bumps:
		bump_crest_s.append((float(bump["s0"]) + float(bump["s1"])) * 0.5)


func _build(raw_segments: Variant) -> void:
	segments.clear()
	bumps.clear()
	total_length = 0.0
	if typeof(raw_segments) != TYPE_ARRAY:
		return
	var pos := start_pos
	var heading: float = start_heading
	for item in raw_segments:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var src: Dictionary = item
		var tipo: String = str(src.get("tipo", "rettilineo"))
		var built: Dictionary = {
			"tipo": tipo,
			"start_pos": pos,
			"start_heading": heading,
			"bank_gradi": float(src.get("bank_gradi", 0.0)),
			"colore": str(src.get("colore", "")),
			"cambia_corsia": bool(src.get("cambia_corsia", false)),
			"parabolica": bool(src.get("parabolica", false)),
			"z0": 0.0,
			"z1": 0.0,
		}
		if tipo == "curva":
			var radius: float = float(src.get("raggio", 1.8))
			var angle: float = deg_to_rad(float(src.get("angolo_gradi", 90.0)))
			var length: float = absf(angle) * radius
			built["raggio"] = radius
			built["angolo"] = angle
			built["lunghezza"] = length
			var turn_sign: float = 1.0 if angle >= 0.0 else -1.0
			var center: Vector2 = pos + _left_normal(heading) * radius * turn_sign
			heading += angle
			pos = center - _left_normal(heading) * radius * turn_sign
			total_length += length
		else:
			var length_s: float = float(src.get("lunghezza", 1.0))
			built["lunghezza"] = length_s
			var changer: Variant = src.get("lane_changer", {})
			if typeof(changer) == TYPE_DICTIONARY and not (changer as Dictionary).is_empty():
				var ch: Dictionary = changer
				built["cambia_corsia"] = true
				overpass_lane = int(ch.get("corsia_ponte", inner_lane))
				bridge_height = float(ch.get("altezza", bridge_height))
				changer_ramp = float(ch.get("rampa", changer_ramp))
				changer_bridge_u0 = float(ch.get("ponte_inizio", changer_bridge_u0))
				changer_bridge_u1 = float(ch.get("ponte_fine", changer_bridge_u1))
			var raw_bumps: Variant = src.get("dossi", [])
			if typeof(raw_bumps) == TYPE_ARRAY:
				for bump_item in raw_bumps:
					if typeof(bump_item) != TYPE_DICTIONARY:
						continue
					var bump_src: Dictionary = bump_item
					var s_rel: float = float(bump_src.get("s_rel", 0.0))
					var bump_len: float = float(bump_src.get("lunghezza", 1.0))
					bumps.append({
						"s0": total_length + s_rel,
						"s1": total_length + s_rel + bump_len,
						"altezza": float(bump_src.get("altezza", 0.036)),
					})
			pos += Vector2(cos(heading), sin(heading)) * length_s
			total_length += length_s
		segments.append(built)


func _read_lane_map(raw: Variant) -> void:
	lane_map.clear()
	if typeof(raw) == TYPE_ARRAY:
		for item in raw:
			lane_map.append(int(item))
	while lane_map.size() < lane_count:
		var lane: int = lane_map.size()
		lane_map.append(lane_count - 1 if lane == inner_lane else lane - 1)


func _left_normal(heading: float) -> Vector2:
	return Vector2(-sin(heading), cos(heading))
