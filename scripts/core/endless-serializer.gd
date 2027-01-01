class_name EndlessSerializer
extends RefCounted

## Handles save_version=2 serialization and defensive restoration for EndlessController runs.


static func serialize_run(ec: EndlessController) -> Dictionary:
	return {
		"board": ec.board_state.to_dict(),
		"score": ec.score,
		"combo_streak": ec.combo_streak,
		"max_combo": ec.max_combo,
		"turn_count": ec.turn_count,
		"turns_without_clear": ec.turns_without_clear,
		"new_record_announced": ec.new_record_announced,
		"all_clear_count": ec.all_clear_count,
		"phase": ec.phase,
		"active_constraints": ec.active_constraints.to_dict(),
		"root_piece": ec.root_piece.to_dict() if ec.root_piece != null else {},
		"piece_a": ec.piece_a.to_dict() if ec.piece_a != null else null,
		"piece_b": ec.piece_b.to_dict() if ec.piece_b != null else null,
		"placed_a": ec.placed_a,
		"placed_b": ec.placed_b,
		"slash_context": ec.slash_context,
		"turn_had_clear": ec.turn_had_clear,
		"soft_stuck": ec.soft_stuck,
		"undo_charges": ec.undo_charges,
		"bad_cut_pending": ec.bad_cut_pending,
	}


static func deserialize_run(ec: EndlessController, data: Dictionary) -> bool:
	var rp: int = int(data.get("phase", -1))
	if rp not in [EndlessController.Phase.READY, EndlessController.Phase.SLASHED, EndlessController.Phase.PIECE_1_PLACED]:
		return false
	if not (data.get("root_piece") is Dictionary) or (data["root_piece"] as Dictionary).is_empty():
		return false
	var restored_root: BlockPiece = BlockPiece.from_dict(data["root_piece"])
	if restored_root == null or restored_root.cells.is_empty():
		return false

	var stats: Dictionary = ec.save_manager.load_stats()
	ec.initial_best_score = int(stats["endless_best_score"])
	ec.score = maxi(0, int(data.get("score", 0)))
	ec.best_score = maxi(ec.initial_best_score, ec.score)
	ec.combo_streak = maxi(0, int(data.get("combo_streak", 0)))
	ec.max_combo = maxi(ec.combo_streak, int(data.get("max_combo", ec.combo_streak)))
	ec.turn_count = maxi(1, int(data.get("turn_count", 1)))
	ec.turns_without_clear = maxi(0, int(data.get("turns_without_clear", 0)))
	ec.new_record_announced = bool(data.get("new_record_announced", false))
	ec.all_clear_count = maxi(0, int(data.get("all_clear_count", 0)))
	ec.board_state = BoardState.from_dict(data["board"])
	var c_val: Variant = data.get("active_constraints", {})
	ec.active_constraints = CutConstraints.from_dict(c_val) if c_val is Dictionary else CutConstraints.none()
	ec.phase = rp
	ec.root_piece = restored_root
	ec.piece_a = BlockPiece.from_dict(data["piece_a"]) if data.get("piece_a") is Dictionary else null
	ec.piece_b = BlockPiece.from_dict(data["piece_b"]) if data.get("piece_b") is Dictionary else null
	ec.placed_a = bool(data.get("placed_a", false))
	ec.placed_b = bool(data.get("placed_b", false))
	ec.slash_context = data["slash_context"] if data.get("slash_context") is Dictionary else GridSeamSlasher.make_uncut_context()
	ec.turn_had_clear = bool(data.get("turn_had_clear", false))
	ec.soft_stuck = bool(data.get("soft_stuck", false))
	ec.undo_charges = clampi(int(data.get("undo_charges", EndlessController.MAX_UNDO_CHARGES)), 0, EndlessController.MAX_UNDO_CHARGES)
	ec.bad_cut_pending = bool(data.get("bad_cut_pending", false))
	if rp in [EndlessController.Phase.SLASHED, EndlessController.Phase.PIECE_1_PLACED] and (ec.piece_a == null or ec.piece_b == null):
		return false
	return true
