class_name TrackPropsView
extends Node2D

## Deterministic off-track isometric props placed outside the outer rail.
## Placement is presentation-only and never overlaps lanes, rails, or the bridge.

const PROP_SCALE: float = 0.62
const MARGIN: float = 0.55
const SAMPLE_STEP: float = 0.18
const Z_FAR: int = -4
const Z_NEAR: int = 4

var track: RaceTrack
var track_id: String = ""
var _props: Array[Node2D] = []
var _world_positions: Array[Vector2] = []
var _clearances: Array[float] = []
var _outer_sign: float = -1.0
var _center_iso_y: float = 0.0


func setup(p_track: RaceTrack, p_track_id: String, prop_paths: Array[String]) -> void:
	track = p_track
	track_id = p_track_id
	_clear_props()
	if track == null or prop_paths.is_empty():
		return
	_outer_sign = _compute_outer_sign()
	_center_iso_y = _track_center_iso_y()
	var count: int = prop_paths.size()
	for i in count:
		var path: String = prop_paths[i]
		var tex: Texture2D = UiChrome.load_menu_texture(path)
		if tex == null:
			continue
		var radius: float = _prop_world_radius(tex)
		var placed: Dictionary = _place_prop(i, count, radius)
		if placed.is_empty():
			continue
		_spawn_prop(path, tex, placed["world"], radius, float(placed["clearance"]))


func prop_count() -> int:
	return _props.size()


func prop_world_positions() -> Array[Vector2]:
	return _world_positions.duplicate()


func min_prop_clearance() -> float:
	if _clearances.is_empty():
		return 0.0
	var lowest: float = _clearances[0]
	for value in _clearances:
		lowest = minf(lowest, value)
	return lowest


func _clear_props() -> void:
	for node in _props:
		node.queue_free()
	_props.clear()
	_world_positions.clear()
	_clearances.clear()


func _spawn_prop(path: String, tex: Texture2D, world_xy: Vector2, radius: float, clearance: float) -> void:
	var root := Node2D.new()
	root.name = path.get_file().get_basename()
	var iso: Vector2 = IsoMath.world_to_iso(Vector3(world_xy.x, world_xy.y, 0.0))
	root.position = iso
	root.z_as_relative = false
	root.z_index = Z_NEAR if iso.y >= _center_iso_y else Z_FAR

	var shadow := Sprite2D.new()
	shadow.name = "Shadow"
	shadow.texture = _shadow_texture()
	shadow.centered = true
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.position = Vector2(0.0, 8.0)
	shadow.scale = Vector2(PROP_SCALE * 1.15, PROP_SCALE * 0.72)
	shadow.modulate = Color(1, 1, 1, 0.85)
	root.add_child(shadow)

	var body := Sprite2D.new()
	body.name = "Body"
	body.texture = tex
	body.centered = true
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.scale = Vector2(PROP_SCALE, PROP_SCALE)
	body.offset = Vector2(0.0, -float(tex.get_height()) * 0.18)
	root.add_child(body)

	add_child(root)
	_props.append(root)
	_world_positions.append(world_xy)
	_clearances.append(clearance)
	var _radius: float = radius


func _place_prop(index: int, count: int, radius: float) -> Dictionary:
	var need: float = track.half_width() + MARGIN + radius
	var start_u: float = (float(index) + 0.5) / float(maxi(count, 1))
	for attempt in 24:
		var u: float = fposmod(start_u + float(attempt) * 0.035, 1.0)
		var s: float = track.total_length * u
		var candidate: Vector2 = _outer_point(s, need)
		var clearance: float = _min_track_distance(candidate) - track.half_width()
		if clearance >= MARGIN + radius * 0.85 and not _inside_infield(candidate):
			return {"world": candidate, "clearance": clearance}
	# Last-resort AABB corner, still outside the bounding margin.
	var fallback: Vector2 = _aabb_fallback(index, need)
	return {
		"world": fallback,
		"clearance": _min_track_distance(fallback) - track.half_width(),
	}


func _outer_point(s: float, distance: float) -> Vector2:
	var smp: TrackSample = track.sample(s)
	var left: Vector2 = IsoMath.left_normal(smp.tangent)
	var outward: Vector2 = left * _outer_sign
	if outward.length_squared() < 0.0001:
		outward = Vector2(1.0, 0.0)
	else:
		outward = outward.normalized()
	return Vector2(smp.position.x, smp.position.y) + outward * distance


func _aabb_fallback(index: int, distance: float) -> Vector2:
	var bounds: Rect2 = _track_bounds()
	var corners: Array[Vector2] = [
		bounds.position + Vector2(-distance, -distance),
		Vector2(bounds.end.x + distance, bounds.position.y - distance),
		bounds.end + Vector2(distance, distance),
		Vector2(bounds.position.x - distance, bounds.end.y + distance),
	]
	return corners[index % corners.size()]


func _min_track_distance(world_xy: Vector2) -> float:
	var best: float = INF
	var s: float = 0.0
	while s < track.total_length:
		var smp: TrackSample = track.sample(s)
		var d: float = world_xy.distance_to(Vector2(smp.position.x, smp.position.y))
		best = minf(best, d)
		s += SAMPLE_STEP
	return best


func _inside_infield(world_xy: Vector2) -> bool:
	var poly := PackedVector2Array()
	var inner_lat: float = track.lane_center(0) + track.lane_width * 0.5 + track.wall_thickness
	var s: float = 0.0
	while s < track.total_length:
		var edge: Vector3 = track.world_position(s, inner_lat)
		poly.append(Vector2(edge.x, edge.y))
		s += 0.35
	if poly.size() < 3:
		return false
	return Geometry2D.is_point_in_polygon(world_xy, poly)


func _compute_outer_sign() -> float:
	# Positive signed area means CCW travel; outer rail is then opposite the left normal.
	var area: float = 0.0
	var prev: TrackSample = track.sample(0.0)
	var s: float = 0.25
	while s <= track.total_length:
		var smp: TrackSample = track.sample(minf(s, track.total_length))
		area += prev.position.x * smp.position.y - smp.position.x * prev.position.y
		prev = smp
		s += 0.25
	return -1.0 if area >= 0.0 else 1.0


func _track_center_iso_y() -> float:
	var sum: float = 0.0
	var n: int = 0
	var s: float = 0.0
	while s < track.total_length:
		var smp: TrackSample = track.sample(s)
		sum += IsoMath.world_to_iso(smp.position).y
		n += 1
		s += 0.6
	return sum / float(maxi(n, 1))


func _track_bounds() -> Rect2:
	var min_x: float = INF
	var min_y: float = INF
	var max_x: float = -INF
	var max_y: float = -INF
	var s: float = 0.0
	while s < track.total_length:
		var smp: TrackSample = track.sample(s)
		min_x = minf(min_x, smp.position.x)
		min_y = minf(min_y, smp.position.y)
		max_x = maxf(max_x, smp.position.x)
		max_y = maxf(max_y, smp.position.y)
		s += 0.25
	return Rect2(min_x, min_y, max_x - min_x, max_y - min_y)


func _prop_world_radius(tex: Texture2D) -> float:
	var px: float = maxf(float(tex.get_width()), float(tex.get_height())) * PROP_SCALE * 0.5
	# Conservative: one world unit is about 49 iso pixels on this projection.
	return maxf(px / 42.0, 0.55)


static var _cached_shadow: Texture2D


static func _shadow_texture() -> Texture2D:
	if _cached_shadow != null:
		return _cached_shadow
	var size: int = 48
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx: float = 23.5
	var cy: float = 23.5
	for y in size:
		for x in size:
			var nx: float = (float(x) - cx) / 18.0
			var ny: float = (float(y) - cy) / 9.0
			var d: float = nx * nx + ny * ny
			if d <= 1.0:
				img.set_pixel(x, y, Color(0.02, 0.03, 0.04, (1.0 - d) * 0.50))
	_cached_shadow = ImageTexture.create_from_image(img)
	return _cached_shadow
