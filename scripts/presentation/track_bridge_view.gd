class_name TrackBridgeView
extends Node2D

var track: RaceTrack
var samples: Array[TrackSample] = []
var shadow_pass: bool = false


func setup(p_track: RaceTrack, p_samples: Array[TrackSample], p_shadow_pass: bool) -> void:
	track = p_track
	samples = p_samples
	shadow_pass = p_shadow_pass
	queue_redraw()


func _draw() -> void:
	if track == null or samples.size() < 2:
		return
	if shadow_pass:
		_draw_shadows()
		return
	_draw_bridge()


func _draw_shadows() -> void:
	for i in range(samples.size() - 1):
		var a: TrackSample = samples[i]
		var b: TrackSample = samples[i + 1]
		if a.position.z < 0.18 and b.position.z < 0.18:
			continue
		TrackPaint.draw_bridge_shadow(self, track, a, b)


func _draw_bridge() -> void:
	var drew_pillar := false
	for i in range(samples.size() - 1):
		var a: TrackSample = samples[i]
		var b: TrackSample = samples[i + 1]
		if a.position.z < 0.04 and b.position.z < 0.04:
			continue
		TrackPaint.draw_bridge_volume(self, track, a, b)
		if a.position.z >= track.bridge_height * 0.72:
			TrackPaint.draw_underpass_portal(self, track, a, b)
		TrackPaint.draw_lane_ribbon(self, track, a, b)
		TrackPaint.draw_walls(self, track, a, b)
		if not drew_pillar and a.segment_type == "ponte":
			TrackPaint.draw_pillar(self, track, a)
			drew_pillar = true
	# Far pillar at the end of the deck.
	for smp in samples:
		if smp.segment_type == "ponte" and smp.s > 0.0:
			pass
	var last_bridge: TrackSample = null
	for smp in samples:
		if smp.segment_type == "ponte":
			last_bridge = smp
	if last_bridge != null:
		TrackPaint.draw_pillar(self, track, last_bridge)
	TrackPaint.draw_wall_crowns(self, track, samples, true)


func occlusion_polygon() -> PackedVector2Array:
	var poly := PackedVector2Array()
	if track == null:
		return poly
	var left_pts: Array[Vector2] = []
	var right_pts: Array[Vector2] = []
	var half: float = track.half_width() + 0.12
	for smp in samples:
		if smp.position.z < track.bridge_height * 0.42:
			continue
		# Use the ground footprint so a car on the underpass is tested against
		# the crossing, not the elevated deck which sits higher on screen.
		var ground := Vector3(smp.position.x, smp.position.y, 0.0)
		left_pts.append(IsoMath.world_to_iso(IsoMath.offset_point(ground, smp.tangent, half)))
		right_pts.append(IsoMath.world_to_iso(IsoMath.offset_point(ground, smp.tangent, -half)))
	for p in left_pts:
		poly.append(p)
	for i in range(right_pts.size() - 1, -1, -1):
		poly.append(right_pts[i])
	return poly
