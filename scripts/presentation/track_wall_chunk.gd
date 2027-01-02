class_name TrackWallChunk
extends Node2D

## One short spondina span. Drawn once; z-index is updated against the car.

var depth_iso_y: float = 0.0
var elevated: bool = false
var _a: TrackSample
var _b: TrackSample
var _lateral: float = 0.0
var _thick: float = 0.028
var _height: float = 0.22
var _color: Color = Color.WHITE
var _outer: bool = true
var _ready_draw: bool = false
var _face: PackedVector2Array = PackedVector2Array()
var _cap: PackedVector2Array = PackedVector2Array()
var _crown_a: Vector2 = Vector2.ZERO
var _crown_b: Vector2 = Vector2.ZERO
var _edge_a0: Vector2 = Vector2.ZERO
var _edge_a1: Vector2 = Vector2.ZERO
var _edge_b0: Vector2 = Vector2.ZERO
var _edge_b1: Vector2 = Vector2.ZERO


var _world_ready: bool = false
var _world_a: Vector3 = Vector3.ZERO
var _world_b: Vector3 = Vector3.ZERO
var _world_tangent_a: Vector2 = Vector2.RIGHT
var _world_tangent_b: Vector2 = Vector2.RIGHT


func setup(
	a: TrackSample,
	b: TrackSample,
	lateral: float,
	thick: float,
	height: float,
	color: Color,
	outer: bool,
	p_elevated: bool,
	track: RaceTrack = null
) -> void:
	_a = a
	_b = b
	_lateral = lateral
	_thick = thick
	_height = height
	_color = color
	_outer = outer
	elevated = p_elevated
	_world_ready = false
	_precompute(track)
	var wall_a: Vector3 = TrackPaint.wall_point(track, a, lateral) if track != null else IsoMath.offset_point(a.position, a.tangent, lateral)
	var wall_b: Vector3 = TrackPaint.wall_point(track, b, lateral) if track != null else IsoMath.offset_point(b.position, b.tangent, lateral)
	_finish_setup(wall_a, wall_b)


func setup_world(
	a_mid: Vector3,
	b_mid: Vector3,
	tangent_a: Vector2,
	tangent_b: Vector2,
	thick: float,
	height: float,
	color: Color,
	outer: bool,
	p_elevated: bool
) -> void:
	_world_ready = true
	_world_a = a_mid
	_world_b = b_mid
	_world_tangent_a = tangent_a
	_world_tangent_b = tangent_b
	_thick = thick
	_height = height
	_color = color
	_outer = outer
	elevated = p_elevated
	_a = TrackSample.new()
	_b = TrackSample.new()
	_precompute_world()
	_finish_setup(a_mid, b_mid)


func _finish_setup(wall_a: Vector3, wall_b: Vector3) -> void:
	var wall_mid := Vector3(
		(wall_a.x + wall_b.x) * 0.5,
		(wall_a.y + wall_b.y) * 0.5,
		(wall_a.z + wall_b.z) * 0.5
	)
	depth_iso_y = IsoMath.world_to_iso(wall_mid).y
	_ready_draw = true
	set_process(false)
	queue_redraw()


func _precompute_world() -> void:
	var a_out: Vector3 = IsoMath.offset_point(_world_a, _world_tangent_a, _thick * 0.5)
	var a_in: Vector3 = IsoMath.offset_point(_world_a, _world_tangent_a, -_thick * 0.5)
	var b_out: Vector3 = IsoMath.offset_point(_world_b, _world_tangent_b, _thick * 0.5)
	var b_in: Vector3 = IsoMath.offset_point(_world_b, _world_tangent_b, -_thick * 0.5)
	_build_faces(a_out, a_in, b_out, b_in)
	_crown_a = IsoMath.world_to_iso(Vector3(_world_a.x, _world_a.y, _world_a.z + _height))
	_crown_b = IsoMath.world_to_iso(Vector3(_world_b.x, _world_b.y, _world_b.z + _height))


func _precompute(track: RaceTrack) -> void:
	var a_out: Vector3 = TrackPaint.wall_point(track, _a, _lateral + _thick * 0.5) if track != null else IsoMath.offset_point(_a.position, _a.tangent, _lateral + _thick * 0.5)
	var a_in: Vector3 = TrackPaint.wall_point(track, _a, _lateral - _thick * 0.5) if track != null else IsoMath.offset_point(_a.position, _a.tangent, _lateral - _thick * 0.5)
	var b_out: Vector3 = TrackPaint.wall_point(track, _b, _lateral + _thick * 0.5) if track != null else IsoMath.offset_point(_b.position, _b.tangent, _lateral + _thick * 0.5)
	var b_in: Vector3 = TrackPaint.wall_point(track, _b, _lateral - _thick * 0.5) if track != null else IsoMath.offset_point(_b.position, _b.tangent, _lateral - _thick * 0.5)
	_build_faces(a_out, a_in, b_out, b_in)
	var crown_a: Vector3 = TrackPaint.wall_point(track, _a, _lateral, _height) if track != null else IsoMath.offset_point(_a.position, _a.tangent, _lateral)
	var crown_b: Vector3 = TrackPaint.wall_point(track, _b, _lateral, _height) if track != null else IsoMath.offset_point(_b.position, _b.tangent, _lateral)
	if track == null:
		crown_a.z += _height
		crown_b.z += _height
	_crown_a = IsoMath.world_to_iso(crown_a)
	_crown_b = IsoMath.world_to_iso(crown_b)


func _build_faces(a_out: Vector3, a_in: Vector3, b_out: Vector3, b_in: Vector3) -> void:
	var a_out_t := Vector3(a_out.x, a_out.y, a_out.z + _height)
	var a_in_t := Vector3(a_in.x, a_in.y, a_in.z + _height)
	var b_out_t := Vector3(b_out.x, b_out.y, b_out.z + _height)
	var b_in_t := Vector3(b_in.x, b_in.y, b_in.z + _height)
	var iso_a_out: Vector2 = IsoMath.world_to_iso(a_out)
	var iso_b_out: Vector2 = IsoMath.world_to_iso(b_out)
	var iso_a_in: Vector2 = IsoMath.world_to_iso(a_in)
	var iso_b_in: Vector2 = IsoMath.world_to_iso(b_in)
	var use_out: bool = (iso_a_out.y + iso_b_out.y) >= (iso_a_in.y + iso_b_in.y)
	var base_a: Vector3 = a_out if use_out else a_in
	var base_b: Vector3 = b_out if use_out else b_in
	var top_a: Vector3 = a_out_t if use_out else a_in_t
	var top_b: Vector3 = b_out_t if use_out else b_in_t
	_face = PackedVector2Array([
		IsoMath.world_to_iso(base_a),
		IsoMath.world_to_iso(base_b),
		IsoMath.world_to_iso(top_b),
		IsoMath.world_to_iso(top_a),
	])
	_cap = PackedVector2Array([
		IsoMath.world_to_iso(a_out_t),
		IsoMath.world_to_iso(a_in_t),
		IsoMath.world_to_iso(b_in_t),
		IsoMath.world_to_iso(b_out_t),
	])
	_edge_a0 = IsoMath.world_to_iso(a_out_t)
	_edge_a1 = IsoMath.world_to_iso(b_out_t)
	_edge_b0 = IsoMath.world_to_iso(a_in_t)
	_edge_b1 = IsoMath.world_to_iso(b_in_t)


func segment_a() -> Vector2:
	return _crown_a


func segment_b() -> Vector2:
	return _crown_b


func distance_to_point(point: Vector2) -> float:
	var ab: Vector2 = _crown_b - _crown_a
	var denom: float = ab.length_squared()
	if denom <= 0.0001:
		return point.distance_to(_crown_a)
	var t: float = clampf((point - _crown_a).dot(ab) / denom, 0.0, 1.0)
	return point.distance_to(_crown_a + ab * t)


func overlaps_rect(rect: Rect2) -> bool:
	if rect.has_point(_crown_a) or rect.has_point(_crown_b):
		return true
	var grown: Rect2 = rect.grow(2.0)
	return grown.intersects(Rect2(_crown_a, Vector2.ZERO).expand(_crown_b))


func _draw() -> void:
	if not _ready_draw or _a == null or _b == null:
		return
	TrackPaint.draw_quad_tris(self, _face, _color.darkened(0.16))
	TrackPaint.draw_quad_tris(self, _cap, _color.lightened(0.10))
	draw_line(_edge_a0, _edge_a1, _color.lightened(0.18), 1.15)
	draw_line(_edge_b0, _edge_b1, _color.lightened(0.12), 0.95)
	draw_line(_crown_a, _crown_b, _color.lightened(0.16), 1.35 if _outer else 1.05)
