class_name RaceController
extends Node2D

## Bridges deterministic RaceSim with isometric presentation, camera and HUD.
## The player never drives: Mini4WD races are observational.

signal menu_requested
signal session_changed(loadout: Dictionary)
signal layout_changed(vertical: bool)
signal race_finished(result: Dictionary)

const COUNTDOWN_SEC: float = 3.0
const CAMERA_ZOOM_WIDE: float = 6.30
const CAMERA_ZOOM_COMPACT: float = 5.66
const CAMERA_ZOOM_VERTICAL: float = 5.92
const AI_COLORS: Array[String] = ["#1d4ed8", "#16a34a", "#eab308"]
const AI_NAMES: Array[String] = ["Blu", "Verde", "Gialla"]

var catalog: Catalog
var sim: RaceSim
var track: RaceTrack
var hud: RaceHud
var camera: Camera2D
var world: Node2D
var track_view: TrackView
var floor_view: TrackFloorView
var props_view: TrackPropsView

var loadout: Dictionary = {}
var race_seed: int = 20261225
var selected_car_id: String = Catalog.DEFAULT_CAR_ID
var selected_track_id: String = Catalog.DEFAULT_TRACK_ID
var _prepared_vertical: bool = false
var _prepared_layout_locked: bool = false
var _race_index: int = 0
var countdown: float = COUNTDOWN_SEC
var accum: float = 0.0
var prev_snap: Dictionary = {}
var curr_snap: Dictionary = {}

var car_sprites: Array[Sprite2D] = []
var shadow_sprites: Array[Sprite2D] = []
var car_frames: Array = []
var shadow_tex: Texture2D
var _car_frame_idx: Array[int] = []
var _car_model_ids: Array[String] = []
var _follow_iso: Vector2 = Vector2.ZERO
var _car_scale: float = 1.0
var _shadow_scale: float = 0.78
var career_opts: Dictionary = {}
var _career_mode: bool = false
var _career_result_shown: bool = false
var _result_layer: CanvasLayer
var _lap_times: RaceLapTimes = RaceLapTimes.new()
var _rail_clip_shader: Shader


func prepare_session(
	p_catalog: Catalog,
	car_id: String,
	track_id: String,
	p_loadout: Dictionary,
	vertical: bool,
	layout_locked: bool,
	p_career_opts: Dictionary = {}
) -> void:
	catalog = p_catalog
	selected_car_id = car_id
	selected_track_id = track_id
	loadout = p_loadout.duplicate(true)
	_prepared_vertical = vertical
	_prepared_layout_locked = layout_locked
	career_opts = p_career_opts.duplicate(true)
	_career_mode = not career_opts.is_empty()


func current_loadout() -> Dictionary:
	return loadout.duplicate(true)


func is_vertical_layout() -> bool:
	return hud != null and hud.is_vertical_layout()


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.10, 0.11, 0.13))
	if catalog == null:
		catalog = Catalog.new()
		catalog.load_all()
	if selected_track_id.is_empty():
		selected_track_id = catalog.default_track_id
	if selected_car_id.is_empty():
		selected_car_id = catalog.default_car_id
	track = catalog.build_track(selected_track_id)
	if loadout.is_empty():
		loadout = catalog.loadout_for_car(selected_car_id)
	shadow_tex = SpriteFactory.make_shadow_texture()
	_car_scale = SpriteFactory.display_scale()
	_build_world()
	_build_camera()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_hud()
	_start_race()
	if track_view != null:
		track_view.cache_static_layers()


func _process(delta: float) -> void:
	if sim == null:
		return
	if _career_result_shown:
		_render(1.0)
		_update_hud()
		_follow_camera(delta)
		return
	if countdown > 0.0:
		countdown = maxf(0.0, countdown - delta)
		_render(1.0)
		_update_hud()
		_follow_camera(delta)
		_update_audio()
		return

	accum += delta
	while accum >= RaceSim.FIXED_DT:
		prev_snap = curr_snap
		sim.step()
		curr_snap = sim.snapshot()
		_lap_times.observe(curr_snap)
		accum -= RaceSim.FIXED_DT
		if sim.race_over:
			_maybe_finish_race()
			break
	var alpha: float = clampf(accum / RaceSim.FIXED_DT, 0.0, 1.0)
	_render(alpha)
	_update_hud()
	_follow_camera(delta)
	_update_audio()


func _unhandled_input(event: InputEvent) -> void:
	if _career_result_shown:
		return
	if _career_mode:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and event.keycode == KEY_R):
		_start_race()


func _build_world() -> void:
	world = Node2D.new()
	world.name = "World"
	world.y_sort_enabled = false
	add_child(world)

	floor_view = TrackFloorView.new()
	floor_view.name = "TrackFloor"
	var floor_tex: Texture2D = UiChrome.load_menu_texture(catalog.track_background_path(selected_track_id))
	floor_view.setup(floor_tex)
	world.add_child(floor_view)

	props_view = TrackPropsView.new()
	props_view.name = "TrackProps"
	props_view.setup(track, selected_track_id, catalog.track_prop_paths(selected_track_id))
	world.add_child(props_view)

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
	camera.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	hud.menu_pressed.connect(_on_menu_pressed)
	add_child(hud)
	hud.bind_catalog(catalog, loadout)
	hud.bind_car(catalog.get_car(selected_car_id), catalog.car_image_path(selected_car_id))
	if hud.has_method("set_career_mode"):
		hud.set_career_mode(_career_mode)
	if _prepared_layout_locked:
		hud.set_layout_vertical(_prepared_vertical)
	var setup: CarSetup = catalog.assemble_setup(loadout)
	hud.bind_track(track, Color.html(setup.color_hex))


func _on_layout_changed(vertical: bool) -> void:
	_update_camera_zoom()
	layout_changed.emit(vertical)


func _on_menu_pressed() -> void:
	menu_requested.emit()


func _on_loadout_changed(new_loadout: Dictionary) -> void:
	loadout = new_loadout.duplicate(true)
	session_changed.emit(loadout.duplicate(true))
	_start_race()


func _start_race() -> void:
	var seed_now: int = race_seed + _race_index
	_race_index += 1
	var config := RaceConfig.new()
	config.track_id = track.id
	config.seed = seed_now
	config.player_index = 0
	config.player_lane = track.player_lane
	config.setups.clear()
	config.lanes.clear()
	var player_setup: CarSetup = catalog.assemble_setup(loadout)
	player_setup.id = "player"
	player_setup.display_name = "Player"
	config.setups.append(player_setup)
	config.lanes.append(track.player_lane)

	if _career_mode and str(career_opts.get("kind", "")) == "boss":
		var boss: Dictionary = career_opts.get("boss", {})
		var boss_loadout: Dictionary = boss.get("loadout", {})
		var boss_setup: CarSetup = catalog.assemble_setup(boss_loadout)
		boss_setup.id = "boss"
		boss_setup.display_name = str(boss.get("boss_name", "Boss"))
		boss_setup.color_hex = "#1d4ed8"
		config.setups.append(boss_setup)
		var boss_lane: int = 0 if track.player_lane != 0 else 1
		config.lanes.append(boss_lane)
	else:
		var ai_rng := SeededRng.new(seed_now ^ 0x51F2A11)
		var next_lane: int = 0
		for i in AI_COLORS.size():
			while next_lane == track.player_lane or config.lanes.has(next_lane):
				next_lane += 1
			var ai_setup: CarSetup = catalog.assemble_ai_setup(
				ai_rng,
				AI_COLORS[i],
				AI_NAMES[i],
				"ai_%d" % i
			)
			config.setups.append(ai_setup)
			config.lanes.append(next_lane)
			next_lane += 1

	sim = RaceSim.new()
	sim.start(config, track)
	curr_snap = sim.snapshot()
	prev_snap = curr_snap
	var names: Array[String] = []
	for car in curr_snap.get("cars", []):
		names.append(str((car as Dictionary).get("name", "")))
	_lap_times.reset(names.size(), track.laps, track.sectors_per_lap, names)
	_lap_times.observe(curr_snap)
	countdown = COUNTDOWN_SEC
	accum = 0.0
	_rebuild_car_views()
	_render(1.0)
	_update_hud()
	if camera != null and not curr_snap.is_empty():
		camera.position = _player_iso(curr_snap)
		_follow_iso = camera.position
		camera.reset_smoothing()
	if floor_view != null and camera != null:
		floor_view.cover_camera(camera)
	var audio: Node = UiChrome.audio_node()
	if _career_mode and str(career_opts.get("kind", "")) == "boss" and audio != null and audio.has_method("play_boss"):
		audio.call("play_boss")
	elif audio != null and audio.has_method("play_race"):
		audio.call("play_race")
	_career_result_shown = false
	if _result_layer != null:
		_result_layer.queue_free()
		_result_layer = null


func _rebuild_car_views() -> void:
	for sprite in car_sprites:
		sprite.queue_free()
	for sprite in shadow_sprites:
		sprite.queue_free()
	car_sprites.clear()
	shadow_sprites.clear()
	car_frames.clear()
	_car_frame_idx.clear()
	_assign_car_models()

	var cars: Array = curr_snap.get("cars", [])
	for i in cars.size():
		var model_id: String = _car_model_ids[i] if i < _car_model_ids.size() else selected_car_id
		car_frames.append(SpriteFactory.load_iso_frames(model_id))
		_car_frame_idx.append(-1)

		var shadow := Sprite2D.new()
		shadow.texture = shadow_tex
		shadow.centered = true
		shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		shadow.scale = Vector2(_shadow_scale, _shadow_scale)
		world.add_child(shadow)
		shadow_sprites.append(shadow)

		var body := Sprite2D.new()
		body.centered = true
		body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		body.scale = Vector2(_car_scale, _car_scale)
		body.material = _make_rail_clip_material()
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
		var airborne_now: bool = bool(now.get("airborne", false))
		var surface_now: float = float(now.get("surface_z", pos.z))
		if airborne_now:
			# Keep a short readable hop without making planted cars look weightless.
			var gap_now: float = maxf(pos.z - surface_now, 0.0)
			pos.z = surface_now + maxf(gap_now * 1.85, 0.10)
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

		var airborne: bool = airborne_now
		var surface_z: float = surface_now
		if airborne:
			surface_z = lerpf(float(prev.get("surface_z", surface_z)), surface_z, alpha)
			elevated = elevated or pos.z >= 0.08
			under = false
		var shadow_iso: Vector2 = IsoMath.world_to_iso(Vector3(pos.x, pos.y, surface_z if airborne else pos.z))
		var car_iso: Vector2 = IsoMath.world_to_iso(pos)
		var ground_iso: Vector2 = IsoMath.world_to_iso(Vector3(pos.x, pos.y, 0.0))
		var height: float = pos.z
		var air_gap: float = maxf(pos.z - surface_z, 0.0) if airborne else 0.0
		var shadow: Sprite2D = shadow_sprites[i]
		shadow.position = shadow_iso + Vector2(0.0, 6.0)
		var shadow_scale: float = _shadow_scale * clampf(1.15 - height * 0.08 - air_gap * 0.55, 0.72, 1.18)
		shadow.scale = Vector2(shadow_scale, shadow_scale)
		shadow.modulate = Color(1, 1, 1, 0.55 if airborne else 1.0)

		var body: Sprite2D = car_sprites[i]
		body.position = car_iso
		var roll_now: float = float(now.get("roll", 0.0))
		var roll_prev: float = float(prev.get("roll", roll_now))
		body.rotation = lerpf(roll_prev, roll_now, alpha) * 0.55
		var frames: Array = car_frames[i]
		var frame_idx: int = SpriteFactory.screen_heading_to_frame(heading)
		if not frames.is_empty() and _car_frame_idx[i] != frame_idx:
			body.texture = frames[frame_idx]
			_car_frame_idx[i] = frame_idx
		var occ_point: Vector2 = ground_iso if under else car_iso
		var draw_z: int = track_view.car_draw_z(occ_point, elevated or airborne, under)
		if not elevated and not airborne and not under:
			draw_z += int(round(pos.z * 18.0))
		body.z_index = draw_z
		shadow.z_index = track_view.shadow_draw_z(occ_point, elevated, under)
		_apply_rail_clip(body, occ_point, elevated or airborne, draw_z)
		if bool(now.get("course_out", false)):
			var flash_on: bool = int(Time.get_ticks_msec() / 90) % 2 == 0
			body.modulate = Color(1.0, 0.35, 0.28) if flash_on else Color(1.0, 0.92, 0.55)
		elif airborne:
			body.modulate = Color(0.92, 0.97, 1.0)
		else:
			body.modulate = Color.WHITE
		if i == 0:
			_follow_iso = car_iso
	_update_all_car_occlusion()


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
	if floor_view != null:
		floor_view.cover_camera(camera)


func _player_iso(snap: Dictionary) -> Vector2:
	var cars: Array = snap.get("cars", [])
	if cars.is_empty():
		return Vector2.ZERO
	var car: Dictionary = cars[0]
	var pos: Vector3 = car.get("position", Vector3.ZERO)
	return IsoMath.world_to_iso(pos)


func _assign_car_models() -> void:
	_car_model_ids.clear()
	_car_model_ids.append(selected_car_id)
	if _career_mode and str(career_opts.get("kind", "")) == "boss":
		var boss: Dictionary = career_opts.get("boss", {})
		_car_model_ids.append(str(boss.get("car_id", selected_car_id)))
		return
	var remaining: Array[String] = []
	if catalog != null:
		for car_id in catalog.car_ids():
			if car_id != selected_car_id:
				remaining.append(car_id)
	var rng := SeededRng.new((race_seed + maxi(_race_index - 1, 0)) ^ 0xC4A11E5)
	for i in range(remaining.size() - 1, 0, -1):
		var j: int = rng.next_index(i + 1)
		var tmp: String = remaining[i]
		remaining[i] = remaining[j]
		remaining[j] = tmp
	var ai_needed: int = AI_COLORS.size()
	for i in ai_needed:
		if i < remaining.size():
			_car_model_ids.append(remaining[i])
		else:
			_car_model_ids.append(selected_car_id)


func _visual_snapshot() -> Dictionary:
	var snap: Dictionary = curr_snap.duplicate(true)
	var cars: Array = snap.get("cars", [])
	var visual: Array = []
	for i in cars.size():
		var car: Dictionary = (cars[i] as Dictionary).duplicate(true)
		if i < _car_model_ids.size():
			car["model_id"] = _car_model_ids[i]
		visual.append(car)
	snap["cars"] = visual
	return snap


func _update_audio() -> void:
	var audio: Node = UiChrome.audio_node()
	if audio != null and audio.has_method("update_from_race_snapshot"):
		audio.call("update_from_race_snapshot", curr_snap, countdown)


func _update_hud() -> void:
	if hud == null or curr_snap.is_empty():
		return
	hud.update_from_snapshot(_visual_snapshot(), 0, track.laps, countdown)


func _maybe_finish_race() -> void:
	if _career_result_shown or sim == null or not sim.race_over:
		return
	_career_result_shown = true
	curr_snap = sim.snapshot()
	_lap_times.observe(curr_snap)
	var cars: Array = curr_snap.get("cars", [])
	var player: Dictionary = cars[0] if not cars.is_empty() else {}
	var won: bool = int(player.get("race_pos", 99)) == 1 and bool(player.get("finished", false))
	var kind: String = str(career_opts.get("kind", "single"))
	var audio: Node = UiChrome.audio_node()
	if _career_mode and kind == "boss" and won and audio != null and audio.has_method("play_boss_victory"):
		audio.call("play_boss_victory")
	elif audio != null and audio.has_method("play_results"):
		audio.call("play_results")
	_show_race_result(won, player)


func _show_race_result(won: bool, player: Dictionary) -> void:
	var overlay := RaceResultsOverlay.new()
	overlay.name = "RaceResultsOverlay"
	_result_layer = overlay
	add_child(overlay)
	overlay.continue_pressed.connect(func() -> void:
		race_finished.emit({
			"kind": str(career_opts.get("kind", "single")),
			"location_id": str(career_opts.get("location_id", "")),
			"track_id": selected_track_id,
			"won": won,
			"race_pos": int(player.get("race_pos", 0)),
			"finish_time": float(player.get("finish_time", 0.0)),
		})
	)
	overlay.restart_pressed.connect(_start_race)
	overlay.menu_pressed.connect(_on_menu_pressed)
	overlay.bind_result(
		won,
		int(player.get("race_pos", 0)),
		selected_car_id,
		catalog,
		_lap_times.lap_times(),
		_lap_times.car_names(),
		_lap_times.fastest_lap(),
		_career_mode,
		hud != null and hud.is_vertical_layout()
	)


func _make_rail_clip_material() -> ShaderMaterial:
	if _rail_clip_shader == null and ResourceLoader.exists("res://assets/race/car_rail_clip.gdshader"):
		_rail_clip_shader = load("res://assets/race/car_rail_clip.gdshader")
	if _rail_clip_shader == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = _rail_clip_shader
	mat.set_shader_parameter("clip_count", 0)
	mat.set_shader_parameter("clip_radius", 4.5)
	return mat


func rail_clip_plan(car_iso: Vector2, elevated: bool, car_z: int = 0) -> Dictionary:
	if track_view == null:
		return {"enabled": false, "rails": [], "fully_hidden": false}
	var half := Vector2(24.0, 24.0) * maxf(_car_scale, 1.0)
	var car_rect := Rect2(car_iso - half, half * 2.0)
	return track_view.clip_plan_for_car(car_iso, car_rect, elevated, car_z)


func _apply_rail_clip(body: Sprite2D, car_iso: Vector2, elevated: bool, car_z: int) -> void:
	if body == null or track_view == null:
		return
	var mat: ShaderMaterial = body.material as ShaderMaterial
	if mat == null:
		return
	var plan: Dictionary = rail_clip_plan(car_iso, elevated, car_z)
	var rails: Array = plan.get("rails", [])
	if not bool(plan.get("enabled", false)) or rails.is_empty():
		mat.set_shader_parameter("clip_count", 0)
		return
	var count: int = mini(rails.size(), 6)
	mat.set_shader_parameter("clip_count", count)
	mat.set_shader_parameter("clip_radius", 4.5)
	for i in count:
		var rail: Dictionary = rails[i]
		mat.set_shader_parameter("clip_a%d" % i, _iso_to_body_local(body, rail.get("a", Vector2.ZERO)))
		mat.set_shader_parameter("clip_b%d" % i, _iso_to_body_local(body, rail.get("b", Vector2.ZERO)))
	for i in range(count, 6):
		mat.set_shader_parameter("clip_a%d" % i, Vector2.ZERO)
		mat.set_shader_parameter("clip_b%d" % i, Vector2.ZERO)


func _iso_to_body_local(body: Sprite2D, iso_point: Vector2) -> Vector2:
	if body == null or world == null:
		return iso_point
	return body.to_local(world.to_global(iso_point))


func _update_all_car_occlusion() -> void:
	if track_view == null or curr_snap.is_empty():
		return
	var cars: Array = curr_snap.get("cars", [])
	var isos: Array = []
	var elevated_flags: Array = []
	for i in cars.size():
		var car: Dictionary = cars[i]
		var pos: Vector3 = car.get("position", Vector3.ZERO)
		var elevated: bool = bool(car.get("on_bridge", false)) or bool(car.get("on_ramp", false)) or pos.z >= 0.08
		isos.append(IsoMath.world_to_iso(pos if elevated else Vector3(pos.x, pos.y, 0.0)))
		elevated_flags.append(elevated)
	track_view.update_occlusion_cars(isos, elevated_flags)
