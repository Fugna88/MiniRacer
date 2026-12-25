class_name IsoMath
extends RefCounted

const TILE_W: float = 88.0
const TILE_H: float = 44.0
const HEIGHT_PX: float = 64.0


static func world_to_iso(pos: Vector3) -> Vector2:
	var sx: float = (pos.x - pos.y) * (TILE_W * 0.5)
	var sy: float = (pos.x + pos.y) * (TILE_H * 0.5) - pos.z * HEIGHT_PX
	return Vector2(sx, sy)


static func heading_to_iso_angle(heading: float) -> float:
	var dir := Vector2(cos(heading), sin(heading))
	var iso := Vector2((dir.x - dir.y) * (TILE_W * 0.5), (dir.x + dir.y) * (TILE_H * 0.5))
	return iso.angle()


static func depth_key(pos: Vector3) -> float:
	return pos.x + pos.y
