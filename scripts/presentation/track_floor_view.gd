class_name TrackFloorView
extends Node2D

## World-anchored seamless floor under the isometric track.
## The sprite region follows the camera so PC and mobile views never show empty borders.

const TILE: float = 512.0
const Z_FLOOR: int = -20

var _sprite: Sprite2D


func setup(texture: Texture2D) -> void:
	z_as_relative = false
	z_index = Z_FLOOR
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite = Sprite2D.new()
	_sprite.name = "FloorSprite"
	_sprite.centered = false
	_sprite.texture = texture
	_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.region_enabled = true
	add_child(_sprite)


func cover_camera(camera: Camera2D) -> void:
	if camera == null or _sprite == null or _sprite.texture == null:
		return
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var vp: Vector2 = viewport.get_visible_rect().size
	var zoom_x: float = maxf(camera.zoom.x, 0.001)
	var zoom_y: float = maxf(camera.zoom.y, 0.001)
	var half := Vector2(vp.x / zoom_x, vp.y / zoom_y) * 0.5
	var pad := Vector2(TILE, TILE)
	var top_left: Vector2 = camera.global_position - half - pad
	var size: Vector2 = half * 2.0 + pad * 2.0
	_sprite.position = top_left
	_sprite.region_rect = Rect2(top_left, size)
