extends Node2D

## Bridges deterministic RaceSim with isometric presentation, camera and HUD.
## The player never drives: Mini4WD races are observational.

const COUNTDOWN_SEC: float = 3.0
const PRESET_ORDER: Array[String] = ["bilanciata", "alta_velocita", "alta_stabilita"]

var catalog: Catalog
var sim: RaceSim
var track: RaceTrack
var hud: RaceHud
var camera: Camera2D
var world: Node2D
var track_view: TrackView

var player_preset: String = "bilanciata"
var race_seed: int = 20261225
var countdown: float = COUNTDOWN_SEC
var accum: float = 0.0
var prev_snap: Dictionary = {}
var curr_snap: Dictionary = {}

var car_sprites: Array[Sprite2D] = []
var shadow_sprites: Array[Sprite2D] = []
var car_frames: Array = []
var shadow_tex: Texture2D


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.11, 0.26, 0.16))
	catalog = Catalog.new()
	catalog.load_all()
	track = catalog.build_track("loop_v01")
	shadow_tex = SpriteFactory.make_shadow_texture()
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
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			_select_preset("bilanciata")
		elif event.keycode == KEY_2:
			_select_preset("alta_velocita")
		elif event.keycode == KEY_3:
			_select_preset("alta_stabilita")


func _build_world() -> void:
	world = Node2D.new()
	world.name = "World"
	world.y_sort_enabled = true
	add_child(world)

	track_view = TrackView.new()
	track_view.name = "TrackView"
	track_view.z_index = -10
	track_view.setup(track)
	world.add_child(track_view)


func _build_camera() -> void:
	camera = Camera2D.new()
	camera.name = "RaceCamera"
	camera.enabled = true
	camera.position_smoothing_enabled = false
	camera.zoom = Vector2(1.45, 1.45)
	add_child(camera)
	camera.make_current()


func _build_hud() -> void:
	hud = RaceHud.new()
	hud.name = "HUD"
	hud.preset_selected.connect(_select_preset)
	hud.restart_pressed.connect(_start_race)
	add_child(hud)
	hud.set_active_preset(player_preset)


func _select_preset(preset_id: String) -> void:
	player_preset = preset_id
	if hud != null:
		hud.set_active_preset(player_preset)
	_start_race()


func _start_race() -> void:
	var config := RaceConfig.new()
	config.track_id = track.id
	config.seed = race_seed
	config.player_index = 0
	config.setups.clear()
	config.setups.append(catalog.assemble_setup(player_preset))
	for preset_id in PRESET_ORDER:
		if preset_id == player_preset:
			continue
		config.setups.append(catalog.assemble_setup(preset_id))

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
		camera.reset_smoothing()


func _rebuild_car_views() -> void:
	for sprite in car_sprites:
		sprite.queue_free()
	for sprite in shadow_sprites:
		sprite.queue_free()
	car_sprites.clear()
	shadow_sprites.clear()
	car_frames.clear()

	var cars: Array = curr_snap.get("cars", [])
	for i in cars.size():
		var car: Dictionary = cars[i]
		var color := Color.html(str(car.get("color_hex", "#ffffff")))
		car_frames.append(SpriteFactory.make_car_frames(color))

		var shadow := Sprite2D.new()
		shadow.texture = shadow_tex
		shadow.centered = true
		shadow.scale = Vector2(1.7, 1.7)
		shadow.z_index = 0
		world.add_child(shadow)
		shadow_sprites.append(shadow)

		var body := Sprite2D.new()
		body.centered = true
		body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		body.scale = Vector2(1.25, 1.25)
		body.z_index = 1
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

		var ground := Vector3(pos.x, pos.y, 0.0)
		var shadow_iso: Vector2 = IsoMath.world_to_iso(ground)
		var car_iso: Vector2 = IsoMath.world_to_iso(pos)
		var height: float = pos.z
		var shadow: Sprite2D = shadow_sprites[i]
		shadow.position = shadow_iso
		var shadow_scale: float = clampf(1.7 - height * 0.55, 1.05, 1.8)
		shadow.scale = Vector2(shadow_scale, shadow_scale)
		shadow.modulate = Color(1, 1, 1, clampf(0.95 - height * 0.45, 0.35, 0.95))

		var body: Sprite2D = car_sprites[i]
		body.position = car_iso
		var frames: Array = car_frames[i]
		var frame_idx: int = SpriteFactory.heading_to_frame(heading)
		body.texture = frames[frame_idx]
		body.z_index = 2 + int(IsoMath.depth_key(pos))
		shadow.z_index = 1 + int(IsoMath.depth_key(ground))
		if bool(now.get("course_out", false)):
			body.modulate = Color(1.0, 0.7, 0.7)
		else:
			body.modulate = Color.WHITE


func _follow_camera(delta: float) -> void:
	if camera == null or curr_snap.is_empty():
		return
	var target: Vector2 = _player_iso(curr_snap)
	camera.position = camera.position.lerp(target, clampf(delta * 12.0, 0.0, 1.0))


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
