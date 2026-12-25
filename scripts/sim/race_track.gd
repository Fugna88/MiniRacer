class_name RaceTrack
extends RefCounted

## Logical closed-loop track in 3D (x, y ground, z elevation).
## Presentation projects these coordinates; the sim never talks to SceneTree.

var id: String = ""
var display_name: String = ""
var width: float = 0.52
var laps: int = 3
var total_length: float = 0.0
var segments: Array[Dictionary] = []


static func from_dict(data: Dictionary) -> RaceTrack:
	var track := RaceTrack.new()
	track.id = str(data.get("id", "loop"))
	track.display_name = str(data.get("nome", track.id))
	track.width = float(data.get("larghezza", 0.78))
	track.laps = int(data.get("giri", 3))
	track._build(data.get("segmenti", []))
	return track


func wrap_s(s: float) -> float:
	if total_length <= 0.0:
		return 0.0
	var wrapped: float = fmod(s, total_length)
	if wrapped < 0.0:
		wrapped += total_length
	return wrapped


func sample(s: float) -> TrackSample:
	var out := TrackSample.new()
	if segments.is_empty() or total_length <= 0.0:
		return out
	var wrapped: float = wrap_s(s)
	out.s = wrapped
	var remaining: float = wrapped
	var seg: Dictionary = segments[0]
	for i in segments.size():
		var candidate: Dictionary = segments[i]
		var length: float = float(candidate["lunghezza"])
		if remaining <= length or i == segments.size() - 1:
			seg = candidate
			break
		remaining -= length
	var length_seg: float = maxf(float(seg["lunghezza"]), 0.0001)
	var t: float = clampf(remaining / length_seg, 0.0, 1.0)
	var start_pos: Vector2 = seg["start_pos"]
	var start_heading: float = float(seg["start_heading"])
	var tipo: String = str(seg["tipo"])
	out.segment_type = tipo
	out.bank = deg_to_rad(float(seg.get("bank_gradi", 0.0)))
	out.on_curve = tipo == "curva"
	out.on_ramp = tipo == "rampa"

	if tipo == "curva":
		var radius: float = float(seg["raggio"])
		var angle: float = float(seg["angolo"])
		var heading: float = start_heading + angle * t
		var turn_sign: float = 1.0 if angle >= 0.0 else -1.0
		var center: Vector2 = start_pos + _left_normal(start_heading) * radius * turn_sign
		var pos2: Vector2 = center - _left_normal(heading) * radius * turn_sign
		out.position = Vector3(pos2.x, pos2.y, 0.0)
		out.heading = heading
		out.tangent = Vector2(cos(heading), sin(heading))
		out.curvature = turn_sign / maxf(radius, 0.05)
		out.slope = 0.0
	else:
		var heading_s: float = start_heading
		var dist: float = length_seg * t
		var pos_s: Vector2 = start_pos + Vector2(cos(heading_s), sin(heading_s)) * dist
		var z: float = 0.0
		var slope: float = 0.0
		if tipo == "rampa":
			var height: float = float(seg.get("altezza", 0.6))
			z = height * sin(PI * t)
			slope = height * PI / length_seg * cos(PI * t)
			out.ramp_crest = t > 0.42 and t < 0.58
		out.position = Vector3(pos_s.x, pos_s.y, z)
		out.heading = heading_s
		out.tangent = Vector2(cos(heading_s), sin(heading_s))
		out.curvature = 0.0
		out.slope = slope
	return out


func world_position(s: float, lateral: float) -> Vector3:
	var smp: TrackSample = sample(s)
	var left := Vector2(-smp.tangent.y, smp.tangent.x)
	return Vector3(
		smp.position.x + left.x * lateral,
		smp.position.y + left.y * lateral,
		smp.position.z
	)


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


func _build(raw_segments: Variant) -> void:
	segments.clear()
	total_length = 0.0
	if typeof(raw_segments) != TYPE_ARRAY:
		return
	var pos := Vector2.ZERO
	var heading: float = 0.0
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
			built["altezza"] = float(src.get("altezza", 0.0))
			pos += Vector2(cos(heading), sin(heading)) * length_s
			total_length += length_s
		segments.append(built)


func _left_normal(heading: float) -> Vector2:
	return Vector2(-sin(heading), cos(heading))
