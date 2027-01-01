class_name DeadlockSolver
extends RefCounted

## Bitboard-based solver distinguishing playable, Soft-Stuck, Mid-turn Stuck, and True Deadlock.


static func can_place_single(board_mask: int, piece: BlockPiece) -> bool:
	if piece == null or piece.cells.is_empty():
		return false
	return piece.has_any_placement(board_mask)


static func can_place_pair(board_mask: int, piece_a: BlockPiece, piece_b: BlockPiece) -> bool:
	if piece_a == null or piece_b == null:
		return false
	if _can_place_ordered(board_mask, piece_a, piece_b):
		return true
	# Skip symmetric second check when both pieces share identical normalized geometry.
	if piece_a.to_board_mask(0, 0) == piece_b.to_board_mask(0, 0):
		return false
	return _can_place_ordered(board_mask, piece_b, piece_a)


static func is_split_playable(board_state: BoardState, piece_a: BlockPiece, piece_b: BlockPiece) -> bool:
	if board_state == null:
		return false
	return can_place_pair(board_state.board, piece_a, piece_b)


static func can_finish_turn(board_state_after_first: BoardState, remaining_piece: BlockPiece) -> bool:
	if board_state_after_first == null:
		return false
	return can_place_single(board_state_after_first.board, remaining_piece)


static func is_true_deadlock(board_state: BoardState, root_piece: BlockPiece, constraints: CutConstraints = null) -> bool:
	return not bool(evaluate_spawn_quality(board_state, root_piece, constraints)["playable"])


static func evaluate_spawn_quality(board_state: BoardState, root_piece: BlockPiece, constraints: CutConstraints = null) -> Dictionary:
	if board_state == null or root_piece == null or root_piece.cells.is_empty():
		return {"playable": false, "comfortable": false, "playable_count": 0, "straight_count": 0}
	var playable_count: int = 0
	var straight_count: int = 0
	var no_uncut: bool = (constraints != null and constraints.forbid_uncut)
	var no_straight: bool = (constraints != null and constraints.forbid_straight)
	var comf_target: int = 2 if no_straight else 3
	if not no_uncut and can_place_single(board_state.board, root_piece):
		playable_count += 1
	var splits: Array[Dictionary] = GridSeamSlasher.enumerate_valid_splits(root_piece, constraints)
	for split in splits:
		if not can_place_pair(board_state.board, split["piece_a"], split["piece_b"]):
			continue
		playable_count += 1
		if bool(split["slash_context"].get("was_straight_cut", false)):
			straight_count += 1
		if straight_count >= 1 or playable_count >= comf_target:
			return {"playable": true, "comfortable": true, "playable_count": playable_count, "straight_count": straight_count}
	return {
		"playable": playable_count > 0,
		"comfortable": straight_count >= 1 or playable_count >= comf_target,
		"playable_count": playable_count,
		"straight_count": straight_count,
	}


static func _can_place_ordered(board_mask: int, first: BlockPiece, second: BlockPiece) -> bool:
	if first.width > Bitboard64.BOARD_SIZE or first.height > Bitboard64.BOARD_SIZE:
		return false
	var base_first: int = first.to_board_mask(0, 0)
	if base_first == 0:
		return false
	var base_second: int = second.to_board_mask(0, 0)
	if base_second == 0 or second.width > Bitboard64.BOARD_SIZE or second.height > Bitboard64.BOARD_SIZE:
		return false

	var max_ox1: int = Bitboard64.BOARD_SIZE - first.width
	var max_oy1: int = Bitboard64.BOARD_SIZE - first.height
	var max_ox2: int = Bitboard64.BOARD_SIZE - second.width
	var max_oy2: int = Bitboard64.BOARD_SIZE - second.height

	for oy1 in range(max_oy1 + 1):
		var shift_y1: int = oy1 * Bitboard64.BOARD_SIZE
		for ox1 in range(max_ox1 + 1):
			var mask1: int = base_first << (shift_y1 + ox1)
			if (board_mask & mask1) != 0:
				continue
			var after_mask: int = _clear_full_lines_mask(board_mask | mask1)
			if _can_fit_base_mask(after_mask, base_second, max_ox2, max_oy2):
				return true
	return false


static func _can_fit_base_mask(board_mask: int, base_mask: int, max_ox: int, max_oy: int) -> bool:
	for oy in range(max_oy + 1):
		var shift_y: int = oy * Bitboard64.BOARD_SIZE
		for ox in range(max_ox + 1):
			if (board_mask & (base_mask << (shift_y + ox))) == 0:
				return true
	return false


static func _clear_full_lines_mask(board_mask: int) -> int:
	var clear_mask: int = 0
	for y in range(Bitboard64.BOARD_SIZE):
		var rm: int = Bitboard64.ROW_BASE << (y * Bitboard64.BOARD_SIZE)
		if (board_mask & rm) == rm:
			clear_mask |= rm
	for x in range(Bitboard64.BOARD_SIZE):
		var cm: int = Bitboard64.COL_BASE << x
		if (board_mask & cm) == cm:
			clear_mask |= cm
	return board_mask & ~clear_mask
