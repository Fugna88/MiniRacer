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
const WALL_CHUNK_STEP: int = 8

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


func car_draw_z(car_iso: Vector2, on_bridge: bool, under_bridge: bool) -> int:
	if on_bridge:
		return Z_CAR_BRIDGE
	if under_bridge or point_under_bridge(car_iso):
		return Z_CAR_GROUND
	return Z_CAR_GROUND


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
		chunk.z_index = z_near if chunk.depth_iso_y > car_depth + 0.8 else z_far


func _build_wall_chunks() -> void:
	_ground_walls.clear()
	_bridge_walls.clear()
	if track == null:
		return
	var thick: float = TrackPaint.wall_draw_thickness(track)
	for lane in track.lane_count:
		var lane_samples: Array[TrackSample] = track.sample_lane_polyline(lane, 0.10)
		_add_lane_walls(lane_samples, lane, thick)
	_add_overpass_walls(thick)


func _add_lane_walls(lane_samples: Array[TrackSample], lane: int, thick: float) -> void:
	if lane_samples.size() < 2:
		return
	var i: int = 0
	while i < lane_samples.size() - 1:
		var j: int = mini(i + WALL_CHUNK_STEP, lane_samples.size() - 1)
		var a: TrackSample = lane_samples[i]
		var b: TrackSample = lane_samples[j]
		if a.on_bridge or b.on_bridge:
			i = j
			continue
		var half: float = track.lane_width * 0.5 + track.wall_thickness * 0.5
		if lane == 0:
			_spawn_wall(a, b, half, thick, true, false)
		if lane == track.lane_count - 1:
			_spawn_wall(a, b, -half, thick, true, false)
		if lane < track.lane_count - 1:
			_spawn_wall(a, b, -half, thick, false, false)
		i = j


func _add_overpass_walls(thick: float) -> void:
	var lane_samples: Array[TrackSample] = track.sample_lane_polyline(track.overpass_lane, 0.10)
	var i: int = 0
	while i < lane_samples.size() - 1:
		var j: int = mini(i + WALL_CHUNK_STEP, lane_samples.size() - 1)
		var a: TrackSample = lane_samples[i]
		var b: TrackSample = lane_samples[j]
		if a.position.z < 0.06 and b.position.z < 0.06:
			i = j
			continue
		var half: float = track.lane_width * 0.5 + track.wall_thickness * 0.5
		_spawn_wall(a, b, half, thick, true, true)
		_spawn_wall(a, b, -half, thick, true, true)
		i = j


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
