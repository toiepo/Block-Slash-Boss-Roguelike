class_name GameController
extends RefCounted

## Full 3-floor Boss Roguelike Run orchestrator (v0.2a) with Relics, Shield/Heal, CutConstraints, and Save v2.

signal state_changed()
signal damage_dealt(dmg: int, breakdown: Dictionary, rows: Array[int], cols: Array[int])
signal boss_attacked(dmg: int, garbage_cells: Array[Vector2i], locked_axis: int)
signal boss_slammed(dmg: int, slam_origin: Vector2i, reason: String)
signal true_deadlock_triggered(root_piece: BlockPiece)
signal mid_turn_stuck_triggered(remaining_piece: BlockPiece)
signal relic_draft_ready(options: Array[String], floor_cleared: int)
signal piece_discarded(slot_id: int)
signal match_ended(victory: bool, stats: Dictionary)

enum Phase { READY = 0, SLASHED = 1, PIECE_1_PLACED = 2, VICTORY = 3, DEFEAT = 4, RELIC_DRAFT = 5 }

const MAX_PLAYER_HP: int = 100
const HEAL_CELL_AMOUNT: int = 8
const FLOOR_CLEAR_HEAL: int = 15
const MAX_FREEZE_DELAY: int = 2

var rng := RandomNumberGenerator.new()
var board_state := BoardState.new()
var boss := BossController.new()
var save_manager := SaveManager.new()
var relic_manager := RelicManager.new()
var active_constraints := CutConstraints.none()
var axis_lock_turns: int = 0
var pending_draft_options: Array[String] = []

var floor_index: int = 0
var player_hp: int = MAX_PLAYER_HP
var player_shield: int = 0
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
func start_new_run(seed_val: int = -1, boss_config_override: Dictionary = {}) -> void:
	if seed_val >= 0: rng.seed = seed_val
	else: rng.randomize()
	save_manager.clear_save(); relic_manager.reset_all(); pending_draft_options.clear()
	floor_index = 0; player_hp = MAX_PLAYER_HP; combo_streak = 0; max_combo = 0
	turn_count = 1; total_damage_dealt = 0; axis_lock_turns = 0; active_constraints = CutConstraints.none()
	_setup_floor(boss_config_override)
func _setup_floor(boss_config_override: Dictionary = {}) -> void:
	var cfg: Dictionary = BossDatabase.get_floor_config(floor_index)
	for k in boss_config_override.keys(): cfg[k] = boss_config_override[k]
	boss.setup(cfg); relic_manager.reset_floor_flags(); player_shield = relic_manager.get_floor_start_shield()
	axis_lock_turns = 0; active_constraints = CutConstraints.none()
	board_state.init_random(rng, 22, 29); phase = Phase.READY; begin_turn(null, true)
func try_resume_run() -> bool:
	var data: Dictionary = save_manager.load_state()
	if data.is_empty() or not RunSerializer.deserialize_run(self, data): return false
	state_changed.emit(); return true
func begin_turn(forced_piece: BlockPiece = null, guarantee_playable: bool = false) -> void:
	phase = Phase.READY; piece_a = null; piece_b = null; placed_a = false; placed_b = false
	turn_had_clear = false; soft_stuck = false; slash_context = GridSeamSlasher.make_uncut_context()
	var cur_lock: int = active_constraints.locked_axis if axis_lock_turns > 0 else CutConstraints.AxisLock.NONE
	var hp_ratio: float = float(player_hp) / float(MAX_PLAYER_HP)
	if forced_piece != null:
		root_piece = forced_piece; active_constraints = CutConstraints.new(cur_lock, RunSpawner.collect_steel_coords(forced_piece))
	else:
		var rolled: Dictionary = RunSpawner.pick_piece_with_constraints(board_state, boss, relic_manager, rng, guarantee_playable, cur_lock, hp_ratio)
		root_piece = rolled["piece"]; active_constraints = rolled["constraints"]
	if forced_piece == null and guarantee_playable:
		if DeadlockSolver.is_true_deadlock(board_state, root_piece, active_constraints):
			board_state.clear_3x3(Bitboard64.find_densest_3x3(board_state.board))
			var re: Dictionary = RunSpawner.pick_piece_with_constraints(board_state, boss, relic_manager, rng, true, cur_lock, hp_ratio)
			root_piece = re["piece"]; active_constraints = re["constraints"]
		_save(); state_changed.emit(); return
	if DeadlockSolver.is_true_deadlock(board_state, root_piece, active_constraints):
		true_deadlock_triggered.emit(root_piece); _trigger_boss_slam("true_deadlock"); return
	_save(); state_changed.emit()
func apply_cut(pa: BlockPiece, pb: BlockPiece, ctx: Dictionary) -> void:
	if phase != Phase.READY or pa == null or pb == null: return
	piece_a = pa; piece_b = pb; placed_a = false; placed_b = false; slash_context = ctx
	soft_stuck = not DeadlockSolver.is_split_playable(board_state, pa, pb)
	phase = Phase.SLASHED; _save(); state_changed.emit()
func undo_cut() -> bool:
	if phase != Phase.SLASHED or placed_a or placed_b: return false
	phase = Phase.READY; piece_a = null; piece_b = null; soft_stuck = false
	slash_context = GridSeamSlasher.make_uncut_context(); _save(); state_changed.emit(); return true
func discard_piece(slot_id: int) -> bool:
	if not relic_manager.can_use_sacrifice() or phase not in [Phase.SLASHED, Phase.PIECE_1_PLACED] or slot_id not in [1, 2]: return false
	if (slot_id == 1 and placed_a) or (slot_id == 2 and placed_b): return false
	relic_manager.consume_sacrifice()
	if slot_id == 1: placed_a = true
	else: placed_b = true
	soft_stuck = false; piece_discarded.emit(slot_id); _after_slot_consumed(slot_id); return true
func place_piece(slot_id: int, gx: int, gy: int) -> bool:
	var piece: BlockPiece = _resolve_slot_piece(slot_id)
	if piece == null: return false
	var ctx: Dictionary = GridSeamSlasher.make_uncut_context() if slot_id == 0 else slash_context
	var res: Dictionary = board_state.place_piece(piece, gx, gy)
	if not bool(res["placed"]): return false
	var cc: int = int(res["clear_count"])
	if cc > 0:
		turn_had_clear = true; combo_streak += 1; max_combo = maxi(max_combo, combo_streak)
		var fx: Dictionary = _apply_clear_effects(res["cleared_cells"])
		var bd: Dictionary = DamageCalculator.calculate(res["cleared_cells"], cc, combo_streak, ctx, relic_manager.build_damage_modifiers(cc, ctx))
		var dmg: int = int(bd["final_dmg"]); total_damage_dealt += dmg; boss.apply_damage(dmg)
		var vamp: int = relic_manager.get_vampire_heal(res["cleared_cells"], dmg)
		if vamp > 0: player_hp = mini(MAX_PLAYER_HP, player_hp + vamp)
		bd["bomb_origins"] = res["bomb_origins"]; bd["freeze_delay"] = fx["freeze_delay"]
		bd["heal_total"] = int(fx["heal_total"]) + vamp; bd["shield_total"] = fx["shield_total"]
		damage_dealt.emit(dmg, bd, res["rows"], res["cols"])
	if boss.is_defeated(): _handle_boss_defeated(); return true
	if slot_id == 0: _advance_after_turn(); return true
	if slot_id == 1: placed_a = true
	else: placed_b = true
	soft_stuck = false; _after_slot_consumed(slot_id); return true
func _after_slot_consumed(slot_id: int) -> void:
	if phase == Phase.SLASHED:
		phase = Phase.PIECE_1_PLACED
		var rem: BlockPiece = piece_b if slot_id == 1 else piece_a
		if not DeadlockSolver.can_finish_turn(board_state, rem):
			mid_turn_stuck_triggered.emit(rem); _trigger_boss_slam("mid_turn"); return
		_save(); state_changed.emit()
	else:
		_advance_after_turn()
func select_draft_relic(relic_id: String) -> bool:
	if phase != Phase.RELIC_DRAFT or not pending_draft_options.has(relic_id): return false
	relic_manager.add_relic(relic_id); pending_draft_options.clear(); floor_index += 1; turn_count += 1; _setup_floor(); return true
func get_stats() -> Dictionary:
	return {
		"floors_cleared": floor_index + (1 if phase == Phase.VICTORY else 0), "total_floors": BossDatabase.FLOOR_COUNT,
		"turns": turn_count, "total_damage": total_damage_dealt, "max_combo": max_combo,
		"player_hp": player_hp, "player_shield": player_shield, "boss_hp": boss.hp, "owned_relics": relic_manager.owned_ids.duplicate(),
	}
func serialize() -> Dictionary: return RunSerializer.serialize_run(self)
func _handle_boss_defeated() -> void:
	var base_heal: int = FLOOR_CLEAR_HEAL if floor_index < BossDatabase.FLOOR_COUNT - 1 else 0
	player_hp = mini(MAX_PLAYER_HP, player_hp + base_heal + relic_manager.get_boss_kill_heal())
	if floor_index < BossDatabase.FLOOR_COUNT - 1:
		phase = Phase.RELIC_DRAFT; pending_draft_options = relic_manager.roll_draft_options(rng, 3)
		_save(); state_changed.emit(); relic_draft_ready.emit(pending_draft_options.duplicate(), floor_index + 1)
	else:
		phase = Phase.VICTORY; save_manager.clear_save(); save_manager.record_boss_clear(); state_changed.emit(); match_ended.emit(true, get_stats())
func _apply_clear_effects(cleared_cells: Array[CellData]) -> Dictionary:
	var shield_val: int = relic_manager.get_shield_cell_value()
	var shield_sum: int = 0; var heal_sum: int = 0; var freeze_cnt: int = 0
	for cell in cleared_cells:
		if cell.is_shield(): player_shield += shield_val; shield_sum += shield_val
		elif cell.is_heal(): player_hp = mini(MAX_PLAYER_HP, player_hp + HEAL_CELL_AMOUNT); heal_sum += HEAL_CELL_AMOUNT
		elif cell.is_freeze(): freeze_cnt += 1
	var delay: int = mini(MAX_FREEZE_DELAY, freeze_cnt)
	if delay > 0: boss.delay_turn(delay)
	return {"freeze_delay": delay, "heal_total": heal_sum, "shield_total": shield_sum}
func _apply_player_damage(raw_dmg: int) -> int:
	var absorbed: int = mini(player_shield, maxi(0, raw_dmg)); player_shield -= absorbed
	var hp_loss: int = maxi(0, raw_dmg - absorbed); player_hp = maxi(0, player_hp - hp_loss); return hp_loss
func _advance_after_turn() -> void:
	if not turn_had_clear: combo_streak = 0
	player_shield += relic_manager.get_straight_cut_end_shield(slash_context)
	if axis_lock_turns > 0:
		axis_lock_turns -= 1
		if axis_lock_turns == 0: active_constraints.locked_axis = CutConstraints.AxisLock.NONE
	var b_act: Dictionary = boss.tick_turn(); var boss_acted: bool = bool(b_act["acted"])
	if boss_acted:
		var dmg: int = int(b_act["dmg"]); _apply_player_damage(dmg)
		var trash: Array[Vector2i] = board_state.spawn_garbage(rng, int(b_act["garbage_count"]))
		var new_lock: int = int(b_act.get("lock_axis", CutConstraints.AxisLock.NONE))
		if new_lock != CutConstraints.AxisLock.NONE: active_constraints.locked_axis = new_lock; axis_lock_turns = 1
		boss_attacked.emit(dmg, trash, new_lock)
		if player_hp <= 0: _end_defeat(); return
	turn_count += 1; begin_turn(null, boss_acted)
func _trigger_boss_slam(reason: String) -> void:
	var mod: Dictionary = relic_manager.modify_slam_penalty(boss.slam_dmg, combo_streak)
	var dmg: int = int(mod["dmg"]); combo_streak = int(mod["next_combo"]); _apply_player_damage(dmg)
	var origin: Vector2i = Bitboard64.find_densest_3x3(board_state.board)
	board_state.clear_3x3(origin); boss_slammed.emit(dmg, origin, reason)
	if player_hp <= 0: _end_defeat(); return
	turn_count += 1; begin_turn(null, true)
func _end_defeat() -> void:
	phase = Phase.DEFEAT; save_manager.clear_save(); state_changed.emit(); match_ended.emit(false, get_stats())
func _resolve_slot_piece(slot_id: int) -> BlockPiece:
	if slot_id == 0 and phase == Phase.READY: return root_piece
	if slot_id == 1 and phase in [Phase.SLASHED, Phase.PIECE_1_PLACED] and not placed_a: return piece_a
	if slot_id == 2 and phase in [Phase.SLASHED, Phase.PIECE_1_PLACED] and not placed_b: return piece_b
	return null
func _save() -> void: save_manager.save_state(serialize())
