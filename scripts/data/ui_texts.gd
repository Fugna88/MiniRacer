class_name UiTexts
extends RefCounted

## Loads data/ui_texts.json (id -> English). Missing file or id returns the built-in default.

const TEXTS_PATH: String = "res://data/ui_texts.json"

const DEFAULTS: Dictionary = {
	"race_results_title_win": "VICTORY",
	"race_results_title_over": "RACE OVER",
	"race_results_position": "POSITION",
	"race_results_lap_table": "LAP TIMES",
	"race_results_fastest": "FASTEST LAP",
	"race_results_continue": "CONTINUE",
	"race_results_restart": "RESTART",
	"race_results_menu": "MENU",
	"race_results_lap_header": "Lap",
	"race_results_car_header": "Car",
	"lock_school": "today the school is closed, you can't go inside",
	"lock_court": "go away kid, this is no place for noobs",
	"lock_generic": "This place is locked.",
	"lock_ok": "OK",
	"enter_confirm_title": "DO YOU WANT TO ENTER?",
	"enter_confirm_yes": "YES",
	"enter_confirm_no": "NO",
	"shop_hub_title": "Hobby Shop",
	"shop_hub_buy_car": "Buy Car",
	"shop_hub_buy_upgrades": "Buy Upgrades",
	"shop_hub_race": "Race",
	"shop_hub_race_locked": "Before racing here, you must show your worth on the streets",
	"shop_hub_back": "BACK TO MAP",
}

static var _loaded: bool = false
static var _texts: Dictionary = {}


static func reload() -> void:
	_loaded = false
	_texts.clear()
	_ensure_loaded()


static func t(id: String, fallback: String = "") -> String:
	_ensure_loaded()
	if _texts.has(id):
		var value: String = str(_texts[id])
		if not value.is_empty():
			return value
	if DEFAULTS.has(id):
		return str(DEFAULTS[id])
	if not fallback.is_empty():
		return fallback
	return id


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_texts.clear()
	if not FileAccess.file_exists(TEXTS_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEXTS_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	_texts = parsed
