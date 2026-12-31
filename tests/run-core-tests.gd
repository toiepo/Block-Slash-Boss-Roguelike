extends SceneTree

## Headless unit test runner for Block Slash core modules.

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_test_bitboard64()
	_test_cell_data()
	_test_block_piece()
	_test_block_templates()
	_test_board_state()

	print("Core tests finished: %d passed, %d failed" % [_passed, _failed])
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


func _test_bitboard64() -> void:
	var b: int = 0
	b = Bitboard64.set_bit(b, 7, 7)
	_assert_true(Bitboard64.is_occupied(b, 7, 7), "bit 63 (7,7) is occupied")
	_assert_eq(Bitboard64.popcount(b), 1, "popcount(1 << 63) == 1")
	_assert_eq(Bitboard64.popcount(-1), 64, "popcount(-1) == 64")
	b = Bitboard64.clear_bit(b, 7, 7)
	_assert_eq(b, 0, "clearing bit 63 yields 0")

	var row7: int = Bitboard64.row_mask(7)
	var line_r7: Dictionary = Bitboard64.get_full_lines(row7)
	_assert_eq(line_r7["rows"], [7], "row 7 full detected")
	_assert_eq(line_r7["clear_count"], 1, "row 7 clear_count == 1")

	var col7: int = Bitboard64.col_mask(7)
	var line_c7: Dictionary = Bitboard64.get_full_lines(col7)
	_assert_eq(line_c7["cols"], [7], "col 7 full detected")
	_assert_eq(line_c7["clear_count"], 1, "col 7 clear_count == 1")

	var dense_board: int = 0
	for y in range(4, 7):
		for x in range(3, 6):
			dense_board = Bitboard64.set_bit(dense_board, x, y)
	dense_board = Bitboard64.set_bit(dense_board, 0, 0)
	_assert_eq(Bitboard64.find_densest_3x3(dense_board), Vector2i(3, 4), "find_densest_3x3 finds cluster")


func _test_cell_data() -> void:
	_assert_eq(CellData.normal().get_base_dmg(), 5, "normal dmg == 5")
	_assert_eq(CellData.sword().get_base_dmg(), 15, "sword dmg == 15")
	_assert_eq(CellData.double_mult().get_base_dmg(), 5, "double dmg == 5")
	_assert_eq(CellData.garbage().get_base_dmg(), 0, "garbage dmg == 0")
	var rt: CellData = CellData.from_dict(CellData.sword().to_dict())
	_assert_eq(rt.type, CellData.Type.SWORD, "CellData round-trip SWORD")
	var invalid: CellData = CellData.from_dict({"type": 999})
	_assert_eq(invalid.type, CellData.Type.EMPTY, "CellData invalid type falls back to EMPTY")


func _test_block_piece() -> void:
	var raw: Array[Dictionary] = [
		{"x": 2, "y": 3, "data": CellData.normal()},
		{"x": 3, "y": 3, "data": CellData.sword()},
	]
	var p: BlockPiece = BlockPiece.from_cells(raw, Vector2i(2, 3))
	_assert_eq(p.width, 2, "normalized width == 2")
	_assert_eq(p.height, 1, "normalized height == 1")
	_assert_eq(p.to_board_mask(7, 0), 0, "out-of-bounds mask == 0")
	_assert_true(p.can_fit_at(0, 6, 7), "fits bottom-right corner incl bit 63")
	_assert_true(p.has_any_placement(0), "empty board fits 2x1 piece")
	_assert_true(not p.has_any_placement(-1), "full board cannot fit piece")
	var rt: BlockPiece = BlockPiece.from_dict(p.to_dict())
	_assert_eq(rt.parent_offset, Vector2i(2, 3), "BlockPiece parent_offset round-trip")
	_assert_eq(rt.cell_count(), 2, "BlockPiece cell_count round-trip")


func _test_block_templates() -> void:
	var count: int = BlockTemplates.get_template_count()
	_assert_eq(count, 14, "14 block templates present")
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(count):
		var coords: Array[Vector2i] = BlockTemplates.get_template_coords(i)
		_assert_true(coords.size() >= 7 and coords.size() <= 10, "template %d size 7..10" % i)
		_assert_true(BlockTemplates.is_shape_connected(coords), "template %d connected & unique" % i)
		var piece: BlockPiece = BlockTemplates.build_piece(i, rng)
		_assert_true(piece.width <= 4 and piece.height <= 5, "template %d fits 4x5" % i)


func _test_board_state() -> void:
	var rng := RandomNumberGenerator.new()
	for s in range(20):
		rng.seed = 100 + s
		var bs := BoardState.new()
		bs.init_random(rng, 22, 29)
		var occ: int = Bitboard64.popcount(bs.board)
		_assert_true(occ >= 22 and occ <= 29, "seed %d occupancy in 22..29 (got %d)" % [s, occ])
		_assert_eq(Bitboard64.get_full_lines(bs.board)["clear_count"], 0, "seed %d no pre-filled lines" % s)

	# Simultaneous row 3 + col 4 clear counts intersection (4,3) once (15 cells).
	var cross := BoardState.new()
	for x in range(8):
		if x != 4:
			cross.set_cell(x, 3, CellData.normal())
	for y in range(8):
		if y != 3:
			cross.set_cell(4, y, CellData.normal())
	var dot := BlockPiece.from_cells([{"x": 0, "y": 0, "data": CellData.sword()}])
	var res: Dictionary = cross.place_piece(dot, 4, 3)
	_assert_true(bool(res["placed"]), "cross piece placed")
	_assert_eq(int(res["clear_count"]), 2, "row + col clear_count == 2")
	_assert_eq(res["cleared_cells"].size(), 15, "intersection counted once (15 cleared cells)")
	_assert_eq(cross.board, 0, "board empty after cross clear")

	# Garbage spawn caps cleanly when < 2 empty cells remain.
	var almost_full := BoardState.new()
	for y in range(8):
		for x in range(8):
			if not (x == 7 and y == 7):
				almost_full.set_cell(x, y, CellData.normal())
	rng.seed = 7
	var spawned: Array[Vector2i] = almost_full.spawn_garbage(rng, 2)
	_assert_eq(spawned.size(), 1, "garbage capped to 1 remaining empty cell")
	_assert_eq(spawned[0], Vector2i(7, 7), "garbage spawned in bit 63 cell")
	_assert_eq(almost_full.get_cell(7, 7).type, CellData.Type.GARBAGE, "cell (7,7) is GARBAGE")

	# clear_3x3 removes densest region accurately.
	var cleared_n: int = almost_full.clear_3x3(Vector2i(5, 5))
	_assert_eq(cleared_n, 9, "clear_3x3 cleared 9 occupied cells")
	_assert_eq(Bitboard64.popcount(almost_full.board), 55, "55 cells remain after 3x3 clear")

	# Serialization round-trip matches bit-for-bit.
	var rt := BoardState.from_dict(almost_full.to_dict())
	_assert_eq(rt.board, almost_full.board, "BoardState bitboard round-trip exact")
	_assert_eq(rt.get_cell(7, 7).type, CellData.Type.EMPTY, "cleared cell (7,7) preserved")
