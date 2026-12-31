class_name SaveManager
extends RefCounted

## Local JSON mid-level auto-save (v2) and unified settings persistence (SFX, Haptics, Tutorial).

const SAVE_VERSION: int = 2
const DEFAULT_SAVE_PATH: String = "user://block_slash_autosave.json"
const DEFAULT_SETTINGS_PATH: String = "user://block_slash_settings.json"
const REQUIRED_KEYS: Array[String] = [
	"save_version",
	"floor_index",
	"board",
	"boss",
	"player_hp",
	"player_shield",
	"combo_streak",
	"turn_count",
	"phase",
	"root_piece",
	"relics",
]

var save_path: String = DEFAULT_SAVE_PATH
var settings_path: String = DEFAULT_SETTINGS_PATH


func _init(p_save_path: String = DEFAULT_SAVE_PATH, p_settings_path: String = DEFAULT_SETTINGS_PATH) -> void:
	save_path = p_save_path
	settings_path = p_settings_path


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func save_state(payload: Dictionary) -> bool:
	var data: Dictionary = payload.duplicate(true)
	data["save_version"] = SAVE_VERSION
	var file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	return true


func load_state() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {}
	var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not (json.data is Dictionary):
		return {}
	var data: Dictionary = json.data
	if int(data.get("save_version", -1)) != SAVE_VERSION:
		return {}
	for key in REQUIRED_KEYS:
		if not data.has(key):
			return {}
	if not (data["board"] is Dictionary) or not (data["boss"] is Dictionary) or not (data["relics"] is Dictionary):
		return {}
	return data


func get_save_preview() -> Dictionary:
	var data: Dictionary = load_state()
	if data.is_empty():
		return {"has_save": false, "floor_index": 0, "boss_name": ""}
	var f_idx: int = clampi(int(data.get("floor_index", 0)), 0, BossDatabase.FLOOR_COUNT - 1)
	var b_dict: Dictionary = data["boss"]
	return {"has_save": true, "floor_index": f_idx, "boss_name": str(b_dict.get("boss_name", "Stone Golem"))}


func clear_save() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


func load_settings() -> Dictionary:
	var defaults := {"muted": false, "haptics_enabled": true, "tutorial_completed": false}
	if not FileAccess.file_exists(settings_path):
		return defaults
	var file: FileAccess = FileAccess.open(settings_path, FileAccess.READ)
	if file == null:
		return defaults
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not (json.data is Dictionary):
		return defaults
	for k in defaults.keys():
		if (json.data as Dictionary).has(k):
			defaults[k] = bool(json.data[k])
	return defaults


func save_settings(settings: Dictionary) -> bool:
	var file: FileAccess = FileAccess.open(settings_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(settings))
	file.flush()
	return true


func save_muted(muted: bool) -> bool:
	var s: Dictionary = load_settings(); s["muted"] = muted; return save_settings(s)

func load_muted() -> bool:
	return bool(load_settings()["muted"])

func save_haptics_enabled(enabled: bool) -> bool:
	var s: Dictionary = load_settings(); s["haptics_enabled"] = enabled; return save_settings(s)

func load_haptics_enabled() -> bool:
	return bool(load_settings()["haptics_enabled"])

func save_tutorial_completed(completed: bool) -> bool:
	var s: Dictionary = load_settings(); s["tutorial_completed"] = completed; return save_settings(s)

func load_tutorial_completed() -> bool:
	return bool(load_settings()["tutorial_completed"])
