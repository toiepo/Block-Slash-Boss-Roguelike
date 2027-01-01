class_name RelicDatabase
extends RefCounted

## Static catalog of all 15 Relics for Block Slash v0.2.2.

const RELICS: Array[Dictionary] = [
	{"id": "sharp_blade", "name": "Lưỡi Dao Bén", "icon": "🔪", "desc": "Ô sát vết cắt +6 DMG khi bị ăn."},
	{"id": "perfect_balance", "name": "Cân Bằng Hoàn Hảo", "icon": "⚖", "desc": "2 mảnh bằng số ô: +35% DMG lượt đó."},
	{"id": "single_slash", "name": "Nhát Chém Độc Nhất", "icon": "━", "desc": "Cắt thẳng 1 nét: +6 Shield cuối lượt."},
	{"id": "lethal_angle", "name": "Góc Vuông Tử Thần", "icon": "┗", "desc": "Cắt chữ L: +25% DMG lượt đó."},
	{"id": "heavy_strike", "name": "Trọng Kích", "icon": "🔨", "desc": "Thả nguyên khối tăng từ x1.5 lên x2.0."},
	{"id": "flame_chain", "name": "Chuỗi Lửa", "icon": "🔥", "desc": "Bước Combo tăng từ +0.2 lên +0.35."},
	{"id": "armory", "name": "Kho Vũ Khí", "icon": "⚔", "desc": "Ô Kiếm +10 DMG & tăng tỷ lệ rơi."},
	{"id": "stone_breaker", "name": "Phá Đá", "icon": "💎", "desc": "Ô Đá rác gây 20 DMG khi bị xóa."},
	{"id": "multi_line", "name": "Đa Tuyến", "icon": "✦", "desc": "Xóa ≥ 2 hàng/cột cùng lúc: +40 DMG."},
	{"id": "thick_armor", "name": "Giáp Dày", "icon": "🛡", "desc": "Vào tầng +15 Shield; ô Shield +4 giáp."},
	{"id": "campfire", "name": "Lửa Trại", "icon": "⛺", "desc": "Hồi +20 HP mỗi khi hạ gục Boss."},
	{"id": "slam_resist", "name": "Kháng Đập Bàn", "icon": "🪨", "desc": "Giảm 50% DMG đập bàn & giữ ½ Combo."},
	{"id": "break_cap", "name": "Đột Phá Trần", "icon": "✖", "desc": "Trần x2 nâng lên x32 & tăng tỷ lệ rơi."},
	{"id": "sacrifice_shard", "name": "Mảnh Vỡ Hi Sinh", "icon": "🗑", "desc": "1 lần/tầng: vứt bỏ 1 mảnh sau khi cắt."},
	{"id": "vampire_fang", "name": "Nanh Huyết", "icon": "🩸", "desc": "Ăn hàng có ô Kiếm: hồi 10% DMG (min +4, max +15 HP)."},
]


static func get_all_ids() -> Array[String]:
	var ids: Array[String] = []
	for r in RELICS:
		ids.append(str(r["id"]))
	return ids


static func get_relic(relic_id: String) -> Dictionary:
	for r in RELICS:
		if str(r["id"]) == relic_id:
			return r
	return {}


static func is_valid_id(relic_id: String) -> bool:
	return not get_relic(relic_id).is_empty()
