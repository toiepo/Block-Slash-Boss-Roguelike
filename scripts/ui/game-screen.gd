class_name GameScreen
extends Control

## Thin portrait UI binder connecting HudView, BoardView, CuttingBoardView, ResultPopup, and SFX to GameController.

@onready var hud_view: HudView = %TopHud
@onready var board_view: BoardView = %BoardView
@onready var cutting_board: CuttingBoardView = %CuttingBoardView
@onready var undo_cut_button: Button = %UndoCutButton
@onready var whole_block_button: Button = %WholeBlockButton
@onready var drag_controller: DragDropController = %DragDropController
@onready var result_popup: ResultPopup = %ResultPopup
@onready var sfx: ProceduralSfx = %ProceduralSfx

var controller := GameController.new()
var _undo_pulse_tween: Tween = null


func _ready() -> void:
	drag_controller.board_view = board_view
	sfx.set_muted(controller.save_manager.load_muted())
	hud_view.set_muted(sfx.is_muted())

	hud_view.mute_toggled.connect(_on_mute_toggled)
	hud_view.restart_requested.connect(_on_restart_requested)
	result_popup.play_again_requested.connect(_on_restart_requested)
	cutting_board.cut_completed.connect(_on_cut_completed)
	cutting_board.piece_drag_started.connect(_on_piece_drag_started)
	drag_controller.piece_dropped.connect(_on_piece_dropped)
	drag_controller.drag_cancelled.connect(_on_drag_cancelled)
	undo_cut_button.pressed.connect(_on_undo_cut_pressed)
	whole_block_button.button_down.connect(_on_whole_block_button_down)

	controller.state_changed.connect(_sync_all_views)
	controller.damage_dealt.connect(_on_damage_dealt)
	controller.boss_attacked.connect(_on_boss_attacked)
	controller.boss_slammed.connect(_on_boss_slammed)
	controller.match_ended.connect(_on_match_ended)

	if not controller.try_resume_run():
		controller.start_new_run()


func _sync_all_views() -> void:
	board_view.set_board_state(controller.board_state)
	hud_view.update_state(controller)
	_sync_cutting_board()
	_update_action_buttons()


func _sync_cutting_board() -> void:
	if controller.phase == GameController.Phase.READY:
		if cutting_board.mode != CuttingBoardView.Mode.WHOLE or cutting_board.root_piece != controller.root_piece:
			cutting_board.set_root_piece(controller.root_piece)
	elif controller.phase in [GameController.Phase.SLASHED, GameController.Phase.PIECE_1_PLACED]:
		cutting_board.root_piece = controller.root_piece
		cutting_board.piece_a = controller.piece_a
		cutting_board.piece_b = controller.piece_b
		cutting_board.placed_a = controller.placed_a
		cutting_board.placed_b = controller.placed_b
		cutting_board.mode = CuttingBoardView.Mode.SPLIT
		cutting_board.set_soft_stuck(controller.soft_stuck)
		cutting_board.queue_redraw()


func _update_action_buttons() -> void:
	var can_undo: bool = (controller.phase == GameController.Phase.SLASHED)
	undo_cut_button.disabled = not can_undo
	var can_whole: bool = (
		controller.phase == GameController.Phase.READY
		and DeadlockSolver.can_place_single(controller.board_state.board, controller.root_piece)
	)
	whole_block_button.disabled = not can_whole
	if _undo_pulse_tween != null and _undo_pulse_tween.is_valid():
		_undo_pulse_tween.kill()
		undo_cut_button.modulate = Color.WHITE
	if can_undo and controller.soft_stuck:
		_undo_pulse_tween = create_tween().set_loops()
		_undo_pulse_tween.tween_property(undo_cut_button, "modulate", Color(1.0, 0.85, 0.2), 0.35)
		_undo_pulse_tween.tween_property(undo_cut_button, "modulate", Color.WHITE, 0.35)


func _on_cut_completed(pa: BlockPiece, pb: BlockPiece, ctx: Dictionary) -> void:
	sfx.play_slash_snap()
	controller.apply_cut(pa, pb, ctx)
	hud_view.set_status("Cắt sai — Bấm Hủy cắt!" if controller.soft_stuck else "Thả cả 2 mảnh lên bàn 8x8")


func _on_undo_cut_pressed() -> void:
	if controller.undo_cut():
		hud_view.set_status("Đã ghép lại khối — Chọn đường cắt mới")


func _on_whole_block_button_down() -> void:
	if controller.phase != GameController.Phase.READY or controller.root_piece == null or drag_controller.is_busy():
		return
	if not DeadlockSolver.can_place_single(controller.board_state.board, controller.root_piece):
		return
	cutting_board.set_hidden_slot(0)
	drag_controller.start_drag(
		0, controller.root_piece, get_global_mouse_position(),
		cutting_board.get_whole_origin_global(), GridSeamSlasher.make_uncut_context(), controller.combo_streak
	)


func _on_piece_drag_started(slot_id: int, piece: BlockPiece, ptr_global: Vector2, origin_global: Vector2) -> void:
	if drag_controller.is_busy() or controller.phase not in [GameController.Phase.SLASHED, GameController.Phase.PIECE_1_PLACED]:
		cutting_board.set_hidden_slot(-1)
		return
	drag_controller.start_drag(slot_id, piece, ptr_global, origin_global, controller.slash_context, controller.combo_streak)


func _on_drag_cancelled(_slot_id: int) -> void:
	cutting_board.set_hidden_slot(-1)


func _on_piece_dropped(slot_id: int, _piece: BlockPiece, gx: int, gy: int) -> void:
	if controller.place_piece(slot_id, gx, gy):
		sfx.play_place_piece()
	cutting_board.set_hidden_slot(-1)


func _on_damage_dealt(dmg: int, _breakdown: Dictionary, rows: Array[int], cols: Array[int]) -> void:
	sfx.play_line_clear(controller.combo_streak)
	board_view.flash_cleared_lines(rows, cols)
	hud_view.set_status("+%d DMG!" % dmg)


func _on_boss_attacked(dmg: int, garbage_cells: Array[Vector2i]) -> void:
	sfx.play_boss_hit()
	hud_view.play_player_hit_feedback()
	hud_view.set_status("Boss đập -%d HP (+%d đá rác)!" % [dmg, garbage_cells.size()])


func _on_boss_slammed(dmg: int, slam_origin: Vector2i, reason: String) -> void:
	sfx.play_boss_hit()
	hud_view.play_player_hit_feedback()
	board_view.flash_3x3_slam(slam_origin)
	var label := "KẸT MẢNH 2" if reason == "mid_turn" else "TRUE DEADLOCK"
	hud_view.set_status("%s! Boss đập bàn -%d HP" % [label, dmg])


func _on_match_ended(victory: bool, stats: Dictionary) -> void:
	if victory:
		sfx.play_victory()
	else:
		sfx.play_defeat()
	result_popup.show_result(victory, stats, ResultPopup.DEFAULT_COOLDOWN_SEC)


func _on_mute_toggled(muted: bool) -> void:
	sfx.set_muted(muted)
	controller.save_manager.save_muted(muted)


func _on_restart_requested() -> void:
	result_popup.hide_popup()
	controller.start_new_run()
	hud_view.set_status("Vuốt cắt khối thành 2 mảnh")
