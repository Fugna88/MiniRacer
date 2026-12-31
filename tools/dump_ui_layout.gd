extends SceneTree

## Dump current UI rects into data/ui_layout.json and data/ui_layout.baked.json.
## Run: godot --headless --path . -s res://tools/dump_ui_layout.gd

const LANDSCAPE := Vector2i(1920, 1080)
const PORTRAIT := Vector2i(1080, 1920)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var layout: Node = root.get_node_or_null("UILayout")
	if layout == null:
		push_error("UILayout autoload missing")
		quit(1)
		return
	var screens: Array = []
	for vertical in [false, true]:
		await _set_view(PORTRAIT if vertical else LANDSCAPE)
		screens.append_array(await _dump_orientation(layout, vertical))
	var payload := {"screens": screens}
	var text: String = JSON.stringify(payload, "\t", false)
	_write("res://data/ui_layout.json", text)
	_write("res://data/ui_layout.baked.json", text)
	print("Wrote ui_layout.json with %d screen entries" % screens.size())
	quit(0)


func _set_view(size: Vector2i) -> void:
	DisplayServer.window_set_size(size)
	root.size = size
	await process_frame
	await process_frame


func _dump_orientation(layout: Node, vertical: bool) -> Array:
	var catalog := Catalog.new()
	catalog.load_all()
	var career: CareerState = CareerState.fresh("user://career_layout_dump.json")
	career.intro_seen = true
	var out: Array = []

	var splash := TitleSplash.new()
	root.add_child(splash)
	splash.set_layout_vertical(vertical) if splash.has_method("set_layout_vertical") else null
	await _settle(splash)
	out.append(layout.capture_screen("splash", splash, vertical, layout.catalog_elements("splash")))
	splash.queue_free()
	await process_frame

	var mode := ModeSelect.new()
	root.add_child(mode)
	mode.set_layout_vertical(vertical)
	var mode_confirm: Button = mode.find_child("ResetCareerConfirm", true, false) as Button
	if mode_confirm != null:
		mode_confirm.visible = true
	await _settle(mode)
	out.append(layout.capture_screen("mode_select", mode, vertical, layout.catalog_elements("mode_select")))
	out.append(layout.capture_screen("popup_reset", mode, vertical, layout.catalog_elements("popup_reset")))
	mode.queue_free()
	await process_frame

	var hub := MenuHub.new()
	root.add_child(hub)
	hub.bind_state(catalog, catalog.default_car_id, catalog.default_track_id, false, true, true)
	hub.set_layout_vertical(vertical)
	await _settle(hub)
	out.append(layout.capture_screen("menu_hub", hub, vertical, layout.catalog_elements("menu_hub")))
	hub.queue_free()
	await process_frame

	var cars := CarSelectMenu.new()
	root.add_child(cars)
	cars.bind_catalog(catalog, catalog.default_car_id, "arcade")
	cars.set_layout_vertical(vertical)
	await _settle(cars)
	out.append(layout.capture_screen("car_select", cars, vertical, layout.catalog_elements("car_select")))
	cars.queue_free()
	await process_frame

	var workshop := WorkshopMenu.new()
	root.add_child(workshop)
	workshop.bind_catalog(catalog, catalog.loadout_for_car(catalog.default_car_id))
	workshop.set_layout_vertical(vertical)
	await _settle(workshop)
	out.append(layout.capture_screen("workshop", workshop, vertical, layout.catalog_elements("workshop")))
	workshop.queue_free()
	await process_frame

	var tracks := TrackSelectMenu.new()
	root.add_child(tracks)
	tracks.bind_catalog(catalog, catalog.default_track_id)
	tracks.set_layout_vertical(vertical)
	await _settle(tracks)
	out.append(layout.capture_screen("track_select", tracks, vertical, layout.catalog_elements("track_select")))
	tracks.queue_free()
	await process_frame

	var city := CityMapMenu.new()
	root.add_child(city)
	city.bind_catalog(catalog, catalog.default_track_id)
	city.set_layout_vertical(vertical)
	await _settle(city)
	out.append(layout.capture_screen("city_map", city, vertical, layout.catalog_elements("city_map")))
	city.queue_free()
	await process_frame

	var intro := CareerIntro.new()
	root.add_child(intro)
	intro.set_layout_vertical(vertical)
	intro.play()
	await _settle(intro)
	out.append(layout.capture_screen("career_intro", intro, vertical, layout.catalog_elements("career_intro")))
	intro.queue_free()
	await process_frame

	var cmap := CareerMap.new()
	root.add_child(cmap)
	cmap.bind_state(catalog, career)
	cmap.set_layout_vertical(vertical)
	var map_confirm: Button = cmap.find_child("ResetCareerConfirm", true, false) as Button
	if map_confirm != null:
		map_confirm.visible = true
	await _settle(cmap)
	out.append(layout.capture_screen("career_map", cmap, vertical, layout.catalog_elements("career_map")))
	cmap.queue_free()
	await process_frame

	for location_id in ["garage", "school", "court", "shop"]:
		var loc := CareerLocation.new()
		root.add_child(loc)
		loc.bind_state(catalog, career, location_id)
		loc.set_layout_vertical(vertical)
		await _settle(loc)
		var screen_id: String = "career_location_%s" % location_id
		out.append(layout.capture_screen(screen_id, loc, vertical, layout.catalog_elements(screen_id)))
		loc.queue_free()
		await process_frame

	var shop := CareerShop.new()
	root.add_child(shop)
	shop.bind_state(catalog, career)
	shop.set_layout_vertical(vertical)
	await _settle(shop)
	out.append(layout.capture_screen("career_shop", shop, vertical, layout.catalog_elements("career_shop")))
	shop.queue_free()
	await process_frame

	var hud := RaceHud.new()
	root.add_child(hud)
	hud.bind_catalog(catalog, catalog.stock_loadout())
	hud.bind_car(catalog.get_car(catalog.default_car_id), catalog.car_image_path(catalog.default_car_id))
	hud.bind_track(catalog.build_track(catalog.default_track_id), Color.html("#d62828"))
	hud.set_layout_vertical(vertical)
	await _settle(hud)
	out.append(layout.capture_screen("race_hud", hud, vertical, layout.catalog_elements("race_hud")))
	if hud.has_method("_toggle_officina"):
		hud.call("_toggle_officina")
	await _settle(hud)
	out.append(layout.capture_screen("race_officina", hud, vertical, layout.catalog_elements("race_officina")))
	hud.queue_free()
	await process_frame

	var results := RaceResultsOverlay.new()
	root.add_child(results)
	var dump_catalog := Catalog.new()
	dump_catalog.load_all()
	results.bind_result(true, 1, dump_catalog.default_car_id, dump_catalog, [[12.0, 12.2, 12.1]], ["Player"], {"car": 0, "lap": 0, "time": 12.0}, true, vertical)
	await process_frame
	await process_frame
	out.append(layout.capture_screen("race_results", results, vertical, layout.catalog_elements("race_results")))
	out.append(layout.capture_screen("race_results_overlay", results, vertical, layout.catalog_elements("race_results_overlay")))
	results.queue_free()
	await process_frame

	var dialogue := DialogueOverlay.new()
	root.add_child(dialogue)
	dialogue.visible = true
	if dialogue.has_method("_on_resize"):
		dialogue.call("_on_resize")
	await _settle(dialogue)
	out.append(layout.capture_screen("dialogue", dialogue, vertical, layout.catalog_elements("dialogue")))
	dialogue.queue_free()
	await process_frame
	return out


func _settle(node: Node) -> void:
	if node.has_method("set_layout_vertical"):
		pass
	if node.has_method("_on_resize"):
		node.call("_on_resize")
	await process_frame
	await process_frame
	if node.has_method("_on_resize"):
		node.call("_on_resize")
	await process_frame


func _make_results(vertical: bool) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "RaceResults"
	layer.layer = 12
	var root_ctrl := Control.new()
	root_ctrl.name = "ResultRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root_ctrl)
	var panel := PanelContainer.new()
	panel.name = "ResultPanel"
	panel.add_theme_stylebox_override("panel", UiChrome.hud_panel_style())
	root_ctrl.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title := Label.new()
	title.name = "ResultTitle"
	title.text = "VICTORY"
	UiChrome.apply_label(title, 24, UiChrome.ACCENT, true)
	box.add_child(title)
	var detail := Label.new()
	detail.name = "ResultDetail"
	detail.text = "Pos 1   Time 12.00s"
	UiChrome.apply_label(detail, 16)
	box.add_child(detail)
	var cont := Button.new()
	cont.name = "CareerContinue"
	cont.text = "CONTINUE"
	UiChrome.apply_button(cont, 16, true)
	box.add_child(cont)
	var view: Vector2 = Vector2(PORTRAIT if vertical else LANDSCAPE)
	panel.position = Vector2(view.x * 0.5 - 180.0, view.y * 0.5 - 90.0)
	panel.size = Vector2(360, 180)
	return layer


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write %s" % path)
		return
	file.store_string(text)
	file.store_string("\n")
