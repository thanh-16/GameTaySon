extends Node

## Quản lý trạng thái game và dữ liệu người chơi.
## Autoload singleton — truy cập qua GameManager.

signal state_changed(new_state: GameState)

enum GameState {
	SPLASH,
	CINEMATIC,
	MENU,
	HUB,
	MISSION,
	PAUSE
}

# --- Game State ---
var current_state: GameState = GameState.SPLASH:
	set(value):
		current_state = value
		state_changed.emit(value)

# --- Player Data ---
var player_data: Dictionary = {
	"name": "Lâm",
	"act": 1,
	"mission": 0,
	"level": 1,
	"xp": 0,
	"resources": {
		"gold": 0,
		"wood": 0,
		"iron": 0
	},
	"legacy_fragments": [],
	"unlocked_skills": [],
	"weapons": [],
	"first_time": true
}

# --- Settings ---
var settings: Dictionary = {
	"music_volume": 0.8,
	"sfx_volume": 1.0,
	"language": "vi",
	"screen_shake": true,
	"haptics": true
}

# --- Constants ---
const SAVE_PATH := "user://save_data.json"
const MAX_LEGACY_FRAGMENTS := 12
const GAME_VERSION := "0.1.0"
const BASE_XP := 50  # XP needed for level 2
const XP_GROWTH := 1.4  # XP multiplier per level


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_settings()


## XP cần để lên level tiếp theo
func xp_to_next_level() -> int:
	var lvl: int = player_data.get("level", 1)
	return int(BASE_XP * pow(XP_GROWTH, lvl - 1))


## Thêm XP, tự động lên level nếu đủ
func add_xp(amount: int) -> bool:
	var leveled_up := false
	player_data["xp"] = player_data.get("xp", 0) + amount
	while player_data["xp"] >= xp_to_next_level():
		player_data["xp"] -= xp_to_next_level()
		player_data["level"] = player_data.get("level", 1) + 1
		leveled_up = true
	save_game()
	return leveled_up


## Lấy bonus stats dựa trên level
func get_level_stats() -> Dictionary:
	var lvl: int = player_data.get("level", 1)
	return {
		"bonus_hp": (lvl - 1) * 5,
		"bonus_atk": (lvl - 1) * 3,
		"level": lvl,
	}


## Lưu game
func save_game() -> void:
	var save_file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if save_file:
		var data := {
			"player_data": player_data,
			"settings": settings,
			"version": GAME_VERSION,
			"timestamp": Time.get_datetime_string_from_system()
		}
		save_file.store_string(JSON.stringify(data, "\t"))
		save_file.close()


## Tải game
func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var save_file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if save_file:
		var json := JSON.new()
		var result := json.parse(save_file.get_as_text())
		save_file.close()
		if result == OK:
			var data: Dictionary = json.data
			player_data = data.get("player_data", player_data)
			settings = data.get("settings", settings)
			return true
	return false


## Kiểm tra có save game không
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## Thêm legacy fragment
func add_legacy_fragment(fragment_id: String) -> void:
	if fragment_id not in player_data["legacy_fragments"]:
		player_data["legacy_fragments"].append(fragment_id)
		save_game()


## Kiểm tra đã thu thập đủ fragments chưa
func has_all_fragments() -> bool:
	return player_data["legacy_fragments"].size() >= MAX_LEGACY_FRAGMENTS


## Áp dụng settings volume
func apply_settings() -> void:
	AudioManager.set_music_volume(settings.get("music_volume", 0.8))
	AudioManager.set_sfx_volume(settings.get("sfx_volume", 1.0))


func _load_settings() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		load_game()
	# Defer apply_settings vì AudioManager chưa ready lúc GameManager._ready()
	call_deferred("apply_settings")

