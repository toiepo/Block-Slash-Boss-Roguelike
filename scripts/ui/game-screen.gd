class_name GameScreen
extends Control

## Main portrait screen controller wiring HUD placeholders, BoardView, CuttingBoardView, and DragDropController.

signal true_deadlock_triggered(root_piece: BlockPiece)
signal mid_turn_stuck_triggered(remaining_piece: BlockPiece)
signal damage_dealt(dmg: int, breakdown: Dictionary)
signal turn_completed(had_clear: bool)

const BOSS_SLAM_DMG: int = 20
const MAX_PLAYER_HP: int = 100
const MAX_BOSS_HP: int = 300

@onready var boss_hp_bar: ProgressBar = %BossHpBar
@onready var boss_hp_label: Label = %BossHpLabel
@onready var boss_intent_label: Label = %BossIntentLabel
@onready var player_hp_bar: ProgressBar = %PlayerHpBar
@onready var player_hp_label: Label = %PlayerHpLabel
@onready var combo_label: Label = %ComboLabel
@onready var status_label: Label = %StatusLabel
@onready var board_view: BoardView = %BoardView
@onready var cutting_board: CuttingBoardView = %CuttingBoardView
@onready var undo_cut_button: Button = %UndoCutButton
@onready var whole_block_button: Button = %WholeBlockButton
@onready var drag_controller: DragDropController = %DragDropController

var rng := RandomNumberGenerator.new()
var board_state := BoardState.new()
var player_hp: int = MAX_PLAYER_HP
var boss_hp: int = MAX_BOSS_HP
var boss_turns_left: int = 3
var combo_streak: int = 0

var current_root_piece: BlockPiece = null
var current_slash_context: Dictionary = {}
var turn_placed_count: int = 0
var turn_had_clear: bool = false
var _soft_stuck: bool = false
var _undo_pulse_tween: Tween = null


func _ready() -> void:
	rng.randomize()
	drag_controller.board_view = board_view
	cutting_board.cut_completed.connect(_on_cut_completed)
	cutting_board.piece_drag_started.connect(_on_piece_drag_started)
	drag_controller.piece_dropped.connect(_on_piece_dropped)
	drag_controller.drag_cancelled.connect(_on_drag_cancelled)
	undo_cut_button.pressed.connect(_on_undo_cut_pressed)
	whole_block_button.button_down.connect(_on_whole_block_button_down)
	start_sandbox_match()


func start_sandbox_match(seed_val: int = -1) -> void:
	if seed_val >= 0: rng.seed = seed_val
	player_hp = MAX_PLAYER_HP; boss_hp = MAX_BOSS_HP; boss_turns_left = 3; combo_streak = 0
	board_state.init_random(rng, 22, 29); board_view.set_board_state(board_state)
	_refresh_hud(); begin_turn()


func begin_turn(forced_piece: BlockPiece = null) -> void:
	turn_placed_count = 0; turn_had_clear = false; _soft_stuck = false
	current_slash_context = GridSeamSlasher.make_uncut_context()
	current_root_piece = forced_piece if forced_piece != null else BlockTemplates.roll_random_piece(rng)
	cutting_board.set_root_piece(current_root_piece)
	_update_action_buttons(); _refresh_hud()

	# Check True Deadlock exactly once at turn start (never in _process or drag).
	if DeadlockSolver.is_true_deadlock(board_state, current_root_piece):
		true_deadlock_triggered.emit(current_root_piece)
		_apply_boss_slam("TRUE DEADLOCK! Boss đập bàn -%d HP" % BOSS_SLAM_DMG)


func _on_cut_completed(piece_a: BlockPiece, piece_b: BlockPiece, slash_context: Dictionary) -> void:
	current_slash_context = slash_context
	_soft_stuck = not DeadlockSolver.is_split_playable(board_state, piece_a, piece_b)
	cutting_board.set_soft_stuck(_soft_stuck)
	status_label.text = "Cắt sai — Bấm Hủy cắt!" if _soft_stuck else "Thả cả 2 mảnh lên bàn 8x8"
	_update_action_buttons()


func _on_undo_cut_pressed() -> void:
	if turn_placed_count > 0 or cutting_board.mode != CuttingBoardView.Mode.SPLIT:
		return
	_soft_stuck = false
	current_slash_context = GridSeamSlasher.make_uncut_context()
	cutting_board.undo_to_whole()
	status_label.text = "Đã ghép lại khối — Chọn đường cắt mới"
	_update_action_buttons()


func _on_whole_block_button_down() -> void:
	if cutting_board.mode != CuttingBoardView.Mode.WHOLE or current_root_piece == null or drag_controller.is_busy():
		return
	if not DeadlockSolver.can_place_single(board_state.board, current_root_piece):
		return
	cutting_board.set_hidden_slot(0)
	var ptr: Vector2 = get_global_mouse_position()
	drag_controller.start_drag(0, current_root_piece, ptr, cutting_board.get_whole_origin_global(), GridSeamSlasher.make_uncut_context(), combo_streak)


func _on_piece_drag_started(slot_id: int, piece: BlockPiece, ptr_global: Vector2, origin_global: Vector2) -> void:
	if drag_controller.is_busy():
		cutting_board.set_hidden_slot(-1)
		return
	drag_controller.start_drag(slot_id, piece, ptr_global, origin_global, current_slash_context, combo_streak)


func _on_drag_cancelled(_slot_id: int) -> void:
	cutting_board.set_hidden_slot(-1)


func _on_piece_dropped(slot_id: int, piece: BlockPiece, gx: int, gy: int) -> void:
	var ctx: Dictionary = GridSeamSlasher.make_uncut_context() if slot_id == 0 else current_slash_context
	var place_res: Dictionary = board_state.place_piece(piece, gx, gy)
	if not bool(place_res["placed"]):
		cutting_board.set_hidden_slot(-1)
		return

	var clear_count: int = int(place_res["clear_count"])
	if clear_count > 0:
		turn_had_clear = true
		combo_streak += 1
		var breakdown: Dictionary = DamageCalculator.calculate(place_res["cleared_cells"], clear_count, combo_streak, ctx)
		var dmg: int = int(breakdown["final_dmg"])
		boss_hp = maxi(0, boss_hp - dmg)
		board_view.flash_cleared_lines(place_res["rows"], place_res["cols"])
		status_label.text = "+%d DMG!" % dmg
		damage_dealt.emit(dmg, breakdown)

	board_view.queue_redraw()
	if slot_id == 0:
		_finish_turn()
		return

	cutting_board.mark_slot_placed(slot_id)
	turn_placed_count += 1
	_soft_stuck = false
	cutting_board.set_soft_stuck(false)
	_update_action_buttons()
	_refresh_hud()

	if turn_placed_count == 1:
		# No Undo Piece 1: lock placement and check if Piece 2 can still fit.
		var remaining: BlockPiece = cutting_board.piece_b if slot_id == 1 else cutting_board.piece_a
		if not DeadlockSolver.can_finish_turn(board_state, remaining):
			mid_turn_stuck_triggered.emit(remaining)
			_apply_boss_slam("KẸT MẢNH 2! Boss đập bàn -%d HP" % BOSS_SLAM_DMG)
	elif turn_placed_count >= 2:
		_finish_turn()


func _finish_turn() -> void:
	if not turn_had_clear:
		combo_streak = 0
	boss_turns_left = boss_turns_left - 1 if boss_turns_left > 1 else 3
	turn_completed.emit(turn_had_clear)
	begin_turn()


func _apply_boss_slam(msg: String) -> void:
	player_hp = maxi(0, player_hp - BOSS_SLAM_DMG)
	combo_streak = 0
	var origin: Vector2i = Bitboard64.find_densest_3x3(board_state.board)
	board_state.clear_3x3(origin)
	board_view.flash_3x3_slam(origin)
	status_label.text = msg
	_refresh_hud()
	begin_turn()


func _update_action_buttons() -> void:
	var can_undo: bool = (cutting_board.mode == CuttingBoardView.Mode.SPLIT and turn_placed_count == 0)
	undo_cut_button.disabled = not can_undo
	var can_whole: bool = (cutting_board.mode == CuttingBoardView.Mode.WHOLE and DeadlockSolver.can_place_single(board_state.board, current_root_piece))
	whole_block_button.disabled = not can_whole
	if _undo_pulse_tween != null and _undo_pulse_tween.is_valid():
		_undo_pulse_tween.kill()
		undo_cut_button.modulate = Color.WHITE
	if can_undo and _soft_stuck:
		_undo_pulse_tween = create_tween().set_loops()
		_undo_pulse_tween.tween_property(undo_cut_button, "modulate", Color(1.0, 0.85, 0.2), 0.35)
		_undo_pulse_tween.tween_property(undo_cut_button, "modulate", Color.WHITE, 0.35)


func _refresh_hud() -> void:
	boss_hp_bar.max_value = MAX_BOSS_HP; boss_hp_bar.value = boss_hp
	boss_hp_label.text = "BOSS  %d / %d" % [boss_hp, MAX_BOSS_HP]
	boss_intent_label.text = "Đòn kế: %d lượt" % boss_turns_left
	player_hp_bar.max_value = MAX_PLAYER_HP; player_hp_bar.value = player_hp
	player_hp_label.text = "HP  %d / %d" % [player_hp, MAX_PLAYER_HP]
	combo_label.text = "COMBO x%d" % combo_streak if combo_streak > 0 else "COMBO -"
