class_name TrackWallChunk
extends Node2D

## One short spondina span. Drawn once; z-index is updated against the car.

var depth_iso_y: float = 0.0
var elevated: bool = false
var _a: TrackSample
var _b: TrackSample
var _lateral: float = 0.0
var _thick: float = 0.07
var _height: float = 0.22
var _color: Color = Color.WHITE
var _outer: bool = true
var _ready_draw: bool = false


func setup(
	a: TrackSample,
	b: TrackSample,
	lateral: float,
	thick: float,
	height: float,
	color: Color,
	outer: bool,
	p_elevated: bool
) -> void:
	_a = a
	_b = b
	_lateral = lateral
	_thick = thick
	_height = height
	_color = color
	_outer = outer
	elevated = p_elevated
	var mid := Vector3(
		(a.position.x + b.position.x) * 0.5,
		(a.position.y + b.position.y) * 0.5,
		(a.position.z + b.position.z) * 0.5
	)
	var wall_mid: Vector3 = IsoMath.offset_point(mid, a.tangent, lateral)
	# Depth uses the ground footprint so elevated decks sort like the 2.5D camera.
	depth_iso_y = IsoMath.world_to_iso(Vector3(wall_mid.x, wall_mid.y, 0.0)).y
	_ready_draw = true
	queue_redraw()


func _draw() -> void:
	if not _ready_draw or _a == null or _b == null:
		return
	TrackPaint.draw_wall_segment(self, _a, _b, _lateral, _thick, _height, _color)
	var top_a: Vector3 = IsoMath.offset_point(_a.position, _a.tangent, _lateral)
	var top_b: Vector3 = IsoMath.offset_point(_b.position, _b.tangent, _lateral)
	top_a.z += _height
	top_b.z += _height
	var crown: Color = _color.lightened(0.16)
	draw_line(IsoMath.world_to_iso(top_a), IsoMath.world_to_iso(top_b), crown, 3.2 if _outer else 2.4)
