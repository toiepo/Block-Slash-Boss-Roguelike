extends SceneTree

## Headless verification for Phase 4: BossController, GameController, SaveManager, ResultPopup, and ProceduralSfx.

const TMP_SAVE := "user://test_phase4_autosave.json"
const TMP_SETTINGS := "user://test_phase4_settings.json"

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_run_all.call_deferred()


func _run_all() -> void:
	_test_boss_normal_attack_3_turns()
	_test_no_double_hit_after_boss_attack()
	_test_victory_priority_over_mid_turn_stuck()
	_test_defeat_from_boss_attack_and_slam()
	_test_autosave_round_trip_and_corruption()
	await _test_result_popup_cooldown()
	await _test_procedural_sfx_headless()
	_cleanup_temp_files()
	print("Phase 4 tests finished: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_true(cond: bool, msg: String) -> void:
	if cond: _passed += 1
	else: _failed += 1; printerr("FAIL: " + msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected: _passed += 1
	else: _failed += 1; printerr("FAIL: %s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)])


func _make_rect(w: int, h: int, fill_type: int = CellData.Type.NORMAL) -> BlockPiece:
	var raw: Array[Dictionary] = []
	for y in range(h):
		for x in range(w):
			raw.append({"x": x, "y": y, "data": CellData.create(fill_type)})
	return BlockPiece.from_cells(raw)


func _make_gc(seed_val: int = 11) -> GameController:
	var sm := SaveManager.new(TMP_SAVE, TMP_SETTINGS)
	sm.clear_save()
	var gc := GameController.new(sm)
	gc.start_new_run(seed_val)
	return gc


func _test_boss_normal_attack_3_turns() -> void:
	var gc := _make_gc(21)
	gc.start_new_run(21, BossDatabase.get_boss_config("stone_golem"))
	gc.board_state.clear_all()
	var attacked := {"count": 0, "dmg": 0, "garbage": 0}
	gc.boss_attacked.connect(func(dmg: int, cells: Array[Vector2i], _lock: int) -> void:
		attacked["count"] += 1; attacked["dmg"] = dmg; attacked["garbage"] = cells.size()
	)
	_assert_eq(gc.boss.max_hp, 550, "Stone Golem max_hp == 550")
	_assert_true(gc.boss.get_intent_text().contains("15 DMG"), "intent shows 15 DMG")
	for _t in range(3):
		gc.begin_turn(_make_rect(1, 1), false)
		gc.place_piece(0, 0, _t)
	_assert_eq(int(attacked["count"]), 1, "Boss acts once after 3 turns")
	_assert_eq(int(attacked["dmg"]), 15, "Boss normal attack deals 15 DMG")
	_assert_eq(int(attacked["garbage"]), 2, "Boss spawns 2 garbage cells")
	_assert_eq(gc.player_hp, 85, "player HP 100 - 15 == 85")
	_assert_eq(Bitboard64.get_full_lines(gc.board_state.board)["clear_count"], 0, "garbage creates no full lines")


func _test_no_double_hit_after_boss_attack() -> void:
	var gc := _make_gc(77)
	gc.start_new_run(77, BossDatabase.get_boss_config("stone_golem"))
	gc.board_state.clear_all()
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0 and not (x == 0 and y == 0): gc.board_state.set_cell(x, y, CellData.normal())
	gc.player_hp = 100; gc.boss.turns_left = 1
	var dead_flag := {"hit": false}
	gc.true_deadlock_triggered.connect(func(_r: BlockPiece) -> void: dead_flag["hit"] = true)
	gc.begin_turn(_make_rect(1, 1))
	gc.place_piece(0, 0, 0)
	_assert_true(not bool(dead_flag["hit"]), "no True Deadlock stacked after Boss attack")
	_assert_eq(gc.player_hp, 85, "only -15 HP taken (not -35 HP)")
	_assert_true(not DeadlockSolver.is_true_deadlock(gc.board_state, gc.root_piece), "spawned block after Boss attack is playable")


func _test_victory_priority_over_mid_turn_stuck() -> void:
	var gc := _make_gc(33)
	gc.board_state.clear_all()
	# Fill row 0 except (0,0), plus checkerboard elsewhere so 2x2 cannot fit after row 0 clears!
	for x in range(1, 8):
		gc.board_state.set_cell(x, 0, CellData.normal())
	for y in range(1, 8):
		for x in range(8):
			if (x + y) % 2 == 0:
				gc.board_state.set_cell(x, y, CellData.normal())
	gc.floor_index = BossDatabase.FLOOR_COUNT - 1
	gc.boss.boss_shield = 0
	gc.boss.hp = 10  # One line clear kills final Boss
	var flags := {"mid_stuck": false, "victory": false}
	gc.mid_turn_stuck_triggered.connect(func(_r: BlockPiece) -> void: flags["mid_stuck"] = true)
	gc.match_ended.connect(func(v: bool, _s: Dictionary) -> void: flags["victory"] = v)
	gc.apply_cut(_make_rect(1, 1, CellData.Type.SWORD), _make_rect(2, 2), {"was_uncut": false})
	gc.place_piece(1, 0, 0)
	_assert_true(bool(flags["victory"]), "Piece 1 killing Boss triggers VICTORY immediately")
	_assert_true(not bool(flags["mid_stuck"]), "Mid-turn Stuck skipped on Victory")
	_assert_eq(gc.phase, GameController.Phase.VICTORY, "phase is VICTORY")
	_assert_true(not gc.save_manager.has_save(), "save cleared on Victory")


func _test_defeat_from_boss_attack_and_slam() -> void:
	var gc1 := _make_gc(44)
	gc1.start_new_run(44, BossDatabase.get_boss_config("stone_golem"))
	gc1.board_state.clear_all()
	gc1.player_hp = 15
	gc1.boss.turns_left = 1
	var end1 := {"hit": false, "win": true}
	gc1.match_ended.connect(func(v: bool, _s: Dictionary) -> void: end1["hit"] = true; end1["win"] = v)
	gc1.begin_turn(_make_rect(1, 1))
	gc1.place_piece(0, 0, 0)
	_assert_true(bool(end1["hit"]) and not bool(end1["win"]), "Defeat triggered by Boss normal attack")
	_assert_eq(gc1.player_hp, 0, "player HP clamped at 0")

	var gc2 := _make_gc(55)
	gc2.start_new_run(55, BossDatabase.get_boss_config("stone_golem"))
	gc2.board_state.clear_all()
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0:
				gc2.board_state.set_cell(x, y, CellData.normal())
	gc2.player_hp = 20
	var end2 := {"hit": false, "win": true}
	gc2.match_ended.connect(func(v: bool, _s: Dictionary) -> void: end2["hit"] = true; end2["win"] = v)
	gc2.begin_turn(_make_rect(4, 2))
	_assert_true(bool(end2["hit"]) and not bool(end2["win"]), "Defeat triggered by Boss slam (-20 HP)")
	_assert_true(not gc2.save_manager.has_save(), "save cleared on Defeat")


func _test_autosave_round_trip_and_corruption() -> void:
	var gc := _make_gc(66)
	gc.start_new_run(66, BossDatabase.get_boss_config("stone_golem"))
	gc.board_state.clear_all(); gc.board_state.set_cell(0, 0, CellData.sword())
	gc.boss.hp = 420; gc.player_hp = 77; gc.combo_streak = 2; gc.turn_count = 4
	gc.begin_turn(_make_rect(3, 2))
	gc.apply_cut(_make_rect(1, 1), _make_rect(2, 1), {"was_uncut": false, "was_straight_cut": true})
	gc.place_piece(1, 5, 5)
	_assert_eq(gc.phase, GameController.Phase.PIECE_1_PLACED, "saved in PIECE_1_PLACED")
	var restored := GameController.new(SaveManager.new(TMP_SAVE, TMP_SETTINGS))
	_assert_true(restored.try_resume_run(), "resumes cleanly from autosave")
	_assert_eq(restored.board_state.board, gc.board_state.board, "board bitboard matches 100%")
	_assert_eq(restored.boss.hp, 420, "boss HP restored")
	_assert_eq(restored.player_hp, 77, "player HP restored")
	_assert_eq(restored.combo_streak, 2, "combo restored")
	_assert_eq(restored.turn_count, 4, "turn_count restored")
	_assert_eq(restored.phase, GameController.Phase.PIECE_1_PLACED, "phase restored")
	_assert_true(restored.placed_a and not restored.placed_b, "Piece 2 remains unplaced")
	var f := FileAccess.open(TMP_SAVE, FileAccess.WRITE); f.store_string("{not valid json!!!"); f.flush()
	_assert_true(not restored.try_resume_run(), "corrupt JSON safely ignored")
	var f2 := FileAccess.open(TMP_SAVE, FileAccess.WRITE); f2.store_string(JSON.stringify({"save_version": 1})); f2.flush()
	_assert_true(not restored.try_resume_run(), "v1 save_version safely ignored")


func _test_result_popup_cooldown() -> void:
	var packed: PackedScene = load("res://scenes/game-screen.tscn")
	var gs: GameScreen = packed.instantiate()
	gs.controller.save_manager = SaveManager.new(TMP_SAVE, TMP_SETTINGS)
	root.add_child(gs)
	await process_frame
	gs.result_popup.show_result(true, {"turns": 5, "total_damage": 620, "max_combo": 3}, 0.7)
	_assert_true(gs.result_popup.visible, "popup visible after show_result")
	_assert_true(gs.result_popup.play_again_button.disabled, "Play Again locked during 0.7s cooldown")
	await create_timer(0.76).timeout
	_assert_true(not gs.result_popup.play_again_button.disabled, "Play Again unlocked after 0.7s cooldown")
	root.remove_child(gs)
	gs.free()


func _test_procedural_sfx_headless() -> void:
	var sfx := ProceduralSfx.new()
	root.add_child(sfx); await process_frame
	_assert_true(sfx.is_headless_safe(), "ProceduralSfx detects headless mode safely")
	sfx.play_slash_snap(); sfx.play_place_piece(); sfx.play_line_clear(3)
	sfx.play_boss_hit(); sfx.play_victory(); sfx.play_defeat()
	sfx.set_muted(true); _assert_true(sfx.is_muted(), "mute toggle updates state")
	sfx.set_muted(false); _assert_true(not sfx.is_muted(), "unmute updates state")
	root.remove_child(sfx); sfx.free()

func _cleanup_temp_files() -> void:
	for p in [TMP_SAVE, TMP_SETTINGS]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
