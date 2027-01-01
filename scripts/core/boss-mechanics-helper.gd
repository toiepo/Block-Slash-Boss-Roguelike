class_name BossMechanicsHelper
extends RefCounted

## Pure static hooks implementing all 22 Boss mechanics and 4 Floor Affixes.


static func get_initial_boss_shield(boss: BossController) -> int:
	var shield: int = 0
	if boss.boss_id == "crystal_golem": shield += mini(200, int(round(float(boss.max_hp) * 0.15)))
	elif boss.boss_id == "abyssal_architect": shield += mini(450, int(round(float(boss.max_hp) * 0.12)))
	elif boss.boss_id == "dune_colossus": shield += mini(240, int(round(float(boss.max_hp) * 0.15)))
	if boss.has_affix("frost_wall"): shield += mini(300, int(round(float(boss.max_hp) * 0.12)))
	return shield


static func get_recharge_shield(boss: BossController) -> int:
	if boss.boss_id == "crystal_golem": return mini(160, int(round(float(boss.max_hp) * 0.12)))
	if boss.boss_id == "abyssal_architect" and boss.boss_phase == 1: return mini(350, int(round(float(boss.max_hp) * 0.10)))
	return 0


static func get_max_boss_shield(boss: BossController) -> int:
	return maxi(get_initial_boss_shield(boss), get_recharge_shield(boss))


static func get_effective_attack_dmg(boss: BossController, board_state: BoardState) -> int:
	var dmg: int = boss.attack_dmg
	if boss.boss_id == "magma_core" and board_state != null:
		dmg += board_state.count_cell_type(CellData.Type.GARBAGE) * 3
	return dmg


static func get_steel_cell_count(boss: BossController, rng: RandomNumberGenerator) -> int:
	var count: int = 0
	if boss.boss_id == "ironclad" or boss.mechanic == "steel_cells" or boss.copied_mechanic == "steel_cells":
		count = rng.randi_range(1, 2)
	elif boss.boss_id == "obsidian_overlord":
		count = 1
	if boss.has_affix("iron_plating"): count += 1
	return mini(2, count)


static func apply_spawn_debuff(boss: BossController, piece: BlockPiece, rng: RandomNumberGenerator) -> void:
	if boss.boss_id != "glacier_hag" or piece == null or piece.cells.is_empty(): return
	var idx: int = rng.randi_range(0, piece.cells.size() - 1)
	(piece.cells[idx]["data"] as CellData).is_frostbitten = true


static func modify_player_damage(boss: BossController, clear_count: int, raw_dmg: int, slash_context: Dictionary = {}) -> int:
	var dmg: float = float(raw_dmg)
	if boss.boss_id == "mirror_phantom" or boss.copied_mechanic == "mirror_dmg":
		if clear_count == 1: dmg *= 0.5
		elif clear_count >= 2: dmg *= 1.25
	elif boss.boss_id == "abyssal_architect" and boss.boss_phase == 1 and clear_count == 1:
		dmg *= 0.75
	elif boss.boss_id == "dune_colossus" and boss.boss_shield > 0:
		dmg *= 0.5
	elif boss.boss_id == "mirage_sphinx" and not bool(slash_context.get("was_uncut", false)):
		var is_straight: bool = bool(slash_context.get("was_straight_cut", false))
		if (boss.sphinx_wants_l_cut and not is_straight) or (not boss.sphinx_wants_l_cut and is_straight):
			dmg *= 1.5
	return int(round(dmg))


static func on_turn_end_no_clear(boss: BossController, _floor_index: int) -> int:
	if boss.hp <= 0 or boss.hp >= boss.max_hp: return 0
	var heal_amt: int = 0
	if boss.boss_id == "plague_maw" or boss.copied_mechanic == "regen_on_miss": heal_amt = maxi(1, int(round(float(boss.max_hp) * 0.05)))
	elif boss.boss_id == "chrono_lich" and boss.boss_phase == 2: heal_amt = 80
	if heal_amt <= 0: return 0
	var applied: int = mini(heal_amt, boss.max_hp - boss.hp)
	boss.hp += applied
	return applied


static func on_turn_end_damage_check(boss: BossController, board_state: BoardState, turn_dmg: int, rng: RandomNumberGenerator, floor_index: int = 0) -> Array[Vector2i]:
	if boss.boss_id == "spore_hydra" and turn_dmg < 60 + 15 * floor_index:
		return board_state.spawn_garbage(rng, 1, false)
	return []


static func on_boss_attack_board(boss: BossController, board_state: BoardState, rng: RandomNumberGenerator) -> int:
	if boss.boss_id != "quake_titan": return 0
	var normals: Array[Vector2i] = []
	for y in range(8):
		for x in range(8):
			if board_state.get_cell(x, y).type == CellData.Type.NORMAL: normals.append(Vector2i(x, y))
	var converted: int = 0
	for _i in range(mini(2, normals.size())):
		var pick: int = rng.randi_range(0, normals.size() - 1)
		var pt: Vector2i = normals[pick]; normals.remove_at(pick)
		board_state.set_cell(pt.x, pt.y, CellData.garbage()); converted += 1
	return converted


static func on_before_boss_attack_player(boss: BossController, player_shield: int) -> int:
	if boss.boss_id == "blight_leech" and player_shield > 0:
		return int(floor(float(player_shield) * 0.5))
	return 0


static func should_hide_intent_dmg(boss: BossController) -> bool:
	return boss.boss_id == "sand_wraith" and boss.turns_left == boss.attack_interval


static func check_phase_transition(boss: BossController) -> bool:
	if boss.boss_phase >= 2 or boss.hp <= 0 or boss.hp * 2 > boss.max_hp: return false
	if boss.boss_id in ["obsidian_overlord", "chrono_lich", "apex_amalgam"]:
		boss.boss_phase = 2; return true
	if boss.boss_id == "abyssal_architect":
		boss.boss_phase = 2; boss.attack_interval = 2; boss.turns_left = mini(boss.turns_left, 2); return true
	return false


static func pick_amalgam_mechanic(boss: BossController, rng: RandomNumberGenerator) -> String:
	var pool: Array[String] = []
	for bid in boss.visited_biomes:
		match bid:
			"stone_cavern": pool.append("garbage")
			"frost_cavern": pool.append("lock_axis")
			"iron_forge": pool.append("steel_cells")
			"venom_marsh": pool.append("regen_on_miss")
			"void_citadel": pool.append("forbid_straight")
			"sunken_ruins": pool.append("mirror_dmg")
	if pool.is_empty(): pool = ["garbage", "lock_axis", "steel_cells"]
	return pool[rng.randi_range(0, pool.size() - 1)]


static func build_turn_constraints(boss: BossController, lock_axis: int, forbid_straight: bool, steel_pts: Array[Vector2i]) -> CutConstraints:
	var no_uncut: bool = (boss.boss_id == "abyssal_architect" and boss.boss_phase == 2)
	return CutConstraints.new(lock_axis, steel_pts, forbid_straight, no_uncut)


static func get_spawn_rate_bonus(boss: BossController) -> Dictionary:
	if boss.has_affix("blood_frenzy"): return {"extra_sword_chance": 0.30, "double_chance_bonus": 0.14}
	return {"extra_sword_chance": 0.0, "double_chance_bonus": 0.0}
