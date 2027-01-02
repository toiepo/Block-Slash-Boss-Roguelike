class_name RelicDatabase
extends RefCounted

## Lazy catalog of 15 base Relics + 12 Biome Relics + 6 Boss Signature Relics + 6 Consumables.

const ITEMS_JSON_PATH: String = "res://data/items-and-relics.json"

const BASE_RELICS: Array[Dictionary] = [
	{"id": "sharp_blade", "tier": "base", "name": "Razor Edge", "icon": "🔪", "desc": "Cut-adjacent tiles deal +6 DMG when cleared."},
	{"id": "perfect_balance", "tier": "base", "name": "Perfect Balance", "icon": "⚖", "desc": "Even cut (equal sizes): +35% DMG this turn."},
	{"id": "single_slash", "tier": "base", "name": "Clean Cut", "icon": "━", "desc": "Straight cut: +6 Shield at turn end."},
	{"id": "lethal_angle", "tier": "base", "name": "Lethal Corner", "icon": "┗", "desc": "L-cut: +25% DMG this turn."},
	{"id": "heavy_strike", "tier": "base", "name": "Heavy Slam", "icon": "🔨", "desc": "Full Drop multiplier raised from x1.5 to x2.0."},
	{"id": "flame_chain", "tier": "base", "name": "Flame Streak", "icon": "🔥", "desc": "Combo step increased from +0.2 to +0.35."},
	{"id": "armory", "tier": "base", "name": "Armory", "icon": "⚔", "desc": "SWORD tiles +10 DMG & higher spawn rate."},
	{"id": "stone_breaker", "tier": "base", "name": "Stonebreaker", "icon": "💎", "desc": "Garbage tiles deal 20 DMG when cleared."},
	{"id": "multi_line", "tier": "base", "name": "Multi-Line", "icon": "✦", "desc": "Clearing 2+ lines at once deals +40 DMG."},
	{"id": "thick_armor", "tier": "base", "name": "Heavy Armor", "icon": "🛡", "desc": "Start floor with +15 Shield; SHIELD +4."},
	{"id": "campfire", "tier": "base", "name": "Campfire", "icon": "⛺", "desc": "Heal +12 HP after defeating each Boss."},
	{"id": "slam_resist", "tier": "base", "name": "Slam Guard", "icon": "🪨", "desc": "-50% Boss Slam DMG & keep half Combo."},
	{"id": "break_cap", "tier": "base", "name": "Limit Break", "icon": "✖", "desc": "DOUBLE cap raised to x32 & higher drop rate."},
	{"id": "sacrifice_shard", "tier": "base", "name": "Sacrificial Shard", "icon": "🗑", "desc": "Once/floor: discard 1 piece after cutting."},
	{"id": "vampire_fang", "tier": "base", "name": "Blood Fang", "icon": "🩸", "desc": "Clear with SWORD: heal 6% DMG (2–10 HP)."},
]

static var _loaded: bool = false
static var _all_relics: Array[Dictionary] = []
static var _biome_relics: Array[Dictionary] = []
static var _boss_relics: Array[Dictionary] = []
static var _consumables: Array[Dictionary] = []


static func _ensure_loaded() -> void:
	if _loaded: return
	_loaded = true
	_all_relics = BASE_RELICS.duplicate(true)
	if not FileAccess.file_exists(ITEMS_JSON_PATH): return
	var f: FileAccess = FileAccess.open(ITEMS_JSON_PATH, FileAccess.READ)
	if f == null: return
	var j := JSON.new()
	if j.parse(f.get_as_text()) != OK or not (j.data is Dictionary): return
	var data: Dictionary = j.data
	for item in data.get("consumables", []):
		if item is Dictionary: _consumables.append(item)
	for item in data.get("biome_relics", []):
		if item is Dictionary: _biome_relics.append(item); _all_relics.append(item)
	for item in data.get("boss_relics", []):
		if item is Dictionary: _boss_relics.append(item); _all_relics.append(item)


static func get_all_ids() -> Array[String]:
	_ensure_loaded()
	var ids: Array[String] = []
	for r in _all_relics: ids.append(str(r["id"]))
	return ids


static func get_relic(relic_id: String) -> Dictionary:
	_ensure_loaded()
	for r in _all_relics:
		if str(r["id"]) == relic_id: return r
	return {}


static func is_valid_id(relic_id: String) -> bool: return not get_relic(relic_id).is_empty()
static func is_boss_relic(relic_id: String) -> bool: return str(get_relic(relic_id).get("tier", "")) == "boss"
static func is_biome_relic(relic_id: String) -> bool: return str(get_relic(relic_id).get("tier", "")) == "biome"


static func get_biome_relics(biome_id: String) -> Array[String]:
	_ensure_loaded()
	var out: Array[String] = []
	for r in _biome_relics:
		if str(r.get("biome_id", "")) == biome_id: out.append(str(r["id"]))
	return out


static func get_boss_relic_for_biome(biome_id: String) -> String:
	_ensure_loaded()
	for r in _boss_relics:
		if str(r.get("biome_id", "")) == biome_id: return str(r["id"])
	return str(_boss_relics[0]["id"]) if not _boss_relics.is_empty() else ""


static func get_all_consumable_ids() -> Array[String]:
	_ensure_loaded()
	var out: Array[String] = []
	for c in _consumables: out.append(str(c["id"]))
	return out


static func get_consumable(item_id: String) -> Dictionary:
	_ensure_loaded()
	for c in _consumables:
		if str(c["id"]) == item_id: return c
	return {}


static func get_consumable_for_biome(biome_id: String) -> String:
	_ensure_loaded()
	for c in _consumables:
		if str(c.get("biome_id", "")) == biome_id: return str(c["id"])
	return str(_consumables[0]["id"]) if not _consumables.is_empty() else ""
