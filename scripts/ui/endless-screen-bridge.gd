class_name EndlessScreenBridge
extends RefCounted

## Connects EndlessController to shared Board/Cutting/Drag/FX/Popup views inside GameScreen.

var controller := EndlessController.new()
var _hud: EndlessHudView = null
var _board: BoardView = null
var _cutting: CuttingBoardView = null
var _drag: DragDropController = null
var _fx: FxController = null
var _result: ResultPopup = null
var _sfx: ProceduralSfx = null
var _haptics: HapticsManager = null
var _undo_btn: Button = null
var _undo_tween: Tween = null


func bind(
	p_hud: EndlessHudView,
	p_board: BoardView,
	p_cutting: CuttingBoardView,
	p_drag: DragDropController,
	p_fx: FxController,
	p_result: ResultPopup,
	p_sfx: ProceduralSfx,
	p_haptics: HapticsManager,
	p_undo_btn: Button,
	p_save_manager: SaveManager = null
) -> void:
	_hud = p_hud; _board = p_board; _cutting = p_cutting; _drag = p_drag
	_fx = p_fx; _result = p_result; _sfx = p_sfx; _haptics = p_haptics; _undo_btn = p_undo_btn
	if p_save_manager != null: controller.save_manager = p_save_manager

	_board.endless_mode = true
	_drag.relic_manager = null
	_cutting.cut_completed.connect(_on_cut_completed)
	_cutting.piece_drag_started.connect(_on_piece_drag_started)
	_drag.piece_dropped.connect(_on_piece_dropped)
	_drag.drag_cancelled.connect(func(_s: int) -> void: _cutting.set_hidden_slot(-1))
	_undo_btn.pressed.connect(_on_undo_pressed)

	controller.state_changed.connect(_sync_views)
	controller.points_scored.connect(_on_points_scored)
	controller.new_record_reached.connect(_on_new_record)
	controller.garbage_pressure_dropped.connect(_on_garbage_pressure)
	controller.game_over_triggered.connect(_on_game_over)


func start(start_fresh: bool) -> void:
	_hud.reset_record_badge()
	if start_fresh or not controller.try_resume_run():
		controller.start_new_run()
	_sync_views()


func restart() -> void:
	_result.hide_popup()
	_hud.reset_record_badge()
	controller.start_new_run()
	_hud.set_status("Vuốt cắt khối • Nuôi Combo săn điểm!")


func _sync_views() -> void:
	_board.set_board_state(controller.board_state)
	_hud.update_state(controller)
	_cutting.set_constraints(controller.active_constraints)
	if controller.phase == EndlessController.Phase.READY:
		_cutting.set_discard_mode(false)
		if _cutting.mode != CuttingBoardView.Mode.WHOLE or _cutting.root_piece != controller.root_piece:
			_cutting.set_root_piece(controller.root_piece)
	elif controller.phase in [EndlessController.Phase.SLASHED, EndlessController.Phase.PIECE_1_PLACED]:
		_cutting.root_piece = controller.root_piece
		_cutting.piece_a = controller.piece_a; _cutting.piece_b = controller.piece_b
		_cutting.placed_a = controller.placed_a; _cutting.placed_b = controller.placed_b
		_cutting.mode = CuttingBoardView.Mode.SPLIT
		_cutting.set_soft_stuck(controller.soft_stuck); _cutting.queue_redraw()
	var can_undo: bool = (controller.phase == EndlessController.Phase.SLASHED)
	_undo_btn.visible = can_undo; _undo_btn.disabled = not can_undo
	_cutting.set_can_drag_whole(controller.phase == EndlessController.Phase.READY and DeadlockSolver.can_place_single(controller.board_state.board, controller.root_piece))
	if _undo_tween != null and _undo_tween.is_valid():
		_undo_tween.kill(); _undo_btn.modulate = Color.WHITE
	if can_undo and controller.soft_stuck and _undo_btn.is_inside_tree():
		_undo_tween = _undo_btn.create_tween().set_loops()
		_undo_tween.tween_property(_undo_btn, "modulate", Color(1.0, 0.85, 0.2), 0.35)
		_undo_tween.tween_property(_undo_btn, "modulate", Color.WHITE, 0.35)


func _on_cut_completed(pa: BlockPiece, pb: BlockPiece, ctx: Dictionary) -> void:
	_sfx.play_slash_snap(); _haptics.vibrate_slash()
	var c := _cutting.global_position + _cutting.size * 0.5
	_fx.spawn_slash_glow(c - Vector2(120, 0), c + Vector2(120, 0), ThemePalette.get_endless_palette()["spark"])
	controller.apply_cut(pa, pb, ctx)
	_hud.set_status("Cắt sai — Bấm ↩!" if controller.soft_stuck else "Đặt cả 2 mảnh lên bàn 8x8")


func _on_undo_pressed() -> void:
	if controller.undo_cut(): _hud.set_status("Đã ghép lại khối — Chọn đường cắt mới")


func _on_piece_drag_started(slot_id: int, piece: BlockPiece, ptr_global: Vector2, origin_global: Vector2) -> void:
	if _drag.is_busy(): _cutting.set_hidden_slot(-1); return
	if slot_id == 0:
		if controller.phase != EndlessController.Phase.READY: _cutting.set_hidden_slot(-1); return
		_drag.start_drag(0, piece, ptr_global, origin_global, GridSeamSlasher.make_uncut_context(), controller.combo_streak); return
	if controller.phase not in [EndlessController.Phase.SLASHED, EndlessController.Phase.PIECE_1_PLACED]: _cutting.set_hidden_slot(-1); return
	_drag.start_drag(slot_id, piece, ptr_global, origin_global, controller.slash_context, controller.combo_streak)


func _on_piece_dropped(slot_id: int, _piece: BlockPiece, gx: int, gy: int) -> void:
	if controller.place_piece(slot_id, gx, gy): _sfx.play_place_piece(); _haptics.vibrate_place()
	_cutting.set_hidden_slot(-1)


func _on_points_scored(pts: int, bd: Dictionary, rows: Array[int], cols: Array[int]) -> void:
	_sfx.play_line_clear(controller.combo_streak)
	_haptics.vibrate_line_clear(rows.size() + cols.size(), controller.combo_streak)
	_board.flash_cleared_lines(rows, cols)
	var from_pt: Vector2 = _board.get_clear_center_global(rows, cols)
	var to_pt: Vector2 = _hud.get_score_center_global()
	var is_ac: bool = bool(bd.get("is_all_clear", false))
	_fx.spawn_line_clear_burst(from_pt, Color(1.0, 0.45, 0.22) if is_ac else Color(1.0, 0.86, 0.28))
	_fx.spawn_floating_score(from_pt, to_pt, pts, is_ac)
	var bombs: Array = bd.get("bomb_origins", [])
	if not bombs.is_empty():
		_sfx.play_bomb_blast()
		for b_pos in bombs: _fx.spawn_bomb_blast(_board.get_cell_center_global(b_pos))
	_hud.set_status("ALL CLEAR! +%s" % EndlessScoreCalculator.format_score(pts) if is_ac else "+%s điểm!" % EndlessScoreCalculator.format_score(pts))


func _on_new_record(new_best: int) -> void:
	_sfx.play_victory(); _hud.trigger_new_record_feedback()
	_fx.spawn_new_record_burst(_hud.get_score_center_global())
	_hud.set_status("★ KỶ LỤC MỚI: %s!" % EndlessScoreCalculator.format_score(new_best))


func _on_garbage_pressure(_cells: Array[Vector2i]) -> void:
	_sfx.play_boss_hit(); _haptics.vibrate_boss_hit()
	_hud.set_status("5 lượt không ăn hàng — Thả 1 đá rác!")


func _on_game_over(reason: String, stats: Dictionary) -> void:
	_sfx.play_defeat(); _haptics.vibrate_boss_hit()
	_hud.set_status("KẸT MẢNH 2 — GAME OVER" if reason == "mid_turn" else "HẾT ĐƯỜNG — GAME OVER")
	_result.show_endless_result(stats, ResultPopup.DEFAULT_COOLDOWN_SEC)
