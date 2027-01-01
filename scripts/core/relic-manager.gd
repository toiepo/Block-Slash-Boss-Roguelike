class_name RelicManager
extends RefCounted

## Tracks owned Relics, per-floor usage flags, and computes all combat/spawn modifiers.

var owned_ids: Array[String] = []
var sacrifice_used_this_floor: bool = false


func reset_all() -> void:
	owned_ids.clear()
	sacrifice_used_this_floor = false


func reset_floor_flags() -> void:
	sacrifice_used_this_floor = false


func has_relic(relic_id: String) -> bool:
	return owned_ids.has(relic_id)


func add_relic(relic_id: String) -> bool:
	if not RelicDatabase.is_valid_id(relic_id) or owned_ids.has(relic_id):
		return false
	owned_ids.append(relic_id)
	return true


func roll_draft_options(rng: RandomNumberGenerator, count: int = 3) -> Array[String]:
	var pool: Array[String] = []
	for rid in RelicDatabase.get_all_ids():
		if not owned_ids.has(rid):
			pool.append(rid)
	for i in range(pool.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var picked: Array[String] = []
	var limit: int = mini(count, pool.size())
	for k in range(limit):
		picked.append(pool[k])
	return picked


func build_damage_modifiers(clear_count: int, slash_context: Dictionary) -> Dictionary:
	var flat_bonus: int = 40 if (has_relic("multi_line") and clear_count >= 2) else 0
	var extra_mult: float = 1.0
	var was_uncut: bool = bool(slash_context.get("was_uncut", false))
	var was_straight: bool = bool(slash_context.get("was_straight_cut", false))
	if has_relic("perfect_balance") and not was_uncut and bool(slash_context.get("equal_sizes", false)):
		extra_mult *= 1.35
	if has_relic("lethal_angle") and not was_uncut and not was_straight:
		extra_mult *= 1.25

	var bonus_map: Dictionary = {}
	if has_relic("armory"):
		bonus_map[CellData.Type.SWORD] = 10
	if has_relic("stone_breaker"):
		bonus_map[CellData.Type.GARBAGE] = 20

	return {
		"flat_bonus": flat_bonus,
		"extra_mult": extra_mult,
		"uncut_mult_override": 2.0 if has_relic("heavy_strike") else -1.0,
		"combo_step_override": 0.35 if has_relic("flame_chain") else -1.0,
		"max_double_mult_override": 32.0 if has_relic("break_cap") else -1.0,
		"cell_dmg_bonus_map": bonus_map,
		"cut_adjacent_bonus": 6 if has_relic("sharp_blade") else 0,
	}


func get_spawn_rate_overrides() -> Dictionary:
	return {
		"extra_sword_chance": 0.45 if has_relic("armory") else 0.0,
		"double_chance": 0.45 if has_relic("break_cap") else 0.30,
	}


func get_floor_start_shield() -> int:
	return 15 if has_relic("thick_armor") else 0


func get_shield_cell_value() -> int:
	return 12 if has_relic("thick_armor") else 8


func get_boss_kill_heal() -> int:
	return 20 if has_relic("campfire") else 0


func get_vampire_heal(cleared_cells: Array[CellData], final_dmg: int) -> int:
	if not has_relic("vampire_fang") or final_dmg <= 0:
		return 0
	for cell in cleared_cells:
		if cell != null and cell.type == CellData.Type.SWORD:
			return clampi(int(round(float(final_dmg) * 0.10)), 4, 15)
	return 0


func get_straight_cut_end_shield(slash_context: Dictionary) -> int:
	if has_relic("single_slash") and not bool(slash_context.get("was_uncut", false)) and bool(slash_context.get("was_straight_cut", false)):
		return 6
	return 0


func modify_slam_penalty(raw_dmg: int, current_combo: int) -> Dictionary:
	if has_relic("slam_resist"):
		return {
			"dmg": int(floor(float(raw_dmg) * 0.5)),
			"next_combo": int(floor(float(current_combo) * 0.5)),
		}
	return {"dmg": raw_dmg, "next_combo": 0}


func can_use_sacrifice() -> bool:
	return has_relic("sacrifice_shard") and not sacrifice_used_this_floor


func consume_sacrifice() -> void:
	sacrifice_used_this_floor = true


func serialize() -> Dictionary:
	return {
		"owned_ids": owned_ids.duplicate(),
		"sacrifice_used_this_floor": sacrifice_used_this_floor,
	}


func deserialize(d: Dictionary) -> void:
	reset_all()
	var arr: Variant = d.get("owned_ids", [])
	if arr is Array:
		for item in arr:
			add_relic(str(item))
	sacrifice_used_this_floor = bool(d.get("sacrifice_used_this_floor", false))
