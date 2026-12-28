extends Node

## UI/audio layer for DMG-01. Reads race snapshots from the renderer; never touches sim/.

const AUDIO_DIR: String = "res://assets/audio/"
const BGM_MENU: String = "res://assets/audio/bgm/menu_garage_dmg.ogg"
const BGM_RACE: String = "res://assets/audio/bgm/race_track_dmg.ogg"
const BGM_RESULTS: String = "res://assets/audio/bgm/results_victory_dmg.ogg"
const BGM_OVERWORLD: String = "res://assets/audio/bgm/overworld_dmg.ogg"
const BGM_BOSS: String = "res://assets/audio/bgm/boss_race_dmg.ogg"
const SFX_ROLLERS_WAV: String = AUDIO_DIR + "sfx_rollers_loop_dmg.wav"
const SFX_ROLLERS_OGG: String = "res://assets/audio/sfx/sfx_rollers_loop_dmg.ogg"
const SFX_JUMP: String = "res://assets/audio/sfx/sfx_jump_dmg.ogg"
const SFX_LANDING_WAV: String = AUDIO_DIR + "sfx_landing_dmg.wav"
const SFX_LANDING_OGG: String = "res://assets/audio/sfx/sfx_landing_dmg.ogg"
const SFX_DRIFT: String = "res://assets/audio/sfx/sfx_drift_dmg.ogg"
const SFX_CRASH: String = "res://assets/audio/sfx/sfx_crash_dmg.ogg"

enum BgmMode { NONE, MENU, RACE, RESULTS, OVERWORLD }

signal mute_changed(muted: bool)

var muted: bool = false
var unlocked: bool = false
var bgm_mode: int = BgmMode.NONE

var _bgm: AudioStreamPlayer
var _rollers: AudioStreamPlayer
var _drift: AudioStreamPlayer
var _sfx: AudioStreamPlayer
var _pending_bgm: int = BgmMode.MENU
var _prev_airborne: bool = false
var _prev_landing: bool = false
var _prev_course_out: bool = false
var _race_active: bool = false
var _results_latched: bool = false
var _rollers_path: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm = _make_player("BgmPlayer")
	_rollers = _make_player("RollerPlayer")
	_drift = _make_player("DriftPlayer")
	_sfx = _make_player("SfxPlayer")
	_bgm.finished.connect(_on_bgm_finished)
	_rollers.finished.connect(_on_rollers_finished)
	_drift.finished.connect(_on_drift_finished)
	if not OS.has_feature("web"):
		unlocked = true
	play_menu()


func _input(event: InputEvent) -> void:
	if unlocked:
		return
	if event is InputEventMouseButton and event.pressed:
		unlock()
	elif event is InputEventScreenTouch and event.pressed:
		unlock()
	elif event is InputEventKey and event.pressed:
		unlock()
	elif event is InputEventJoypadButton and event.pressed:
		unlock()


func unlock() -> void:
	if unlocked:
		_apply_mute()
		return
	unlocked = true
	_apply_mute()
	_play_bgm(_pending_bgm)


func is_muted() -> bool:
	return muted


func set_muted(value: bool) -> void:
	if muted == value:
		_apply_mute()
		return
	muted = value
	_apply_mute()
	mute_changed.emit(muted)
	if not muted and unlocked:
		_play_bgm(_pending_bgm)


func toggle_muted() -> void:
	unlock()
	set_muted(not muted)


func mute_button_text() -> String:
	return "Audio: Off" if muted else "Audio: On"


func play_menu() -> void:
	_race_active = false
	_results_latched = false
	_stop_race_sfx()
	_pending_bgm = BgmMode.MENU
	_play_bgm(BgmMode.MENU)


func play_race() -> void:
	_race_active = true
	_results_latched = false
	_prev_airborne = false
	_prev_landing = false
	_prev_course_out = false
	_stop_race_sfx()
	_pending_bgm = BgmMode.RACE
	_play_bgm(BgmMode.RACE)


func play_overworld() -> void:
	_race_active = false
	_results_latched = false
	_stop_race_sfx()
	_pending_bgm = BgmMode.OVERWORLD
	_play_bgm(BgmMode.OVERWORLD)


func play_results() -> void:
	_race_active = false
	_results_latched = true
	_stop_race_sfx()
	_pending_bgm = BgmMode.RESULTS
	_play_bgm(BgmMode.RESULTS)


func update_from_race_snapshot(snap: Dictionary, countdown: float) -> void:
	if snap.is_empty():
		return
	var cars: Array = snap.get("cars", [])
	if cars.is_empty():
		return
	var car: Dictionary = cars[0]
	var finished: bool = bool(car.get("finished", false)) or bool(snap.get("race_over", false))
	if finished:
		if not _results_latched:
			play_results()
		return
	if not _race_active:
		play_race()
	var airborne: bool = bool(car.get("airborne", false))
	var landing: bool = bool(car.get("landing", false))
	var course_out: bool = bool(car.get("course_out", false))
	var speed: float = float(car.get("speed", 0.0))
	var stability: float = float(car.get("stability", 1.0))
	var on_curve: bool = bool(car.get("on_curve", false))
	if countdown > 0.0:
		_stop_rollers()
		_stop_drift()
	else:
		_update_rollers(speed, course_out, airborne)
		_update_drift(on_curve, stability, course_out, airborne)
	if airborne and not _prev_airborne:
		_play_sfx(_first_existing([SFX_JUMP]))
	if landing and not _prev_landing:
		_play_sfx(_landing_path())
	if course_out and not _prev_course_out:
		_play_sfx(_first_existing([SFX_CRASH]))
		_stop_rollers()
		_stop_drift()
	_prev_airborne = airborne
	_prev_landing = landing
	_prev_course_out = course_out


func overworld_path() -> String:
	return BGM_OVERWORLD


func rollers_path() -> String:
	return _rollers_stream_path()


func landing_path() -> String:
	return _landing_path()


func play_ui(key: String) -> void:
	unlock()
	var path: String = AssetsManifest.audio_path(key)
	if path.is_empty():
		return
	_play_sfx(path)


func play_boss() -> void:
	_race_active = true
	_results_latched = false
	_pending_bgm = BgmMode.RACE
	_play_bgm_path(AssetsManifest.audio_path("bgm_boss"))


func play_boss_victory() -> void:
	_race_active = false
	_results_latched = true
	_stop_race_sfx()
	unlock()
	var path: String = AssetsManifest.audio_path("bgm_boss_victory")
	if path.is_empty():
		play_results()
		return
	_play_sfx(path)


func _make_player(player_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	add_child(player)
	return player


func _play_bgm_path(path: String) -> void:
	if path.is_empty():
		return
	if not unlocked or muted:
		if muted and _bgm.playing:
			_bgm.stop()
		return
	var stream: AudioStream = _load_stream(path, true)
	if stream == null:
		return
	if _bgm.stream == stream and _bgm.playing:
		return
	_bgm.stream = stream
	_bgm.play()


func _play_bgm(mode: int) -> void:
	bgm_mode = mode
	_pending_bgm = mode
	if not unlocked or muted:
		if muted and _bgm.playing:
			_bgm.stop()
		return
	var path: String = BGM_MENU
	match mode:
		BgmMode.RACE:
			path = BGM_RACE
		BgmMode.RESULTS:
			path = BGM_RESULTS
		BgmMode.OVERWORLD:
			path = BGM_OVERWORLD
		BgmMode.MENU:
			path = BGM_MENU
		_:
			_bgm.stop()
			return
	path = _first_existing([path, AUDIO_DIR + path.get_file()])
	var stream: AudioStream = _load_stream(path, true)
	if stream == null:
		return
	if _bgm.stream == stream and _bgm.playing:
		return
	_bgm.stream = stream
	_bgm.play()


func _update_rollers(speed: float, course_out: bool, airborne: bool) -> void:
	if course_out or airborne or muted or not unlocked:
		_stop_rollers()
		return
	var path: String = _rollers_stream_path()
	var stream: AudioStream = _load_stream(path, true)
	if stream == null:
		return
	if _rollers.stream != stream:
		_rollers.stream = stream
	var t: float = clampf(speed / 10.0, 0.0, 1.0)
	_rollers.pitch_scale = lerpf(0.92, 1.18, t)
	_rollers.volume_db = lerpf(-14.0, -5.0, t)
	if not _rollers.playing:
		_rollers.play()


func _update_drift(on_curve: bool, stability: float, course_out: bool, airborne: bool) -> void:
	var stressed: bool = (not course_out) and (not airborne) and (stability < 0.45 or (on_curve and stability < 0.62))
	if not stressed or muted or not unlocked:
		_stop_drift()
		return
	var stream: AudioStream = _load_stream(SFX_DRIFT, true)
	if stream == null:
		return
	if _drift.stream != stream:
		_drift.stream = stream
	if not _drift.playing:
		_drift.play()


func _play_sfx(path: String) -> void:
	if muted or not unlocked or path.is_empty():
		return
	var stream: AudioStream = _load_stream(path, false)
	if stream == null:
		return
	_sfx.stream = stream
	_sfx.pitch_scale = 1.0
	_sfx.play()


func _stop_race_sfx() -> void:
	_stop_rollers()
	_stop_drift()


func _stop_rollers() -> void:
	if _rollers != null and _rollers.playing:
		_rollers.stop()


func _stop_drift() -> void:
	if _drift != null and _drift.playing:
		_drift.stop()


func _apply_mute() -> void:
	var silent: bool = muted or not unlocked
	if _bgm != null:
		_bgm.stream_paused = false
		if silent and _bgm.playing:
			_bgm.stop()
	if silent:
		_stop_race_sfx()
		if _sfx != null and _sfx.playing:
			_sfx.stop()


func _rollers_stream_path() -> String:
	if not _rollers_path.is_empty():
		return _rollers_path
	# WAV keeps sample-accurate seamless loops on desktop, mobile and Web.
	_rollers_path = _first_existing([
		SFX_ROLLERS_OGG,
		AUDIO_DIR + "sfx_rollers_loop_dmg.ogg",
		SFX_ROLLERS_WAV,
	])
	return _rollers_path


func _landing_path() -> String:
	return _first_existing([
		SFX_LANDING_OGG,
		AUDIO_DIR + "sfx_landing_dmg.ogg",
		SFX_LANDING_WAV,
	])


func _first_existing(paths: Array[String]) -> String:
	for path in paths:
		if _resource_exists(path):
			return path
	return ""


func _resource_exists(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)


func _load_stream(path: String, loop: bool) -> AudioStream:
	if path.is_empty() or not _resource_exists(path):
		return null
	var loaded: Resource = load(path)
	if loaded is AudioStreamOggVorbis:
		var ogg := loaded as AudioStreamOggVorbis
		ogg.loop = loop
		return ogg
	if loaded is AudioStreamWAV:
		var wav := loaded as AudioStreamWAV
		if loop:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			var frames: int = int(round(wav.get_length() * float(wav.mix_rate)))
			wav.loop_end = maxi(frames, 1)
		else:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
		return wav
	if loaded is AudioStream:
		return loaded as AudioStream
	return null


func _on_bgm_finished() -> void:
	if muted or not unlocked:
		return
	if bgm_mode == BgmMode.NONE:
		return
	_bgm.play()


func _on_rollers_finished() -> void:
	if muted or not unlocked or not _race_active:
		return
	_rollers.play()


func _on_drift_finished() -> void:
	if muted or not unlocked or not _race_active:
		return
	_drift.play()
