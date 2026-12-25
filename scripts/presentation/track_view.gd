class_name TrackView
extends Node2D

var track: RaceTrack
var _samples: Array[TrackSample] = []


func setup(p_track: RaceTrack) -> void:
	track = p_track
	_samples = track.sample_polyline(0.12)
	queue_redraw()


func _draw() -> void:
	if track == null or _samples.size() < 2:
		return
	_draw_infield()
	_draw_track_ribbon()
	_draw_start_line()
	_draw_ramp_markers()


func _draw_infield() -> void:
	var inner: PackedVector2Array = PackedVector2Array()
	var half: float = track.width * 0.5
	for smp in _samples:
		var left := Vector2(-smp.tangent.y, smp.tangent.x)
		var p := Vector3(smp.position.x + left.x * (-half - 0.08), smp.position.y + left.y * (-half - 0.08), 0.0)
		inner.append(IsoMath.world_to_iso(p))
	if inner.size() >= 3:
		draw_colored_polygon(inner, Color(0.18, 0.42, 0.24))


func _draw_track_ribbon() -> void:
	var half: float = track.width * 0.5
	for i in range(_samples.size() - 1):
		var a: TrackSample = _samples[i]
		var b: TrackSample = _samples[i + 1]
		var a_left := Vector2(-a.tangent.y, a.tangent.x)
		var b_left := Vector2(-b.tangent.y, b.tangent.x)
		var a_l := IsoMath.world_to_iso(Vector3(a.position.x + a_left.x * half, a.position.y + a_left.y * half, a.position.z))
		var a_r := IsoMath.world_to_iso(Vector3(a.position.x - a_left.x * half, a.position.y - a_left.y * half, a.position.z))
		var b_l := IsoMath.world_to_iso(Vector3(b.position.x + b_left.x * half, b.position.y + b_left.y * half, b.position.z))
		var b_r := IsoMath.world_to_iso(Vector3(b.position.x - b_left.x * half, b.position.y - b_left.y * half, b.position.z))
		var surface := Color(0.28, 0.29, 0.32)
		if a.on_ramp or b.on_ramp:
			surface = Color(0.46, 0.34, 0.18)
		elif a.on_curve or b.on_curve:
			surface = Color(0.32, 0.33, 0.38)
		draw_colored_polygon(PackedVector2Array([a_l, a_r, b_r, b_l]), surface)
		draw_line(a_l, b_l, Color(0.82, 0.18, 0.16), 2.0)
		draw_line(a_r, b_r, Color(0.92, 0.92, 0.90), 2.0)


func _draw_start_line() -> void:
	var smp: TrackSample = track.sample(0.0)
	var left := Vector2(-smp.tangent.y, smp.tangent.x)
	var half: float = track.width * 0.5
	var p_l := IsoMath.world_to_iso(Vector3(smp.position.x + left.x * half, smp.position.y + left.y * half, 0.02))
	var p_r := IsoMath.world_to_iso(Vector3(smp.position.x - left.x * half, smp.position.y - left.y * half, 0.02))
	draw_line(p_l, p_r, Color(0.95, 0.95, 0.2), 3.0)


func _draw_ramp_markers() -> void:
	for smp in _samples:
		if not smp.on_ramp:
			continue
		if int(smp.s * 8.0) % 3 != 0:
			continue
		var iso: Vector2 = IsoMath.world_to_iso(smp.position + Vector3(0, 0, 0.02))
		draw_circle(iso, 1.6, Color(0.95, 0.78, 0.28, 0.85))
