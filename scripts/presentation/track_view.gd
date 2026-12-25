class_name TrackView
extends Node2D

## Presentation root for the 4-lane circuit.
## Ground, bridge shadow and overpass are separate layers so the car can
## pass under the deck with correct 2D occlusion.

const Z_GROUND: int = -40
const Z_BRIDGE_SHADOW: int = -20
const Z_CAR_UNDER: int = 10
const Z_BRIDGE: int = 40
const Z_CAR_OPEN: int = 55
const Z_CAR_BRIDGE: int = 70

var track: RaceTrack
var ground: TrackGroundView
var bridge_shadow: TrackBridgeView
var bridge: TrackBridgeView
var _samples: Array[TrackSample] = []
var _occlusion: PackedVector2Array = PackedVector2Array()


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


func car_draw_z(car_iso: Vector2, on_bridge: bool, under_bridge: bool) -> int:
	if on_bridge:
		return Z_CAR_BRIDGE
	if under_bridge or point_under_bridge(car_iso):
		return Z_CAR_UNDER
	return Z_CAR_OPEN


func shadow_draw_z(car_iso: Vector2, on_bridge: bool, under_bridge: bool) -> int:
	return car_draw_z(car_iso, on_bridge, under_bridge) - 1


func point_under_bridge(iso: Vector2) -> bool:
	if _occlusion.size() < 3:
		return false
	return Geometry2D.is_point_in_polygon(iso, _occlusion)
