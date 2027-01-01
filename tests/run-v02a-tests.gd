extends SceneTree

## Headless verification suite for Block Slash v0.2a (Core Roguelike Run).

const TMP_SAVE := "user://test_v02a_autosave.json"
const TMP_SETTINGS := "user://test_v02a_settings.json"

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	_run_all.call_deferred()


func _run_all() -> void:
	_test_shield_and_heal_cells()
	_test_frost_warden_axis_lock_and_solver()
	_test_ironclad_steel_cells_and_solver()
	TestV02aRelics.run_all(_assert_true, _assert_eq, _make_gc, _make_rect)
	await _test_full_3_floor_run_and_mid_draft_save()
	_cleanup_temp_files()
	print("v0.2a tests finished: %d passed, %d failed" % [_passed, _failed])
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


func _make_gc(seed_val: int = 200) -> GameController:
	var sm := SaveManager.new(TMP_SAVE, TMP_SETTINGS)
	sm.clear_save()
	var gc := GameController.new(sm)
	gc.start_new_run(seed_val)
	return gc


func _test_shield_and_heal_cells() -> void:
	var gc := _make_gc(201)
	gc.start_new_run(201, BossDatabase.get_boss_config("stone_golem"))
	gc.board_state.clear_all()
	for x in range(1, 8): gc.board_state.set_cell(x, 0, CellData.normal())
	for y in range(1, 8): gc.board_state.set_cell(0, y, CellData.normal())
	gc.player_hp = 97
	gc.begin_turn(_make_rect(1, 1, CellData.Type.SHIELD))
	gc.place_piece(0, 0, 0)
	_assert_eq(gc.player_shield, 8, "SHIELD intersection counted once (+8 Shield)")

	gc.board_state.clear_all()
	for x in range(1, 8): gc.board_state.set_cell(x, 0, CellData.normal())
	gc.begin_turn(_make_rect(1, 1, CellData.Type.HEAL))
	gc.place_piece(0, 0, 0)
	_assert_eq(gc.player_hp, 100, "HEAL capped at max_hp 100")

	# Shield absorbs normal attack before HP.
	gc.boss.turns_left = 1
	gc.begin_turn(_make_rect(1, 1))
	gc.place_piece(0, 5, 5) # Boss hits 15: 8 absorbed by shield, 7 to HP -> 93
	_assert_eq(gc.player_shield, 0, "Shield depleted after absorbing")
	_assert_eq(gc.player_hp, 93, "Remaining 7 DMG deducted from HP")


func _test_frost_warden_axis_lock_and_solver() -> void:
	var sq: BlockPiece = _make_rect(3, 3)
	var v_lock := CutConstraints.new(CutConstraints.AxisLock.VERTICAL)
	var v_cut := GridSeamSlasher.evaluate_path(sq, [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3)], v_lock)
	var l_cut := GridSeamSlasher.evaluate_path(sq, [Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3)], v_lock)
	var h_cut := GridSeamSlasher.evaluate_path(sq, [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)], v_lock)
	_assert_true(not bool(v_cut["valid"]), "VERTICAL lock blocks straight vertical cut")
	_assert_true(not bool(l_cut["valid"]), "VERTICAL lock blocks L-cut")
	_assert_true(bool(h_cut["valid"]), "VERTICAL lock still allows straight horizontal cut")

	var splits := GridSeamSlasher.enumerate_valid_splits(sq, v_lock)
	for s in splits:
		_assert_true(bool(s["slash_context"]["was_straight_cut"]), "enumerated splits under lock are straight only")

	var gc := _make_gc(202)
	gc.tower_plan[1]["boss_id"] = "frost_warden"
	gc.floor_index = 1; gc._setup_floor()
	gc.board_state.clear_all()
	gc.boss.turns_left = 1
	gc.begin_turn(_make_rect(1, 1))
	gc.place_piece(0, 0, 0)
	_assert_eq(gc.active_constraints.locked_axis, CutConstraints.AxisLock.VERTICAL, "Frost Warden locks VERTICAL axis")
	_assert_true(not DeadlockSolver.is_true_deadlock(gc.board_state, gc.root_piece, gc.active_constraints), "Smart Spawner keeps constrained block playable")


func _test_ironclad_steel_cells_and_solver() -> void:
	var sq: BlockPiece = _make_rect(3, 3)
	var steel := CutConstraints.new(CutConstraints.AxisLock.NONE, [Vector2i(1, 1)])
	var bad_mid := GridSeamSlasher.evaluate_path(sq, [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3)], steel)
	_assert_true(not bool(bad_mid["valid"]), "steel cell blocks internal seam along its edge")
	var valid_splits := GridSeamSlasher.enumerate_valid_splits(sq, steel)
	_assert_eq(valid_splits.size(), 4, "center steel cell leaves only 4 corner L-cuts on 3x3")
	for vs in valid_splits:
		_assert_true(steel.is_path_allowed(vs["path"], 3, 3), "every valid split respects steel cell edges")

	var gc := _make_gc(203)
	gc.tower_plan[2]["boss_id"] = "ironclad"
	gc.floor_index = 2; gc._setup_floor()
	_assert_true(gc.active_constraints.steel_cells.size() >= 1, "Ironclad spawns steel cells")
	_assert_true(not DeadlockSolver.is_true_deadlock(gc.board_state, gc.root_piece, gc.active_constraints), "Ironclad Smart Spawner guarantees playable block")


func _test_full_3_floor_run_and_mid_draft_save() -> void:
	var gc := _make_gc(204)
	gc.start_new_run(204, BossDatabase.get_boss_config("stone_golem"))
	gc.player_hp = 82; gc.player_shield = 16
	gc.board_state.clear_all()
	for x in range(1, 8): gc.board_state.set_cell(x, 0, CellData.normal())
	gc.boss.hp = 10; gc.begin_turn(_make_rect(1, 1)); gc.place_piece(0, 0, 0)
	_assert_eq(gc.phase, GameController.Phase.INTERMISSION, "Floor 0 clear opens INTERMISSION")
	_assert_true(gc.choose_intermission_door("loot"), "Door A opens RELIC_DRAFT")
	_assert_eq(gc.phase, GameController.Phase.RELIC_DRAFT, "phase is RELIC_DRAFT")
	var saved_opts: Array[String] = gc.pending_draft_options.duplicate()
	_assert_eq(saved_opts.size(), 3, "Draft offers 3 unique Relics")

	var resumed := GameController.new(SaveManager.new(TMP_SAVE, TMP_SETTINGS))
	_assert_true(resumed.try_resume_run(), "resumes cleanly mid-Draft")
	_assert_eq(resumed.phase, GameController.Phase.RELIC_DRAFT, "phase is RELIC_DRAFT after resume")
	_assert_eq(resumed.pending_draft_options, saved_opts, "exact same 3 Draft options preserved")

	var pick1: String = saved_opts[0]
	_assert_true(resumed.select_draft_relic(pick1), "selecting draft relic advances floor")
	_assert_eq(resumed.floor_index, 1, "now on Floor 1")
	_assert_eq(resumed.player_hp, 97, "HP preserved +15 floor clear heal across floors")
	_assert_eq(resumed.player_shield, 15 if pick1 == "thick_armor" else 0, "Shield reset for new floor (+Thick Armor if owned)")

	# Clear Floor 1 -> Intermission -> Door A -> Floor 2 (Chapter Boss -> direct Draft!) -> T10 Victory
	resumed.board_state.clear_all()
	for x in range(1, 8): resumed.board_state.set_cell(x, 0, CellData.normal())
	resumed.boss.boss_shield = 0; resumed.boss.hp = 10; resumed.begin_turn(_make_rect(1, 1)); resumed.place_piece(0, 0, 0)
	resumed.choose_intermission_door("loot")
	resumed.select_draft_relic(resumed.pending_draft_options[0])
	_assert_eq(resumed.floor_index, 2, "now on Floor 2 (Chapter Boss)")

	var ended := {"win": false}
	resumed.match_ended.connect(func(v: bool, _s: Dictionary) -> void: ended["win"] = v)
	resumed.floor_index = BossDatabase.FLOOR_COUNT - 1; resumed._setup_floor()
	resumed.board_state.clear_all()
	for x in range(1, 8): resumed.board_state.set_cell(x, 0, CellData.normal())
	resumed.boss.boss_shield = 0; resumed.boss.hp = 10; resumed.begin_turn(_make_rect(1, 1)); resumed.place_piece(0, 0, 0)
	_assert_true(bool(ended["win"]), "Clearing Floor 10 triggers RUN VICTORY")
	_assert_eq(int(resumed.get_stats()["floors_cleared"]), 10, "stats report 10/10 floors cleared")

	var dp := RelicDraftPopup.new(); root.add_child(dp); await process_frame
	dp.show_draft(RelicDatabase.get_all_ids().slice(0, 3), 1, 0.5)
	_assert_true(dp.is_locked(), "RelicDraftPopup locked during 0.5s cooldown")
	await create_timer(0.56).timeout
	_assert_true(not dp.is_locked(), "RelicDraftPopup unlocked after 0.5s cooldown")
	root.remove_child(dp); dp.free()


func _cleanup_temp_files() -> void:
	for p in [TMP_SAVE, TMP_SETTINGS]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
