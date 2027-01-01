extends SceneTree

## Headless verification suite for Block Slash v0.3 (Dual-Mode: Endless + Boss Challenge).

const TMP_BOSS := "user://test_v03_boss.json"
const TMP_ENDLESS := "user://test_v03_endless.json"
const TMP_SETTINGS := "user://test_v03_settings.json"
const TMP_STATS := "user://test_v03_stats.json"

var _passed: int = 0
var _failed: int = 0


func _init() -> void: _run_all.call_deferred()


func _run_all() -> void:
	_test_endless_score_calculator()
	_test_combo_persistence_and_reset()
	_test_instant_game_over_no_clear_3x3()
	_test_difficulty_tiers_steel_and_pressure_garbage()
	_test_dual_save_slots_and_stats()
	await _test_dual_mode_menu_and_endless_hud_headless()
	_cleanup()
	print("v0.3 tests finished: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _ok(cond: bool, msg: String) -> void:
	if cond: _passed += 1
	else: _failed += 1; printerr("FAIL: " + msg)


func _eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected: _passed += 1
	else: _failed += 1; printerr("FAIL: %s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)])


func _rect(w: int, h: int, t: int = CellData.Type.NORMAL) -> BlockPiece:
	var raw: Array[Dictionary] = []
	for y in range(h):
		for x in range(w): raw.append({"x": x, "y": y, "data": CellData.create(t)})
	return BlockPiece.from_cells(raw)


func _sm() -> SaveManager:
	var sm := SaveManager.new(TMP_BOSS, TMP_SETTINGS, TMP_ENDLESS, TMP_STATS)
	sm.clear_save(); sm.clear_endless_save()
	if FileAccess.file_exists(TMP_STATS): DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_STATS))
	return sm


func _test_endless_score_calculator() -> void:
	_eq(EndlessScoreCalculator.calculate_placement_points(8), 80, "+10 pts per placed cell")
	_eq(EndlessScoreCalculator.format_score(0), "0", "format 0")
	_eq(EndlessScoreCalculator.format_score(16600), "16,600", "format 16,600")
	_eq(EndlessScoreCalculator.format_score(1234567), "1,234,567", "format 1,234,567")

	var c1 := EndlessScoreCalculator.calculate_clear([CellData.normal()], 1, 1)
	var c2 := EndlessScoreCalculator.calculate_clear([CellData.normal()], 2, 1)
	var c3 := EndlessScoreCalculator.calculate_clear([CellData.normal()], 3, 1)
	var c4 := EndlessScoreCalculator.calculate_clear([CellData.normal()], 4, 1)
	_eq(int(c1["base_multi_line"]), 200, "1 line = 200")
	_eq(int(c2["base_multi_line"]), 600, "2 lines = 600")
	_eq(int(c3["base_multi_line"]), 1400, "3 lines = 1,400")
	_eq(int(c4["base_multi_line"]), 2800, "4+ lines = 2,800")

	var cc6 := EndlessScoreCalculator.calculate_clear([CellData.normal()], 1, 6)
	_ok(absf(float(cc6["combo_mult"]) - 3.5) < 0.001, "combo 6 = x3.5")
	var d4: Array[CellData] = [CellData.double_mult(), CellData.double_mult(), CellData.double_mult(), CellData.double_mult()]
	var cd := EndlessScoreCalculator.calculate_clear(d4, 1, 1)
	_eq(float(cd["double_mult"]), 8.0, "DOUBLE capped at x8 in Endless")

	var cu := EndlessScoreCalculator.calculate_clear([CellData.normal()], 1, 1, {"was_uncut": true})
	var ce := EndlessScoreCalculator.calculate_clear([CellData.normal()], 1, 1, {"was_uncut": false, "equal_sizes": true})
	_eq(int(cu["clear_points"]), 300, "uncut x1.5 (200*1.5=300)")
	_eq(int(ce["clear_points"]), 240, "equal_sizes x1.2 (200*1.2=240)")

	var ac := EndlessScoreCalculator.calculate_clear([CellData.normal()], 1, 3, {}, true)
	# combo 3 -> x2.0 => clear=400, ALL CLEAR=10,000, total=10,400
	_eq(int(ac["all_clear_bonus"]), 10000, "ALL CLEAR = 5,000 * combo_mult (x2.0 = 10,000)")
	_eq(int(ac["total_clear_points"]), 10400, "total clear + ALL CLEAR = 10,400")


func _test_combo_persistence_and_reset() -> void:
	var ec := EndlessController.new(_sm())
	ec.start_new_run(77)
	_eq(ec.board_state.board, 0, "Endless starts with empty 8x8 board")
	for x in range(1, 8): ec.board_state.set_cell(x, 0, CellData.normal())
	ec.begin_turn(_rect(2, 1))
	ec.apply_cut(_rect(1, 1), _rect(1, 1), {"was_uncut": false, "equal_sizes": true})
	ec.place_piece(1, 0, 0) # clears row 0 -> combo = 1
	_eq(ec.combo_streak, 1, "Piece 1 clear increases combo to 1")
	ec.place_piece(2, 7, 7) # does not clear, turn ends -> combo kept!
	_eq(ec.combo_streak, 1, "Piece 1 clear + Piece 2 miss keeps combo")

	# Next turn: neither piece clears -> combo resets to 0
	ec.begin_turn(_rect(2, 1))
	ec.apply_cut(_rect(1, 1), _rect(1, 1), {"was_uncut": false, "equal_sizes": true})
	ec.place_piece(1, 5, 5); ec.place_piece(2, 6, 5)
	_eq(ec.combo_streak, 0, "Full turn without any clear resets combo to 0")


func _test_instant_game_over_no_clear_3x3() -> void:
	var ec := EndlessController.new(_sm())
	ec.start_new_run(88)
	var reason := {"r": ""}
	ec.game_over_triggered.connect(func(r: String, _s: Dictionary) -> void: reason["r"] = r)
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0: ec.board_state.set_cell(x, y, CellData.normal())
	var before_board: int = ec.board_state.board
	ec.begin_turn(_rect(4, 2)) # True Deadlock on checkerboard
	_eq(ec.phase, EndlessController.Phase.GAME_OVER, "True Deadlock ends run immediately")
	_eq(str(reason["r"]), "true_deadlock", "reason is true_deadlock")
	_eq(ec.board_state.board, before_board, "board untouched (no clear_3x3 slam)")

	# Mid-turn Stuck -> instant GAME_OVER, no clear_3x3
	var ec2 := EndlessController.new(_sm())
	ec2.start_new_run(89)
	var r2 := {"r": ""}
	ec2.game_over_triggered.connect(func(r: String, _s: Dictionary) -> void: r2["r"] = r)
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0: ec2.board_state.set_cell(x, y, CellData.normal())
	ec2.board_state.set_cell(0, 1, CellData.empty())
	ec2.apply_cut(_rect(1, 1), _rect(2, 2), {"was_uncut": false})
	ec2.place_piece(1, 0, 1) # fits; 2x2 cannot fit anywhere
	_eq(ec2.phase, EndlessController.Phase.GAME_OVER, "Mid-turn Stuck ends run immediately")
	_eq(str(r2["r"]), "mid_turn", "reason is mid_turn")


func _test_difficulty_tiers_steel_and_pressure_garbage() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 606
	var bs := BoardState.new()
	for _i in range(40):
		var out1: Dictionary = EndlessSpawner.pick_piece(bs, rng, 5)
		var p1: BlockPiece = out1["piece"]
		_ok(p1.cells.size() <= 8, "Tier 1 (turn 1-12) spawns compact 7-8 cell blocks")
		_ok((out1["constraints"] as CutConstraints).steel_cells.is_empty(), "Tier 1 has no steel")
		for e in p1.cells:
			var t: int = (e["data"] as CellData).type
			_ok(t in [CellData.Type.NORMAL, CellData.Type.DOUBLE, CellData.Type.BOMB], "Endless spawns only NORMAL/DOUBLE/BOMB")
	_eq(int(EndlessSpawner.get_tier_config(18)["tier"]), 2, "turn 18 is Tier 2")
	_ok(not bool(EndlessSpawner.get_tier_config(18)["compact_only"]), "Tier 2 unlocks all 14 templates")

	var saw_steel := false
	for _j in range(60):
		var out3: Dictionary = EndlessSpawner.pick_piece(bs, rng, 32)
		var cons3: CutConstraints = out3["constraints"]
		if not cons3.steel_cells.is_empty():
			saw_steel = true
			_ok(GridSeamSlasher.enumerate_valid_splits(out3["piece"], cons3).size() >= 1, "Turn 29+ steel piece has >=1 valid split")
	_ok(saw_steel, "Turn 29+ can spawn steel cells")

	# Pressure garbage: turn >= 29 + 5 consecutive non-clear turns spawns 1 GARBAGE
	var ec := EndlessController.new(_sm())
	ec.start_new_run(90); ec.turn_count = 29; ec.turns_without_clear = 4
	var dropped := {"cnt": 0}
	ec.garbage_pressure_dropped.connect(func(arr: Array[Vector2i]) -> void: dropped["cnt"] = arr.size())
	ec.begin_turn(_rect(1, 1)); ec.place_piece(0, 0, 0)
	_eq(int(dropped["cnt"]), 1, "Turn 29+ drops 1 GARBAGE after 5 missed turns")
	_eq(ec.turns_without_clear, 0, "miss counter resets after pressure drop")


func _test_dual_save_slots_and_stats() -> void:
	var sm := _sm()
	var gc := GameController.new(sm); gc.start_new_run(11); gc.floor_index = 1; gc.boss.setup(BossDatabase.get_floor_config(1)); gc._save()
	var ec := EndlessController.new(sm); ec.start_new_run(22); ec.score = 4560; ec.turn_count = 7; ec._save()
	_ok(sm.has_save() and sm.has_endless_save(), "both Boss and Endless saves coexist")

	var gc2 := GameController.new(sm); _ok(gc2.try_resume_run() and gc2.floor_index == 1, "Boss save intact")
	var ec2 := EndlessController.new(sm); _ok(ec2.try_resume_run() and ec2.score == 4560 and ec2.turn_count == 7, "Endless save intact")
	var rec: Dictionary = sm.record_endless_result(12300, 9)
	_ok(bool(rec["is_new_record"]) and int(sm.load_stats()["endless_best_score"]) == 12300, "endless_best_score persisted")


func _test_dual_mode_menu_and_endless_hud_headless() -> void:
	var sm := _sm(); sm.record_endless_result(8800, 5); sm.record_boss_clear()
	var mm: MainMenu = (load("res://scenes/main-menu.tscn") as PackedScene).instantiate()
	mm.save_manager = sm; root.add_child(mm); await process_frame
	_ok(mm.endless_best_label.text.contains("8,800"), "Menu displays formatted Endless best score")
	_ok(mm.boss_clears_label.text.contains("1"), "Menu displays Boss clear count")
	root.remove_child(mm); mm.free()

	GameMode.current_mode = GameMode.Mode.ENDLESS; GameMode.start_fresh_requested = true
	var gs: GameScreen = (load("res://scenes/game-screen.tscn") as PackedScene).instantiate()
	gs.controller.save_manager = sm; root.add_child(gs); await process_frame
	_ok(gs.endless_hud_view.visible and not gs.hud_view.visible, "GameScreen routes to EndlessTopHud in ENDLESS mode")
	_ok(gs.board_view.endless_mode, "BoardView switches to Endless preview mode")
	gs.controller.save_manager.clear_endless_save()
	root.remove_child(gs); gs.free()
	GameMode.current_mode = GameMode.Mode.BOSS_CHALLENGE


func _cleanup() -> void:
	for p in [TMP_BOSS, TMP_ENDLESS, TMP_SETTINGS, TMP_STATS]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
