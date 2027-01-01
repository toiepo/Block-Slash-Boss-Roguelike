extends SceneTree

## Headless verification for Block Slash v0.5a (Endless 3-Skin Visual Overhaul, SettingsPopup, Live Hot-Swap).

const TMP_BOSS := "user://test_v05a_boss.json"
const TMP_ENDLESS := "user://test_v05a_endless.json"
const TMP_SETTINGS := "user://test_v05a_settings.json"
const TMP_STATS := "user://test_v05a_stats.json"

var _passed: int = 0
var _failed: int = 0


func _init() -> void: _run_all.call_deferred()


func _run_all() -> void:
	_test_save_manager_endless_skin()
	_test_skin_config_and_styles()
	_test_contour_dots_hug_piece_and_steel()
	await _test_endless_live_hot_swap_and_settings_popup()
	await _test_boss_challenge_isolation()
	_cleanup()
	print("v0.5a tests finished: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _ok(c: bool, msg: String) -> void:
	if c: _passed += 1
	else: _failed += 1; printerr("FAIL: " + msg)
func _eq(a: Variant, b: Variant, msg: String) -> void:
	if a == b: _passed += 1
	else: _failed += 1; printerr("FAIL: %s (expected=%s, actual=%s)" % [msg, str(b), str(a)])
func _sm() -> SaveManager: return SaveManager.new(TMP_BOSS, TMP_SETTINGS, TMP_ENDLESS, TMP_STATS)
func _rect(w: int, h: int) -> BlockPiece:
	var raw: Array[Dictionary] = []
	for y in range(h):
		for x in range(w): raw.append({"x": x, "y": y, "data": CellData.normal()})
	return BlockPiece.from_cells(raw)


func _test_save_manager_endless_skin() -> void:
	var sm := _sm()
	_cleanup()
	_eq(sm.load_endless_skin(), "chunky_toy", "Default endless_skin is chunky_toy")
	for sid in EndlessSkinConfig.SKIN_IDS:
		_ok(sm.save_endless_skin(sid), "save_endless_skin succeeds for %s" % sid)
		_eq(sm.load_endless_skin(), sid, "load_endless_skin matches %s" % sid)
	# Legacy settings without endless_skin field safely fallback
	var f := FileAccess.open(TMP_SETTINGS, FileAccess.WRITE)
	f.store_string(JSON.stringify({"muted": true, "haptics_enabled": false})); f.flush()
	var s: Dictionary = sm.load_settings()
	_eq(str(s["endless_skin"]), "chunky_toy", "Missing endless_skin falls back to chunky_toy")
	_ok(bool(s["muted"]) and not bool(s["haptics_enabled"]), "Legacy muted/haptics preserved")
	# Invalid endless_skin value safely falls back
	f = FileAccess.open(TMP_SETTINGS, FileAccess.WRITE)
	f.store_string(JSON.stringify({"endless_skin": "invalid_theme_xyz"})); f.flush()
	_eq(sm.load_endless_skin(), "chunky_toy", "Invalid endless_skin falls back to chunky_toy")


func _test_skin_config_and_styles() -> void:
	_eq(EndlessSkinConfig.SKIN_IDS.size(), 3, "Exactly 3 Endless skins registered")
	for sid in EndlessSkinConfig.SKIN_IDS:
		var sk: Dictionary = EndlessSkinConfig.get_skin(sid)
		_ok(not sk.is_empty(), "Skin config exists for %s" % sid)
		_eq((sk["block_colors"] as Array).size(), 5, "%s has 5 block colors" % sid)
		_ok(EndlessSkinConfig.make_hud_style(sid) != null, "%s HUD StyleBox non-null" % sid)
		_ok(EndlessSkinConfig.make_btn_style(sid) != null, "%s btn StyleBox non-null" % sid)
		_ok(EndlessSkinConfig.make_undo_style(sid) != null, "%s undo StyleBox non-null" % sid)
	_eq(str(EndlessSkinConfig.get_skin("unknown")["id"]), "chunky_toy", "get_skin falls back to chunky_toy")


func _test_endless_live_hot_swap_and_settings_popup() -> void:
	var packed: PackedScene = load("res://scenes/game-screen.tscn")
	var gs: GameScreen = packed.instantiate()
	var sm := _sm(); sm.save_endless_skin("chunky_toy")
	gs.controller.save_manager = sm
	GameMode.current_mode = GameMode.Mode.ENDLESS
	GameMode.start_fresh_requested = true
	root.add_child(gs)
	await process_frame

	_ok(gs.endless_backdrop.visible, "EndlessBackdrop visible in Endless mode")
	_ok(not gs.ambient_backdrop.visible, "AmbientBackdrop hidden in Endless mode")
	_eq(gs.board_view.endless_skin_id, "chunky_toy", "BoardView starts with chunky_toy")
	_eq(gs.cutting_board.endless_skin_id, "chunky_toy", "CuttingBoardView starts with chunky_toy")
	var ml: Control = gs.find_child("MainLayout", true, false) as Control
	_eq(ml.offset_left, 0.0, "MainLayout full-bleed left 0px for Bottom Sheet")
	_eq(ml.offset_right, 0.0, "MainLayout full-bleed right 0px for Bottom Sheet")
	_eq(ml.offset_bottom, 0.0, "MainLayout full-bleed bottom 0px for Bottom Sheet")
	_ok(gs.endless_hud_view.custom_minimum_size.y <= 210.0, "EndlessTopHud compact <=210px")
	_ok(gs.undo_cut_button.visible and gs.undo_cut_button.disabled, "UndoCutButton always visible and disabled in READY")

	# Unplaceable whole piece must STILL be draggable in READY phase (springs back on invalid drop)
	var ec: EndlessController = gs._endless_bridge.controller
	ec.board_state.clear_all()
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0: ec.board_state.set_cell(x, y, CellData.normal())
	ec.phase = EndlessController.Phase.READY; ec.root_piece = _rect(2, 2)
	gs._endless_bridge._sync_views()
	_ok(not DeadlockSolver.can_place_single(ec.board_state.board, ec.root_piece), "2x2 does not fit checkerboard")
	_ok(gs.cutting_board.can_drag_whole, "Endless still allows dragging unplaceable whole piece")

	# Mid-turn state after cutting a piece
	var ec2_board := ec.board_state
	ec2_board.clear_all(); ec2_board.set_cell(0, 0, CellData.normal())
	ec.score = 1250; ec.undo_charges = 2
	ec.begin_turn(_rect(2, 2))
	ec.apply_cut(_rect(1, 2), _rect(1, 2), {"was_uncut": false})
	var mask_before: int = ec.board_state.board
	_eq(ec.phase, EndlessController.Phase.SLASHED, "Endless in SLASHED before hot-swap")

	# Open SettingsPopup and switch through all 3 skins live
	gs.settings_popup.open_settings(sm, true)
	_ok(gs.settings_popup.visible, "SettingsPopup opens in Endless")
	_ok(gs.undo_cut_button.visible and not gs.undo_cut_button.disabled, "UndoCutButton enabled in SLASHED")
	_eq(gs.settings_popup.get_skin_card_count(), 3, "SettingsPopup shows 3 preview cards")
	for sid in ["cyber_neon", "dark_fantasy", "chunky_toy"]:
		gs.settings_popup.select_skin(sid)
		_eq(gs.endless_backdrop.skin_id, sid, "EndlessBackdrop switched live to %s" % sid)
		_eq(gs.board_view.endless_skin_id, sid, "BoardView switched live to %s" % sid)
		_eq(gs.cutting_board.endless_skin_id, sid, "CuttingBoardView switched live to %s" % sid)
		_eq(gs.drag_controller.endless_skin_id, sid, "DragDropController switched live to %s" % sid)
		_eq(ec.score, 1250, "Score preserved across hot-swap to %s" % sid)
		_eq(ec.board_state.board, mask_before, "Board mask preserved across hot-swap to %s" % sid)
		_eq(ec.undo_charges, 2, "Undo charges preserved across hot-swap to %s" % sid)
		_eq(ec.phase, EndlessController.Phase.SLASHED, "Phase SLASHED preserved across hot-swap to %s" % sid)

	# FX juice calls remain headless-safe
	gs.fx_controller.trigger_hit_stop(0.032)
	gs.fx_controller.spawn_skin_clear_burst(Vector2(200, 200), "dark_fantasy", true)
	gs.board_view.play_place_bounce(_rect(1, 1), 2, 2)
	_ok(gs.fx_controller.is_headless_safe(), "FXController headless-safe")
	var rst := {"hit": false}
	gs.settings_popup.restart_requested.connect(func() -> void: rst["hit"] = true)
	gs.settings_popup.open_settings(sm, true)
	_ok(gs.settings_popup._restart_btn.visible, "SettingsPopup Restart button visible in Endless")
	gs.settings_popup._restart_btn.pressed.emit()
	_ok(bool(rst["hit"]), "SettingsPopup Restart button emits restart_requested")

	# MainMenu instantiates with SettingsButton and SettingsPopup
	var mm: MainMenu = (load("res://scenes/main-menu.tscn") as PackedScene).instantiate()
	mm.save_manager = sm; root.add_child(mm); await process_frame
	_ok(mm.find_child("SettingsButton", true, false) != null, "MainMenu has SettingsButton")
	_ok(mm.find_child("SettingsPopup", true, false) != null, "MainMenu has SettingsPopup")
	mm.free(); gs.free()


func _test_boss_challenge_isolation() -> void:
	var sm := _sm(); sm.save_endless_skin("cyber_neon"); sm.save_tutorial_completed(true)
	var gs: GameScreen = (load("res://scenes/game-screen.tscn") as PackedScene).instantiate()
	gs.controller.save_manager = sm
	GameMode.current_mode = GameMode.Mode.BOSS_CHALLENGE
	GameMode.start_fresh_requested = true
	root.add_child(gs); await process_frame
	_ok(not gs.endless_backdrop.visible, "EndlessBackdrop hidden in Boss Challenge")
	_ok(gs.ambient_backdrop.visible, "AmbientBackdrop visible in Boss Challenge")
	_eq(gs.board_view.endless_skin_id, "", "Boss Challenge BoardView unaffected by endless_skin")
	_eq(gs.cutting_board.endless_skin_id, "", "Boss Challenge CuttingBoardView unaffected by endless_skin")
	gs.free()


func _test_contour_dots_hug_piece_and_steel() -> void:
	# T-shape (4x3, 8 cells): top bar y=0 (x=0..3), stem x=1..2 (y=1..2)
	var t_raw: Array[Dictionary] = []
	for x in range(4): t_raw.append({"x": x, "y": 0, "data": CellData.normal()})
	for y in range(1, 3):
		for x in range(1, 3): t_raw.append({"x": x, "y": y, "data": CellData.normal()})
	var t_piece := BlockPiece.from_cells(t_raw)
	var t_dots: Array[Vector2i] = CutSeamDotsPainter.compute_contour_dots(t_piece)
	_ok(not t_dots.has(Vector2i(0, 3)) and not t_dots.has(Vector2i(4, 3)), "T-shape excludes empty corners")
	_ok(t_dots.has(Vector2i(1, 0)) and t_dots.has(Vector2i(2, 0)), "T-shape includes valid top seam vertices")
	_eq(CutSeamDotsPainter.get_visible_dot_count(false, 0.0, t_dots), 0, "Clean Idle draws 0 dots")
	_ok(CutSeamDotsPainter.get_visible_dot_count(true, 1.0, t_dots) == t_dots.size(), "Dragging shows contour dots")
	var sq := _rect(3, 3)
	var open_seams: Array = CutSeamDotsPainter.compute_cuttable_seams(sq, CutConstraints.none())
	var steel_seams: Array = CutSeamDotsPainter.compute_cuttable_seams(sq, CutConstraints.new(CutConstraints.AxisLock.NONE, [Vector2i(1, 1)]))
	_ok(steel_seams.size() < open_seams.size(), "Steel excludes locked internal seams")
	var l_raw: Array[Dictionary] = [{"x": 0, "y": 0, "data": CellData.normal()}, {"x": 0, "y": 1, "data": CellData.normal()}, {"x": 0, "y": 2, "data": CellData.normal()}, {"x": 1, "y": 2, "data": CellData.normal()}, {"x": 2, "y": 2, "data": CellData.normal()}]
	var l_dots: Array[Vector2i] = CutSeamDotsPainter.compute_contour_dots(BlockPiece.from_cells(l_raw))
	_ok(not l_dots.has(Vector2i(3, 0)) and l_dots.size() > 0, "L-shape excludes empty corner (3,0)")
	var open_paths: Array = CutSeamDotsPainter.compute_valid_paths(sq, CutConstraints.none())
	var steel_paths: Array = CutSeamDotsPainter.compute_valid_paths(sq, CutConstraints.new(CutConstraints.AxisLock.NONE, [Vector2i(1, 1)]))
	_ok(steel_paths.size() < open_paths.size(), "Steel cell filters out locked cut paths")
	for sid in EndlessSkinConfig.SKIN_IDS:
		var gtex: GradientTexture2D = BottomSheetPainter.get_radial_glow_texture(sid)
		_ok(gtex != null and gtex.fill == GradientTexture2D.FILL_RADIAL, "Radial glow texture ready for %s" % sid)
		_ok(EndlessSkinConfig.make_undo_disabled_style(sid) != null, "Disabled undo style ready for %s" % sid)
	var ehud := EndlessHudView.new(); root.add_child(ehud); var ec_t := EndlessController.new(_sm())
	ec_t.combo_streak = 0; ehud.update_state(ec_t); _ok(not ehud._combo_pill.visible, "COMBO hidden at 0")
	ec_t.combo_streak = 1; ehud.update_state(ec_t); _ok(not ehud._combo_pill.visible, "COMBO hidden at 1")
	ec_t.combo_streak = 2; ehud.update_state(ec_t); _ok(ehud._combo_pill.visible, "COMBO visible at 2+")
	ehud.free()


func _cleanup() -> void:
	for p in [TMP_BOSS, TMP_ENDLESS, TMP_SETTINGS, TMP_STATS]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
