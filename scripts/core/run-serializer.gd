class_name RunSerializer
extends RefCounted

## Handles save_version=2 serialization and defensive restoration for GameController runs.


static func serialize_run(gc: GameController) -> Dictionary:
	return {
		"floor_index": gc.floor_index,
		"board": gc.board_state.to_dict(),
		"boss": gc.boss.serialize(),
		"relics": gc.relic_manager.serialize(),
		"active_constraints": gc.active_constraints.to_dict(),
		"axis_lock_turns": gc.axis_lock_turns,
		"pending_draft_options": gc.pending_draft_options.duplicate(),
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
	}


static func deserialize_run(gc: GameController, data: Dictionary) -> bool:
	var rp: int = int(data.get("phase", -1))
	var valid_phases := [
		GameController.Phase.READY,
		GameController.Phase.SLASHED,
		GameController.Phase.PIECE_1_PLACED,
		GameController.Phase.RELIC_DRAFT,
	]
	if rp not in valid_phases:
		return false
	var restored_root: BlockPiece = null
	if data.get("root_piece") is Dictionary and not (data["root_piece"] as Dictionary).is_empty():
		restored_root = BlockPiece.from_dict(data["root_piece"])
	if rp != GameController.Phase.RELIC_DRAFT and (restored_root == null or restored_root.cells.is_empty()):
		return false

	gc.floor_index = clampi(int(data.get("floor_index", 0)), 0, BossDatabase.FLOOR_COUNT - 1)
	gc.board_state = BoardState.from_dict(data["board"])
	gc.boss.deserialize(data["boss"])
	gc.relic_manager.deserialize(data["relics"])
	var c_val: Variant = data.get("active_constraints", {})
	gc.active_constraints = CutConstraints.from_dict(c_val) if c_val is Dictionary else CutConstraints.none()
	gc.axis_lock_turns = maxi(0, int(data.get("axis_lock_turns", 0)))

	gc.pending_draft_options.clear()
	var draft_val: Variant = data.get("pending_draft_options", [])
	if draft_val is Array:
		for rid in draft_val:
			if RelicDatabase.is_valid_id(str(rid)):
				gc.pending_draft_options.append(str(rid))
	if rp == GameController.Phase.RELIC_DRAFT and gc.pending_draft_options.is_empty():
		return false

	gc.player_hp = clampi(int(data["player_hp"]), 1, GameController.MAX_PLAYER_HP)
	gc.player_shield = maxi(0, int(data["player_shield"]))
	gc.combo_streak = maxi(0, int(data["combo_streak"]))
	gc.max_combo = maxi(gc.combo_streak, int(data.get("max_combo", gc.combo_streak)))
	gc.turn_count = maxi(1, int(data["turn_count"]))
	gc.total_damage_dealt = maxi(0, int(data.get("total_damage_dealt", 0)))
	gc.phase = rp
	gc.root_piece = restored_root
	gc.piece_a = BlockPiece.from_dict(data["piece_a"]) if data.get("piece_a") is Dictionary else null
	gc.piece_b = BlockPiece.from_dict(data["piece_b"]) if data.get("piece_b") is Dictionary else null
	gc.placed_a = bool(data.get("placed_a", false))
	gc.placed_b = bool(data.get("placed_b", false))
	gc.slash_context = data["slash_context"] if data.get("slash_context") is Dictionary else GridSeamSlasher.make_uncut_context()
	gc.turn_had_clear = bool(data.get("turn_had_clear", false))
	gc.soft_stuck = bool(data.get("soft_stuck", false))
	if rp in [GameController.Phase.SLASHED, GameController.Phase.PIECE_1_PLACED] and (gc.piece_a == null or gc.piece_b == null):
		return false
	return true
