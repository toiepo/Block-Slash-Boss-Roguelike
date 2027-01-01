class_name RelicDatabase
extends RefCounted

## Lazy catalog of 15 base Relics + 12 Biome Relics + 6 Boss Signature Relics + 6 Consumables.

const ITEMS_JSON_PATH: String = "res://data/items-and-relics.json"

const BASE_RELICS: Array[Dictionary] = [
	{"id": "sharp_blade", "tier": "base", "name": "Lưỡi Dao Bén", "icon": "🔪", "desc": "Ô sát vết cắt +6 DMG khi bị ăn."},
	{"id": "perfect_balance", "tier": "base", "name": "Cân Bằng Hoàn Hảo", "icon": "⚖", "desc": "2 mảnh bằng số ô: +35% DMG lượt đó."},
	{"id": "single_slash", "tier": "base", "name": "Nhát Chém Độc Nhất", "icon": "━", "desc": "Cắt thẳng 1 nét: +6 Shield cuối lượt."},
	{"id": "lethal_angle", "tier": "base", "name": "Góc Vuông Tử Thần", "icon": "┗", "desc": "Cắt chữ L: +25% DMG lượt đó."},
	{"id": "heavy_strike", "tier": "base", "name": "Trọng Kích", "icon": "🔨", "desc": "Thả nguyên khối tăng từ x1.5 lên x2.0."},
	{"id": "flame_chain", "tier": "base", "name": "Chuỗi Lửa", "icon": "🔥", "desc": "Bước Combo tăng từ +0.2 lên +0.35."},
	{"id": "armory", "tier": "base", "name": "Kho Vũ Khí", "icon": "⚔", "desc": "Ô Kiếm +10 DMG & tăng tỷ lệ rơi."},
	{"id": "stone_breaker", "tier": "base", "name": "Phá Đá", "icon": "💎", "desc": "Ô Đá rác gây 20 DMG khi bị xóa."},
	{"id": "multi_line", "tier": "base", "name": "Đa Tuyến", "icon": "✦", "desc": "Xóa ≥ 2 hàng/cột cùng lúc: +40 DMG."},
	{"id": "thick_armor", "tier": "base", "name": "Giáp Dày", "icon": "🛡", "desc": "Vào tầng +15 Shield; ô Shield +4 giáp."},
	{"id": "campfire", "tier": "base", "name": "Lửa Trại", "icon": "⛺", "desc": "Hồi +20 HP mỗi khi hạ gục Boss."},
	{"id": "slam_resist", "tier": "base", "name": "Kháng Đập Bàn", "icon": "🪨", "desc": "Giảm 50% DMG đập bàn & giữ ½ Combo."},
	{"id": "break_cap", "tier": "base", "name": "Đột Phá Trần", "icon": "✖", "desc": "Trần x2 nâng lên x32 & tăng tỷ lệ rơi."},
	{"id": "sacrifice_shard", "tier": "base", "name": "Mảnh Vỡ Hi Sinh", "icon": "🗑", "desc": "1 lần/tầng: vứt bỏ 1 mảnh sau khi cắt."},
	{"id": "vampire_fang", "tier": "base", "name": "Nanh Huyết", "icon": "🩸", "desc": "Ăn hàng có ô Kiếm: hồi 10% DMG (min +4, max +15 HP)."},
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
