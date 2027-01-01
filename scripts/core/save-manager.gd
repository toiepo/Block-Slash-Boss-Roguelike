class_name SaveManager
extends RefCounted

## Dual-slot JSON auto-save (Boss Challenge + Endless), lifetime stats, and settings persistence.

const SAVE_VERSION: int = 3
const BOSS_SAVE_VERSION: int = 3
const ENDLESS_SAVE_VERSION: int = 2
const DEFAULT_BOSS_SAVE_PATH: String = "user://block_slash_autosave_boss.json"
const LEGACY_BOSS_SAVE_PATH: String = "user://block_slash_autosave.json"
const DEFAULT_SAVE_PATH: String = DEFAULT_BOSS_SAVE_PATH
const DEFAULT_ENDLESS_SAVE_PATH: String = "user://block_slash_autosave_endless.json"
const DEFAULT_SETTINGS_PATH: String = "user://block_slash_settings.json"
const DEFAULT_STATS_PATH: String = "user://block_slash_stats.json"
const DEFAULT_ENDLESS_SKIN: String = "chunky_toy"
const VALID_ENDLESS_SKINS: Array[String] = ["chunky_toy", "cyber_neon", "dark_fantasy"]
const REQUIRED_KEYS: Array[String] = [
	"save_version", "floor_index", "board", "boss", "player_hp", "player_shield",
	"combo_streak", "turn_count", "phase", "root_piece", "relics",
]
const ENDLESS_REQUIRED_KEYS: Array[String] = [
	"save_version", "board", "score", "combo_streak", "turn_count", "phase", "root_piece",
]

var save_path: String = DEFAULT_BOSS_SAVE_PATH
var settings_path: String = DEFAULT_SETTINGS_PATH
var endless_save_path: String = DEFAULT_ENDLESS_SAVE_PATH
var stats_path: String = DEFAULT_STATS_PATH


func _init(
	p_save_path: String = DEFAULT_BOSS_SAVE_PATH,
	p_settings_path: String = DEFAULT_SETTINGS_PATH,
	p_endless_path: String = DEFAULT_ENDLESS_SAVE_PATH,
	p_stats_path: String = DEFAULT_STATS_PATH
) -> void:
	save_path = p_save_path; settings_path = p_settings_path
	endless_save_path = p_endless_path; stats_path = p_stats_path


func has_save() -> bool:
	return FileAccess.file_exists(save_path) or (save_path == DEFAULT_BOSS_SAVE_PATH and FileAccess.file_exists(LEGACY_BOSS_SAVE_PATH))


func save_state(payload: Dictionary) -> bool:
	return _write_versioned_json(save_path, payload, BOSS_SAVE_VERSION)


func load_state() -> Dictionary:
	var target: String = save_path
	if not FileAccess.file_exists(target) and save_path == DEFAULT_BOSS_SAVE_PATH and FileAccess.file_exists(LEGACY_BOSS_SAVE_PATH):
		target = LEGACY_BOSS_SAVE_PATH
	var data: Dictionary = _read_versioned_json(target, REQUIRED_KEYS, BOSS_SAVE_VERSION)
	if data.is_empty(): return {}
	if not (data["board"] is Dictionary) or not (data["boss"] is Dictionary) or not (data["relics"] is Dictionary): return {}
	return data


func get_save_preview() -> Dictionary:
	var data: Dictionary = load_state()
	if data.is_empty(): return {"has_save": false, "floor_index": 0, "boss_name": "", "biome_name": "", "overdrive_mode": false}
	var f_idx: int = maxi(0, int(data.get("floor_index", 0)))
	var b_dict: Dictionary = data["boss"]
	var biome: Dictionary = BossDatabase.get_biome(str(b_dict.get("biome_id", "stone_cavern")))
	return {
		"has_save": true, "floor_index": f_idx,
		"boss_name": str(b_dict.get("boss_name", "Stone Golem")),
		"biome_name": str(biome.get("name", "")),
		"overdrive_mode": bool(data.get("overdrive_mode", false)),
	}


func clear_save() -> void:
	_remove_file(save_path)
	if save_path == DEFAULT_BOSS_SAVE_PATH: _remove_file(LEGACY_BOSS_SAVE_PATH)


func has_endless_save() -> bool:
	return FileAccess.file_exists(endless_save_path)


func save_endless_state(payload: Dictionary) -> bool:
	return _write_versioned_json(endless_save_path, payload, ENDLESS_SAVE_VERSION)


func load_endless_state() -> Dictionary:
	var data: Dictionary = _read_versioned_json(endless_save_path, ENDLESS_REQUIRED_KEYS, ENDLESS_SAVE_VERSION)
	if data.is_empty() or not (data["board"] is Dictionary): return {}
	return data


func get_endless_save_preview() -> Dictionary:
	var data: Dictionary = load_endless_state()
	if data.is_empty(): return {"has_save": false, "score": 0, "turn_count": 1}
	return {"has_save": true, "score": maxi(0, int(data.get("score", 0))), "turn_count": maxi(1, int(data.get("turn_count", 1)))}


func clear_endless_save() -> void:
	_remove_file(endless_save_path)


func load_stats() -> Dictionary:
	var defaults := {"endless_best_score": 0, "endless_best_combo": 0, "boss_clears_count": 0, "boss_best_floor": 0}
	var parsed: Dictionary = _read_json_dict(stats_path)
	if parsed.is_empty(): return defaults
	for k in defaults.keys():
		if parsed.has(k): defaults[k] = maxi(0, int(parsed[k]))
	return defaults


func save_stats(stats: Dictionary) -> bool:
	return _write_json(stats_path, stats)


func record_endless_result(score: int, max_combo: int) -> Dictionary:
	var s: Dictionary = load_stats()
	var is_new_best: bool = score > int(s["endless_best_score"])
	if is_new_best: s["endless_best_score"] = score
	if max_combo > int(s["endless_best_combo"]): s["endless_best_combo"] = max_combo
	save_stats(s)
	return {"is_new_record": is_new_best, "best_score": int(s["endless_best_score"]), "best_combo": int(s["endless_best_combo"])}


func record_boss_clear() -> void:
	var s: Dictionary = load_stats()
	s["boss_clears_count"] = int(s["boss_clears_count"]) + 1
	save_stats(s)


func record_boss_floor(floor_num: int) -> void:
	var s: Dictionary = load_stats()
	if floor_num > int(s["boss_best_floor"]):
		s["boss_best_floor"] = floor_num
		save_stats(s)


func load_settings() -> Dictionary:
	var defaults := {"muted": false, "haptics_enabled": true, "tutorial_completed": false, "endless_skin": DEFAULT_ENDLESS_SKIN}
	var parsed: Dictionary = _read_json_dict(settings_path)
	if parsed.is_empty(): return defaults
	for k in ["muted", "haptics_enabled", "tutorial_completed"]:
		if parsed.has(k): defaults[k] = bool(parsed[k])
	var raw_skin: String = str(parsed.get("endless_skin", DEFAULT_ENDLESS_SKIN))
	defaults["endless_skin"] = raw_skin if VALID_ENDLESS_SKINS.has(raw_skin) else DEFAULT_ENDLESS_SKIN
	return defaults


func save_settings(settings: Dictionary) -> bool:
	return _write_json(settings_path, settings)

func save_muted(muted: bool) -> bool:
	var s: Dictionary = load_settings(); s["muted"] = muted; return save_settings(s)
func load_muted() -> bool: return bool(load_settings()["muted"])
func save_haptics_enabled(enabled: bool) -> bool:
	var s: Dictionary = load_settings(); s["haptics_enabled"] = enabled; return save_settings(s)
func load_haptics_enabled() -> bool: return bool(load_settings()["haptics_enabled"])
func save_tutorial_completed(completed: bool) -> bool:
	var s: Dictionary = load_settings(); s["tutorial_completed"] = completed; return save_settings(s)
func load_tutorial_completed() -> bool: return bool(load_settings()["tutorial_completed"])
func save_endless_skin(skin_id: String) -> bool:
	var s: Dictionary = load_settings()
	s["endless_skin"] = skin_id if VALID_ENDLESS_SKINS.has(skin_id) else DEFAULT_ENDLESS_SKIN
	return save_settings(s)
func load_endless_skin() -> String: return str(load_settings()["endless_skin"])


func _write_versioned_json(path: String, payload: Dictionary, version: int = SAVE_VERSION) -> bool:
	var data: Dictionary = payload.duplicate(true)
	data["save_version"] = version
	return _write_json(path, data)


func _read_versioned_json(path: String, required: Array[String], expected_version: int = SAVE_VERSION) -> Dictionary:
	var data: Dictionary = _read_json_dict(path)
	if data.is_empty() or int(data.get("save_version", -1)) != expected_version: return {}
	for key in required:
		if not data.has(key): return {}
	return data


func _read_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null: return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not (json.data is Dictionary): return {}
	return json.data


func _write_json(path: String, data: Dictionary) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(data)); file.flush(); return true


func _remove_file(path: String) -> void:
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
