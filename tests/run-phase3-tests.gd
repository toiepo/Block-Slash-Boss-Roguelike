extends SceneTree

## Headless verification for Phase 3 UI/UX controllers and GameScreen deadlock/slash flows.

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_run_all.call_deferred()


func _run_all() -> void:
	_test_slash_input_controller()
	_test_board_view_preview_cache()
	await _test_game_screen_scene_and_rules()
	print("Phase 3 tests finished: %d passed, %d failed" % [_passed, _failed])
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


func _test_slash_input_controller() -> void:
	var sq: BlockPiece = _make_rect(3, 3)
	var sic := SlashInputController.new()
	var origin := Vector2(100, 100)
	var cell_px: float = 50.0
	_assert_true(sic.begin_drag(origin + Vector2(52, -4), sq, origin, cell_px), "forgiving border snap starts cut")
	_assert_true(sic.update_drag(origin + Vector2(50, 150), origin, cell_px), "fast vertical swipe interpolates all segments")
	_assert_eq(sic.get_path().size(), 4, "interpolated path has 4 seam vertices")
	_assert_true(sic.is_current_valid(), "straight vertical swipe evaluates valid")
	var res: Dictionary = sic.end_drag()
	_assert_true(bool(res["valid"]), "end_drag returns valid split")
	var offs: Array[Vector2] = SlashInputController.compute_split_offsets(res["piece_a"], res["piece_b"], 10.0)
	_assert_true(offs[0].distance_to(offs[1]) >= 9.9, "live split offsets separate pieces by ~10px")

	# Backtrack through corner
	_assert_true(sic.begin_drag(origin + Vector2(0, 50), sq, origin, cell_px), "start left border")
	sic.update_drag(origin + Vector2(50, 50), origin, cell_px)
	sic.update_drag(origin + Vector2(50, 100), origin, cell_px)
	_assert_true(sic.slasher.has_turned, "turned down")
	sic.update_drag(origin + Vector2(50, 50), origin, cell_px)
	_assert_true(not sic.slasher.has_turned, "backtrack resets has_turned")


func _test_board_view_preview_cache() -> void:
	var bv := BoardView.new()
	bv.size = Vector2(640, 640)
	var bs := BoardState.new()
	for x in range(7):
		bs.set_cell(x, 0, CellData.normal())
	bv.set_board_state(bs)
	var dot: BlockPiece = _make_rect(1, 1, CellData.Type.SWORD)
	_assert_true(bv.update_hover_preview(dot, 7, 0, 0, {}), "preview valid at (7,0)")
	var c1: int = bv.get_cache_eval_count()
	_assert_true(bv.get_preview_dmg() > 0, "predicted damage computed for line clear")
	bv.update_hover_preview(dot, 7, 0, 0, {})
	_assert_eq(bv.get_cache_eval_count(), c1, "identical hover coordinate hits cache")
	bv.update_hover_preview(dot, 7, 1, 0, {})
	_assert_eq(bv.get_cache_eval_count(), c1 + 1, "new hover coordinate recomputes cache")
	bv.free()


func _test_game_screen_scene_and_rules() -> void:
	var packed: PackedScene = load("res://scenes/game-screen.tscn")
	_assert_true(packed != null, "game-screen.tscn loads cleanly")
	var gs: GameScreen = packed.instantiate()
	root.add_child(gs)
	await process_frame

	# Undo Cut disabled while whole; enabled when split & 0 placed; disabled after Piece 1.
	gs.start_sandbox_match(42)
	_assert_true(gs.undo_cut_button.disabled, "Undo Cut disabled in WHOLE mode")
	var pa: BlockPiece = _make_rect(1, 1)
	var pb: BlockPiece = _make_rect(2, 2)
	gs.cutting_board.mode = CuttingBoardView.Mode.SPLIT
	gs.cutting_board.piece_a = pa
	gs.cutting_board.piece_b = pb
	gs._on_cut_completed(pa, pb, {"was_uncut": false})
	_assert_true(not gs.undo_cut_button.disabled, "Undo Cut enabled after split before placement")

	# Mid-turn Stuck: fill board leaving only (0,0) empty (no line clear possible? use checkerboard + place 1x1!).
	var mid_flag := {"hit": false}
	gs.mid_turn_stuck_triggered.connect(func(_rem: BlockPiece) -> void: mid_flag["hit"] = true)
	gs.board_state.clear_all()
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0:
				gs.board_state.set_cell(x, y, CellData.normal())
	gs.player_hp = 100
	gs.combo_streak = 3
	gs.turn_placed_count = 0
	gs._on_piece_dropped(1, pa, 1, 0)
	_assert_true(bool(mid_flag["hit"]), "Mid-turn Stuck signal emitted when Piece 2 cannot fit")
	_assert_eq(gs.player_hp, 80, "Boss slam deducts 20 HP on Mid-turn Stuck")
	_assert_eq(gs.combo_streak, 0, "Boss slam resets combo to 0")
	_assert_true(gs.undo_cut_button.disabled, "Undo Cut stays disabled after Piece 1 locked / new turn")

	# True Deadlock check emits signal and slams Boss.
	var dead_flag := {"hit": false}
	gs.true_deadlock_triggered.connect(func(_r: BlockPiece) -> void: dead_flag["hit"] = true)
	gs.board_state.clear_all()
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0:
				gs.board_state.set_cell(x, y, CellData.normal())
	gs.player_hp = 100
	gs.combo_streak = 2
	gs.begin_turn(_make_rect(4, 2))
	_assert_true(bool(dead_flag["hit"]), "True Deadlock signal emitted at turn start")
	_assert_eq(gs.player_hp, 80, "Boss slam deducts 20 HP on True Deadlock")
	_assert_eq(gs.combo_streak, 0, "True Deadlock resets combo to 0")

	root.remove_child(gs)
	gs.free()
