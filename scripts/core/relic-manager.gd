class_name RelicManager
extends RefCounted

## Tracks owned Relics with Lv.1-3 stacking, permanent Forge bonuses, and combat/spawn modifiers.

const MAX_RELIC_LEVEL: int = 3

var owned_ids: Array[String] = []
var relic_levels: Dictionary = {}
var forge_bonuses: Dictionary = {"sword_dmg": 0, "shield_val": 0, "bonus_rates": 0}
var sacrifice_uses_this_floor: int = 0
var sacrifice_used_this_floor: bool = false
var gauntlet_used_this_floor: bool = false


func reset_all() -> void:
	owned_ids.clear(); relic_levels.clear()
	forge_bonuses = {"sword_dmg": 0, "shield_val": 0, "bonus_rates": 0}
	sacrifice_uses_this_floor = 0; sacrifice_used_this_floor = false; gauntlet_used_this_floor = false


func reset_floor_flags() -> void:
	sacrifice_uses_this_floor = 0; sacrifice_used_this_floor = false; gauntlet_used_this_floor = false


func has_relic(relic_id: String) -> bool:
	return get_level(relic_id) > 0


func get_level(relic_id: String) -> int:
	return int(relic_levels.get(relic_id, 0))


func add_relic(relic_id: String) -> bool:
	if not RelicDatabase.is_valid_id(relic_id): return false
	var cur: int = get_level(relic_id)
	if cur >= MAX_RELIC_LEVEL: return false
	relic_levels[relic_id] = cur + 1
	if not owned_ids.has(relic_id): owned_ids.append(relic_id)
	return true


func apply_forge_upgrade(upgrade_id: String) -> bool:
	match upgrade_id:
		"forge_sword": forge_bonuses["sword_dmg"] = int(forge_bonuses["sword_dmg"]) + 8; return true
		"forge_shield": forge_bonuses["shield_val"] = int(forge_bonuses["shield_val"]) + 4; return true
		"forge_rates": forge_bonuses["bonus_rates"] = int(forge_bonuses["bonus_rates"]) + 1; return true
		_: return false


func roll_draft_options(rng: RandomNumberGenerator, count: int = 3) -> Array[String]:
	var pool: Array[String] = []
	for rid in RelicDatabase.get_all_ids():
		if get_level(rid) < MAX_RELIC_LEVEL: pool.append(rid)
	for i in range(pool.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = pool[i]; pool[i] = pool[j]; pool[j] = tmp
	var picked: Array[String] = []
	for k in range(mini(count, pool.size())): picked.append(pool[k])
	return picked


func roll_draft_options_for_floor(rng: RandomNumberGenerator, biome_id: String, is_chapter_boss: bool, is_cursed: bool, count: int = 3) -> Array[String]:
	return RelicEffectsV04b.roll_draft_for_floor(self, rng, biome_id, is_chapter_boss, is_cursed, count)


func build_damage_modifiers(clear_count: int, slash_context: Dictionary) -> Dictionary:
	var ml_lv: int = get_level("multi_line")
	var flat_bonus: int = ([0, 40, 70, 110][ml_lv]) if (ml_lv > 0 and clear_count >= 2) else 0
	var extra_mult: float = 1.0
	var was_uncut: bool = bool(slash_context.get("was_uncut", false))
	var was_straight: bool = bool(slash_context.get("was_straight_cut", false))
	var pb_lv: int = get_level("perfect_balance")
	if pb_lv > 0 and not was_uncut and bool(slash_context.get("equal_sizes", false)):
		extra_mult *= [1.0, 1.35, 1.55, 1.80][pb_lv]
	var la_lv: int = get_level("lethal_angle")
	if la_lv > 0 and not was_uncut and not was_straight:
		extra_mult *= [1.0, 1.25, 1.45, 1.70][la_lv]

	var bonus_map: Dictionary = {}
	var sword_bonus: int = [0, 10, 16, 24][get_level("armory")] + int(forge_bonuses.get("sword_dmg", 0))
	if sword_bonus > 0: bonus_map[CellData.Type.SWORD] = sword_bonus
	var sb_lv: int = get_level("stone_breaker")
	if sb_lv > 0: bonus_map[CellData.Type.GARBAGE] = [0, 20, 32, 45][sb_lv]

	var hs_lv: int = get_level("heavy_strike")
	var fc_lv: int = get_level("flame_chain")
	var bc_lv: int = get_level("break_cap")
	var sh_lv: int = get_level("sharp_blade")
	return {
		"flat_bonus": flat_bonus,
		"extra_mult": extra_mult,
		"uncut_mult_override": [ -1.0, 2.0, 2.35, 2.75 ][hs_lv],
		"combo_step_override": [ -1.0, 0.35, 0.45, 0.60 ][fc_lv],
		"max_double_mult_override": [ -1.0, 32.0, 64.0, 128.0 ][bc_lv],
		"cell_dmg_bonus_map": bonus_map,
		"cut_adjacent_bonus": [0, 6, 10, 15][sh_lv],
	}


func get_spawn_rate_overrides() -> Dictionary:
	var r_bonus: float = float(forge_bonuses.get("bonus_rates", 0))
	return {
		"extra_sword_chance": (0.45 if has_relic("armory") else 0.0) + r_bonus * 0.12,
		"double_chance": [0.30, 0.45, 0.52, 0.60][get_level("break_cap")] + r_bonus * 0.08,
	}


func get_floor_start_shield() -> int:
	return [0, 15, 25, 38][get_level("thick_armor")]


func get_shield_cell_value() -> int:
	return 8 + [0, 4, 7, 11][get_level("thick_armor")] + int(forge_bonuses.get("shield_val", 0))


func get_boss_kill_heal() -> int:
	return [0, 20, 32, 45][get_level("campfire")]


func get_vampire_heal(cleared_cells: Array[CellData], final_dmg: int) -> int:
	var lv: int = get_level("vampire_fang")
	if lv <= 0 or final_dmg <= 0: return 0
	for cell in cleared_cells:
		if cell != null and cell.type == CellData.Type.SWORD:
			var pct: float = [0.0, 0.10, 0.14, 0.18][lv]
			var min_h: int = [0, 4, 6, 8][lv]
			var max_h: int = [0, 15, 22, 30][lv]
			return clampi(int(round(float(final_dmg) * pct)), min_h, max_h)
	return 0


func get_straight_cut_end_shield(slash_context: Dictionary) -> int:
	var lv: int = get_level("single_slash")
	if lv > 0 and not bool(slash_context.get("was_uncut", false)) and bool(slash_context.get("was_straight_cut", false)):
		return [0, 6, 10, 15][lv]
	return 0


func modify_slam_penalty(raw_dmg: int, current_combo: int) -> Dictionary:
	var lv: int = get_level("slam_resist")
	if lv > 0:
		var dmg_mult: float = [1.0, 0.50, 0.35, 0.20][lv]
		var combo_keep: float = [0.0, 0.50, 0.70, 1.00][lv]
		return {
			"dmg": int(floor(float(raw_dmg) * dmg_mult)),
			"next_combo": int(floor(float(current_combo) * combo_keep)),
		}
	return {"dmg": raw_dmg, "next_combo": 0}


func can_use_sacrifice() -> bool:
	var lv: int = get_level("sacrifice_shard")
	return lv > 0 and sacrifice_uses_this_floor < lv


func consume_sacrifice() -> void:
	sacrifice_uses_this_floor += 1
	sacrifice_used_this_floor = not can_use_sacrifice()


func serialize() -> Dictionary:
	return {
		"owned_ids": owned_ids.duplicate(),
		"relic_levels": relic_levels.duplicate(),
		"forge_bonuses": forge_bonuses.duplicate(),
		"sacrifice_uses_this_floor": sacrifice_uses_this_floor,
		"sacrifice_used_this_floor": sacrifice_used_this_floor,
		"gauntlet_used_this_floor": gauntlet_used_this_floor,
	}


func deserialize(d: Dictionary) -> void:
	reset_all()
	var lv_val: Variant = d.get("relic_levels", {})
	if lv_val is Dictionary and not (lv_val as Dictionary).is_empty():
		for k in (lv_val as Dictionary).keys():
			var rid := str(k)
			var lv := clampi(int(lv_val[k]), 0, MAX_RELIC_LEVEL)
			if lv > 0 and RelicDatabase.is_valid_id(rid):
				relic_levels[rid] = lv
				if not owned_ids.has(rid): owned_ids.append(rid)
	else:
		var arr: Variant = d.get("owned_ids", [])
		if arr is Array:
			for item in arr: add_relic(str(item))
	var fb: Variant = d.get("forge_bonuses", {})
	if fb is Dictionary:
		for k in forge_bonuses.keys():
			if (fb as Dictionary).has(k): forge_bonuses[k] = maxi(0, int(fb[k]))
	sacrifice_uses_this_floor = maxi(0, int(d.get("sacrifice_uses_this_floor", 1 if bool(d.get("sacrifice_used_this_floor", false)) else 0)))
	sacrifice_used_this_floor = not can_use_sacrifice()
	gauntlet_used_this_floor = bool(d.get("gauntlet_used_this_floor", false))
