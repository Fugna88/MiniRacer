extends Node2D

## Bridges deterministic RaceSim with isometric presentation, camera and HUD.
## The player never drives: Mini4WD races are observational.

const COUNTDOWN_SEC: float = 3.0
const CAMERA_ZOOM_WIDE: float = 4.85
const CAMERA_ZOOM_COMPACT: float = 4.35
const CAMERA_ZOOM_VERTICAL: float = 4.55

var catalog: Catalog
var sim: RaceSim
var track: RaceTrack
var hud: RaceHud
var camera: Camera2D
var world: Node2D
var track_view: TrackView

var loadout: Dictionary = {}
var race_seed: int = 20261225
var countdown: float = COUNTDOWN_SEC
var accum: float = 0.0
var prev_snap: Dictionary = {}
var curr_snap: Dictionary = {}

var car_sprites: Array[Sprite2D] = []
var shadow_sprites: Array[Sprite2D] = []
var car_frames: Array = []
var shadow_tex: Texture2D
var _car_frame_idx: Array[int] = []
var _follow_iso: Vector2 = Vector2.ZERO
var _car_scale: float = 1.0


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.11, 0.26, 0.16))
	catalog = Catalog.new()
	catalog.load_all()
	track = catalog.build_track(Catalog.DEFAULT_TRACK_ID)
	loadout = catalog.stock_loadout()
	shadow_tex = SpriteFactory.make_shadow_texture()
	_car_scale = SpriteFactory.display_scale()
	_build_world()
	_build_camera()
	_build_hud()
	_start_race()


func _process(delta: float) -> void:
	if sim == null:
		return
	if countdown > 0.0:
		countdown = maxf(0.0, countdown - delta)
		_render(1.0)
		_update_hud()
		_follow_camera(delta)
		return

	accum += delta
	while accum >= RaceSim.FIXED_DT:
		prev_snap = curr_snap
		sim.step()
		curr_snap = sim.snapshot()
		accum -= RaceSim.FIXED_DT
	var alpha: float = clampf(accum / RaceSim.FIXED_DT, 0.0, 1.0)
	_render(alpha)
	_update_hud()
	_follow_camera(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and event.keycode == KEY_R):
		_start_race()


func _build_world() -> void:
	world = Node2D.new()
	world.name = "World"
	world.y_sort_enabled = false
	add_child(world)

	track_view = TrackView.new()
	track_view.name = "TrackView"
	track_view.setup(track)
	world.add_child(track_view)


func _build_camera() -> void:
	camera = Camera2D.new()
	camera.name = "RaceCamera"
	camera.enabled = true
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 12.0
	camera.zoom = Vector2(CAMERA_ZOOM_WIDE, CAMERA_ZOOM_WIDE)
	add_child(camera)
	camera.make_current()
	get_viewport().size_changed.connect(_update_camera_zoom)
	_update_camera_zoom()


func _update_camera_zoom() -> void:
	if camera == null:
		return
	var width: float = get_viewport().get_visible_rect().size.x
	var height: float = get_viewport().get_visible_rect().size.y
	var display_width: float = float(DisplayServer.window_get_size().x)
	var display_height: float = float(DisplayServer.window_get_size().y)
	if OS.has_feature("web"):
		var js_width: Variant = JavaScriptBridge.eval("window.innerWidth", true)
		var js_height: Variant = JavaScriptBridge.eval("window.innerHeight", true)
		if js_width != null and float(js_width) > 0.0:
			display_width = float(js_width)
		if js_height != null and float(js_height) > 0.0:
			display_height = float(js_height)
	var compact: bool = width < 720.0 or (display_width > 0.0 and display_width < 720.0)
	var vertical: bool = hud != null and hud.is_vertical_layout()
	if not vertical:
		vertical = height > width + 40.0 or (display_height > display_width + 40.0)
	var z: float = CAMERA_ZOOM_WIDE
	if vertical:
		z = CAMERA_ZOOM_VERTICAL
	elif compact:
		z = CAMERA_ZOOM_COMPACT
	camera.zoom = Vector2(z, z)


func _build_hud() -> void:
	hud = RaceHud.new()
	hud.name = "HUD"
	hud.loadout_changed.connect(_on_loadout_changed)
	hud.restart_pressed.connect(_start_race)
	hud.layout_changed.connect(_on_layout_changed)
	add_child(hud)
	hud.bind_catalog(catalog, loadout)
	var setup: CarSetup = catalog.assemble_setup(loadout)
	hud.bind_track(track, Color.html(setup.color_hex))


func _on_layout_changed(_vertical: bool) -> void:
	_update_camera_zoom()


func _on_loadout_changed(new_loadout: Dictionary) -> void:
	loadout = new_loadout.duplicate(true)
	_start_race()


func _start_race() -> void:
	var config := RaceConfig.new()
	config.track_id = track.id
	config.seed = race_seed
	config.player_index = 0
	config.player_lane = track.player_lane
	config.setups.clear()
	config.setups.append(catalog.assemble_setup(loadout))

	sim = RaceSim.new()
	sim.start(config, track)
	curr_snap = sim.snapshot()
	prev_snap = curr_snap
	countdown = COUNTDOWN_SEC
	accum = 0.0
	_rebuild_car_views()
	_render(1.0)
	_update_hud()
	if camera != null and not curr_snap.is_empty():
		camera.position = _player_iso(curr_snap)
		_follow_iso = camera.position
		camera.reset_smoothing()


func _rebuild_car_views() -> void:
	for sprite in car_sprites:
		sprite.queue_free()
	for sprite in shadow_sprites:
		sprite.queue_free()
	car_sprites.clear()
	shadow_sprites.clear()
	car_frames.clear()
	_car_frame_idx.clear()

	var cars: Array = curr_snap.get("cars", [])
	for i in cars.size():
		var car: Dictionary = cars[i]
		var color := Color.html(str(car.get("color_hex", "#ffffff")))
		car_frames.append(SpriteFactory.make_car_frames(color))
		_car_frame_idx.append(-1)

		var shadow := Sprite2D.new()
		shadow.texture = shadow_tex
		shadow.centered = true
		shadow.scale = Vector2(_car_scale * 1.15, _car_scale * 1.15)
		world.add_child(shadow)
		shadow_sprites.append(shadow)

		var body := Sprite2D.new()
		body.centered = true
		body.offset = Vector2(0.0, -6.0)
		body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		body.scale = Vector2(_car_scale, _car_scale)
		world.add_child(body)
		car_sprites.append(body)


func _render(alpha: float) -> void:
	if curr_snap.is_empty():
		return
	var cars_now: Array = curr_snap.get("cars", [])
	var cars_prev: Array = prev_snap.get("cars", cars_now)
	for i in cars_now.size():
		if i >= car_sprites.size():
			break
		var now: Dictionary = cars_now[i]
		var prev: Dictionary = cars_prev[i] if i < cars_prev.size() else now
		var pos_now: Vector3 = now.get("position", Vector3.ZERO)
		var pos_prev: Vector3 = prev.get("position", pos_now)
		var pos: Vector3 = pos_prev.lerp(pos_now, alpha)
		var heading: float = lerp_angle(float(prev.get("heading", 0.0)), float(now.get("heading", 0.0)), alpha)
		var elevated: bool = (
			bool(now.get("on_bridge", false))
			or bool(now.get("on_ramp", false))
			or pos.z >= 0.08
		)
		var under: bool = (not elevated) and (
			bool(now.get("on_underpass", false))
			or track.is_under_bridge_xy(pos)
			or track_view.point_under_bridge(IsoMath.world_to_iso(Vector3(pos.x, pos.y, 0.0)))
		)

		var shadow_iso: Vector2 = IsoMath.world_to_iso(Vector3(pos.x, pos.y, pos.z))
		var car_iso: Vector2 = IsoMath.world_to_iso(pos)
		var ground_iso: Vector2 = IsoMath.world_to_iso(Vector3(pos.x, pos.y, 0.0))
		var height: float = pos.z
		var shadow: Sprite2D = shadow_sprites[i]
		shadow.position = shadow_iso + Vector2(0.0, 4.0 * _car_scale)
		var shadow_scale: float = _car_scale * clampf(1.15 - height * 0.08, 0.92, 1.18)
		shadow.scale = Vector2(shadow_scale, shadow_scale)

		var body: Sprite2D = car_sprites[i]
		body.position = car_iso
		var frames: Array = car_frames[i]
		var frame_idx: int = SpriteFactory.heading_to_frame(heading)
		if _car_frame_idx[i] != frame_idx:
			body.texture = frames[frame_idx]
			_car_frame_idx[i] = frame_idx
		var occ_point: Vector2 = ground_iso if under else car_iso
		body.z_index = track_view.car_draw_z(occ_point, elevated, under)
		shadow.z_index = track_view.shadow_draw_z(occ_point, elevated, under)
		if bool(now.get("course_out", false)):
			body.modulate = Color(1.0, 0.7, 0.7)
		else:
			body.modulate = Color.WHITE
		if i == 0:
			_follow_iso = car_iso
			track_view.update_occlusion(ground_iso, elevated)


func _follow_camera(delta: float) -> void:
	if camera == null:
		return
	var target: Vector2 = _follow_iso
	if target == Vector2.ZERO and not curr_snap.is_empty():
		target = _player_iso(curr_snap)
	if camera.position.distance_to(target) > 80.0:
		camera.position = target
		camera.reset_smoothing()
	else:
		camera.position = camera.position.lerp(target, clampf(delta * 14.0, 0.0, 1.0))


func _player_iso(snap: Dictionary) -> Vector2:
	var cars: Array = snap.get("cars", [])
	if cars.is_empty():
		return Vector2.ZERO
	var car: Dictionary = cars[0]
	var pos: Vector3 = car.get("position", Vector3.ZERO)
	return IsoMath.world_to_iso(pos)


func _update_hud() -> void:
	if hud == null or curr_snap.is_empty():
		return
	hud.update_from_snapshot(curr_snap, 0, track.laps, countdown)
