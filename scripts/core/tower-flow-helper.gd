class_name TowerFlowHelper
extends RefCounted

## Handles RunDirector tower flow, 3-Tier Relic drafts, 4 Crossroads stations, Terrain/Scenario rewards, and Overdrive.

const FORGE_OPTIONS: Array[String] = ["forge_sword", "forge_shield", "forge_item"]
const STATION_TYPES: Array[String] = ["rest", "forge", "black_market", "shrine"]


static func ensure_tower_plan(gc: GameController) -> void:
	if gc.tower_plan.is_empty():
		var gen: Dictionary = RunDirector.generate_run(gc.run_seed if gc.run_seed >= 0 else gc.rng.randi())
		gc.run_seed = int(gen["run_seed"]); gc.selected_biomes.assign(gen["selected_biomes"])
		gc.tower_plan = gen["tower_plan"]


static func get_current_floor_entry(gc: GameController) -> Dictionary:
	ensure_tower_plan(gc)
	while gc.floor_index >= gc.tower_plan.size():
		var prev_id: String = str(gc.tower_plan[gc.tower_plan.size() - 1].get("boss_id", ""))
		gc.tower_plan.append(RunDirector.generate_overdrive_floor(gc.tower_plan.size(), gc.rng, prev_id))
	return gc.tower_plan[gc.floor_index]


static func get_next_floor_preview(gc: GameController) -> Dictionary:
	ensure_tower_plan(gc)
	var next_idx: int = gc.floor_index + 1
	var entry: Dictionary = {}
	if next_idx < gc.tower_plan.size(): entry = gc.tower_plan[next_idx]
	else:
		var prev_id: String = str(gc.tower_plan[gc.tower_plan.size() - 1].get("boss_id", ""))
		entry = RunDirector.generate_overdrive_floor(next_idx, gc.rng, prev_id); gc.tower_plan.append(entry)
	var bcfg: Dictionary = BossDatabase.get_boss_config(str(entry["boss_id"]))
	var biome: Dictionary = BossDatabase.get_biome(str(bcfg["biome_id"]))
	var affix_names: Array[String] = []
	for aid in entry.get("affixes", []):
		var af: Dictionary = BossDatabase.get_affix(str(aid))
		if not af.is_empty(): affix_names.append(str(af["name"]))
	return {
		"floor_num": next_idx + 1, "biome_name": str(biome.get("name", "")),
		"boss_id": str(bcfg["id"]), "boss_name": str(bcfg["boss_name"]),
		"desc": str(bcfg["desc"]), "scenario": str(entry.get("scenario", "STANDARD")),
		"affix_names": affix_names,
	}


static func setup_floor_state(gc: GameController, boss_config_override: Dictionary = {}) -> void:
	var carry_shield: int = RelicEffectsV04b.get_carry_shield(gc.relic_manager, gc.player_shield)
	var entry: Dictionary = get_current_floor_entry(gc)
	var cfg: Dictionary = RunDirector.build_floor_boss_config(entry)
	for k in boss_config_override.keys(): cfg[k] = boss_config_override[k]
	gc.boss.visited_biomes = gc.selected_biomes.duplicate(); gc.boss.setup(cfg)
	gc.current_scenario = str(entry.get("scenario", "STANDARD"))
	gc.floor_turns_elapsed = 0; gc.turn_damage_dealt = 0; gc.null_double_turns = 0
	gc.bounty_completed = false; gc.intro_quote_active = true
	gc.relic_manager.reset_floor_flags(); gc.consumables.reset_turn_flags()
	gc.player_shield = gc.relic_manager.get_floor_start_shield() + carry_shield
	gc.axis_lock_turns = 0; gc.forbid_straight_turns = 0; gc.active_constraints = CutConstraints.none()
	gc.terrain_grid.setup_for_floor(gc.boss.biome_id, gc.current_scenario, gc.board_state, gc.rng)
	if gc.boss.has_affix("ruined_board"): gc.board_state.spawn_garbage(gc.rng, 3, false)
	if gc.relic_manager.has_relic("heart_of_stone"): gc.board_state.spawn_garbage(gc.rng, 2, false)
	gc.phase = GameController.Phase.READY; gc.begin_turn(null, true)


static func resolve_line_clear_extras(gc: GameController, res: Dictionary, ctx: Dictionary, cc: int, pre_board: BoardState) -> Dictionary:
	var fx: Dictionary = gc._apply_clear_effects(res["cleared_cells"])
	var clear_mask: int = int(res["clear_mask"])
	var expanded: int = gc.terrain_grid.expand_clear_mask(pre_board, clear_mask)
	var extra_dmg: int = 0
	var had_terrain: bool = false
	for idx in range(64):
		if (expanded & (1 << idx)) == 0: continue
		if gc.terrain_grid.tiles[idx] != TerrainGrid.Tile.NONE: had_terrain = true
		if ((expanded & ~clear_mask) & (1 << idx)) != 0:
			var px: int = idx % 8; var py: int = int(idx / 8)
			extra_dmg += gc.board_state.get_cell(px, py).get_base_dmg()
			gc.board_state.set_cell(px, py, CellData.empty())
	var t_fx: Dictionary = gc.terrain_grid.on_lines_cleared(gc.board_state, expanded, gc.rng)
	if bool(t_fx["bounty_completed"]): gc.bounty_completed = true
	var mods: Dictionary = gc.relic_manager.build_damage_modifiers(cc, ctx)
	if gc.null_double_turns > 0: mods["max_double_mult_override"] = 1.0
	mods["flat_bonus"] = int(mods.get("flat_bonus", 0)) + int(t_fx["flat_dmg"]) + extra_dmg
	mods["extra_mult"] = float(mods.get("extra_mult", 1.0)) * float(t_fx["dmg_mult"])
	var steel_cnt: int = gc.active_constraints.steel_cells.size() if gc.active_constraints != null else 0
	RelicEffectsV04b.apply_damage_mods(gc.relic_manager, mods, res["cleared_cells"], cc, ctx, had_terrain, steel_cnt)
	var bd: Dictionary = DamageCalculator.calculate(res["cleared_cells"], cc, gc.combo_streak, ctx, mods)
	var dmg: int = BossMechanicsHelper.modify_player_damage(gc.boss, cc, int(bd["final_dmg"]), ctx)
	bd["final_dmg"] = dmg; gc.total_damage_dealt += dmg; gc.turn_damage_dealt += dmg; gc.boss.apply_damage(dmg)
	var vamp: int = gc.relic_manager.get_vampire_heal(res["cleared_cells"], dmg)
	var r_heal: int = RelicEffectsV04b.apply_clear_effects(gc.relic_manager, gc, res["cleared_cells"], cc, dmg, ctx)
	if vamp + r_heal > 0: gc.player_hp = mini(gc.max_player_hp, gc.player_hp + vamp + r_heal)
	RelicEffectsV04b.apply_aftershock(gc.relic_manager, gc.board_state, res["bomb_origins"], gc.rng)
	bd["bomb_origins"] = res["bomb_origins"]; bd["freeze_delay"] = fx["freeze_delay"]
	bd["heal_total"] = int(fx["heal_total"]) + vamp + r_heal; bd["shield_total"] = fx["shield_total"]
	return bd


static func on_boss_defeated(gc: GameController) -> void:
	gc.save_manager.record_boss_floor(gc.floor_index + 1)
	if gc.current_scenario == "BLITZ" and gc.floor_turns_elapsed <= 4:
		gc.player_hp = mini(gc.max_player_hp, gc.player_hp + 10)
		gc.consumables.add_consumable(RelicDatabase.get_consumable_for_biome(gc.boss.biome_id))
	if gc.floor_index == BossDatabase.FLOOR_COUNT - 1 and not gc.overdrive_mode:
		gc.player_hp = mini(gc.max_player_hp, gc.player_hp + gc.relic_manager.get_boss_kill_heal())
		gc.phase = GameController.Phase.VICTORY
		gc.save_manager.clear_save(); gc.save_manager.record_boss_clear()
		gc.state_changed.emit(); gc.match_ended.emit(true, gc.get_stats()); return
	if gc.floor_index in [2, 5, 8]:
		if gc.floor_index == 5: gc.max_player_hp += 15
		gc.undo_charges = GameController.MAX_UNDO_CHARGES
		gc.player_hp = mini(gc.max_player_hp, gc.player_hp + 20 + gc.relic_manager.get_boss_kill_heal())
		gc.pending_intermission = false; gc.pending_drafts_remaining = 1
		gc.pending_draft_options = gc.relic_manager.roll_draft_options_for_floor(gc.rng, gc.boss.biome_id, true, false, 3)
		gc.phase = GameController.Phase.RELIC_DRAFT; gc._save(); gc.state_changed.emit()
		gc.relic_draft_ready.emit(gc.pending_draft_options.duplicate(), gc.floor_index + 1); return
	gc.player_hp = mini(gc.max_player_hp, gc.player_hp + GameController.FLOOR_CLEAR_HEAL + gc.relic_manager.get_boss_kill_heal())
	gc.pending_intermission = true
	gc.pending_intermission_type = STATION_TYPES[gc.rng.randi_range(0, STATION_TYPES.size() - 1)]
	gc.pending_forge_option = FORGE_OPTIONS[gc.rng.randi_range(0, FORGE_OPTIONS.size() - 1)]
	gc.phase = GameController.Phase.INTERMISSION; gc._save(); gc.state_changed.emit()
	gc.intermission_ready.emit(gc.floor_index + 1, get_next_floor_preview(gc), gc.pending_forge_option)


static func choose_intermission_door(gc: GameController, choice: String) -> bool:
	if gc.phase != GameController.Phase.INTERMISSION: return false
	if choice == "loot":
		gc.pending_intermission = false; gc.pending_drafts_remaining = 2 if gc.bounty_completed else 1
		gc.pending_draft_options = gc.relic_manager.roll_draft_options_for_floor(gc.rng, gc.boss.biome_id, false, gc.current_scenario == "CURSED", 3)
		gc.phase = GameController.Phase.RELIC_DRAFT; gc._save(); gc.state_changed.emit()
		gc.relic_draft_ready.emit(gc.pending_draft_options.duplicate(), gc.floor_index + 1); return true
	if choice == "rest": gc.player_hp = mini(gc.max_player_hp, gc.player_hp + 35)
	elif choice == "temper": gc.max_player_hp += 20; gc.player_hp = mini(gc.max_player_hp, gc.player_hp + 20)
	elif choice == "forge":
		if gc.pending_forge_option == "forge_item":
			gc.consumables.add_consumable(RelicDatabase.get_consumable_for_biome(gc.boss.biome_id))
		else:
			gc.relic_manager.apply_forge_upgrade(gc.pending_forge_option)
	elif choice == "black_market":
		if gc.player_hp <= 20: return false
		gc.player_hp -= 15
		var opts: Array[String] = gc.relic_manager.roll_draft_options(gc.rng, 1)
		if not opts.is_empty(): gc.relic_manager.add_relic(opts[0])
		gc.consumables.add_consumable(RelicDatabase.get_consumable_for_biome(gc.boss.biome_id))
	elif choice == "shrine":
		var upg: Array[String] = []
		for oid in gc.relic_manager.owned_ids:
			if gc.relic_manager.get_level(oid) < RelicManager.MAX_RELIC_LEVEL: upg.append(oid)
		if not upg.is_empty(): gc.relic_manager.add_relic(upg[gc.rng.randi_range(0, upg.size() - 1)])
		else:
			var fresh: Array[String] = gc.relic_manager.roll_draft_options(gc.rng, 1)
			if not fresh.is_empty(): gc.relic_manager.add_relic(fresh[0])
	else: return false
	gc.pending_intermission = false; gc.floor_index += 1; gc.turn_count += 1; gc._setup_floor(); return true


static func enter_overdrive(gc: GameController) -> bool:
	if gc.phase != GameController.Phase.VICTORY: return false
	gc.overdrive_mode = true; gc.undo_charges = GameController.MAX_UNDO_CHARGES; gc.pending_drafts_remaining = 1
	gc.pending_draft_options = gc.relic_manager.roll_draft_options_for_floor(gc.rng, gc.boss.biome_id, true, false, 3)
	gc.phase = GameController.Phase.RELIC_DRAFT; gc._save(); gc.state_changed.emit()
	gc.relic_draft_ready.emit(gc.pending_draft_options.duplicate(), gc.floor_index + 1); return true


static func has_bad_cut_escape(gc: GameController) -> bool:
	return gc.undo_charges > 0 or gc.relic_manager.can_use_sacrifice() or gc.consumables.has_item("siege_hammer") or gc.consumables.has_item("phase_cube")


static func undo_cut(gc: GameController) -> bool:
	if not gc.can_undo_cut(): return false
	gc.undo_charges -= 1; gc.phase = GameController.Phase.READY
	gc.piece_a = null; gc.piece_b = null; gc.placed_a = false; gc.placed_b = false
	gc.soft_stuck = false; gc.bad_cut_pending = false
	gc.slash_context = GridSeamSlasher.make_uncut_context()
	gc._save(); gc.state_changed.emit(); return true
