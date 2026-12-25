class_name TrackGroundView
extends Node2D

var track: RaceTrack
var samples: Array[TrackSample] = []


func setup(p_track: RaceTrack, p_samples: Array[TrackSample]) -> void:
	track = p_track
	samples = p_samples
	queue_redraw()


func _draw() -> void:
	if track == null or samples.size() < 2:
		return
	_draw_infields()
	for i in range(samples.size() - 1):
		var a: TrackSample = samples[i]
		var b: TrackSample = samples[i + 1]
		if a.position.z > 0.06 and b.position.z > 0.06:
			continue
		TrackPaint.draw_lane_ribbon(self, track, a, b)
		TrackPaint.draw_walls(self, track, a, b)
	TrackPaint.draw_wall_crowns(self, track, samples, false)
	_draw_start_line()


func _draw_infields() -> void:
	_draw_lobe(Vector2(4.0, 3.8), 2.55)
	_draw_lobe(Vector2(-4.0, -3.8), 2.55)


func _draw_lobe(center: Vector2, radius: float) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var ang: float = TAU * float(i) / 28.0
		var p := Vector3(center.x + cos(ang) * radius, center.y + sin(ang) * radius * 0.92, 0.0)
		pts.append(IsoMath.world_to_iso(p))
	draw_colored_polygon(pts, Color(0.17, 0.40, 0.23))


func _draw_start_line() -> void:
	var smp: TrackSample = track.sample(0.0)
	var half: float = track.half_width()
	var p_l := IsoMath.world_to_iso(IsoMath.offset_point(smp.position, smp.tangent, half, 0.02))
	var p_r := IsoMath.world_to_iso(IsoMath.offset_point(smp.position, smp.tangent, -half, 0.02))
	draw_line(p_l, p_r, Color(0.95, 0.95, 0.2), 3.0)
