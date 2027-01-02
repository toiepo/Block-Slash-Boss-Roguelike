class_name BossDatabase
extends RefCounted

## Lazy JSON loader for 6 Biomes (+ Spire Peak), 22 Bosses, scaling curve, and 4 Floor Affixes.

const BIOMES_JSON_PATH: String = "res://data/biomes.json"
const BOSSES_JSON_PATH: String = "res://data/bosses.json"
const FLOOR_COUNT: int = 10
const FLOOR_HP: Array[int] = [350, 500, 750, 1000, 1300, 1700, 2100, 2600, 3100, 3600]
const FLOOR_ATK: Array[int] = [12, 13, 15, 17, 18, 20, 22, 24, 26, 28]
const FLOOR_SLAM: Array[int] = [25, 27, 29, 31, 33, 35, 37, 39, 41, 44]

const AFFIXES: Dictionary = {
	"iron_plating": {"id": "iron_plating", "name": "Steel Plating", "desc": "+1 permanent Steel tile (cap 2/block)."},
	"ruined_board": {"id": "ruined_board", "name": "Crumbling Board", "desc": "Floor starts with 3 extra Garbage tiles."},
	"blood_frenzy": {"id": "blood_frenzy", "name": "Bloodlust", "desc": "Boss +25% DMG, higher SWORD & DOUBLE rate."},
	"frost_wall": {"id": "frost_wall", "name": "Frost Wall", "desc": "Boss starts with Shield = 12% Max HP."},
}

static var _loaded: bool = false
static var _biomes: Array[Dictionary] = []
static var _bosses: Array[Dictionary] = []


static func _ensure_loaded() -> void:
	if _loaded: return
	_loaded = true
	var b_dict: Dictionary = _load_json_dict(BIOMES_JSON_PATH)
	var b_arr: Variant = b_dict.get("biomes", [])
	if b_arr is Array:
		for item in b_arr:
			if item is Dictionary: _biomes.append(item)
	var bs_dict: Dictionary = _load_json_dict(BOSSES_JSON_PATH)
	var bs_arr: Variant = bs_dict.get("bosses", [])
	if bs_arr is Array:
		for item in bs_arr:
			if item is Dictionary: _bosses.append(item)


static func _load_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null: return {}
	var j := JSON.new()
	if j.parse(f.get_as_text()) != OK or not (j.data is Dictionary): return {}
	return j.data


static func get_all_biome_ids(playable_only: bool = true) -> Array[String]:
	_ensure_loaded()
	var ids: Array[String] = []
	for b in _biomes:
		if not playable_only or bool(b.get("playable", true)):
			ids.append(str(b["id"]))
	return ids


static func get_biome(biome_id: String) -> Dictionary:
	_ensure_loaded()
	for b in _biomes:
		if str(b["id"]) == biome_id: return b.duplicate(true)
	return _biomes[0].duplicate(true) if not _biomes.is_empty() else {}


static func get_all_boss_ids() -> Array[String]:
	_ensure_loaded()
	var ids: Array[String] = []
	for b in _bosses: ids.append(str(b["id"]))
	return ids


static func get_boss_config(boss_id: String) -> Dictionary:
	_ensure_loaded()
	for b in _bosses:
		if str(b["id"]) == boss_id: return b.duplicate(true)
	return _bosses[0].duplicate(true) if not _bosses.is_empty() else {}


static func get_bosses_by_biome(biome_id: String) -> Array[String]:
	_ensure_loaded()
	var out: Array[String] = []
	for b in _bosses:
		if str(b.get("biome_id", "")) == biome_id: out.append(str(b["id"]))
	return out


static func get_bosses_by_chapter(chapter: int) -> Array[String]:
	_ensure_loaded()
	var out: Array[String] = []
	for b in _bosses:
		if int(b.get("chapter", 1)) == chapter: out.append(str(b["id"]))
	return out


static func get_all_affix_ids() -> Array[String]:
	var ids: Array[String] = []
	for k in AFFIXES.keys(): ids.append(str(k))
	return ids


static func get_affix(affix_id: String) -> Dictionary:
	return (AFFIXES[affix_id] as Dictionary).duplicate(true) if AFFIXES.has(affix_id) else {}


static func get_floor_config(floor_index: int) -> Dictionary:
	var idx: int = clampi(floor_index, 0, FLOOR_COUNT - 1)
	var default_id: String = "stone_golem" if idx == 0 else ("frost_warden" if idx == 1 else "ironclad")
	var cfg: Dictionary = get_boss_config(default_id)
	if idx >= 3:
		cfg["max_hp"] = FLOOR_HP[idx]
		cfg["attack_dmg"] = FLOOR_ATK[idx]
		cfg["slam_dmg"] = FLOOR_SLAM[idx]
	return cfg
