extends Node

## Applies res://data/ui_layout.json to UI screens.
## Missing file, screen or element keeps the procedural default layout.

const LAYOUT_PATH: String = "res://data/ui_layout.json"
const BAKED_PATH: String = "res://data/ui_layout.baked.json"
const PCT_EPS: float = 0.08
const PX_EPS: float = 1.25

var _live: Dictionary = {}
var _baked: Dictionary = {}
var _live_ok: bool = false
var _baked_ok: bool = false
var _applying: bool = false


func _ready() -> void:
	reload()


func reload() -> void:
	_live = _read_json(LAYOUT_PATH)
	_baked = _read_json(BAKED_PATH)
	_live_ok = not _live.is_empty()
	_baked_ok = not _baked.is_empty()


func layout_loaded() -> bool:
	return _live_ok


func screen_ids() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	var seen: Dictionary = {}
	for entry in _screen_entries(_live if _live_ok else _baked):
		var screen_id: String = str(entry.get("id", ""))
		if screen_id.is_empty() or seen.has(screen_id):
			continue
		seen[screen_id] = true
		ids.append(screen_id)
	return ids


func screen_entry(screen_id: String, orientation: String, source: Dictionary = {}) -> Dictionary:
	var data: Dictionary = source if not source.is_empty() else (_live if _live_ok else {})
	for entry in _screen_entries(data):
		if str(entry.get("id", "")) == screen_id and str(entry.get("orientation", "")) == orientation:
			return entry
	return {}


func apply_screen(screen_id: String, host: Node, vertical: bool) -> void:
	if host == null or screen_id.is_empty():
		return
	if not _live_ok or not _baked_ok:
		return
	if _applying:
		return
	_applying = true
	var orientation: String = "portrait" if vertical else "landscape"
	var live_screen: Dictionary = screen_entry(screen_id, orientation, _live)
	if live_screen.is_empty():
		_applying = false
		return
	var baked_screen: Dictionary = screen_entry(screen_id, orientation, _baked) if _baked_ok else {}
	var baked_by_id: Dictionary = _elements_by_id(baked_screen)
	var screen_size: Vector2 = _screen_size(host)
	if screen_size.x < 2.0 or screen_size.y < 2.0:
		_applying = false
		return
	var root: Control = _layout_root(host)
	var elements: Array = live_screen.get("elements", [])
	var z_customized: bool = _screen_z_differs(elements, baked_by_id)
	for raw in elements:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var spec: Dictionary = raw
		var element_id: String = str(spec.get("id", ""))
		if element_id.is_empty():
			continue
		var node: Control = _find_control(host, element_id)
		if node == null:
			continue
		var baked_spec: Dictionary = baked_by_id.get(element_id, {})
		var specs_match: bool = not baked_spec.is_empty() and _specs_equal(spec, baked_spec)
		if specs_match and not z_customized:
			continue
		if specs_match and z_customized:
			_apply_draw_order(node, spec, root)
			continue
		_apply_element(node, spec, screen_size, root)
	_applying = false


func capture_screen(screen_id: String, host: Node, vertical: bool, catalog_elements: Array) -> Dictionary:
	var orientation: String = "portrait" if vertical else "landscape"
	var screen_size: Vector2 = _screen_size(host)
	var elements: Array = []
	for raw in catalog_elements:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var meta: Dictionary = raw
		var element_id: String = str(meta.get("id", ""))
		var node: Control = _find_control(host, element_id)
		if node == null or screen_size.x < 2.0 or screen_size.y < 2.0:
			continue
		var rect: Rect2 = _element_rect(node)
		var item: Dictionary = {
			"id": element_id,
			"label": str(meta.get("label", element_id)),
			"type": str(meta.get("type", "panel")),
			"x": _pct(rect.position.x, screen_size.x),
			"y": _pct(rect.position.y, screen_size.y),
			"w": _pct(rect.size.x, screen_size.x),
			"h": _pct(rect.size.y, screen_size.y),
			"z": node.z_index,
		}
		var asset: String = str(meta.get("asset", ""))
		if not asset.is_empty():
			item["asset"] = asset
		var font_size: int = _read_font_size(node)
		if font_size > 0:
			item["font_size"] = font_size
		elements.append(item)
	return {
		"id": screen_id,
		"orientation": orientation,
		"name": str(catalog_name(screen_id, vertical)),
		"elements": elements,
	}


func catalog_name(screen_id: String, vertical: bool) -> String:
	for screen in SCREEN_CATALOG:
		if str(screen.get("id", "")) != screen_id:
			continue
		return str(screen.get("name_portrait" if vertical else "name_landscape", screen_id))
	return screen_id


func catalog_elements(screen_id: String) -> Array:
	for screen in SCREEN_CATALOG:
		if str(screen.get("id", "")) == screen_id:
			return screen.get("elements", [])
	return []


func _apply_element(node: Control, spec: Dictionary, screen_size: Vector2, root: Control) -> void:
	var target := Rect2(
		Vector2(float(spec.get("x", 0.0)) * 0.01 * screen_size.x, float(spec.get("y", 0.0)) * 0.01 * screen_size.y),
		Vector2(float(spec.get("w", 0.0)) * 0.01 * screen_size.x, float(spec.get("h", 0.0)) * 0.01 * screen_size.y)
	)
	_ensure_absolute(node, root)
	var parent_ctrl: Control = node.get_parent() as Control
	if parent_ctrl != null:
		node.position = target.position - parent_ctrl.get_global_rect().position
	else:
		node.global_position = target.position
	node.size = target.size
	node.custom_minimum_size = target.size
	if spec.has("z"):
		_apply_draw_order(node, spec, root)
	if spec.has("font_size"):
		_write_font_size(node, int(spec.get("font_size", 0)))


func _screen_z_differs(elements: Array, baked_by_id: Dictionary) -> bool:
	for raw in elements:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var spec: Dictionary = raw
		var element_id: String = str(spec.get("id", ""))
		if element_id.is_empty() or not spec.has("z"):
			continue
		var baked_spec: Dictionary = baked_by_id.get(element_id, {})
		if baked_spec.is_empty():
			return true
		if int(spec.get("z", 0)) != int(baked_spec.get("z", 0)):
			return true
	return false


func _apply_draw_order(node: Control, spec: Dictionary, root: Control) -> void:
	_ensure_absolute(node, root)
	# Absolute z so nested controls follow ui_layout.json instead of the parent panel.
	node.z_as_relative = false
	node.z_index = clampi(int(spec.get("z", 0)), RenderingServer.CANVAS_ITEM_Z_MIN, RenderingServer.CANVAS_ITEM_Z_MAX)


func _ensure_absolute(node: Control, root: Control) -> void:
	node.set_anchors_preset(Control.PRESET_TOP_LEFT)
	node.anchor_right = 0.0
	node.anchor_bottom = 0.0
	node.offset_left = node.position.x
	node.offset_top = node.position.y
	node.offset_right = node.position.x + node.size.x
	node.offset_bottom = node.position.y + node.size.y
	var parent: Node = node.get_parent()
	if parent is Container and root != null and node.get_parent() != root:
		var global_pos: Vector2 = node.get_global_rect().position
		var global_size: Vector2 = node.size
		parent.remove_child(node)
		root.add_child(node)
		node.position = global_pos - root.get_global_rect().position
		node.size = global_size


func _specs_equal(a: Dictionary, b: Dictionary) -> bool:
	for key in ["x", "y", "w", "h"]:
		if absf(float(a.get(key, 0.0)) - float(b.get(key, 0.0))) > PCT_EPS:
			return false
	if int(a.get("z", 0)) != int(b.get("z", 0)):
		return false
	if int(a.get("font_size", 0)) != int(b.get("font_size", 0)):
		return false
	return true


func _elements_by_id(screen: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for raw in screen.get("elements", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var spec: Dictionary = raw
		var element_id: String = str(spec.get("id", ""))
		if not element_id.is_empty():
			out[element_id] = spec
	return out


func _screen_entries(data: Dictionary) -> Array:
	var screens: Variant = data.get("screens", [])
	if typeof(screens) != TYPE_ARRAY:
		return []
	return screens


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	if text.strip_edges().is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = parsed
	if typeof(data.get("screens", null)) != TYPE_ARRAY:
		return {}
	return data


func _screen_size(host: Node) -> Vector2:
	var viewport: Viewport = host.get_viewport() if host != null else null
	if viewport != null:
		var size: Vector2 = viewport.get_visible_rect().size
		if size.x > 1.0 and size.y > 1.0:
			return size
	return Vector2(1920, 1080)


func _layout_root(host: Node) -> Control:
	if host is Control:
		return host as Control
	for child in host.get_children():
		if child is Control:
			return child as Control
	return host.find_child("ResultRoot", true, false) as Control


func _find_control(host: Node, element_id: String) -> Control:
	if host == null:
		return null
	if host is Control and (host as Control).name == element_id:
		return host as Control
	var found: Node = host.find_child(element_id, true, false)
	return found as Control


func _element_rect(node: Control) -> Rect2:
	var rect: Rect2 = node.get_global_rect()
	if rect.size.x > 1.0 and rect.size.y > 1.0:
		return rect
	var union := Rect2()
	var started: bool = false
	for child in node.get_children():
		if not (child is Control):
			continue
		var child_rect: Rect2 = (child as Control).get_global_rect()
		if child_rect.size.x <= 0.0 or child_rect.size.y <= 0.0:
			continue
		if not started:
			union = child_rect
			started = true
		else:
			union = union.merge(child_rect)
	return union if started else rect


func _read_font_size(node: Control) -> int:
	if node is Label or node is Button or node is OptionButton:
		return int(node.get_theme_font_size("font_size"))
	return 0


func _write_font_size(node: Control, font_size: int) -> void:
	if font_size <= 0:
		return
	if node is Label or node is Button or node is OptionButton:
		node.add_theme_font_size_override("font_size", font_size)


func _pct(value: float, total: float) -> float:
	if total <= 0.0:
		return 0.0
	return snappedf(value / total * 100.0, 0.01)


const SCREEN_CATALOG: Array[Dictionary] = [
	{
		"id": "splash",
		"name_landscape": "Splash - orizzontale",
		"name_portrait": "Splash - verticale",
		"elements": [
			{"id": "TitleSplash", "label": "Immagine splash", "type": "image", "asset": "title_splash"},
			{"id": "TapToStart", "label": "Tocca per iniziare", "type": "text"},
		],
	},
	{
		"id": "mode_select",
		"name_landscape": "Selezione modalità - orizzontale",
		"name_portrait": "Selezione modalità - verticale",
		"elements": [
			{"id": "CoverBackground", "label": "Sfondo menu", "type": "image", "asset": "bg_main_menu_pc"},
			{"id": "Header", "label": "Intestazione", "type": "panel"},
			{"id": "Title", "label": "Titolo MiniRacer", "type": "text"},
			{"id": "LayoutToggle", "label": "Cambio orientamento", "type": "button"},
			{"id": "AudioToggle", "label": "Audio", "type": "button"},
			{"id": "ModeRow", "label": "Riga modalità", "type": "panel"},
			{"id": "CareerButton", "label": "Career", "type": "button", "asset": "card_officina"},
			{"id": "ArcadeButton", "label": "Arcade", "type": "button", "asset": "card_gara"},
			{"id": "ResetCareer", "label": "Reset carriera", "type": "button"},
			{"id": "ResetCareerConfirm", "label": "Conferma reset", "type": "button"},
		],
	},
	{
		"id": "menu_hub",
		"name_landscape": "Hub Arcade - orizzontale",
		"name_portrait": "Hub Arcade - verticale",
		"elements": [
			{"id": "CoverBackground", "label": "Sfondo hub", "type": "image", "asset": "bg_main_menu_pc"},
			{"id": "Header", "label": "Intestazione", "type": "panel"},
			{"id": "Title", "label": "Titolo hub", "type": "text"},
			{"id": "HubStatus", "label": "Stato hub", "type": "text"},
			{"id": "LayoutToggle", "label": "Cambio orientamento", "type": "button"},
			{"id": "AudioToggle", "label": "Audio", "type": "button"},
			{"id": "ArcadeBands", "label": "Bande arcade", "type": "panel"},
			{"id": "CarsButton", "label": "Seleziona auto", "type": "button", "asset": "card_selezione_auto"},
			{"id": "TracksButton", "label": "Seleziona pista", "type": "button", "asset": "card_seleziona_pista"},
			{"id": "RaceButton", "label": "Avvia gara", "type": "button", "asset": "card_gara"},
			{"id": "HubFooter", "label": "Piè di pagina", "type": "panel"},
		],
	},
	{
		"id": "car_select",
		"name_landscape": "Selezione auto - orizzontale",
		"name_portrait": "Selezione auto - verticale",
		"elements": [
			{"id": "CoverBackground", "label": "Sfondo selezione auto", "type": "image", "asset": "bg_shop_pc"},
			{"id": "Header", "label": "Intestazione", "type": "panel"},
			{"id": "Title", "label": "Titolo", "type": "text"},
			{"id": "LayoutToggle", "label": "Cambio orientamento", "type": "button"},
			{"id": "AudioToggle", "label": "Audio", "type": "button"},
			{"id": "CarShowcase", "label": "Vetrina auto", "type": "panel"},
			{"id": "CarHd", "label": "Immagine auto", "type": "image", "asset": "car_01_cutout"},
			{"id": "ArrowLeft", "label": "Freccia sinistra", "type": "image", "asset": "ui_arrow_left"},
			{"id": "ArrowRight", "label": "Freccia destra", "type": "image", "asset": "ui_arrow_right"},
			{"id": "StatPanel", "label": "Pannello statistiche", "type": "panel"},
			{"id": "CarName", "label": "Nome auto", "type": "text"},
			{"id": "StatBars", "label": "Barre statistiche", "type": "panel", "asset": "ui_statbar_bg"},
			{"id": "ConfirmCar", "label": "Conferma auto", "type": "button"},
			{"id": "BackToHub", "label": "Indietro", "type": "button"},
		],
	},
	{
		"id": "workshop",
		"name_landscape": "Officina - orizzontale",
		"name_portrait": "Officina - verticale",
		"elements": [
			{"id": "CoverBackground", "label": "Sfondo officina", "type": "image", "asset": "bg_garage_pc"},
			{"id": "Header", "label": "Intestazione", "type": "panel"},
			{"id": "Title", "label": "Titolo officina", "type": "text"},
			{"id": "LayoutToggle", "label": "Cambio orientamento", "type": "button"},
			{"id": "AudioToggle", "label": "Audio", "type": "button"},
			{"id": "Workbench", "label": "Banco da lavoro", "type": "panel"},
			{"id": "ChassisBase", "label": "Telaio", "type": "image", "asset": "chassis_re_4wd"},
			{"id": "BodyShell", "label": "Carrozzeria", "type": "image", "asset": "car_01_cutout"},
			{"id": "BodyToggle", "label": "Mostra carrozzeria", "type": "button"},
			{"id": "WorkshopPanel", "label": "Pannello officina", "type": "panel"},
			{"id": "WorkshopStats", "label": "Statistiche", "type": "panel", "asset": "ui_statbar_bg"},
			{"id": "ConfirmSetup", "label": "Conferma setup", "type": "button"},
			{"id": "BackToCars", "label": "Indietro", "type": "button"},
		],
	},
	{
		"id": "track_select",
		"name_landscape": "Selezione tracciato - orizzontale",
		"name_portrait": "Selezione tracciato - verticale",
		"elements": [
			{"id": "CoverBackground", "label": "Sfondo mappa", "type": "image", "asset": "bg_map_tokyo"},
			{"id": "Header", "label": "Intestazione", "type": "panel"},
			{"id": "Title", "label": "Titolo", "type": "text"},
			{"id": "LayoutToggle", "label": "Cambio orientamento", "type": "button"},
			{"id": "AudioToggle", "label": "Audio", "type": "button"},
			{"id": "LocationShowcase", "label": "Anteprima luogo", "type": "panel"},
			{"id": "LocationTabs", "label": "Schede luogo", "type": "panel"},
			{"id": "TrackPreview", "label": "Anteprima pista", "type": "panel"},
			{"id": "TrackListPanel", "label": "Elenco piste", "type": "panel"},
			{"id": "ConfirmTrack", "label": "Conferma pista", "type": "button"},
			{"id": "BackToHub", "label": "Indietro", "type": "button"},
		],
	},
	{
		"id": "city_map",
		"name_landscape": "Mappa città - orizzontale",
		"name_portrait": "Mappa città - verticale",
		"elements": [
			{"id": "CoverBackground", "label": "Sfondo mappa città", "type": "image", "asset": "map_city"},
			{"id": "Header", "label": "Intestazione", "type": "panel"},
			{"id": "Footer", "label": "Piè di pagina", "type": "panel"},
			{"id": "Pin_garage", "label": "Pin Garage", "type": "image", "asset": "pin_garage"},
			{"id": "Pin_soggiorno", "label": "Pin Soggiorno", "type": "image", "asset": "pin_soggiorno"},
			{"id": "Pin_basket", "label": "Pin Basket", "type": "image", "asset": "pin_basket"},
			{"id": "Pin_scuola", "label": "Pin Scuola", "type": "image", "asset": "pin_scuola"},
			{"id": "ConfirmTrack", "label": "Conferma pista", "type": "button"},
			{"id": "BackToHub", "label": "Indietro", "type": "button"},
		],
	},
	{
		"id": "career_intro",
		"name_landscape": "Intro carriera - orizzontale",
		"name_portrait": "Intro carriera - verticale",
		"elements": [
			{"id": "IntroBackground", "label": "Sfondo intro", "type": "image", "asset": "bg_career_intro_01_pc"},
			{"id": "SkipIntro", "label": "Salta intro", "type": "button"},
			{"id": "IntroHint", "label": "Suggerimento intro", "type": "text"},
		],
	},
	{
		"id": "career_map",
		"name_landscape": "Mappa carriera - orizzontale",
		"name_portrait": "Mappa carriera - verticale",
		"elements": [
			{"id": "TokyoMap", "label": "Mappa Tokyo", "type": "image", "asset": "bg_map_tokyo"},
			{"id": "CareerHud", "label": "HUD carriera", "type": "panel"},
			{"id": "GarageShortcut", "label": "Scorciatoia garage", "type": "button"},
			{"id": "ShopShortcut", "label": "Scorciatoia negozio", "type": "button"},
			{"id": "ResetCareer", "label": "Reset carriera", "type": "button"},
			{"id": "ResetCareerConfirm", "label": "Conferma reset", "type": "button"},
			{"id": "LayoutToggle", "label": "Cambio orientamento", "type": "button"},
			{"id": "AudioToggle", "label": "Audio", "type": "button"},
			{"id": "BackToModes", "label": "Selezione modalità", "type": "button"},
			{"id": "Marker_garage", "label": "Marker Garage", "type": "image", "asset": "ui_map_bubble"},
			{"id": "Marker_school", "label": "Marker Scuola", "type": "image", "asset": "ui_map_bubble"},
			{"id": "Marker_court", "label": "Marker Campo sportivo", "type": "image", "asset": "ui_map_bubble"},
			{"id": "Marker_shop", "label": "Marker Hobby Shop", "type": "image", "asset": "ui_map_bubble"},
			{"id": "PlayerWalker", "label": "Personaggio", "type": "image", "asset": "player_walk_sheet"},
			{"id": "EntryPrompt", "label": "Prompt ingresso", "type": "image", "asset": "ui_entry_prompt_pc"},
		],
	},
	{
		"id": "career_location_garage",
		"name_landscape": "Garage - orizzontale",
		"name_portrait": "Garage - verticale",
		"elements": [
			{"id": "CoverBackground", "label": "Sfondo garage", "type": "image", "asset": "bg_garage_pc"},
			{"id": "Header", "label": "Intestazione", "type": "panel"},
			{"id": "Title", "label": "Titolo luogo", "type": "text"},
			{"id": "LayoutToggle", "label": "Cambio orientamento", "type": "button"},
			{"id": "AudioToggle", "label": "Audio", "type": "button"},
			{"id": "LocationBody", "label": "Corpo luogo", "type": "panel"},
			{"id": "SelectCar", "label": "Seleziona auto", "type": "button"},
			{"id": "OpenWorkshop", "label": "Apri officina", "type": "button"},
			{"id": "StartTournament", "label": "Torneo", "type": "button"},
			{"id": "StartBoss", "label": "Boss", "type": "button"},
			{"id": "BackToMap", "label": "Torna alla mappa", "type": "button"},
		],
	},
	{
		"id": "career_location_school",
		"name_landscape": "Scuola - orizzontale",
		"name_portrait": "Scuola - verticale",
		"elements": [
			{"id": "CoverBackground", "label": "Sfondo scuola", "type": "image", "asset": "bg_garage_pc"},
			{"id": "Header", "label": "Intestazione", "type": "panel"},
			{"id": "Title", "label": "Titolo luogo", "type": "text"},
			{"id": "LayoutToggle", "label": "Cambio orientamento", "type": "button"},
			{"id": "AudioToggle", "label": "Audio", "type": "button"},
			{"id": "LocationBody", "label": "Corpo luogo", "type": "panel"},
			{"id": "StartTournament", "label": "Torneo", "type": "button"},
			{"id": "StartBoss", "label": "Boss", "type": "button"},
			{"id": "BackToMap", "label": "Torna alla mappa", "type": "button"},
		],
	},
	{
		"id": "career_location_court",
		"name_landscape": "Campo sportivo - orizzontale",
		"name_portrait": "Campo sportivo - verticale",
		"elements": [
			{"id": "CoverBackground", "label": "Sfondo campo", "type": "image", "asset": "bg_garage_pc"},
			{"id": "Header", "label": "Intestazione", "type": "panel"},
			{"id": "Title", "label": "Titolo luogo", "type": "text"},
			{"id": "LayoutToggle", "label": "Cambio orientamento", "type": "button"},
			{"id": "AudioToggle", "label": "Audio", "type": "button"},
			{"id": "LocationBody", "label": "Corpo luogo", "type": "panel"},
			{"id": "StartTournament", "label": "Torneo", "type": "button"},
			{"id": "StartBoss", "label": "Boss", "type": "button"},
			{"id": "BackToMap", "label": "Torna alla mappa", "type": "button"},
		],
	},
	{
		"id": "career_location_shop",
		"name_landscape": "Hobby Shop - orizzontale",
		"name_portrait": "Hobby Shop - verticale",
		"elements": [
			{"id": "CoverBackground", "label": "Sfondo negozio", "type": "image", "asset": "bg_shop_pc"},
			{"id": "Header", "label": "Intestazione", "type": "panel"},
			{"id": "Title", "label": "Titolo luogo", "type": "text"},
			{"id": "LayoutToggle", "label": "Cambio orientamento", "type": "button"},
			{"id": "AudioToggle", "label": "Audio", "type": "button"},
			{"id": "LocationBody", "label": "Corpo luogo", "type": "panel"},
			{"id": "OpenShop", "label": "Apri negozio", "type": "button"},
			{"id": "StartTournament", "label": "Torneo", "type": "button"},
			{"id": "StartBoss", "label": "Boss", "type": "button"},
			{"id": "BackToMap", "label": "Torna alla mappa", "type": "button"},
		],
	},
	{
		"id": "career_shop",
		"name_landscape": "Negozio - orizzontale",
		"name_portrait": "Negozio - verticale",
		"elements": [
			{"id": "CoverBackground", "label": "Sfondo negozio", "type": "image", "asset": "bg_shop_pc"},
			{"id": "Header", "label": "Intestazione", "type": "panel"},
			{"id": "Title", "label": "Titolo negozio", "type": "text"},
			{"id": "LayoutToggle", "label": "Cambio orientamento", "type": "button"},
			{"id": "AudioToggle", "label": "Audio", "type": "button"},
			{"id": "ShopScroll", "label": "Elenco articoli", "type": "panel"},
			{"id": "BackFromShop", "label": "Indietro", "type": "button"},
		],
	},
	{
		"id": "race_hud",
		"name_landscape": "HUD gara - orizzontale",
		"name_portrait": "HUD gara - verticale",
		"elements": [
			{"id": "TopBar", "label": "Barra superiore", "type": "hud"},
			{"id": "CarThumb", "label": "Miniatura auto", "type": "image", "asset": "car_01_hd"},
			{"id": "RaceTitle", "label": "Titolo gara", "type": "text"},
			{"id": "AudioToggle", "label": "Audio", "type": "button"},
			{"id": "Minimap", "label": "Minimappa", "type": "hud"},
			{"id": "BottomBar", "label": "Barra inferiore", "type": "panel"},
			{"id": "SetupButton", "label": "Setup / Officina", "type": "button"},
			{"id": "RestartButton", "label": "Riavvia", "type": "button"},
			{"id": "LayoutToggle", "label": "Cambio orientamento", "type": "button"},
			{"id": "MenuButton", "label": "Menu", "type": "button"},
		],
	},
	{
		"id": "race_officina",
		"name_landscape": "Officina in gara - orizzontale",
		"name_portrait": "Officina in gara - verticale",
		"elements": [
			{"id": "Officina", "label": "Pannello officina", "type": "panel"},
			{"id": "CategoryList", "label": "Categorie pezzi", "type": "panel"},
			{"id": "LayoutSelector", "label": "Tipo telaio", "type": "button"},
		],
	},
	{
		"id": "race_results",
		"name_landscape": "Risultati - orizzontale",
		"name_portrait": "Risultati - verticale",
		"elements": [
			{"id": "ResultPanel", "label": "Pannello risultati", "type": "panel"},
			{"id": "ResultTitle", "label": "Titolo risultato", "type": "text"},
			{"id": "ResultCarHd", "label": "Immagine auto HD", "type": "image", "asset": "car_01_hd"},
			{"id": "ResultPosition", "label": "Posizione finale", "type": "text"},
			{"id": "ResultLapTable", "label": "Tabella tempi sul giro", "type": "panel"},
			{"id": "CareerContinue", "label": "Continua", "type": "button"},
		],
	},
	{
		"id": "race_results_overlay",
		"name_landscape": "Overlay risultati gara - orizzontale",
		"name_portrait": "Overlay risultati gara - verticale",
		"elements": [
			{"id": "ResultPanel", "label": "Pannello overlay risultati", "type": "panel"},
			{"id": "ResultTitle", "label": "Titolo overlay", "type": "text"},
			{"id": "ResultCarHd", "label": "Auto HD del giocatore", "type": "image", "asset": "car_01_hd"},
			{"id": "ResultPosition", "label": "Posizione grande", "type": "text"},
			{"id": "ResultLapCaption", "label": "Titolo tempi sul giro", "type": "text"},
			{"id": "ResultLapTable", "label": "Tabella giri di tutti", "type": "panel"},
			{"id": "ResultFastest", "label": "Giro più veloce", "type": "text"},
			{"id": "CareerContinue", "label": "Continua", "type": "button"},
			{"id": "RaceRestart", "label": "Riavvia gara", "type": "button"},
			{"id": "RaceMenu", "label": "Menu", "type": "button"},
		],
	},
	{
		"id": "career_shop_hub",
		"name_landscape": "Hobby Shop scelte - orizzontale",
		"name_portrait": "Hobby Shop scelte - verticale",
		"elements": [
			{"id": "CoverBackground", "label": "Sfondo negozio", "type": "image", "asset": "bg_shop_pc"},
			{"id": "Header", "label": "Intestazione", "type": "panel"},
			{"id": "Title", "label": "Titolo Hobby Shop", "type": "text"},
			{"id": "LayoutToggle", "label": "Cambio orientamento", "type": "button"},
			{"id": "AudioToggle", "label": "Audio", "type": "button"},
			{"id": "LocationBody", "label": "Scelte negozio", "type": "panel"},
			{"id": "BuyCar", "label": "Compra vettura", "type": "button"},
			{"id": "BuyUpgrades", "label": "Compra potenziamenti", "type": "button"},
			{"id": "ShopRace", "label": "Gareggia", "type": "button"},
			{"id": "BackToMap", "label": "Torna alla mappa", "type": "button"},
		],
	},
	{
		"id": "popup_career_lock",
		"name_landscape": "Popup luogo chiuso - orizzontale",
		"name_portrait": "Popup luogo chiuso - verticale",
		"elements": [
			{"id": "LockPanel", "label": "Pannello blocco", "type": "panel"},
			{"id": "LockMessage", "label": "Messaggio di blocco", "type": "text"},
			{"id": "LockOk", "label": "Conferma blocco", "type": "button"},
		],
	},
	{
		"id": "popup_enter_confirm",
		"name_landscape": "Conferma ingresso - orizzontale",
		"name_portrait": "Conferma ingresso - verticale",
		"elements": [
			{"id": "EnterPanel", "label": "Pannello conferma", "type": "panel"},
			{"id": "EnterTitle", "label": "Vuoi entrare", "type": "text"},
			{"id": "EnterYes", "label": "Sì", "type": "button"},
			{"id": "EnterNo", "label": "No", "type": "button"},
		],
	},
	{
		"id": "poi_fade",
		"name_landscape": "Dissolvenza ingresso - orizzontale",
		"name_portrait": "Dissolvenza ingresso - verticale",
		"elements": [
			{"id": "FadeRect", "label": "Dissolvenza nera", "type": "panel"},
		],
	},
	{
		"id": "dialogue",
		"name_landscape": "Finestra dialogo - orizzontale",
		"name_portrait": "Finestra dialogo - verticale",
		"elements": [
			{"id": "DialogueBox", "label": "Riquadro dialogo", "type": "image", "asset": "ui_dialogue_box"},
			{"id": "DialogueSpeaker", "label": "Nome parlante", "type": "text"},
			{"id": "DialogueText", "label": "Testo dialogo", "type": "text"},
			{"id": "DialogueNext", "label": "Avanti", "type": "image", "asset": "ui_dialogue_next"},
		],
	},
	{
		"id": "popup_reset",
		"name_landscape": "Popup reset - orizzontale",
		"name_portrait": "Popup reset - verticale",
		"elements": [
			{"id": "ResetCareer", "label": "Reset carriera", "type": "button"},
			{"id": "ResetCareerConfirm", "label": "Conferma reset", "type": "button"},
		],
	},
]
