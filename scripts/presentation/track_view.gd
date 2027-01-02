class_name TrackView
extends Node2D

## Presentation root for the 4-lane oval.
## Ground, spondine chunks, bridge shadow and overpass are separate layers so
## isometric occlusion can put far rails behind the car and near rails in front.

const Z_GROUND: int = 0
const Z_BRIDGE_SHADOW: int = 8
const Z_GROUND_WALL_FAR: int = 12
const Z_CAR_GROUND: int = 20
const Z_GROUND_WALL_NEAR: int = 28
const Z_BRIDGE: int = 40
const Z_BRIDGE_WALL_FAR: int = 44
const Z_CAR_BRIDGE: int = 52
const Z_BRIDGE_WALL_NEAR: int = 60
const WALL_CHUNK_STEP: float = 0.28
const Z_YSORT_SPAN: int = 6

var track: RaceTrack
var ground: TrackGroundView
var bridge_shadow: TrackBridgeView
var bridge: TrackBridgeView
var _samples: Array[TrackSample] = []
var _occlusion: PackedVector2Array = PackedVector2Array()
var _ground_walls: Array[TrackWallChunk] = []
var _bridge_walls: Array[TrackWallChunk] = []
var _last_car_depth: float = INF
var _last_elevated: bool = false


func setup(p_track: RaceTrack) -> void:
	track = p_track
	_samples = track.sample_polyline(0.10)
	ground = TrackGroundView.new()
	ground.name = "Ground"
	ground.z_index = Z_GROUND
	ground.setup(track, _samples)
	add_child(ground)

	bridge_shadow = TrackBridgeView.new()
	bridge_shadow.name = "BridgeShadow"
	bridge_shadow.z_index = Z_BRIDGE_SHADOW
	bridge_shadow.setup(track, _samples, true)
	add_child(bridge_shadow)

	bridge = TrackBridgeView.new()
	bridge.name = "Bridge"
	bridge.z_index = Z_BRIDGE
	bridge.setup(track, _samples, false)
	add_child(bridge)
	_occlusion = bridge.occlusion_polygon()
	_build_wall_chunks()
	set_process(false)


func cache_static_layers() -> void:
	if OS.has_feature("headless") or DisplayServer.get_name() == "headless":
		return
	call_deferred("_bake_static_layers")


func _bake_static_layers() -> void:
	if ground == null or not is_inside_tree():
		return
	var bounds: Rect2 = _iso_bounds()
	if bounds.size.x < 8.0 or bounds.size.y < 8.0:
		return
	var pad: float = 48.0
	var origin: Vector2 = bounds.position - Vector2(pad, pad)
	var size: Vector2 = bounds.size + Vector2(pad * 2.0, pad * 2.0)
	var vp := SubViewport.new()
	vp.name = "TrackBakeViewport"
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.size = Vector2i(maxi(int(ceil(size.x)), 8), maxi(int(ceil(size.y)), 8))
	add_child(vp)
	var bake_root := Node2D.new()
	bake_root.position = -origin
	vp.add_child(bake_root)
	var baked_ground := TrackGroundView.new()
	baked_ground.setup(track, _samples)
	bake_root.add_child(baked_ground)
	var baked_shadow := TrackBridgeView.new()
	baked_shadow.setup(track, _samples, true)
	bake_root.add_child(baked_shadow)
	await get_tree().process_frame
	await get_tree().process_frame
	var tex: ViewportTexture = vp.get_texture()
	if tex == null:
		vp.queue_free()
		return
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		vp.queue_free()
		return
	var sprite := Sprite2D.new()
	sprite.name = "BakedGround"
	sprite.centered = false
	sprite.texture = ImageTexture.create_from_image(img)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = origin
	sprite.z_index = Z_GROUND
	add_child(sprite)
	ground.visible = false
	bridge_shadow.visible = false
	vp.queue_free()


func _iso_bounds() -> Rect2:
	var min_x: float = INF
	var min_y: float = INF
	var max_x: float = -INF
	var max_y: float = -INF
	for smp in _samples:
		var iso: Vector2 = IsoMath.world_to_iso(smp.position)
		min_x = minf(min_x, iso.x)
		min_y = minf(min_y, iso.y)
		max_x = maxf(max_x, iso.x)
		max_y = maxf(max_y, iso.y)
	var pad_world: float = 3.2
	var extra: Vector2 = Vector2(IsoMath.TILE_W, IsoMath.TILE_H) * pad_world
	return Rect2(Vector2(min_x, min_y) - extra, Vector2(max_x - min_x, max_y - min_y) + extra * 2.0)


func update_occlusion(car_iso: Vector2, elevated: bool) -> void:
	var car_depth: float = car_iso.y
	if absf(car_depth - _last_car_depth) < 0.15 and elevated == _last_elevated:
		return
	_last_car_depth = car_depth
	_last_elevated = elevated
	_sort_walls(_ground_walls, car_depth, Z_GROUND_WALL_FAR, Z_GROUND_WALL_NEAR)
	_sort_walls(_bridge_walls, car_depth, Z_BRIDGE_WALL_FAR, Z_BRIDGE_WALL_NEAR)


func update_occlusion_cars(car_isos: Array, elevated_flags: Array) -> void:
	## Sort every rail against every car so non-player cars are also occluded.
	if car_isos.is_empty():
		return
	_sort_walls_multi(_ground_walls, car_isos, elevated_flags, false, Z_GROUND_WALL_FAR, Z_GROUND_WALL_NEAR, Z_CAR_GROUND)
	_sort_walls_multi(_bridge_walls, car_isos, elevated_flags, true, Z_BRIDGE_WALL_FAR, Z_BRIDGE_WALL_NEAR, Z_CAR_BRIDGE)
	if not car_isos.is_empty():
		_last_car_depth = (car_isos[0] as Vector2).y
		_last_elevated = bool(elevated_flags[0]) if not elevated_flags.is_empty() else false


func car_draw_z(car_iso: Vector2, on_bridge: bool, under_bridge: bool) -> int:
	var base: int = Z_CAR_BRIDGE if on_bridge else Z_CAR_GROUND
	if under_bridge or (not on_bridge and point_under_bridge(car_iso)):
		base = Z_CAR_GROUND
	# Small y-sort bias so a closer car draws above a farther car in the same band.
	var bias: int = clampi(int(round(car_iso.y * 0.02)), -Z_YSORT_SPAN, Z_YSORT_SPAN)
	return base + bias


func near_rail_depth_for_car(car_iso: Vector2, elevated: bool) -> float:
	## Kept for callers that only need a depth hint. Prefer clip_plan_for_car().
	var plan: Dictionary = clip_plan_for_car(car_iso, Rect2(car_iso - Vector2(24, 24), Vector2(48, 48)), elevated, 0)
	var rails: Array = plan.get("rails", [])
	if rails.is_empty():
		return INF
	return float((rails[0] as Dictionary).get("depth", INF))


func clip_plan_for_car(car_iso: Vector2, car_rect: Rect2, elevated: bool, car_z: int) -> Dictionary:
	## Clip only against nearby near-side rails that overlap this car.
	## Far rails, rails on the other side of the track, and empty overlaps produce no clip.
	var chunks: Array[TrackWallChunk] = _bridge_walls if elevated else _ground_walls
	var neighborhood: Rect2 = car_rect.grow(10.0)
	var rails: Array[Dictionary] = []
	for chunk in chunks:
		if chunk == null:
			continue
		var in_front: bool = chunk.depth_iso_y > car_iso.y + 0.15 or chunk.z_index > car_z
		if not in_front:
			continue
		if chunk.distance_to_point(car_iso) > 34.0:
			continue
		if not chunk.overlaps_rect(neighborhood):
			continue
		rails.append({
			"a": chunk.segment_a(),
			"b": chunk.segment_b(),
			"depth": chunk.depth_iso_y,
			"z": chunk.z_index,
		})
		if rails.size() >= 6:
			break
	var enabled: bool = not rails.is_empty()
	if enabled and _clip_would_hide_car(car_rect, rails):
		enabled = false
		rails.clear()
	return {"enabled": enabled, "rails": rails, "fully_hidden": false}


func _clip_would_hide_car(car_rect: Rect2, rails: Array[Dictionary]) -> bool:
	## Safety: never allow a clip plan that covers the whole car sprite.
	var samples: Array[Vector2] = [
		car_rect.get_center(),
		car_rect.position + Vector2(car_rect.size.x * 0.5, car_rect.size.y * 0.25),
		car_rect.position + Vector2(car_rect.size.x * 0.5, car_rect.size.y * 0.75),
		car_rect.position + car_rect.size * 0.25,
		car_rect.position + car_rect.size * 0.75,
	]
	var covered: int = 0
	for point in samples:
		if _point_hits_rails(point, rails, 5.5):
			covered += 1
	return covered >= samples.size()


func _point_hits_rails(point: Vector2, rails: Array[Dictionary], radius: float) -> bool:
	for rail in rails:
		var a: Vector2 = rail.get("a", Vector2.ZERO)
		var b: Vector2 = rail.get("b", Vector2.ZERO)
		var ab: Vector2 = b - a
		var denom: float = ab.length_squared()
		var closest: Vector2 = a
		if denom > 0.0001:
			var t: float = clampf((point - a).dot(ab) / denom, 0.0, 1.0)
			closest = a + ab * t
		if point.distance_to(closest) <= radius:
			return true
	return false


func shadow_draw_z(car_iso: Vector2, on_bridge: bool, under_bridge: bool) -> int:
	return car_draw_z(car_iso, on_bridge, under_bridge) - 1


func point_under_bridge(iso: Vector2) -> bool:
	if _occlusion.size() < 3:
		return false
	return Geometry2D.is_point_in_polygon(iso, _occlusion)


func wall_chunk_count() -> int:
	return _ground_walls.size() + _bridge_walls.size()


func _sort_walls(chunks: Array[TrackWallChunk], car_depth: float, z_far: int, z_near: int) -> void:
	for chunk in chunks:
		chunk.z_index = z_near if chunk.depth_iso_y > car_depth + 0.35 else z_far


func _sort_walls_multi(
	chunks: Array[TrackWallChunk],
	car_isos: Array,
	elevated_flags: Array,
	elevated_walls: bool,
	z_far: int,
	z_near: int,
	z_car: int
) -> void:
	for chunk in chunks:
		var near := false
		for i in car_isos.size():
			var car_iso: Vector2 = car_isos[i]
			var car_elev: bool = bool(elevated_flags[i]) if i < elevated_flags.size() else false
			if car_elev != elevated_walls:
				continue
			if chunk.depth_iso_y > car_iso.y + 0.35:
				near = true
				break
		chunk.z_index = z_near if near else z_far
		# Keep a closer rail above the car band even when several cars share the track.
		if near:
			chunk.z_index = maxi(chunk.z_index, z_car + 1)


func _build_wall_chunks() -> void:
	_ground_walls.clear()
	_bridge_walls.clear()
	if track == null:
		return
	var thick: float = TrackPaint.wall_draw_thickness(track)
	_add_ground_rails(thick)
	_add_overpass_walls(thick)


func _add_ground_rails(thick: float) -> void:
	var rails: Array[Dictionary] = TrackPaint.ground_rail_laterals(track)
	var s: float = 0.0
	while s < track.total_length - 0.001:
		var s1: float = minf(s + WALL_CHUNK_STEP, track.total_length)
		var a: TrackSample = track.sample(s)
		var b: TrackSample = track.sample(s1 if s1 < track.total_length else 0.0)
		for rail in rails:
			var lateral: float = float(rail.get("lateral", 0.0))
			var outer: bool = bool(rail.get("outer", false))
			_spawn_centerline_wall(s, s1 if s1 < track.total_length else 0.0, lateral, thick, outer, false, a)
		s = s1


func _add_overpass_walls(thick: float) -> void:
	if track.lane_changer_s1 <= track.lane_changer_s0:
		return
	var s: float = track.lane_changer_s0
	while s < track.lane_changer_s1 - 0.001:
		var s1: float = minf(s + WALL_CHUNK_STEP, track.lane_changer_s1)
		var a: TrackSample = track.sample_lane(s, track.overpass_lane)
		var b: TrackSample = track.sample_lane(s1, track.overpass_lane)
		if a.position.z < 0.06 and b.position.z < 0.06:
			s = s1
			continue
		var lats_a: Array[float] = TrackPaint.overpass_rail_laterals(track, s)
		var lats_b: Array[float] = TrackPaint.overpass_rail_laterals(track, s1)
		for i in lats_a.size():
			_spawn_overpass_wall(s, s1, lats_a[i], lats_b[i], thick, a)
		s = s1


func _spawn_centerline_wall(s0: float, s1: float, lateral: float, thick: float, outer: bool, elevated: bool, color_smp: TrackSample) -> void:
	var a_mid: Vector3 = TrackPaint.centerline_rail_point(track, s0, lateral, 0.0, elevated)
	var b_mid: Vector3 = TrackPaint.centerline_rail_point(track, s1, lateral, 0.0, elevated)
	var ta: Vector2 = track.sample(s0).tangent
	var tb: Vector2 = track.sample(s1).tangent
	var chunk := TrackWallChunk.new()
	var height: float = TrackPaint.banked_wall_height(track, color_smp, outer)
	chunk.setup_world(a_mid, b_mid, ta, tb, thick, height, TrackPaint.wall_color(color_smp, outer), outer, elevated)
	chunk.z_index = Z_BRIDGE_WALL_FAR if elevated else Z_GROUND_WALL_FAR
	if elevated:
		_bridge_walls.append(chunk)
	else:
		_ground_walls.append(chunk)
	add_child(chunk)


func _spawn_overpass_wall(s0: float, s1: float, lat0: float, lat1: float, thick: float, color_smp: TrackSample) -> void:
	var a_mid: Vector3 = TrackPaint.centerline_rail_point(track, s0, lat0, 0.0, true)
	var b_mid: Vector3 = TrackPaint.centerline_rail_point(track, s1, lat1, 0.0, true)
	# Follow the deck edge direction, which may shift across the changer.
	var delta := Vector2(b_mid.x - a_mid.x, b_mid.y - a_mid.y)
	var tangent: Vector2 = delta.normalized() if delta.length_squared() > 0.000001 else track.sample(s0).tangent
	var chunk := TrackWallChunk.new()
	var height: float = TrackPaint.banked_wall_height(track, color_smp, true)
	chunk.setup_world(a_mid, b_mid, tangent, tangent, thick, height, TrackPaint.wall_color(color_smp, true), true, true)
	chunk.z_index = Z_BRIDGE_WALL_FAR
	_bridge_walls.append(chunk)
	add_child(chunk)


func _spawn_wall(a: TrackSample, b: TrackSample, lateral: float, thick: float, outer: bool, elevated: bool) -> void:
	var chunk := TrackWallChunk.new()
	var height: float = TrackPaint.banked_wall_height(track, a, outer)
	chunk.setup(
		a, b,
		lateral,
		thick,
		height,
		TrackPaint.wall_color(a, outer),
		outer,
		elevated,
		track
	)
	if elevated:
		chunk.z_index = Z_BRIDGE_WALL_FAR
		_bridge_walls.append(chunk)
	else:
		chunk.z_index = Z_GROUND_WALL_FAR
		_ground_walls.append(chunk)
	add_child(chunk)
