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
var _forfeit_btn: Button = null
var _backdrop: EndlessBackdrop = null
var _skin_id: String = EndlessSkinConfig.DEFAULT_SKIN


func bind(
	p_hud: EndlessHudView,
	p_board: BoardView,
	p_cutting: CuttingBoardView,
	p_drag: DragDropController,
	p_fx: FxController,
	p_result: ResultPopup,
	p_sfx: ProceduralSfx,
	p_haptics: HapticsManager,
	p_save_manager: SaveManager = null,
	p_undo_btn: Button = null,
	p_forfeit_btn: Button = null,
	p_backdrop: EndlessBackdrop = null
) -> void:
	_hud = p_hud; _board = p_board; _cutting = p_cutting; _drag = p_drag
	_fx = p_fx; _result = p_result; _sfx = p_sfx; _haptics = p_haptics
	_undo_btn = p_undo_btn; _forfeit_btn = p_forfeit_btn; _backdrop = p_backdrop
	if p_save_manager != null: controller.save_manager = p_save_manager
	if _undo_btn != null:
		_undo_btn.pressed.connect(_on_undo_pressed)
	if _forfeit_btn != null:
		_forfeit_btn.pressed.connect(_on_forfeit_pressed)

	_board.endless_mode = true
	_drag.relic_manager = null
	_cutting.cut_completed.connect(_on_cut_completed)
	_cutting.piece_drag_started.connect(_on_piece_drag_started)
	_drag.piece_dropped.connect(_on_piece_dropped)
	_drag.drag_cancelled.connect(func(_s: int) -> void: _cutting.set_hidden_slot(-1))

	controller.state_changed.connect(_sync_views)
	controller.points_scored.connect(_on_points_scored)
	controller.new_record_reached.connect(_on_new_record)
	controller.garbage_pressure_dropped.connect(_on_garbage_pressure)
	controller.game_over_triggered.connect(_on_game_over)


func start(start_fresh: bool) -> void:
	_hud.reset_record_badge()
	apply_skin(controller.save_manager.load_endless_skin())
	if start_fresh or not controller.try_resume_run():
		controller.start_new_run()
	_sync_views()


func apply_skin(skin_id: String) -> void:
	_skin_id = skin_id if EndlessSkinConfig.is_valid_skin(skin_id) else EndlessSkinConfig.DEFAULT_SKIN
	var sk: Dictionary = EndlessSkinConfig.get_skin(_skin_id)
	if _backdrop != null: _backdrop.apply_skin(_skin_id)
	if _hud != null: _hud.apply_skin(_skin_id)
	if _board != null: _board.set_endless_skin(_skin_id)
	if _cutting != null: _cutting.set_endless_skin(_skin_id)
	if _drag != null: _drag.endless_skin_id = _skin_id; _drag.queue_redraw()
	if _undo_btn != null:
		_undo_btn.add_theme_stylebox_override("normal", EndlessSkinConfig.make_undo_style(_skin_id))
		_undo_btn.add_theme_stylebox_override("disabled", EndlessSkinConfig.make_undo_disabled_style(_skin_id))
		_undo_btn.add_theme_color_override("font_color", sk["undo_text"])
		_undo_btn.add_theme_color_override("font_disabled_color", EndlessSkinConfig.get_undo_disabled_text_color(_skin_id))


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
	if _undo_btn != null:
		var can_u: bool = controller.can_undo_cut()
		_undo_btn.visible = true
		_undo_btn.disabled = not can_u
		_undo_btn.text = "↩ %d" % controller.undo_charges
		_undo_btn.modulate = Color(1.0, 0.90, 0.36, 1.0) if (can_u and (controller.soft_stuck or controller.bad_cut_pending)) else Color.WHITE
	if _forfeit_btn != null:
		_forfeit_btn.visible = controller.phase == EndlessController.Phase.SLASHED and controller.bad_cut_pending
		_forfeit_btn.text = "Bỏ qua"
	_cutting.set_can_drag_whole(controller.phase == EndlessController.Phase.READY)


func _on_cut_completed(pa: BlockPiece, pb: BlockPiece, ctx: Dictionary) -> void:
	_sfx.play_slash_snap(); _haptics.vibrate_slash()
	_fx.trigger_hit_stop(0.032)
	var pts: Array[Vector2] = _cutting.get_last_slash_global()
	var c := _cutting.global_position + _cutting.size * 0.5
	var p0: Vector2 = pts[0] if pts.size() >= 2 else c - Vector2(120, 0)
	var p1: Vector2 = pts[1] if pts.size() >= 2 else c + Vector2(120, 0)
	_fx.spawn_slash_glow(p0, p1, EndlessSkinConfig.get_skin(_skin_id)["slash_color"])
	controller.apply_cut(pa, pb, ctx)
	if controller.phase == EndlessController.Phase.SLASHED:
		_hud.set_status("Kẹt cả 2 mảnh! Bấm Undo hoặc Bỏ qua." if controller.bad_cut_pending else ("Cảnh báo: Không đặt đủ 2 mảnh!" if controller.soft_stuck else "Đặt cả 2 mảnh lên bàn 8x8"))


func _on_piece_drag_started(slot_id: int, piece: BlockPiece, ptr_global: Vector2, origin_global: Vector2) -> void:
	if _drag.is_busy(): _cutting.set_hidden_slot(-1); return
	if slot_id == 0:
		if controller.phase != EndlessController.Phase.READY: _cutting.set_hidden_slot(-1); return
		_drag.start_drag(0, piece, ptr_global, origin_global, GridSeamSlasher.make_uncut_context(), controller.combo_streak); return
	if controller.phase not in [EndlessController.Phase.SLASHED, EndlessController.Phase.PIECE_1_PLACED]: _cutting.set_hidden_slot(-1); return
	_drag.start_drag(slot_id, piece, ptr_global, origin_global, controller.slash_context, controller.combo_streak)


func _on_piece_dropped(slot_id: int, piece: BlockPiece, gx: int, gy: int) -> void:
	if controller.place_piece(slot_id, gx, gy):
		_sfx.play_place_piece(); _haptics.vibrate_place()
		_board.play_place_bounce(piece, gx, gy)
	_cutting.set_hidden_slot(-1)


func _on_points_scored(pts: int, bd: Dictionary, rows: Array[int], cols: Array[int]) -> void:
	_sfx.play_line_clear(controller.combo_streak)
	_haptics.vibrate_line_clear(rows.size() + cols.size(), controller.combo_streak)
	_board.flash_cleared_lines(rows, cols)
	var from_pt: Vector2 = _board.get_clear_center_global(rows, cols)
	var to_pt: Vector2 = _hud.get_score_center_global()
	var is_ac: bool = bool(bd.get("is_all_clear", false))
	_fx.spawn_skin_clear_burst(from_pt, _skin_id, is_ac)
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


func _on_undo_pressed() -> void:
	if controller.undo_cut():
		_sfx.play_slash_snap()
		_hud.set_status("Đã hủy cắt (còn %d lượt Undo)" % controller.undo_charges)


func _on_forfeit_pressed() -> void:
	controller.forfeit_bad_cut()


func _on_game_over(reason: String, stats: Dictionary) -> void:
	_sfx.play_defeat(); _haptics.vibrate_boss_hit()
	var msg := "CẮT KẸT CẢ 2 MẢNH — GAME OVER" if reason == "bad_cut" else ("KẸT MẢNH 2 — GAME OVER" if reason == "mid_turn" else "HẾT ĐƯỜNG — GAME OVER")
	_hud.set_status(msg)
	_result.show_endless_result(stats, ResultPopup.DEFAULT_COOLDOWN_SEC)
