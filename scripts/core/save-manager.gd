class_name SaveManager
extends RefCounted

## Local JSON mid-level auto-save and settings persistence with strict version validation.

const SAVE_VERSION: int = 1
const DEFAULT_SAVE_PATH: String = "user://block_slash_autosave.json"
const DEFAULT_SETTINGS_PATH: String = "user://block_slash_settings.json"
const REQUIRED_KEYS: Array[String] = [
	"save_version",
	"board",
	"boss",
	"player_hp",
	"combo_streak",
	"turn_count",
	"phase",
	"root_piece",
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
	var json_str: String = JSON.stringify(data)
	var file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(json_str)
	file.flush()
	return true


func load_state() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {}
	var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return {}
	var raw_text: String = file.get_as_text()
	var json := JSON.new()
	if json.parse(raw_text) != OK or not (json.data is Dictionary):
		return {}
	var data: Dictionary = json.data
	if int(data.get("save_version", -1)) != SAVE_VERSION:
		return {}
	for key in REQUIRED_KEYS:
		if not data.has(key):
			return {}
	if not (data["board"] is Dictionary) or not (data["boss"] is Dictionary) or not (data["root_piece"] is Dictionary):
		return {}
	return data


func clear_save() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


func save_muted(muted: bool) -> bool:
	var file: FileAccess = FileAccess.open(settings_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"muted": muted}))
	file.flush()
	return true


func load_muted() -> bool:
	if not FileAccess.file_exists(settings_path):
		return false
	var file: FileAccess = FileAccess.open(settings_path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		return bool(parsed.get("muted", false))
	return false
