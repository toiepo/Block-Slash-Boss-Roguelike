class_name GameScreen
extends Control

## Thin portrait UI binder connecting HudView, BoardView, CuttingBoardView, RelicDraftPopup, ResultPopup, and SFX.

@onready var hud_view: HudView = %TopHud
@onready var board_view: BoardView = %BoardView
@onready var cutting_board: CuttingBoardView = %CuttingBoardView
@onready var undo_cut_button: Button = %UndoCutButton
@onready var sacrifice_button: Button = %SacrificeButton
@onready var drag_controller: DragDropController = %DragDropController
@onready var relic_draft_popup: RelicDraftPopup = %RelicDraftPopup
@onready var result_popup: ResultPopup = %ResultPopup
@onready var sfx: ProceduralSfx = %ProceduralSfx

var controller := GameController.new()
var _undo_pulse_tween: Tween = null


func _ready() -> void:
	drag_controller.board_view = board_view
	drag_controller.relic_manager = controller.relic_manager
	sfx.set_muted(controller.save_manager.load_muted())
	hud_view.set_muted(sfx.is_muted())

	hud_view.mute_toggled.connect(_on_mute_toggled)
	hud_view.restart_requested.connect(_on_restart_requested)
	result_popup.play_again_requested.connect(_on_restart_requested)
	relic_draft_popup.relic_selected.connect(_on_relic_selected)
	cutting_board.cut_completed.connect(_on_cut_completed)
	cutting_board.piece_drag_started.connect(_on_piece_drag_started)
	cutting_board.piece_discard_requested.connect(_on_piece_discard_requested)
	drag_controller.piece_dropped.connect(_on_piece_dropped)
	drag_controller.drag_cancelled.connect(_on_drag_cancelled)
	undo_cut_button.pressed.connect(_on_undo_cut_pressed)
	sacrifice_button.pressed.connect(_on_sacrifice_button_pressed)

	controller.state_changed.connect(_sync_all_views)
	controller.damage_dealt.connect(_on_damage_dealt)
	controller.boss_attacked.connect(_on_boss_attacked)
	controller.boss_slammed.connect(_on_boss_slammed)
	controller.relic_draft_ready.connect(_on_relic_draft_ready)
	controller.piece_discarded.connect(_on_piece_discarded)
	controller.match_ended.connect(_on_match_ended)

	if not controller.try_resume_run():
		controller.start_new_run()
	elif controller.phase == GameController.Phase.RELIC_DRAFT:
		relic_draft_popup.show_draft(controller.pending_draft_options, controller.floor_index + 1)


func _sync_all_views() -> void:
	drag_controller.relic_manager = controller.relic_manager
	board_view.set_board_state(controller.board_state)
	hud_view.update_state(controller)
	_sync_cutting_board()
	_update_action_buttons()


func _sync_cutting_board() -> void:
	cutting_board.set_constraints(controller.active_constraints)
	if controller.phase == GameController.Phase.READY:
		cutting_board.set_discard_mode(false)
		if cutting_board.mode != CuttingBoardView.Mode.WHOLE or cutting_board.root_piece != controller.root_piece:
			cutting_board.set_root_piece(controller.root_piece)
	elif controller.phase in [GameController.Phase.SLASHED, GameController.Phase.PIECE_1_PLACED]:
		cutting_board.root_piece = controller.root_piece
		cutting_board.piece_a = controller.piece_a; cutting_board.piece_b = controller.piece_b
		cutting_board.placed_a = controller.placed_a; cutting_board.placed_b = controller.placed_b
		cutting_board.mode = CuttingBoardView.Mode.SPLIT
		cutting_board.set_soft_stuck(controller.soft_stuck)
		cutting_board.queue_redraw()


func _update_action_buttons() -> void:
	var can_undo: bool = (controller.phase == GameController.Phase.SLASHED)
	undo_cut_button.visible = can_undo
	undo_cut_button.disabled = not can_undo
	var can_sac: bool = controller.relic_manager.can_use_sacrifice() and controller.phase in [GameController.Phase.SLASHED, GameController.Phase.PIECE_1_PLACED]
	sacrifice_button.visible = can_sac
	sacrifice_button.disabled = not can_sac
	var can_whole: bool = (controller.phase == GameController.Phase.READY and DeadlockSolver.can_place_single(controller.board_state.board, controller.root_piece))
	cutting_board.set_can_drag_whole(can_whole)
	if _undo_pulse_tween != null and _undo_pulse_tween.is_valid():
		_undo_pulse_tween.kill()
		undo_cut_button.modulate = Color.WHITE
	if can_undo and controller.soft_stuck:
		_undo_pulse_tween = create_tween().set_loops()
		_undo_pulse_tween.tween_property(undo_cut_button, "modulate", Color(1.0, 0.85, 0.2), 0.35)
		_undo_pulse_tween.tween_property(undo_cut_button, "modulate", Color.WHITE, 0.35)


func _on_cut_completed(pa: BlockPiece, pb: BlockPiece, ctx: Dictionary) -> void:
	sfx.play_slash_snap(); controller.apply_cut(pa, pb, ctx)
	hud_view.set_status("Cắt sai — Bấm ↩!" if controller.soft_stuck else "Thả cả 2 mảnh lên bàn 8x8")


func _on_undo_cut_pressed() -> void:
	cutting_board.set_discard_mode(false)
	if controller.undo_cut():
		hud_view.set_status("Đã ghép lại khối — Chọn đường cắt mới")


func _on_sacrifice_button_pressed() -> void:
	if not controller.relic_manager.can_use_sacrifice():
		return
	cutting_board.set_discard_mode(not cutting_board.discard_mode)


func _on_piece_discard_requested(slot_id: int) -> void:
	if controller.discard_piece(slot_id):
		sfx.play_slash_snap()


func _on_piece_discarded(_slot_id: int) -> void:
	cutting_board.set_discard_mode(false)
	hud_view.set_status("Đã hi sinh 1 mảnh (1 lần/tầng)")


func _on_piece_drag_started(slot_id: int, piece: BlockPiece, ptr_global: Vector2, origin_global: Vector2) -> void:
	if drag_controller.is_busy(): cutting_board.set_hidden_slot(-1); return
	if slot_id == 0:
		if controller.phase != GameController.Phase.READY: cutting_board.set_hidden_slot(-1); return
		drag_controller.start_drag(0, piece, ptr_global, origin_global, GridSeamSlasher.make_uncut_context(), controller.combo_streak)
		return
	if controller.phase not in [GameController.Phase.SLASHED, GameController.Phase.PIECE_1_PLACED]:
		cutting_board.set_hidden_slot(-1); return
	drag_controller.start_drag(slot_id, piece, ptr_global, origin_global, controller.slash_context, controller.combo_streak)


func _on_drag_cancelled(_slot_id: int) -> void: cutting_board.set_hidden_slot(-1)

func _on_piece_dropped(slot_id: int, _piece: BlockPiece, gx: int, gy: int) -> void:
	if controller.place_piece(slot_id, gx, gy): sfx.play_place_piece()
	cutting_board.set_hidden_slot(-1)

func _on_damage_dealt(dmg: int, _bd: Dictionary, rows: Array[int], cols: Array[int]) -> void:
	sfx.play_line_clear(controller.combo_streak); board_view.flash_cleared_lines(rows, cols)
	hud_view.set_status("+%d DMG!" % dmg)

func _on_boss_attacked(dmg: int, garbage_cells: Array[Vector2i], locked_axis: int) -> void:
	sfx.play_boss_hit(); hud_view.play_player_hit_feedback()
	if locked_axis != CutConstraints.AxisLock.NONE:
		var ax := "dọc" if locked_axis == CutConstraints.AxisLock.VERTICAL else "ngang"
		hud_view.set_status("Boss -%d HP & khóa cắt %s!" % [dmg, ax])
	else:
		hud_view.set_status("Boss -%d HP (+%d đá rác)!" % [dmg, garbage_cells.size()])

func _on_boss_slammed(dmg: int, slam_origin: Vector2i, reason: String) -> void:
	sfx.play_boss_hit(); hud_view.play_player_hit_feedback(); board_view.flash_3x3_slam(slam_origin)
	hud_view.set_status("%s! Boss đập bàn -%d HP" % ["KẸT MẢNH 2" if reason == "mid_turn" else "TRUE DEADLOCK", dmg])

func _on_relic_draft_ready(options: Array[String], floor_cleared: int) -> void:
	sfx.play_victory(); relic_draft_popup.show_draft(options, floor_cleared)

func _on_relic_selected(relic_id: String) -> void:
	if controller.select_draft_relic(relic_id):
		hud_view.set_status("Tầng %d/%d — %s" % [controller.floor_index + 1, BossDatabase.FLOOR_COUNT, controller.boss.boss_name])

func _on_match_ended(victory: bool, stats: Dictionary) -> void:
	if victory: sfx.play_victory()
	else: sfx.play_defeat()
	result_popup.show_result(victory, stats, ResultPopup.DEFAULT_COOLDOWN_SEC)

func _on_mute_toggled(muted: bool) -> void:
	sfx.set_muted(muted); controller.save_manager.save_muted(muted)

func _on_restart_requested() -> void:
	relic_draft_popup.hide_popup(); result_popup.hide_popup()
	controller.start_new_run(); hud_view.set_status("Vuốt cắt khối thành 2 mảnh")
