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
	# Diagonal drag fallback after turn lock continues along allowed vertical axis.
	sic.update_drag(origin + Vector2(50, 100), origin, cell_px)
	_assert_true(sic.slasher.has_turned, "turned down again")
	_assert_true(sic.update_drag(origin + Vector2(100, 150), origin, cell_px), "diagonal swipe falls back to allowed axis")
	_assert_eq(sic.get_path()[sic.get_path().size() - 1], Vector2i(1, 3), "diagonal fallback reaches bottom border")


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
	var tmp_save := "user://test_p3_save.json"
	var tmp_set := "user://test_p3_settings.json"
	gs.controller.save_manager = SaveManager.new(tmp_save, tmp_set)
	root.add_child(gs)
	await process_frame

	gs.controller.start_new_run(42, BossDatabase.get_boss_config("stone_golem"))
	_assert_true(gs.find_child("WholeBlockButton", true, false) == null, "WholeBlockButton removed")
	var ubtn: Button = gs.find_child("UndoCutButton", true, false) as Button
	_assert_true(ubtn != null and not ubtn.visible, "UndoCutButton exists and hidden in READY")
	var drag_slot := {"id": -1}
	gs.cutting_board.piece_drag_started.connect(func(sid: int, _p: BlockPiece, _pg: Vector2, _og: Vector2) -> void: drag_slot["id"] = sid)
	gs.cutting_board.set_can_drag_whole(true)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true
	var c0: Dictionary = gs.cutting_board.root_piece.cells[0]
	var cell_px: float = gs.cutting_board.get_whole_cell_px()
	ev.position = (gs.cutting_board.get_whole_origin_global() - gs.cutting_board.global_position) + Vector2(float(c0["x"]) + 0.5, float(c0["y"]) + 0.5) * cell_px
	gs.cutting_board._gui_input(ev)
	_assert_eq(int(drag_slot["id"]), 0, "pressing cell center drags whole block (slot 0)")
	gs.drag_controller._finish_drag()
	var pa: BlockPiece = _make_rect(1, 1)
	var pb: BlockPiece = _make_rect(2, 2)
	gs.controller.apply_cut(pa, pb, {"was_uncut": false})
	_assert_eq(gs.controller.phase, GameController.Phase.SLASHED, "split locks into SLASHED without Undo")

	var mid_flag := {"hit": false}
	gs.controller.mid_turn_stuck_triggered.connect(func(_rem: BlockPiece) -> void: mid_flag["hit"] = true)
	gs.controller.board_state.clear_all()
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0:
				gs.controller.board_state.set_cell(x, y, CellData.normal())
	gs.controller.player_hp = 100
	gs.controller.combo_streak = 3
	gs.controller.place_piece(1, 1, 0)
	_assert_true(bool(mid_flag["hit"]), "Mid-turn Stuck signal emitted when Piece 2 cannot fit")
	_assert_eq(gs.controller.player_hp, 80, "Boss slam deducts 20 HP on Mid-turn Stuck")
	_assert_eq(gs.controller.combo_streak, 0, "Boss slam resets combo to 0")

	# Bad cut leaving BOTH pieces unplaceable must trigger Boss Slam instead of soft-lock
	var bad_slam := {"reason": ""}
	gs.controller.boss_slammed.connect(func(_d: int, _o: Vector2i, r: String) -> void: bad_slam["reason"] = r)
	gs.controller.board_state.clear_all()
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0:
				gs.controller.board_state.set_cell(x, y, CellData.normal())
	gs.controller.phase = GameController.Phase.READY
	gs.controller.player_hp = 100
	gs.controller.undo_charges = 0
	gs.controller.apply_cut(_make_rect(2, 2), _make_rect(2, 2), {"was_uncut": false})
	_assert_eq(str(bad_slam["reason"]), "bad_cut", "bad_cut (both unplaceable) triggers Boss Slam")
	_assert_eq(gs.controller.player_hp, 80, "bad_cut Boss Slam deducts 20 HP")

	var dead_flag := {"hit": false}
	gs.controller.true_deadlock_triggered.connect(func(_r: BlockPiece) -> void: dead_flag["hit"] = true)
	gs.controller.board_state.clear_all()
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0:
				gs.controller.board_state.set_cell(x, y, CellData.normal())
	gs.controller.player_hp = 100
	gs.controller.combo_streak = 2
	gs.controller.begin_turn(_make_rect(4, 2))
	_assert_true(bool(dead_flag["hit"]), "True Deadlock signal emitted at turn start")
	_assert_eq(gs.controller.player_hp, 80, "Boss slam deducts 20 HP on True Deadlock")
	_assert_eq(gs.controller.combo_streak, 0, "True Deadlock resets combo to 0")

	gs.controller.save_manager.clear_save()
	root.remove_child(gs)
	gs.free()
