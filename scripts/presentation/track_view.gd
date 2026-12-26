class_name TrackView
extends Node2D

## Presentation root for the 4-lane circuit.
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
const WALL_CHUNK_STEP: int = 3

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
		# Larger iso Y is closer to the camera, so that rail covers the car.
		chunk.z_index = z_near if chunk.depth_iso_y > car_depth + 0.8 else z_far


func _build_wall_chunks() -> void:
	_ground_walls.clear()
	_bridge_walls.clear()
	if track == null or _samples.size() < 2:
		return
	var thick: float = TrackPaint.wall_draw_thickness(track)
	var height: float = TrackPaint.wall_draw_height(track)
	var walls: Array[Dictionary] = TrackPaint.wall_laterals(track)
	var i: int = 0
	while i < _samples.size() - 1:
		var j: int = mini(i + WALL_CHUNK_STEP, _samples.size() - 1)
		var a: TrackSample = _samples[i]
		var b: TrackSample = _samples[j]
		var elevated: bool = (a.position.z + b.position.z) * 0.5 > 0.06
		for wall in walls:
			var chunk := TrackWallChunk.new()
			var outer: bool = bool(wall["outer"])
			chunk.setup(
				a, b,
				float(wall["lateral"]),
				thick,
				height,
				TrackPaint.wall_color(a, outer),
				outer,
				elevated
			)
			if elevated:
				chunk.z_index = Z_BRIDGE_WALL_FAR
				_bridge_walls.append(chunk)
			else:
				chunk.z_index = Z_GROUND_WALL_FAR
				_ground_walls.append(chunk)
			add_child(chunk)
		i = j
