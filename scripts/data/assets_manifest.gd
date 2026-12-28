class_name AssetsManifest
extends RefCounted

## Central asset registry. Missing files never crash: textures, fonts and audio
## fall back to a clean placeholder / default font / silent no-op.

const MANIFEST_PATH: String = "res://data/assets_manifest.json"

static var _loaded: bool = false
static var _paths: Dictionary = {}
static var _placeholder: Texture2D
static var _font_cache: Dictionary = {}
static var _warned: Dictionary = {}


static func reload() -> void:
	_loaded = false
	_paths.clear()
	_font_cache.clear()
	_ensure_loaded()


static func path_for(key: String) -> String:
	_ensure_loaded()
	if key.is_empty():
		return ""
	if _paths.has(key):
		return str(_paths[key])
	if key.begins_with("res://"):
		return key
	return ""


static func texture(key: String) -> Texture2D:
	var path: String = path_for(key)
	var tex: Texture2D = load_texture_path(path)
	if tex != null:
		return tex
	_warn("texture", key, path)
	return placeholder_texture()


static func load_texture_path(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var loaded: Resource = load(path)
		if loaded is Texture2D:
			return loaded as Texture2D
	if FileAccess.file_exists(path):
		var image := Image.new()
		var err: Error = image.load(path)
		if err == OK:
			return ImageTexture.create_from_image(image)
	return null


static func font(key: String) -> Font:
	_ensure_loaded()
	if _font_cache.has(key):
		return _font_cache[key]
	var path: String = path_for(key)
	var loaded: Font = _load_font_path(path)
	if loaded == null:
		_warn("font", key, path)
		loaded = ThemeDB.fallback_font
	_font_cache[key] = loaded
	return loaded


static func font_bold() -> Font:
	return font("font_bold")


static func font_regular() -> Font:
	return font("font_regular")


static func audio_path(key: String) -> String:
	var path: String = path_for(key)
	if path.is_empty():
		_warn("audio", key, path)
		return ""
	if ResourceLoader.exists(path) or FileAccess.file_exists(path):
		return path
	_warn("audio", key, path)
	return ""


static func audio_stream(key: String, loop: bool = false) -> AudioStream:
	var path: String = audio_path(key)
	if path.is_empty():
		return null
	var loaded: Resource = load(path) if ResourceLoader.exists(path) else null
	if loaded is AudioStreamOggVorbis:
		var ogg := loaded as AudioStreamOggVorbis
		ogg.loop = loop
		return ogg
	if loaded is AudioStreamWAV:
		var wav := loaded as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
		return wav
	if loaded is AudioStream:
		return loaded as AudioStream
	_warn("audio", key, path)
	return null


static func placeholder_texture() -> Texture2D:
	if _placeholder != null:
		return _placeholder
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.18, 0.20, 0.24, 1.0))
	for i in 32:
		image.set_pixel(i, 0, Color(0.49, 0.86, 0.42, 1.0))
		image.set_pixel(i, 31, Color(0.49, 0.86, 0.42, 1.0))
		image.set_pixel(0, i, Color(0.49, 0.86, 0.42, 1.0))
		image.set_pixel(31, i, Color(0.49, 0.86, 0.42, 1.0))
	_placeholder = ImageTexture.create_from_image(image)
	return _placeholder


static func bg_key(base: String, portrait: bool) -> String:
	return "%s_%s" % [base, "mobile" if portrait else "pc"]


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_paths.clear()
	if not FileAccess.file_exists(MANIFEST_PATH):
		push_warning("AssetsManifest missing: %s" % MANIFEST_PATH)
		return
	var text: String = FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("AssetsManifest is not a JSON object: %s" % MANIFEST_PATH)
		return
	_paths = parsed


static func _load_font_path(path: String) -> Font:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var loaded: Resource = load(path)
		if loaded is Font:
			return loaded as Font
	if FileAccess.file_exists(path):
		var file_font := FontFile.new()
		var err: Error = file_font.load_dynamic_font(path)
		if err == OK:
			return file_font
	return null


static func _warn(kind: String, key: String, path: String) -> void:
	var stamp: String = "%s:%s:%s" % [kind, key, path]
	if _warned.has(stamp):
		return
	_warned[stamp] = true
	push_warning("AssetsManifest fallback for %s '%s' (%s)" % [kind, key, path])
