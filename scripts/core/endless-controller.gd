class_name EndlessController
extends RefCounted

## Endless high-score mode orchestrator: empty start, Block Blast scoring, instant Game Over on deadlock.

signal state_changed()
signal points_scored(pts: int, breakdown: Dictionary, rows: Array[int], cols: Array[int])
signal combo_reset(previous_combo: int)
signal new_record_reached(new_best: int)
signal garbage_pressure_dropped(cells: Array[Vector2i])
signal game_over_triggered(reason: String, stats: Dictionary)

enum Phase { READY = 0, SLASHED = 1, PIECE_1_PLACED = 2, GAME_OVER = 3 }

const PRESSURE_START_TURN: int = 29
const PRESSURE_MISS_THRESHOLD: int = 5
const MAX_UNDO_CHARGES: int = 3

var rng := RandomNumberGenerator.new()
var board_state := BoardState.new()
var save_manager := SaveManager.new()
var active_constraints := CutConstraints.none()

var score: int = 0
var best_score: int = 0
var initial_best_score: int = 0
var new_record_announced: bool = false
var combo_streak: int = 0
var max_combo: int = 0
var turn_count: int = 1
var turns_without_clear: int = 0
var all_clear_count: int = 0
var phase: int = Phase.READY

var root_piece: BlockPiece = null
var piece_a: BlockPiece = null
var piece_b: BlockPiece = null
var placed_a: bool = false
var placed_b: bool = false
var slash_context: Dictionary = {}
var turn_had_clear: bool = false
var soft_stuck: bool = false
var undo_charges: int = MAX_UNDO_CHARGES
var bad_cut_pending: bool = false


func _init(p_save_manager: SaveManager = null) -> void:
	if p_save_manager != null: save_manager = p_save_manager
	rng.randomize(); slash_context = GridSeamSlasher.make_uncut_context()
func start_new_run(seed_val: int = -1) -> void:
	if seed_val >= 0: rng.seed = seed_val
	else: rng.randomize()
	save_manager.clear_endless_save()
	initial_best_score = int(save_manager.load_stats()["endless_best_score"])
	best_score = initial_best_score; new_record_announced = false
	score = 0; combo_streak = 0; max_combo = 0; turn_count = 1; turns_without_clear = 0; all_clear_count = 0
	undo_charges = MAX_UNDO_CHARGES; bad_cut_pending = false
	active_constraints = CutConstraints.none(); board_state.clear_all(); phase = Phase.READY; begin_turn()
func try_resume_run() -> bool:
	var data: Dictionary = save_manager.load_endless_state()
	if data.is_empty() or not EndlessSerializer.deserialize_run(self, data): return false
	state_changed.emit(); return true
func begin_turn(forced_piece: BlockPiece = null) -> void:
	phase = Phase.READY; piece_a = null; piece_b = null; placed_a = false; placed_b = false
	turn_had_clear = false; soft_stuck = false; bad_cut_pending = false; slash_context = GridSeamSlasher.make_uncut_context()
	if forced_piece != null:
		root_piece = forced_piece; active_constraints = CutConstraints.new(CutConstraints.AxisLock.NONE, RunSpawner.collect_steel_coords(forced_piece))
	else:
		var rolled: Dictionary = EndlessSpawner.pick_piece(board_state, rng, turn_count)
		root_piece = rolled["piece"]; active_constraints = rolled["constraints"]
	if DeadlockSolver.is_true_deadlock(board_state, root_piece, active_constraints):
		_end_game_over("true_deadlock"); return
	_save(); state_changed.emit()
func apply_cut(pa: BlockPiece, pb: BlockPiece, ctx: Dictionary) -> void:
	if phase != Phase.READY or pa == null or pb == null: return
	piece_a = pa; piece_b = pb; placed_a = false; placed_b = false; slash_context = ctx
	soft_stuck = not DeadlockSolver.is_split_playable(board_state, pa, pb)
	var both_stuck: bool = not DeadlockSolver.can_place_single(board_state.board, pa) and not DeadlockSolver.can_place_single(board_state.board, pb)
	bad_cut_pending = both_stuck
	phase = Phase.SLASHED
	if both_stuck and undo_charges <= 0:
		_end_game_over("bad_cut"); return
	_save(); state_changed.emit()
func can_undo_cut() -> bool: return phase == Phase.SLASHED and not placed_a and not placed_b and undo_charges > 0
func undo_cut() -> bool:
	if not can_undo_cut(): return false
	undo_charges -= 1; phase = Phase.READY; piece_a = null; piece_b = null; placed_a = false; placed_b = false
	soft_stuck = false; bad_cut_pending = false; slash_context = GridSeamSlasher.make_uncut_context()
	_save(); state_changed.emit(); return true
func forfeit_bad_cut() -> bool:
	if phase == Phase.SLASHED and (bad_cut_pending or soft_stuck): _end_game_over("bad_cut"); return true
	return false


func place_piece(slot_id: int, gx: int, gy: int) -> bool:
	var piece: BlockPiece = _resolve_slot_piece(slot_id)
	if piece == null:
		return false
	var ctx: Dictionary = GridSeamSlasher.make_uncut_context() if slot_id == 0 else slash_context
	var res: Dictionary = board_state.place_piece(piece, gx, gy)
	if not bool(res["placed"]):
		return false

	var place_pts: int = EndlessScoreCalculator.calculate_placement_points(piece.cells.size())
	_add_score(place_pts)
	var cc: int = int(res["clear_count"])
	if cc > 0:
		turn_had_clear = true
		combo_streak += 1
		max_combo = maxi(max_combo, combo_streak)
		turns_without_clear = 0
		var is_all_clear: bool = (board_state.board == 0)
		if is_all_clear:
			all_clear_count += 1
		var bd: Dictionary = EndlessScoreCalculator.calculate_clear(res["cleared_cells"], cc, combo_streak, ctx, is_all_clear)
		bd["bomb_origins"] = res["bomb_origins"]
		bd["clear_mask"] = int(res["clear_mask"])
		bd["cleared_cells"] = res["cleared_cells"]
		bd["was_uncut"] = bool(ctx.get("was_uncut", false))
		bd["equal_sizes"] = bool(ctx.get("equal_sizes", false))
		bd["combo_streak"] = combo_streak
		bd["clear_count"] = cc
		var clr_pts: int = int(bd["total_clear_points"])
		_add_score(clr_pts)
		points_scored.emit(place_pts + clr_pts, bd, res["rows"], res["cols"])

	if slot_id == 0:
		_advance_after_turn()
		return true
	if slot_id == 1: placed_a = true
	else: placed_b = true
	soft_stuck = false
	bad_cut_pending = false
	if phase == Phase.SLASHED:
		phase = Phase.PIECE_1_PLACED
		var rem: BlockPiece = piece_b if slot_id == 1 else piece_a
		if not DeadlockSolver.can_finish_turn(board_state, rem):
			_end_game_over("mid_turn")
			return true
		_save()
		state_changed.emit()
	else:
		_advance_after_turn()
	return true


func get_stats() -> Dictionary:
	return {"score": score, "best_score": maxi(best_score, score), "is_new_record": score > initial_best_score and score > 0, "turns": turn_count, "max_combo": max_combo, "all_clears": all_clear_count}
func serialize() -> Dictionary: return EndlessSerializer.serialize_run(self)
func _add_score(delta: int) -> void:
	if delta <= 0: return
	score += delta
	if score > best_score:
		best_score = score
		if not new_record_announced and score > initial_best_score: new_record_announced = true; new_record_reached.emit(best_score)
func _advance_after_turn() -> void:
	if not turn_had_clear:
		var prev_combo: int = combo_streak; combo_streak = 0; turns_without_clear += 1
		if prev_combo > 0: combo_reset.emit(prev_combo)
	if turn_count >= PRESSURE_START_TURN and turns_without_clear >= PRESSURE_MISS_THRESHOLD:
		var dropped: Array[Vector2i] = board_state.spawn_garbage(rng, 1)
		turns_without_clear = 0; garbage_pressure_dropped.emit(dropped)
	turn_count += 1; begin_turn()
func _end_game_over(reason: String) -> void:
	phase = Phase.GAME_OVER
	var rec: Dictionary = save_manager.record_endless_result(score, max_combo)
	best_score = int(rec["best_score"]); save_manager.clear_endless_save()
	var stats: Dictionary = get_stats()
	stats["is_new_record"] = bool(rec["is_new_record"]); stats["best_score"] = best_score
	state_changed.emit(); game_over_triggered.emit(reason, stats)
func _resolve_slot_piece(slot_id: int) -> BlockPiece:
	if slot_id == 0 and phase == Phase.READY: return root_piece
	if slot_id == 1 and phase in [Phase.SLASHED, Phase.PIECE_1_PLACED] and not placed_a: return piece_a
	if slot_id == 2 and phase in [Phase.SLASHED, Phase.PIECE_1_PLACED] and not placed_b: return piece_b
	return null
func _save() -> void: save_manager.save_endless_state(serialize())
