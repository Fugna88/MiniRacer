class_name RaceTrack
extends RefCounted

## Logical closed-loop 4-lane track in 3D (x, y ground, z elevation).
## Presentation projects these coordinates; the sim never talks to SceneTree.

var id: String = ""
var display_name: String = ""
var lane_count: int = 4
var lane_width: float = 0.42
var wall_thickness: float = 0.05
var wall_height: float = 0.22
var bridge_height: float = 0.42
var player_lane: int = 1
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


static func from_dict(data: Dictionary) -> RaceTrack:
	var track := RaceTrack.new()
	track.id = str(data.get("id", "circuito_4corsie"))
	track.display_name = str(data.get("nome", track.id))
	track.lane_count = int(data.get("corsie", 4))
	track.lane_width = float(data.get("larghezza_corsia", 0.42))
	track.wall_thickness = float(data.get("spessore_spondina", 0.05))
	track.wall_height = float(data.get("altezza_spondina", 0.22))
	track.bridge_height = float(data.get("altezza_ponte", 0.42))
	track.player_lane = int(data.get("corsia_giocatore", 1))
	track.laps = int(data.get("giri", 3))
	track.sectors_per_lap = int(data.get("settori_per_giro", 4))
	var origin: Variant = data.get("origine", [0.0, 0.0])
	if typeof(origin) == TYPE_ARRAY and (origin as Array).size() >= 2:
		track.start_pos = Vector2(float(origin[0]), float(origin[1]))
	track.start_heading = float(data.get("heading_iniziale", 0.0))
	track._build(data.get("segmenti", []))
	track._detect_crossover()
	track._locate_features()
	return track


func total_width() -> float:
	return float(lane_count) * lane_width + float(lane_count + 1) * wall_thickness


func half_width() -> float:
	return total_width() * 0.5


func lane_pitch() -> float:
	return lane_width + wall_thickness


func lane_center(lane: int) -> float:
	var clamped: int = clampi(lane, 0, maxi(lane_count - 1, 0))
	var mid: float = float(lane_count - 1) * 0.5
	return (float(clamped) - mid) * lane_pitch()


func lane_half_usable() -> float:
	return maxf(lane_width * 0.5 - 0.03, 0.08)


func next_lane(lane: int) -> int:
	if lane_count <= 0:
		return 0
	return (clampi(lane, 0, lane_count - 1) + 1) % lane_count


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
	out.on_ramp = tipo == "rampa"
	out.on_bridge = tipo == "ponte"
	out.on_underpass = tipo == "sottopasso"

	if tipo == "curva":
		var radius: float = float(seg["raggio"])
		var angle: float = float(seg["angolo"])
		var heading: float = heading0 + angle * t
		var turn_sign: float = 1.0 if angle >= 0.0 else -1.0
		var center: Vector2 = start + _left_normal(heading0) * radius * turn_sign
		var pos2: Vector2 = center - _left_normal(heading) * radius * turn_sign
		var z_curve: float = float(seg.get("z0", 0.0))
		out.position = Vector3(pos2.x, pos2.y, z_curve)
		out.heading = heading
		out.tangent = Vector2(cos(heading), sin(heading))
		out.curvature = turn_sign / maxf(radius, 0.05)
		out.slope = 0.0
		out.vertical_curvature = 0.0
	else:
		var dist: float = length_seg * t
		var pos_s: Vector2 = start + Vector2(cos(heading0), sin(heading0)) * dist
		var z0: float = float(seg.get("z0", 0.0))
		var z1: float = float(seg.get("z1", z0))
		var z: float = z0
		var slope: float = 0.0
		var vcurv: float = 0.0
		if tipo == "rampa":
			var profile: Vector3 = _ramp_profile(z0, z1, length_seg, t)
			z = profile.x
			slope = profile.y
			vcurv = profile.z
		else:
			z = lerpf(z0, z1, t)
			slope = (z1 - z0) / length_seg
		out.position = Vector3(pos_s.x, pos_s.y, z)
		out.heading = heading0
		out.tangent = Vector2(cos(heading0), sin(heading0))
		out.curvature = 0.0
		out.slope = slope
		out.vertical_curvature = vcurv
		if tipo == "rampa":
			out.ramp_crest = vcurv < -0.035
			out.on_bridge = z >= bridge_height * 0.55
		if tipo == "ponte" and bool(seg.get("cambia_corsia", false)):
			out.on_lane_changer = t >= 0.12 and t <= 0.88
	out.level = 1 if out.position.z >= bridge_height * 0.45 else 0
	if out.level == 1:
		out.on_bridge = true
	if wrapped >= lane_changer_s0 and wrapped <= lane_changer_s1 and lane_changer_s1 > lane_changer_s0:
		out.on_lane_changer = true
	return out


func world_position(s: float, lateral: float) -> Vector3:
	var smp: TrackSample = sample(s)
	var left := Vector2(-smp.tangent.y, smp.tangent.x)
	return Vector3(
		smp.position.x + left.x * lateral,
		smp.position.y + left.y * lateral,
		smp.position.z
	)


func project_xy(xy: Vector2, s_hint: float, search_back: float = 0.8, search_ahead: float = 10.0) -> Dictionary:
	var best_s: float = wrap_s(s_hint)
	var best_d: float = INF
	var step: float = 0.08
	var s: float = s_hint - search_back
	var end_s: float = s_hint + search_ahead
	while s <= end_s:
		var smp: TrackSample = sample(s)
		var d: float = Vector2(smp.position.x, smp.position.y).distance_squared_to(xy)
		if d < best_d:
			best_d = d
			best_s = smp.s
		s += step
	# Local refine around the coarse winner.
	var refine: float = best_s - 0.10
	var refine_end: float = best_s + 0.10
	while refine <= refine_end:
		var smp_r: TrackSample = sample(refine)
		var d_r: float = Vector2(smp_r.position.x, smp_r.position.y).distance_squared_to(xy)
		if d_r < best_d:
			best_d = d_r
			best_s = smp_r.s
		refine += 0.02
	var landed: TrackSample = sample(best_s)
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
		points.append(sample(s))
		s += ds
	points.append(sample(0.0))
	return points


func is_under_bridge_xy(pos: Vector3, margin: float = 0.35) -> bool:
	if not has_crossover:
		return false
	if pos.z > bridge_height * 0.35:
		return false
	var dx: float = pos.x - crossover_xy.x
	var dy: float = pos.y - crossover_xy.y
	var reach: float = half_width() + margin
	return dx * dx + dy * dy <= reach * reach


func _ramp_profile(z0: float, z1: float, length: float, t: float) -> Vector3:
	# Cosine ease: zero slope at both ends, peak slope mid-ramp, crest curvature at the top.
	var u: float = clampf(t, 0.0, 1.0)
	var dz: float = z1 - z0
	var z: float = z0 + dz * (0.5 - 0.5 * cos(PI * u))
	var slope: float = dz * (PI / (2.0 * maxf(length, 0.0001))) * sin(PI * u)
	var vcurv: float = dz * (PI * PI / (2.0 * maxf(length * length, 0.0001))) * cos(PI * u)
	return Vector3(z, slope, vcurv)


func _detect_crossover() -> void:
	has_crossover = false
	crossover_xy = Vector2.ZERO
	if total_length <= 0.0:
		return
	var under: TrackSample
	var bridge: TrackSample
	var found_under := false
	var found_bridge := false
	var s: float = 0.0
	while s < total_length:
		var smp: TrackSample = sample(s)
		if smp.on_underpass and not found_under:
			under = smp
			found_under = true
		if smp.segment_type == "ponte" and not found_bridge:
			bridge = smp
			found_bridge = true
		s += 0.12
	if found_under and found_bridge:
		var best: float = INF
		var best_xy := Vector2.ZERO
		var su: float = 0.0
		while su < total_length:
			var a: TrackSample = sample(su)
			if a.on_underpass:
				var sb: float = 0.0
				while sb < total_length:
					var b: TrackSample = sample(sb)
					if b.segment_type == "ponte":
						var d: float = Vector2(a.position.x, a.position.y).distance_to(Vector2(b.position.x, b.position.y))
						if d < best:
							best = d
							best_xy = Vector2((a.position.x + b.position.x) * 0.5, (a.position.y + b.position.y) * 0.5)
					sb += 0.18
			su += 0.18
		if best < half_width() + 0.8:
			has_crossover = true
			crossover_xy = best_xy
			return
	if found_bridge:
		has_crossover = true
		crossover_xy = Vector2(bridge.position.x, bridge.position.y)


func _locate_features() -> void:
	lane_changer_s0 = 0.0
	lane_changer_s1 = 0.0
	climb_crest_s = 0.0
	descent_crest_s = 0.0
	max_ramp_slope = 0.0
	var cursor: float = 0.0
	for seg in segments:
		var length: float = float(seg["lunghezza"])
		var tipo: String = str(seg["tipo"])
		if tipo == "ponte" and bool(seg.get("cambia_corsia", false)):
			lane_changer_s0 = cursor + length * 0.12
			lane_changer_s1 = cursor + length * 0.88
		if tipo == "rampa":
			var z0: float = float(seg.get("z0", 0.0))
			var z1: float = float(seg.get("z1", z0))
			var peak: float = absf(z1 - z0) * (PI / (2.0 * maxf(length, 0.0001)))
			max_ramp_slope = maxf(max_ramp_slope, peak)
			if z1 > z0:
				climb_crest_s = cursor + length
			elif z1 < z0:
				descent_crest_s = cursor
		cursor += length
	var s: float = 0.0
	while s < total_length:
		var smp: TrackSample = sample(s)
		max_ramp_slope = maxf(max_ramp_slope, absf(smp.slope))
		s += 0.08


func _build(raw_segments: Variant) -> void:
	segments.clear()
	total_length = 0.0
	if typeof(raw_segments) != TYPE_ARRAY:
		return
	var pos := start_pos
	var heading: float = start_heading
	var z_cursor: float = 0.0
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
			"cambia_corsia": bool(src.get("cambia_corsia", tipo == "ponte")),
			"z0": z_cursor,
		}
		if tipo == "curva":
			var radius: float = float(src.get("raggio", 1.8))
			var angle: float = deg_to_rad(float(src.get("angolo_gradi", 90.0)))
			var length: float = absf(angle) * radius
			built["raggio"] = radius
			built["angolo"] = angle
			built["lunghezza"] = length
			built["z1"] = z_cursor
			var turn_sign: float = 1.0 if angle >= 0.0 else -1.0
			var center: Vector2 = pos + _left_normal(heading) * radius * turn_sign
			heading += angle
			pos = center - _left_normal(heading) * radius * turn_sign
			total_length += length
		else:
			var length_s: float = float(src.get("lunghezza", 1.0))
			var z1: float = z_cursor
			if tipo == "ponte":
				z1 = float(src.get("altezza", bridge_height))
			elif tipo == "rampa":
				z1 = float(src.get("z_fine", src.get("altezza", z_cursor)))
			built["lunghezza"] = length_s
			built["z1"] = z1
			built["altezza"] = z1
			pos += Vector2(cos(heading), sin(heading)) * length_s
			total_length += length_s
			z_cursor = z1
		segments.append(built)


func _left_normal(heading: float) -> Vector2:
	return Vector2(-sin(heading), cos(heading))
