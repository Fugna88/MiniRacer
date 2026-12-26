extends Node

## UI/audio layer for DMG-01. Reads race snapshots from the renderer; never touches sim/.

const AUDIO_DIR: String = "res://assets/audio/"
const BGM_MENU: String = AUDIO_DIR + "menu_garage_dmg.ogg"
const BGM_RACE: String = AUDIO_DIR + "race_track_dmg.ogg"
const BGM_RESULTS: String = AUDIO_DIR + "results_victory_dmg.ogg"
const BGM_OVERWORLD: String = AUDIO_DIR + "overworld_dmg.ogg"
const SFX_MOTOR: String = AUDIO_DIR + "sfx_motor_loop_dmg.ogg"
const SFX_JUMP: String = AUDIO_DIR + "sfx_jump_dmg.ogg"
const SFX_LANDING: String = AUDIO_DIR + "sfx_landing_dmg.ogg"
const SFX_DRIFT: String = AUDIO_DIR + "sfx_drift_dmg.ogg"
const SFX_CRASH: String = AUDIO_DIR + "sfx_crash_dmg.ogg"

enum BgmMode { NONE, MENU, RACE, RESULTS, OVERWORLD }

signal mute_changed(muted: bool)

var muted: bool = false
var unlocked: bool = false
var bgm_mode: int = BgmMode.NONE

var _bgm: AudioStreamPlayer
var _motor: AudioStreamPlayer
var _drift: AudioStreamPlayer
var _sfx: AudioStreamPlayer
var _pending_bgm: int = BgmMode.MENU
var _prev_airborne: bool = false
var _prev_landing: bool = false
var _prev_course_out: bool = false
var _race_active: bool = false
var _results_latched: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm = _make_player("BgmPlayer")
	_motor = _make_player("MotorPlayer")
	_drift = _make_player("DriftPlayer")
	_sfx = _make_player("SfxPlayer")
	_bgm.finished.connect(_on_bgm_finished)
	_motor.finished.connect(_on_motor_finished)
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
		_stop_motor()
		_stop_drift()
	else:
		_update_motor(speed, course_out)
		_update_drift(on_curve, stability, course_out, airborne)
	if airborne and not _prev_airborne:
		_play_sfx(SFX_JUMP)
	if landing and not _prev_landing:
		_play_sfx(SFX_LANDING)
	if course_out and not _prev_course_out:
		_play_sfx(SFX_CRASH)
		_stop_motor()
		_stop_drift()
	_prev_airborne = airborne
	_prev_landing = landing
	_prev_course_out = course_out


func overworld_path() -> String:
	return BGM_OVERWORLD


func _make_player(player_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	add_child(player)
	return player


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
	var stream: AudioStream = _load_stream(path, true)
	if stream == null:
		return
	if _bgm.stream == stream and _bgm.playing:
		return
	_bgm.stream = stream
	_bgm.play()


func _update_motor(speed: float, course_out: bool) -> void:
	if course_out or muted or not unlocked:
		_stop_motor()
		return
	var stream: AudioStream = _load_stream(SFX_MOTOR, true)
	if stream == null:
		return
	if _motor.stream != stream:
		_motor.stream = stream
	var t: float = clampf(speed / 10.0, 0.0, 1.0)
	_motor.pitch_scale = lerpf(0.86, 1.28, t)
	_motor.volume_db = lerpf(-10.0, -2.0, t)
	if not _motor.playing:
		_motor.play()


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
	if muted or not unlocked:
		return
	var stream: AudioStream = _load_stream(path, false)
	if stream == null:
		return
	_sfx.stream = stream
	_sfx.pitch_scale = 1.0
	_sfx.play()


func _stop_race_sfx() -> void:
	_stop_motor()
	_stop_drift()


func _stop_motor() -> void:
	if _motor != null and _motor.playing:
		_motor.stop()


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


func _load_stream(path: String, loop: bool) -> AudioStream:
	if path.is_empty() or not ResourceLoader.exists(path):
		if not FileAccess.file_exists(path):
			return null
	var loaded: Resource = load(path) if ResourceLoader.exists(path) else null
	if loaded == null and FileAccess.file_exists(path):
		loaded = load(path)
	if loaded is AudioStreamOggVorbis:
		var ogg := loaded as AudioStreamOggVorbis
		ogg.loop = loop
		return ogg
	if loaded is AudioStream:
		return loaded as AudioStream
	return null


func _on_bgm_finished() -> void:
	if muted or not unlocked:
		return
	if bgm_mode == BgmMode.NONE:
		return
	_bgm.play()


func _on_motor_finished() -> void:
	if muted or not unlocked or not _race_active:
		return
	_motor.play()


func _on_drift_finished() -> void:
	if muted or not unlocked or not _race_active:
		return
	_drift.play()
