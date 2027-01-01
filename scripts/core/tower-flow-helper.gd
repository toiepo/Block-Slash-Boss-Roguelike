class_name TowerFlowHelper
extends RefCounted

## Handles RunDirector tower flow, Terrain/Scenario rewards, Intermission, and Overdrive.

const FORGE_OPTIONS: Array[String] = ["forge_sword", "forge_shield", "forge_rates"]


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
	var affix_names: Array[String] = []
	for aid in entry.get("affixes", []):
		var af: Dictionary = BossDatabase.get_affix(str(aid))
		if not af.is_empty(): affix_names.append(str(af["name"]))
	return {
		"floor_num": next_idx + 1, "boss_id": str(bcfg["id"]), "boss_name": str(bcfg["boss_name"]),
		"desc": str(bcfg["desc"]), "affix_names": affix_names,
	}


static func setup_floor_state(gc: GameController, boss_config_override: Dictionary = {}) -> void:
	var entry: Dictionary = get_current_floor_entry(gc)
	var cfg: Dictionary = RunDirector.build_floor_boss_config(entry)
	for k in boss_config_override.keys(): cfg[k] = boss_config_override[k]
	gc.boss.visited_biomes = gc.selected_biomes.duplicate()
	gc.boss.setup(cfg)
	gc.current_scenario = str(entry.get("scenario", "STANDARD"))
	gc.floor_turns_elapsed = 0; gc.turn_damage_dealt = 0; gc.null_double_turns = 0
	gc.bounty_completed = false; gc.intro_quote_active = true
	gc.relic_manager.reset_floor_flags(); gc.player_shield = gc.relic_manager.get_floor_start_shield()
	gc.axis_lock_turns = 0; gc.forbid_straight_turns = 0; gc.active_constraints = CutConstraints.none()
	gc.terrain_grid.setup_for_floor(gc.boss.biome_id, gc.current_scenario, gc.board_state, gc.rng)
	if gc.boss.has_affix("ruined_board"): gc.board_state.spawn_garbage(gc.rng, 3, false)
	gc.phase = GameController.Phase.READY; gc.begin_turn(null, true)


static func resolve_line_clear_extras(gc: GameController, res: Dictionary, ctx: Dictionary, cc: int, pre_board: BoardState) -> Dictionary:
	var fx: Dictionary = gc._apply_clear_effects(res["cleared_cells"])
	var clear_mask: int = int(res["clear_mask"])
	var expanded: int = gc.terrain_grid.expand_clear_mask(pre_board, clear_mask)
	var extra_dmg: int = 0
	if expanded != clear_mask:
		for idx in range(64):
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
	var bd: Dictionary = DamageCalculator.calculate(res["cleared_cells"], cc, gc.combo_streak, ctx, mods)
	var dmg: int = BossMechanicsHelper.modify_player_damage(gc.boss, cc, int(bd["final_dmg"]), ctx)
	bd["final_dmg"] = dmg; gc.total_damage_dealt += dmg; gc.turn_damage_dealt += dmg; gc.boss.apply_damage(dmg)
	var vamp: int = gc.relic_manager.get_vampire_heal(res["cleared_cells"], dmg)
	if vamp > 0: gc.player_hp = mini(gc.max_player_hp, gc.player_hp + vamp)
	bd["bomb_origins"] = res["bomb_origins"]; bd["freeze_delay"] = fx["freeze_delay"]
	bd["heal_total"] = int(fx["heal_total"]) + vamp; bd["shield_total"] = fx["shield_total"]
	return bd


static func on_boss_defeated(gc: GameController) -> void:
	gc.save_manager.record_boss_floor(gc.floor_index + 1)
	if gc.current_scenario == "BLITZ" and gc.floor_turns_elapsed <= 4:
		gc.player_hp = mini(gc.max_player_hp, gc.player_hp + 10)
	if gc.floor_index == BossDatabase.FLOOR_COUNT - 1 and not gc.overdrive_mode:
		gc.player_hp = mini(gc.max_player_hp, gc.player_hp + gc.relic_manager.get_boss_kill_heal())
		gc.phase = GameController.Phase.VICTORY
		gc.save_manager.clear_save(); gc.save_manager.record_boss_clear()
		gc.state_changed.emit(); gc.match_ended.emit(true, gc.get_stats()); return
	if gc.floor_index in [2, 5, 8]:
		if gc.floor_index == 5: gc.max_player_hp += 15
		gc.player_hp = mini(gc.max_player_hp, gc.player_hp + 20 + gc.relic_manager.get_boss_kill_heal())
		gc.pending_intermission = false; gc.pending_draft_options = gc.relic_manager.roll_draft_options(gc.rng, 3)
		gc.phase = GameController.Phase.RELIC_DRAFT; gc._save(); gc.state_changed.emit()
		gc.relic_draft_ready.emit(gc.pending_draft_options.duplicate(), gc.floor_index + 1); return
	gc.player_hp = mini(gc.max_player_hp, gc.player_hp + GameController.FLOOR_CLEAR_HEAL + gc.relic_manager.get_boss_kill_heal())
	gc.pending_intermission = true; gc.pending_forge_option = FORGE_OPTIONS[gc.rng.randi_range(0, FORGE_OPTIONS.size() - 1)]
	gc.phase = GameController.Phase.INTERMISSION; gc._save(); gc.state_changed.emit()
	gc.intermission_ready.emit(gc.floor_index + 1, get_next_floor_preview(gc), gc.pending_forge_option)


static func choose_intermission_door(gc: GameController, choice: String) -> bool:
	if gc.phase != GameController.Phase.INTERMISSION: return false
	if choice == "loot":
		gc.pending_intermission = false; gc.pending_draft_options = gc.relic_manager.roll_draft_options(gc.rng, 3)
		gc.phase = GameController.Phase.RELIC_DRAFT; gc._save(); gc.state_changed.emit()
		gc.relic_draft_ready.emit(gc.pending_draft_options.duplicate(), gc.floor_index + 1); return true
	if choice == "rest": gc.player_hp = mini(gc.max_player_hp, gc.player_hp + 35)
	elif choice == "forge": gc.relic_manager.apply_forge_upgrade(gc.pending_forge_option)
	elif choice == "temper": gc.max_player_hp += 20; gc.player_hp = mini(gc.max_player_hp, gc.player_hp + 20)
	else: return false
	gc.pending_intermission = false; gc.floor_index += 1; gc.turn_count += 1; gc._setup_floor(); return true


static func enter_overdrive(gc: GameController) -> bool:
	if gc.phase != GameController.Phase.VICTORY: return false
	gc.overdrive_mode = true; gc.pending_draft_options = gc.relic_manager.roll_draft_options(gc.rng, 3)
	gc.phase = GameController.Phase.RELIC_DRAFT; gc._save(); gc.state_changed.emit()
	gc.relic_draft_ready.emit(gc.pending_draft_options.duplicate(), gc.floor_index + 1); return true
