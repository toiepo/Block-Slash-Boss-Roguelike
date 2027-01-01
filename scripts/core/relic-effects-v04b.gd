class_name RelicEffectsV04b
extends RefCounted

## Implements all 12 Biome Relics and 6 Boss Signature Relics with Lv.1/2/3 scaling (~1.0/1.6/2.2x).


static func apply_damage_mods(
	rm: RelicManager,
	mods: Dictionary,
	cleared_cells: Array[CellData],
	clear_count: int,
	slash_context: Dictionary,
	had_terrain_hit: bool,
	root_steel_cnt: int
) -> void:
	var scale := [0.0, 1.0, 1.6, 2.2]
	var flat: int = int(mods.get("flat_bonus", 0))
	var mult: float = float(mods.get("extra_mult", 1.0))

	var sf_lv: int = rm.get_level("snowfall")
	if sf_lv > 0:
		for c in cleared_cells:
			if c != null and c.is_freeze(): flat += int(round(30.0 * scale[sf_lv]))

	var hos_lv: int = rm.get_level("heart_of_stone")
	if hos_lv > 0:
		for c in cleared_cells:
			if c != null and c.type == CellData.Type.GARBAGE:
				flat += int(round(40.0 * scale[hos_lv])); break

	var mh_lv: int = rm.get_level("molten_hammer")
	if mh_lv > 0 and had_terrain_hit:
		mult *= 1.0 + 0.50 * scale[mh_lv]

	var se_lv: int = rm.get_level("steel_edge")
	if se_lv > 0 and root_steel_cnt > 0:
		mult *= 1.0 + 0.25 * float(root_steel_cnt) * scale[se_lv]

	var ss_lv: int = rm.get_level("sandstorm")
	if ss_lv > 0 and not bool(slash_context.get("was_uncut", false)) and abs(int(slash_context.get("size_diff", 0))) >= 3:
		mult *= 1.0 + 0.25 * scale[ss_lv]

	var gb_lv: int = rm.get_level("glacial_blade")
	if gb_lv > 0:
		mult *= 1.0 + 0.55 * scale[gb_lv]

	var vp_lv: int = rm.get_level("void_prism")
	if vp_lv > 0:
		for c in cleared_cells:
			if c != null and c.is_double():
				mult *= (3.0 / 2.0) * (1.0 + 0.15 * float(vp_lv - 1)); break

	var tm_lv: int = rm.get_level("twin_mirror")
	if tm_lv > 0 and clear_count >= 2:
		var bonus_map: Dictionary = mods.get("cell_dmg_bonus_map", {})
		bonus_map[CellData.Type.SWORD] = int(bonus_map.get(CellData.Type.SWORD, 0)) + int(round(15.0 * scale[tm_lv]))
		mods["cell_dmg_bonus_map"] = bonus_map

	mods["flat_bonus"] = flat
	mods["extra_mult"] = mult


static func apply_clear_effects(
	rm: RelicManager,
	gc: GameController,
	cleared_cells: Array[CellData],
	clear_count: int,
	final_dmg: int,
	slash_context: Dictionary
) -> int:
	var scale := [0.0, 1.0, 1.6, 2.2]
	var extra_heal: int = 0
	var had_garbage := false
	var as_lv: int = rm.get_level("ancient_shard")
	var rr_lv: int = rm.get_level("regen_root")
	var tm_lv: int = rm.get_level("twin_mirror")
	for c in cleared_cells:
		if c == null: continue
		if c.type == CellData.Type.GARBAGE:
			had_garbage = true
			if as_lv > 0: gc.player_shield += int(round(5.0 * scale[as_lv]))
		elif c.is_heal():
			if rr_lv > 0 and float(gc.player_hp) / float(maxi(1, gc.max_player_hp)) < 0.40:
				extra_heal += GameController.HEAL_CELL_AMOUNT
			if tm_lv > 0 and clear_count >= 2:
				extra_heal += GameController.HEAL_CELL_AMOUNT

	var hos_lv: int = rm.get_level("heart_of_stone")
	if hos_lv > 0 and had_garbage:
		gc.player_shield += int(round(10.0 * scale[hos_lv]))

	var cv_lv: int = rm.get_level("corrosive_venom")
	if cv_lv > 0: gc.boss.poison_stacks += 1

	var vm_lv: int = rm.get_level("venom_maw")
	if vm_lv > 0 and final_dmg > 0:
		var pct: float = 0.08 * scale[vm_lv]
		extra_heal += clampi(int(round(float(final_dmg) * pct)), 3, int(round(16.0 * scale[vm_lv])))

	var gs_lv: int = rm.get_level("golden_seal")
	if gs_lv > 0 and bool(slash_context.get("was_uncut", false)):
		if not gc.boss.golden_seal_delayed_this_cycle and gc.boss.delay_turn(1) > 0:
			gc.boss.golden_seal_delayed_this_cycle = true
		gc.player_shield += int(round(10.0 * scale[gs_lv]))
	return extra_heal


static func get_poison_dmg_per_stack(rm: RelicManager) -> int:
	return [0, 12, 19, 26][rm.get_level("corrosive_venom")]


static func resolve_glacial_lock(rm: RelicManager, cur_lock: int, cur_fs: bool, rng: RandomNumberGenerator) -> int:
	if not rm.has_relic("glacial_blade") or cur_fs: return cur_lock
	if cur_lock != CutConstraints.AxisLock.NONE: return cur_lock
	return [CutConstraints.AxisLock.HORIZONTAL, CutConstraints.AxisLock.VERTICAL][rng.randi_range(0, 1)]


static func on_cut_completed(rm: RelicManager, pa: BlockPiece, _pb: BlockPiece, slash_context: Dictionary, _rng: RandomNumberGenerator) -> void:
	if rm.get_level("spatial_slash") <= 0 or bool(slash_context.get("was_straight_cut", false)) or pa == null:
		return
	for e in pa.cells:
		if (e["data"] as CellData).type == CellData.Type.NORMAL:
			(e["data"] as CellData).type = CellData.Type.SWORD; return


static func apply_aftershock(rm: RelicManager, board_state: BoardState, bomb_origins: Array, rng: RandomNumberGenerator) -> int:
	if rm.get_level("aftershock") <= 0 or bomb_origins.is_empty(): return 0
	var adj: Array[Vector2i] = []
	for b in bomb_origins:
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if absi(dx) <= 1 and absi(dy) <= 1: continue
				var p := Vector2i(int(b.x) + dx, int(b.y) + dy)
				if Bitboard64.is_in_bounds(p.x, p.y) and not board_state.get_cell(p.x, p.y).is_empty() and not adj.has(p):
					adj.append(p)
	var cleared: int = 0
	for _i in range(mini(2, adj.size())):
		var pick: int = rng.randi_range(0, adj.size() - 1)
		var pt: Vector2i = adj[pick]; adj.remove_at(pick)
		board_state.set_cell(pt.x, pt.y, CellData.empty()); cleared += 1
	return cleared


static func get_carry_shield(rm: RelicManager, current_shield: int) -> int:
	var lv: int = rm.get_level("permafrost_aegis")
	if lv <= 0: return 0
	return int(floor(float(current_shield) * [0.0, 0.50, 0.75, 1.00][lv]))


static func try_block_slam(rm: RelicManager) -> bool:
	if rm.get_level("iron_gauntlet") > 0 and not rm.gauntlet_used_this_floor:
		rm.gauntlet_used_this_floor = true
		return true
	return false


static func roll_draft_for_floor(
	rm: RelicManager,
	rng: RandomNumberGenerator,
	biome_id: String,
	is_chapter_boss: bool,
	is_cursed: bool,
	count: int = 3
) -> Array[String]:
	var out: Array[String] = []
	if is_chapter_boss:
		var sig: String = RelicDatabase.get_boss_relic_for_biome(biome_id)
		if not sig.is_empty() and rm.get_level(sig) < RelicManager.MAX_RELIC_LEVEL: out.append(sig)
	else:
		var elig: Array[String] = []
		for lid in RelicDatabase.get_biome_relics(biome_id):
			if rm.get_level(lid) < RelicManager.MAX_RELIC_LEVEL: elig.append(lid)
		if not elig.is_empty(): out.append(elig[rng.randi_range(0, elig.size() - 1)])
	if is_cursed and out.size() < count:
		var upg: Array[String] = []
		for oid in rm.owned_ids:
			if rm.get_level(oid) < RelicManager.MAX_RELIC_LEVEL and not out.has(oid): upg.append(oid)
		if not upg.is_empty(): out.append(upg[rng.randi_range(0, upg.size() - 1)])
	for rid in rm.roll_draft_options(rng, RelicDatabase.get_all_ids().size()):
		if out.size() >= count: break
		if not out.has(rid): out.append(rid)
	return out
