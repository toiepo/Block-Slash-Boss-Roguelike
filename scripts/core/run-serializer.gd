class_name RunSerializer
extends RefCounted

## Handles save_version=3 serialization and defensive restoration for 10-floor Boss Tower runs.


static func serialize_run(gc: GameController) -> Dictionary:
	return {
		"floor_index": gc.floor_index,
		"run_seed": gc.run_seed,
		"selected_biomes": gc.selected_biomes.duplicate(),
		"tower_plan": gc.tower_plan.duplicate(true),
		"terrain_grid": gc.terrain_grid.to_dict(),
		"current_scenario": gc.current_scenario,
		"bounty_completed": gc.bounty_completed,
		"null_double_turns": gc.null_double_turns,
		"floor_turns_elapsed": gc.floor_turns_elapsed,
		"overdrive_mode": gc.overdrive_mode,
		"board": gc.board_state.to_dict(),
		"boss": gc.boss.serialize(),
		"relics": gc.relic_manager.serialize(),
		"consumables": gc.consumables.serialize(),
		"active_constraints": gc.active_constraints.to_dict(),
		"axis_lock_turns": gc.axis_lock_turns,
		"forbid_straight_turns": gc.forbid_straight_turns,
		"pending_draft_options": gc.pending_draft_options.duplicate(),
		"pending_drafts_remaining": gc.pending_drafts_remaining,
		"pending_intermission": gc.pending_intermission,
		"pending_intermission_type": gc.pending_intermission_type,
		"pending_forge_option": gc.pending_forge_option,
		"max_player_hp": gc.max_player_hp,
		"player_hp": gc.player_hp,
		"player_shield": gc.player_shield,
		"combo_streak": gc.combo_streak,
		"max_combo": gc.max_combo,
		"turn_count": gc.turn_count,
		"total_damage_dealt": gc.total_damage_dealt,
		"phase": gc.phase,
		"root_piece": gc.root_piece.to_dict() if gc.root_piece != null else {},
		"piece_a": gc.piece_a.to_dict() if gc.piece_a != null else null,
		"piece_b": gc.piece_b.to_dict() if gc.piece_b != null else null,
		"placed_a": gc.placed_a,
		"placed_b": gc.placed_b,
		"slash_context": gc.slash_context,
		"turn_had_clear": gc.turn_had_clear,
		"soft_stuck": gc.soft_stuck,
		"undo_charges": gc.undo_charges,
		"bad_cut_pending": gc.bad_cut_pending,
	}


static func deserialize_run(gc: GameController, data: Dictionary) -> bool:
	var rp: int = int(data.get("phase", -1))
	var valid_phases := [
		GameController.Phase.READY,
		GameController.Phase.SLASHED,
		GameController.Phase.PIECE_1_PLACED,
		GameController.Phase.RELIC_DRAFT,
		GameController.Phase.INTERMISSION,
	]
	if rp not in valid_phases: return false
	var restored_root: BlockPiece = null
	if data.get("root_piece") is Dictionary and not (data["root_piece"] as Dictionary).is_empty():
		restored_root = BlockPiece.from_dict(data["root_piece"])
	if rp not in [GameController.Phase.RELIC_DRAFT, GameController.Phase.INTERMISSION] and (restored_root == null or restored_root.cells.is_empty()):
		return false

	gc.floor_index = maxi(0, int(data.get("floor_index", 0)))
	gc.run_seed = int(data.get("run_seed", -1))
	gc.selected_biomes.clear()
	var sb_val: Variant = data.get("selected_biomes", [])
	if sb_val is Array:
		for s in sb_val: gc.selected_biomes.append(str(s))
	var tg_val: Variant = data.get("terrain_grid", {})
	gc.terrain_grid = TerrainGrid.from_dict(tg_val) if tg_val is Dictionary else TerrainGrid.new()
	gc.current_scenario = str(data.get("current_scenario", "STANDARD"))
	gc.bounty_completed = bool(data.get("bounty_completed", false))
	gc.null_double_turns = maxi(0, int(data.get("null_double_turns", 0)))
	gc.floor_turns_elapsed = maxi(0, int(data.get("floor_turns_elapsed", 0)))
	gc.overdrive_mode = bool(data.get("overdrive_mode", false))
	gc.tower_plan.clear()
	var tp_val: Variant = data.get("tower_plan", [])
	if tp_val is Array:
		for item in tp_val:
			if item is Dictionary: gc.tower_plan.append((item as Dictionary).duplicate(true))
	gc.board_state = BoardState.from_dict(data["board"])
	gc.boss.deserialize(data["boss"])
	gc.relic_manager.deserialize(data["relics"])
	var cons_val: Variant = data.get("consumables", {})
	if cons_val is Dictionary: gc.consumables.deserialize(cons_val)
	else: gc.consumables.reset_all()
	var c_val: Variant = data.get("active_constraints", {})
	gc.active_constraints = CutConstraints.from_dict(c_val) if c_val is Dictionary else CutConstraints.none()
	gc.axis_lock_turns = maxi(0, int(data.get("axis_lock_turns", 0)))
	gc.forbid_straight_turns = maxi(0, int(data.get("forbid_straight_turns", 0)))
	gc.pending_drafts_remaining = maxi(0, int(data.get("pending_drafts_remaining", 0)))
	gc.pending_intermission = bool(data.get("pending_intermission", false))
	gc.pending_intermission_type = str(data.get("pending_intermission_type", "rest"))
	gc.pending_forge_option = str(data.get("pending_forge_option", "forge_sword"))

	gc.pending_draft_options.clear()
	var draft_val: Variant = data.get("pending_draft_options", [])
	if draft_val is Array:
		for rid in draft_val:
			if RelicDatabase.is_valid_id(str(rid)): gc.pending_draft_options.append(str(rid))
	if rp == GameController.Phase.RELIC_DRAFT and gc.pending_draft_options.is_empty(): return false

	gc.max_player_hp = maxi(GameController.MAX_PLAYER_HP, int(data.get("max_player_hp", GameController.MAX_PLAYER_HP)))
	gc.player_hp = clampi(int(data["player_hp"]), 1, gc.max_player_hp)
	gc.player_shield = maxi(0, int(data["player_shield"]))
	gc.combo_streak = maxi(0, int(data["combo_streak"]))
	gc.max_combo = maxi(gc.combo_streak, int(data.get("max_combo", gc.combo_streak)))
	gc.turn_count = maxi(1, int(data["turn_count"]))
	gc.total_damage_dealt = maxi(0, int(data.get("total_damage_dealt", 0)))
	gc.phase = rp; gc.root_piece = restored_root
	gc.piece_a = BlockPiece.from_dict(data["piece_a"]) if data.get("piece_a") is Dictionary else null
	gc.piece_b = BlockPiece.from_dict(data["piece_b"]) if data.get("piece_b") is Dictionary else null
	gc.placed_a = bool(data.get("placed_a", false)); gc.placed_b = bool(data.get("placed_b", false))
	gc.slash_context = data["slash_context"] if data.get("slash_context") is Dictionary else GridSeamSlasher.make_uncut_context()
	gc.turn_had_clear = bool(data.get("turn_had_clear", false)); gc.soft_stuck = bool(data.get("soft_stuck", false))
	gc.undo_charges = clampi(int(data.get("undo_charges", GameController.MAX_UNDO_CHARGES)), 0, GameController.MAX_UNDO_CHARGES)
	gc.bad_cut_pending = bool(data.get("bad_cut_pending", false))
	if rp in [GameController.Phase.SLASHED, GameController.Phase.PIECE_1_PLACED] and (gc.piece_a == null or gc.piece_b == null):
		return false
	return true
