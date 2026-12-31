extends SceneTree

## Headless test suite for Phase 2: GridSeamSlasher, DeadlockSolver, and DamageCalculator.

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_test_straight_and_l_cuts()
	_test_concave_three_piece_rejection()
	_test_backtrack_and_turn_lock()
	_test_enumeration_dedup_all_templates()
	_test_deadlock_line_clear_opens_space()
	_test_soft_mid_uncut_and_true_deadlock()
	_test_damage_calculator()
	_benchmark_worst_case_deadlock()
	print("Phase 2 tests finished: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: " + msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: %s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)])


func _make_rect(w: int, h: int, fill_type: int = CellData.Type.NORMAL) -> BlockPiece:
	var raw: Array[Dictionary] = []
	for y in range(h):
		for x in range(w):
			raw.append({"x": x, "y": y, "data": CellData.create(fill_type)})
	return BlockPiece.from_cells(raw)


func _make_checkerboard() -> BoardState:
	var bs := BoardState.new()
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0:
				bs.set_cell(x, y, CellData.normal())
	return bs


func _test_straight_and_l_cuts() -> void:
	var sq: BlockPiece = _make_rect(3, 3)
	var v_res: Dictionary = GridSeamSlasher.evaluate_path(sq, [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3)])
	_assert_true(bool(v_res["valid"]), "3x3 vertical straight cut valid")
	_assert_eq(int(v_res["components"]), 2, "3x3 vertical cut has 2 components")
	_assert_true(bool(v_res["slash_context"]["was_straight_cut"]), "vertical cut flagged straight")
	_assert_true(not bool(v_res["slash_context"]["was_uncut"]), "vertical cut not uncut")
	_assert_true(not bool(v_res["slash_context"]["equal_sizes"]), "3 vs 6 not equal")
	_assert_eq(int(v_res["slash_context"]["cut_adjacent_count"]), 6, "6 cells touch vertical seam")
	var pa: BlockPiece = v_res["piece_a"]
	var pb: BlockPiece = v_res["piece_b"]
	_assert_eq(pa.cell_count() + pb.cell_count(), 9, "split conserves cell count")
	_assert_true(pa.parent_offset != pb.parent_offset, "distinct parent_offset values")

	var l_res: Dictionary = GridSeamSlasher.evaluate_path(sq, [Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(2, 1), Vector2i(2, 0)])
	_assert_true(bool(l_res["valid"]), "3x3 L-cut valid")
	_assert_true(not bool(l_res["slash_context"]["was_straight_cut"]), "L-cut not straight")
	var counts: Array[int] = [l_res["piece_a"].cell_count(), l_res["piece_b"].cell_count()]
	counts.sort()
	_assert_eq(counts, [4, 5], "L-cut yields 4 and 5 cells")


func _test_concave_three_piece_rejection() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var u_tray: BlockPiece = BlockTemplates.build_piece(1, rng)
	var res: Dictionary = GridSeamSlasher.evaluate_path(u_tray, [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)])
	_assert_true(not bool(res["valid"]), "U-tray 3-piece cut rejected")
	_assert_eq(int(res["components"]), 3, "U-tray cut detects 3 components")


func _test_backtrack_and_turn_lock() -> void:
	var slasher := GridSeamSlasher.new()
	_assert_true(slasher.start_cut(_make_rect(3, 3), Vector2i(0, 1)), "start on border ok")
	_assert_true(slasher.step_vertex(Vector2i(1, 1)), "step right")
	_assert_true(slasher.step_vertex(Vector2i(1, 2)), "turn down sets has_turned")
	_assert_true(slasher.has_turned, "has_turned is true")
	_assert_true(not slasher.step_vertex(Vector2i(2, 2)), "second turn rejected")
	_assert_true(slasher.step_vertex(Vector2i(1, 1)), "backtrack to corner resets turn")
	_assert_true(not slasher.has_turned, "has_turned reset after backtrack")
	_assert_true(slasher.step_vertex(Vector2i(1, 0)), "turn up allowed after backtrack")
	_assert_true(slasher.has_turned, "has_turned true on new turn")
	_assert_true(bool(slasher.evaluate_current()["valid"]), "backtracked L-cut evaluates valid")
	# Sliding along starting border does not lock cut before entering interior.
	var sl2 := GridSeamSlasher.new()
	_assert_true(sl2.start_cut(_make_rect(3, 3), Vector2i(0, 0)), "start corner border")
	_assert_true(sl2.step_vertex(Vector2i(1, 0)), "slide along top border allowed")
	_assert_true(sl2.step_vertex(Vector2i(1, 1)), "enter interior after border slide allowed")


func _test_enumeration_dedup_all_templates() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 10
	for i in range(BlockTemplates.get_template_count()):
		var splits: Array[Dictionary] = GridSeamSlasher.enumerate_valid_splits(BlockTemplates.build_piece(i, rng))
		_assert_true(splits.size() > 0, "template %d has valid splits" % i)
		var seen: Dictionary = {}
		for s in splits:
			var key: String = SlashBfsHelper.canonical_pair_key(s["piece_a"], s["piece_b"])
			_assert_true(not seen.has(key), "template %d no duplicate pair %s" % [i, key])
			seen[key] = true


func _test_deadlock_line_clear_opens_space() -> void:
	var bs := BoardState.new()
	for y in range(8):
		for x in range(8):
			if not (y == 0 and x == 0):
				bs.set_cell(x, y, CellData.normal())
	var dot: BlockPiece = _make_rect(1, 1)
	var bar4: BlockPiece = _make_rect(4, 1)
	_assert_true(not DeadlockSolver.can_place_single(bs.board, bar4), "bar4 cannot fit before clear")
	_assert_true(DeadlockSolver.can_place_pair(bs.board, dot, bar4), "dot clears row 0 so bar4 fits")
	_assert_true(not DeadlockSolver.can_finish_turn(bs, bar4), "mid-turn stuck detects bar4 cannot fit")


func _test_soft_mid_uncut_and_true_deadlock() -> void:
	var bs := BoardState.new()
	for y in range(8):
		for x in range(8):
			if not (y == 0 and x < 4):
				bs.set_cell(x, y, CellData.normal())
	var rect4x2: BlockPiece = _make_rect(4, 2)
	_assert_true(not DeadlockSolver.is_split_playable(bs, _make_rect(2, 2), _make_rect(2, 2)), "vertical 2x2 split Soft-Stuck")
	_assert_true(not DeadlockSolver.is_true_deadlock(bs, rect4x2), "horizontal split clears row 0 -> not True Deadlock")
	_assert_true(not DeadlockSolver.is_true_deadlock(BoardState.new(), rect4x2), "0-cut fits empty board")
	# Checkerboard: 4/8 cells per row/col, only isolated 1x1 gaps -> no split of 4x2 fits or clears a line.
	_assert_true(DeadlockSolver.is_true_deadlock(_make_checkerboard(), rect4x2), "checkerboard is True Deadlock for 4x2")
	var q_dead: Dictionary = DeadlockSolver.evaluate_spawn_quality(_make_checkerboard(), rect4x2)
	_assert_true(not bool(q_dead["playable"]) and not bool(q_dead["comfortable"]), "spawn quality flags deadlocked block")
	var q_good: Dictionary = DeadlockSolver.evaluate_spawn_quality(BoardState.new(), rect4x2)
	_assert_true(bool(q_good["playable"]) and bool(q_good["comfortable"]), "spawn quality flags comfortable block")


func _test_damage_calculator() -> void:
	var bs := BoardState.new()
	for x in range(8):
		if x != 4:
			bs.set_cell(x, 3, CellData.normal())
	for y in range(8):
		if y != 3:
			bs.set_cell(4, y, CellData.normal())
	var pv: Dictionary = bs.preview_clear(_make_rect(1, 1, CellData.Type.DOUBLE), 4, 3)
	var d_res: Dictionary = DamageCalculator.calculate(pv["cleared_cells"], int(pv["clear_count"]), 1, {})
	_assert_eq(int(d_res["double_count"]), 1, "intersection DOUBLE counted once")
	_assert_eq(int(d_res["base_cell_dmg"]), 75, "15 cleared cells * 5 base = 75")
	_assert_eq(int(d_res["line_bonus"]), 25, "15 per-cell + 10 multi-line = 25")
	_assert_eq(int(d_res["final_dmg"]), 200, "(75 + 25) * 2 = 200")

	var five_doubles: Array[CellData] = [
		CellData.double_mult(), CellData.double_mult(), CellData.double_mult(),
		CellData.double_mult(), CellData.double_mult(),
	]
	_assert_eq(float(DamageCalculator.calculate(five_doubles, 1, 1, {})["double_mult"]), 16.0, "5 DOUBLE cells capped at x16")

	var mix: Array[CellData] = [CellData.normal(), CellData.garbage()]
	var u_res: Dictionary = DamageCalculator.calculate(mix, 1, 3, {"was_uncut": true})
	_assert_eq(int(u_res["base_cell_dmg"]), 5, "GARBAGE contributes 0 base dmg")
	_assert_eq(float(u_res["combo_mult"]), 1.4, "combo streak 3 -> x1.4")
	_assert_eq(float(u_res["uncut_mult"]), 1.5, "uncut -> x1.5")
	_assert_eq(int(u_res["final_dmg"]), 15, "round(7 * 1.4 * 1.5) == 15")
	_assert_eq(int(DamageCalculator.calculate([], 0, 5, {"was_uncut": true})["final_dmg"]), 0, "no clear yields 0 dmg")


func _benchmark_worst_case_deadlock() -> void:
	var bs: BoardState = _make_checkerboard()
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var p_2x5: BlockPiece = BlockTemplates.build_piece(6, rng)
	var p_3x3: BlockPiece = BlockTemplates.build_piece(4, rng)
	var t0: int = Time.get_ticks_usec()
	var dead_1: bool = DeadlockSolver.is_true_deadlock(bs, p_2x5)
	var dead_2: bool = DeadlockSolver.is_true_deadlock(bs, p_3x3)
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	_assert_true(dead_1 and dead_2, "checkerboard deadlocks 2x5 and 3x3")
	print("Benchmark worst-case DeadlockSolver (2x5 + 3x3 on checkerboard): %.3f ms" % elapsed_ms)
