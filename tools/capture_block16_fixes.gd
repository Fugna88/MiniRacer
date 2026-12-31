extends SceneTree

## Render Block 16 fix verification frames.
## xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/capture_block16_fixes.gd

const OUT_DIR := "/cursor/stores/bot/block16-fixes"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await _capture_race("circuito_4corsie", "oval")
	await _capture_race("02_garage_g2_ovale_dossi_dolci", "bridge")
	await _capture_map()
	_write_mask_overlay()
	print("CAPTURE DONE")
	quit(0)


func _capture_race(track_id: String, tag: String) -> void:
	var catalog := Catalog.new()
	catalog.load_all()
	var packed: PackedScene = load("res://scenes/race.tscn")
	var race: Node = packed.instantiate()
	root.add_child(race)
	if race.has_method("prepare_session"):
		race.prepare_session(catalog, catalog.default_car_id, track_id, catalog.stock_loadout(), false, true)
	await process_frame
	await process_frame
	race.set("countdown", 0.0)
	var saved := 0
	var near_saved := false
	var bridge_saved := false
	for step in 420:
		if race.has_method("_process"):
			race.call("_process", 1.0 / 30.0)
		await process_frame
		if step in [20, 80, 160, 260]:
			await _save_view("%s/%s_race_%02d.png" % [OUT_DIR, tag, saved])
			saved += 1
		var snap: Dictionary = race.get("curr_snap")
		var cars: Array = snap.get("cars", [])
		if cars.is_empty():
			continue
		var car: Dictionary = cars[0]
		var on_bridge: bool = bool(car.get("on_bridge", false)) or bool(car.get("on_ramp", false))
		if not near_saved and step > 30:
			race.get("camera").zoom = Vector2(9.2, 9.2)
			await process_frame
			await _save_view("%s/%s_near_rail_zoom.png" % [OUT_DIR, tag])
			race.get("camera").zoom = Vector2(6.3, 6.3)
			near_saved = true
		if on_bridge and not bridge_saved:
			race.get("camera").zoom = Vector2(8.6, 8.6)
			await process_frame
			await _save_view("%s/%s_bridge_or_ramp.png" % [OUT_DIR, tag])
			race.get("camera").zoom = Vector2(6.3, 6.3)
			bridge_saved = true
		if saved >= 4 and near_saved and bridge_saved:
			break
	if not bridge_saved:
		await _save_view("%s/%s_bridge_or_ramp.png" % [OUT_DIR, tag])
	race.queue_free()
	await process_frame


func _capture_map() -> void:
	var catalog := Catalog.new()
	catalog.load_all()
	var career: CareerState = CareerState.fresh("user://block16_fix_capture.json")
	career.intro_seen = true
	var map := CareerMap.new()
	root.add_child(map)
	map.bind_state(catalog, career)
	map.set_layout_vertical(false)
	await process_frame
	await process_frame
	# Stand on the road south of the Station and push upward into the building.
	var road := Vector2(0.40, 0.305)
	if map.walk_mask != null and map.walk_mask.loaded:
		road = map.walk_mask.nearest_walkable(road)
	map.debug_set_player_pos(road)
	for _i in 18:
		var next: Vector2 = road + Vector2(0.0, -0.012)
		if map.walk_mask != null:
			next = map.walk_mask.slide_move(road, next)
		road = next
		map.debug_set_player_pos(road)
		map.call("_process", 0.05)
		await process_frame
	await _save_view("%s/map_station_blocked.png" % OUT_DIR)
	map.queue_free()
	await process_frame


func _write_mask_overlay() -> void:
	var map_img := Image.new()
	var mask_img := Image.new()
	if map_img.load("res://assets/bg/map_tokyo_clean.jpg") != OK:
		return
	if mask_img.load("res://assets/map/map_tokyo_walkmask.png") != OK:
		return
	map_img.convert(Image.FORMAT_RGBA8)
	mask_img.convert(Image.FORMAT_RGBA8)
	if mask_img.get_width() != map_img.get_width() or mask_img.get_height() != map_img.get_height():
		mask_img.resize(map_img.get_width(), map_img.get_height())
	for y in map_img.get_height():
		for x in map_img.get_width():
			var m: Color = mask_img.get_pixel(x, y)
			if m.get_luminance() < 0.55:
				var base: Color = map_img.get_pixel(x, y)
				map_img.set_pixel(x, y, base.lerp(Color(0.92, 0.12, 0.10, 1.0), 0.45))
	map_img.save_png("%s/walkmask_overlay_blocked_red.png" % OUT_DIR)


func _save_view(path: String) -> void:
	await process_frame
	var tex: ViewportTexture = root.get_viewport().get_texture()
	if tex == null:
		push_error("no viewport texture for %s" % path)
		return
	var img: Image = tex.get_image()
	if img == null:
		push_error("empty viewport image for %s" % path)
		return
	img.save_png(path)
	print("saved ", path, " ", img.get_width(), "x", img.get_height())
