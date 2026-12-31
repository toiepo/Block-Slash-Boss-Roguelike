class_name GameController
extends RefCounted

## Pure GDScript combat & turn orchestrator with auto-save, Boss turns, and victory-priority edge cases.

signal state_changed()
signal damage_dealt(dmg: int, breakdown: Dictionary, rows: Array[int], cols: Array[int])
signal boss_attacked(dmg: int, garbage_cells: Array[Vector2i])
signal boss_slammed(dmg: int, slam_origin: Vector2i, reason: String)
signal true_deadlock_triggered(root_piece: BlockPiece)
signal mid_turn_stuck_triggered(remaining_piece: BlockPiece)
signal match_ended(victory: bool, stats: Dictionary)

enum Phase { READY = 0, SLASHED = 1, PIECE_1_PLACED = 2, VICTORY = 3, DEFEAT = 4 }

const MAX_PLAYER_HP: int = 100

var rng := RandomNumberGenerator.new()
var board_state := BoardState.new()
var boss := BossController.new()
var save_manager := SaveManager.new()

var player_hp: int = MAX_PLAYER_HP
var combo_streak: int = 0
var max_combo: int = 0
var turn_count: int = 1
var total_damage_dealt: int = 0
var phase: int = Phase.READY

var root_piece: BlockPiece = null
var piece_a: BlockPiece = null
var piece_b: BlockPiece = null
var placed_a: bool = false
var placed_b: bool = false
var slash_context: Dictionary = {}
var turn_had_clear: bool = false
var soft_stuck: bool = false


func _init(p_save_manager: SaveManager = null) -> void:
	if p_save_manager != null: save_manager = p_save_manager
	rng.randomize(); slash_context = GridSeamSlasher.make_uncut_context()

func start_new_run(seed_val: int = -1, boss_config: Dictionary = {}) -> void:
	if seed_val >= 0: rng.seed = seed_val
	else: rng.randomize()
	save_manager.clear_save(); board_state.init_random(rng, 22, 29); boss.setup(boss_config)
	player_hp = MAX_PLAYER_HP; combo_streak = 0; max_combo = 0; turn_count = 1; total_damage_dealt = 0
	phase = Phase.READY; begin_turn(null, true)

func try_resume_run() -> bool:
	var data: Dictionary = save_manager.load_state()
	if data.is_empty(): return false
	var rp: int = int(data.get("phase", -1))
	if rp not in [Phase.READY, Phase.SLASHED, Phase.PIECE_1_PLACED]: return false
	var restored_root: BlockPiece = BlockPiece.from_dict(data["root_piece"])
	if restored_root.cells.is_empty(): return false
	board_state = BoardState.from_dict(data["board"]); boss.deserialize(data["boss"])
	player_hp = clampi(int(data["player_hp"]), 1, MAX_PLAYER_HP)
	combo_streak = maxi(0, int(data["combo_streak"])); max_combo = maxi(combo_streak, int(data.get("max_combo", combo_streak)))
	turn_count = maxi(1, int(data["turn_count"])); total_damage_dealt = maxi(0, int(data.get("total_damage_dealt", 0)))
	phase = rp; root_piece = restored_root
	piece_a = BlockPiece.from_dict(data["piece_a"]) if data.get("piece_a") is Dictionary else null
	piece_b = BlockPiece.from_dict(data["piece_b"]) if data.get("piece_b") is Dictionary else null
	placed_a = bool(data.get("placed_a", false)); placed_b = bool(data.get("placed_b", false))
	slash_context = data["slash_context"] if data.get("slash_context") is Dictionary else GridSeamSlasher.make_uncut_context()
	turn_had_clear = bool(data.get("turn_had_clear", false)); soft_stuck = bool(data.get("soft_stuck", false))
	if phase != Phase.READY and (piece_a == null or piece_b == null): return false
	state_changed.emit(); return true


func begin_turn(forced_piece: BlockPiece = null, guarantee_playable: bool = false) -> void:
	phase = Phase.READY; piece_a = null; piece_b = null; placed_a = false; placed_b = false
	turn_had_clear = false; soft_stuck = false
	slash_context = GridSeamSlasher.make_uncut_context()
	root_piece = forced_piece if forced_piece != null else _pick_piece(guarantee_playable)
	if forced_piece == null and guarantee_playable:
		if DeadlockSolver.is_true_deadlock(board_state, root_piece):
			board_state.clear_3x3(Bitboard64.find_densest_3x3(board_state.board))
			root_piece = _pick_piece(true)
		_save(); state_changed.emit(); return
	if DeadlockSolver.is_true_deadlock(board_state, root_piece):
		true_deadlock_triggered.emit(root_piece)
		_trigger_boss_slam("true_deadlock"); return
	_save(); state_changed.emit()


func apply_cut(pa: BlockPiece, pb: BlockPiece, ctx: Dictionary) -> void:
	if phase != Phase.READY or pa == null or pb == null: return
	piece_a = pa; piece_b = pb; placed_a = false; placed_b = false; slash_context = ctx
	soft_stuck = not DeadlockSolver.is_split_playable(board_state, pa, pb)
	phase = Phase.SLASHED; _save(); state_changed.emit()


func undo_cut() -> bool:
	if phase != Phase.SLASHED or placed_a or placed_b: return false
	phase = Phase.READY; piece_a = null; piece_b = null; soft_stuck = false
	slash_context = GridSeamSlasher.make_uncut_context()
	_save(); state_changed.emit(); return true


func place_piece(slot_id: int, gx: int, gy: int) -> bool:
	var piece: BlockPiece = _resolve_slot_piece(slot_id)
	if piece == null: return false
	var ctx: Dictionary = GridSeamSlasher.make_uncut_context() if slot_id == 0 else slash_context
	var res: Dictionary = board_state.place_piece(piece, gx, gy)
	if not bool(res["placed"]): return false
	var clear_count: int = int(res["clear_count"])
	if clear_count > 0:
		turn_had_clear = true; combo_streak += 1; max_combo = maxi(max_combo, combo_streak)
		var bd: Dictionary = DamageCalculator.calculate(res["cleared_cells"], clear_count, combo_streak, ctx)
		var dmg: int = int(bd["final_dmg"])
		total_damage_dealt += dmg; boss.apply_damage(dmg)
		damage_dealt.emit(dmg, bd, res["rows"], res["cols"])
	# Victory priority: ignore Mid-turn Stuck and Boss turn if Boss HP reached 0.
	if boss.is_defeated():
		phase = Phase.VICTORY; save_manager.clear_save()
		state_changed.emit(); match_ended.emit(true, get_stats()); return true
	if slot_id == 0:
		_advance_after_turn(); return true
	if slot_id == 1: placed_a = true
	else: placed_b = true
	soft_stuck = false
	if phase == Phase.SLASHED:
		phase = Phase.PIECE_1_PLACED
		var rem: BlockPiece = piece_b if slot_id == 1 else piece_a
		if not DeadlockSolver.can_finish_turn(board_state, rem):
			mid_turn_stuck_triggered.emit(rem); _trigger_boss_slam("mid_turn"); return true
		_save(); state_changed.emit()
	else:
		_advance_after_turn()
	return true


func get_stats() -> Dictionary:
	return {"turns": turn_count, "total_damage": total_damage_dealt, "max_combo": max_combo, "player_hp": player_hp, "boss_hp": boss.hp}

func serialize() -> Dictionary:
	return {
		"board": board_state.to_dict(), "boss": boss.serialize(),
		"player_hp": player_hp, "combo_streak": combo_streak, "max_combo": max_combo,
		"turn_count": turn_count, "total_damage_dealt": total_damage_dealt, "phase": phase,
		"root_piece": root_piece.to_dict() if root_piece != null else {},
		"piece_a": piece_a.to_dict() if piece_a != null else null, "piece_b": piece_b.to_dict() if piece_b != null else null,
		"placed_a": placed_a, "placed_b": placed_b,
		"slash_context": slash_context, "turn_had_clear": turn_had_clear, "soft_stuck": soft_stuck,
	}

func _advance_after_turn() -> void:
	if not turn_had_clear: combo_streak = 0
	var b_act: Dictionary = boss.tick_turn()
	var boss_acted: bool = bool(b_act["acted"])
	if boss_acted:
		var dmg: int = int(b_act["dmg"])
		player_hp = maxi(0, player_hp - dmg)
		var trash: Array[Vector2i] = board_state.spawn_garbage(rng, int(b_act["garbage_count"]))
		boss_attacked.emit(dmg, trash)
		if player_hp <= 0: _end_defeat(); return
	turn_count += 1; begin_turn(null, boss_acted)


func _trigger_boss_slam(reason: String) -> void:
	var dmg: int = boss.slam_dmg
	player_hp = maxi(0, player_hp - dmg); combo_streak = 0
	var origin: Vector2i = Bitboard64.find_densest_3x3(board_state.board)
	board_state.clear_3x3(origin)
	boss_slammed.emit(dmg, origin, reason)
	if player_hp <= 0: _end_defeat(); return
	turn_count += 1; begin_turn(null, true)

func _end_defeat() -> void:
	phase = Phase.DEFEAT; save_manager.clear_save()
	state_changed.emit(); match_ended.emit(false, get_stats())

func _pick_piece(guarantee_playable: bool) -> BlockPiece:
	var n: int = BlockTemplates.get_template_count()
	var scan_count: int = n if guarantee_playable else mini(5, n)
	var off: int = rng.randi_range(0, n - 1)
	var first_piece: BlockPiece = null; var fallback_playable: BlockPiece = null; var best_count: int = -1
	for i in range(scan_count):
		var cand: BlockPiece = BlockTemplates.build_piece((off + i) % n, rng)
		if first_piece == null: first_piece = cand
		var q: Dictionary = DeadlockSolver.evaluate_spawn_quality(board_state, cand)
		if bool(q["comfortable"]): return cand
		if bool(q["playable"]) and int(q["playable_count"]) > best_count:
			best_count = int(q["playable_count"]); fallback_playable = cand
	return fallback_playable if fallback_playable != null else first_piece


func _resolve_slot_piece(slot_id: int) -> BlockPiece:
	if slot_id == 0 and phase == Phase.READY: return root_piece
	if slot_id == 1 and phase in [Phase.SLASHED, Phase.PIECE_1_PLACED] and not placed_a: return piece_a
	if slot_id == 2 and phase in [Phase.SLASHED, Phase.PIECE_1_PLACED] and not placed_b: return piece_b
	return null


func _save() -> void:
	save_manager.save_state(serialize())
