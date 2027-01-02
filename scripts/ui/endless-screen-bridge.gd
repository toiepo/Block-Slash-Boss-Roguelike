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
var _last_drop_origin := Vector2i(3, 3)
var _last_drop_cleared: bool = false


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
	controller.combo_reset.connect(_on_combo_reset)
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
	_hud.set_status("Swipe from edge to slash!")


func _sync_views() -> void:
	_board.set_board_state(controller.board_state); _board.set_endless_combo(controller.combo_streak)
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
		_forfeit_btn.text = "Forfeit"
	_cutting.set_can_drag_whole(controller.phase == EndlessController.Phase.READY)


func _on_cut_completed(pa: BlockPiece, pb: BlockPiece, ctx: Dictionary) -> void:
	_sfx.play_slash_snap(); _haptics.vibrate_slash()
	_fx.trigger_hit_stop(0.030)
	var pts: Array[Vector2] = _cutting.get_last_slash_global()
	var c := _cutting.global_position + _cutting.size * 0.5
	var p0: Vector2 = pts[0] if pts.size() >= 2 else c - Vector2(120, 0)
	var p1: Vector2 = pts[1] if pts.size() >= 2 else c + Vector2(120, 0)
	_fx.spawn_slash_glow(p0, p1, EndlessSkinConfig.get_skin(_skin_id)["slash_color"])
	controller.apply_cut(pa, pb, ctx)
	if controller.phase == EndlessController.Phase.SLASHED:
		_hud.set_status("BAD CUT — USE UNDO!" if controller.bad_cut_pending else ("Warning: split won't fit!" if controller.soft_stuck else "Place both pieces on the board"))


func _on_piece_drag_started(slot_id: int, piece: BlockPiece, ptr_global: Vector2, origin_global: Vector2) -> void:
	if _drag.is_busy(): _cutting.set_hidden_slot(-1); return
	if slot_id == 0:
		if controller.phase != EndlessController.Phase.READY: _cutting.set_hidden_slot(-1); return
		_drag.start_drag(0, piece, ptr_global, origin_global, GridSeamSlasher.make_uncut_context(), controller.combo_streak); return
	if controller.phase not in [EndlessController.Phase.SLASHED, EndlessController.Phase.PIECE_1_PLACED]: _cutting.set_hidden_slot(-1); return
	_drag.start_drag(slot_id, piece, ptr_global, origin_global, controller.slash_context, controller.combo_streak)


func _on_piece_dropped(slot_id: int, piece: BlockPiece, gx: int, gy: int) -> void:
	_last_drop_origin = Vector2i(gx + int(piece.width / 2), gy + int(piece.height / 2))
	_last_drop_cleared = false
	if controller.place_piece(slot_id, gx, gy):
		var is_uncut: bool = (slot_id == 0)
		_sfx.play_place_piece(is_uncut or slot_id == 2); _haptics.vibrate_place()
		_board.play_place_bounce(piece, gx, gy, is_uncut)
		_fx.play_placement_fx(_board, piece, gx, gy, is_uncut, not _last_drop_cleared, _skin_id)
	_cutting.set_hidden_slot(-1)


func _on_points_scored(pts: int, bd: Dictionary, rows: Array[int], cols: Array[int]) -> void:
	_last_drop_cleared = true
	_sfx.play_endless_line_clear(controller.combo_streak)
	_haptics.vibrate_line_clear(rows.size() + cols.size(), controller.combo_streak)
	_board.flash_cleared_lines(rows, cols)
	var gr: Rect2 = _board.get_grid_rect(); var grid_g := Rect2(_board.global_position + gr.position, gr.size)
	var is_ac: bool = bool(bd.get("is_all_clear", false)); var cc: int = rows.size() + cols.size()
	_fx.show_combo_stage(grid_g, controller.combo_streak, cc, _skin_id)
	_fx.play_endless_clear_fx(_board, _hud, pts, bd, rows, cols, _skin_id, _last_drop_origin)
	if is_ac: _fx.play_all_clear_fx(grid_g, _skin_id)
	if controller.combo_streak >= 10: EndlessFxHelper.spawn_combo_sparks(_fx, _hud.get_combo_center_global(), _skin_id)
	var bombs: Array = bd.get("bomb_origins", [])
	if not bombs.is_empty(): _fx.play_bomb_explosion(_board, bombs, _skin_id, _sfx, _haptics)
	_hud.set_status("ALL CLEAR! +%s" % EndlessScoreCalculator.format_score(pts) if is_ac else "+%s pts!" % EndlessScoreCalculator.format_score(pts))


func _on_combo_reset(previous_combo: int) -> void:
	if previous_combo >= 4: _sfx.play_combo_reset()


func _on_new_record(new_best: int) -> void:
	_sfx.play_victory(); _hud.trigger_new_record_feedback()
	_fx.spawn_new_record_burst(_hud.get_score_center_global())
	_hud.set_status("★ NEW BEST: %s!" % EndlessScoreCalculator.format_score(new_best))


func _on_garbage_pressure(_cells: Array[Vector2i]) -> void:
	_sfx.play_boss_hit(); _haptics.vibrate_boss_hit()
	_hud.set_status("5 turns without clear — +1 Garbage!")


func _on_undo_pressed() -> void:
	if controller.undo_cut():
		_sfx.play_slash_snap()
		_hud.set_status("Undid cut (%d left)" % controller.undo_charges)


func _on_forfeit_pressed() -> void:
	controller.forfeit_bad_cut()


func _on_game_over(reason: String, stats: Dictionary) -> void:
	_sfx.play_defeat(); _haptics.vibrate_boss_hit()
	var msg := "BAD CUT — GAME OVER" if reason == "bad_cut" else ("MID-TURN STUCK — GAME OVER" if reason == "mid_turn" else "NO MOVES LEFT — GAME OVER")
	_hud.set_status(msg)
	_result.show_endless_result(stats, ResultPopup.DEFAULT_COOLDOWN_SEC)
