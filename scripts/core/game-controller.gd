class_name GameController
extends RefCounted

## 10-floor Data-Driven Tower (+ Overdrive T11+) with 6 Biomes, 22 Bosses, TerrainGrid, and Save v3.

signal state_changed(); signal damage_dealt(dmg: int, breakdown: Dictionary, rows: Array[int], cols: Array[int])
signal boss_attacked(dmg: int, garbage_cells: Array[Vector2i], locked_axis: int)
signal boss_slammed(dmg: int, slam_origin: Vector2i, reason: String); signal true_deadlock_triggered(root_piece: BlockPiece)
signal mid_turn_stuck_triggered(remaining_piece: BlockPiece); signal relic_draft_ready(options: Array[String], floor_cleared: int)
signal intermission_ready(floor_cleared: int, next_preview: Dictionary, forge_option: String)
signal piece_discarded(slot_id: int); signal match_ended(victory: bool, stats: Dictionary)
enum Phase { READY = 0, SLASHED = 1, PIECE_1_PLACED = 2, VICTORY = 3, DEFEAT = 4, RELIC_DRAFT = 5, INTERMISSION = 6 }

const MAX_PLAYER_HP: int = 100; const HEAL_CELL_AMOUNT: int = 8
const FLOOR_CLEAR_HEAL: int = 15; const MAX_FREEZE_DELAY: int = 2; const MAX_UNDO_CHARGES: int = 3
var rng := RandomNumberGenerator.new(); var board_state := BoardState.new()
var boss := BossController.new(); var save_manager := SaveManager.new()
var relic_manager := RelicManager.new(); var consumables := ConsumableManager.new()
var active_constraints := CutConstraints.none(); var terrain_grid := TerrainGrid.new()
var run_seed: int = -1; var selected_biomes: Array[String] = []; var tower_plan: Array[Dictionary] = []
var overdrive_mode: bool = false; var current_scenario: String = "STANDARD"
var axis_lock_turns: int = 0; var forbid_straight_turns: int = 0; var null_double_turns: int = 0
var floor_turns_elapsed: int = 0; var turn_damage_dealt: int = 0; var bounty_completed: bool = false; var intro_quote_active: bool = false
var pending_draft_options: Array[String] = []; var pending_drafts_remaining: int = 0; var pending_intermission: bool = false
var pending_intermission_type: String = "rest"; var pending_forge_option: String = "forge_sword"
var floor_index: int = 0; var max_player_hp: int = MAX_PLAYER_HP; var player_hp: int = MAX_PLAYER_HP
var player_shield: int = 0; var combo_streak: int = 0; var max_combo: int = 0; var turn_count: int = 1
var total_damage_dealt: int = 0; var phase: int = Phase.READY; var root_piece: BlockPiece = null
var piece_a: BlockPiece = null; var piece_b: BlockPiece = null; var placed_a: bool = false; var placed_b: bool = false
var slash_context: Dictionary = {}; var turn_had_clear: bool = false; var soft_stuck: bool = false
var undo_charges: int = MAX_UNDO_CHARGES; var bad_cut_pending: bool = false


func _init(p_save_manager: SaveManager = null) -> void:
	if p_save_manager != null: save_manager = p_save_manager
	rng.randomize(); slash_context = GridSeamSlasher.make_uncut_context()
func start_new_run(seed_val: int = -1, boss_config_override: Dictionary = {}) -> void:
	if seed_val >= 0: rng.seed = seed_val; run_seed = seed_val
	else: rng.randomize(); run_seed = rng.seed
	save_manager.clear_save(); relic_manager.reset_all(); consumables.reset_all(); pending_draft_options.clear()
	var gen: Dictionary = RunDirector.generate_run(run_seed)
	selected_biomes.assign(gen["selected_biomes"]); tower_plan = gen["tower_plan"]
	overdrive_mode = false; pending_intermission = false; pending_drafts_remaining = 0; pending_intermission_type = "rest"
	undo_charges = MAX_UNDO_CHARGES; bad_cut_pending = false
	floor_index = 0; max_player_hp = MAX_PLAYER_HP; player_hp = MAX_PLAYER_HP; combo_streak = 0; max_combo = 0
	turn_count = 1; total_damage_dealt = 0; axis_lock_turns = 0; forbid_straight_turns = 0; null_double_turns = 0
	active_constraints = CutConstraints.none(); _setup_floor(boss_config_override)
func _setup_floor(boss_config_override: Dictionary = {}) -> void: TowerFlowHelper.setup_floor_state(self, boss_config_override)
func try_resume_run() -> bool:
	var data: Dictionary = save_manager.load_state()
	if data.is_empty() or not RunSerializer.deserialize_run(self, data): return false
	state_changed.emit(); return true
func begin_turn(forced_piece: BlockPiece = null, guarantee_playable: bool = false) -> void:
	phase = Phase.READY; piece_a = null; piece_b = null; placed_a = false; placed_b = false
	turn_had_clear = false; soft_stuck = false; bad_cut_pending = false; turn_damage_dealt = 0; slash_context = GridSeamSlasher.make_uncut_context()
	consumables.reset_turn_flags()
	var cur_fs: bool = forbid_straight_turns > 0
	var cur_lock: int = RelicEffectsV04b.resolve_glacial_lock(relic_manager, active_constraints.locked_axis if axis_lock_turns > 0 else CutConstraints.AxisLock.NONE, cur_fs, rng)
	if cur_lock != CutConstraints.AxisLock.NONE and axis_lock_turns == 0: axis_lock_turns = 1
	var hp_ratio: float = float(player_hp) / float(maxi(1, max_player_hp))
	if forced_piece != null:
		root_piece = forced_piece; active_constraints = BossMechanicsHelper.build_turn_constraints(boss, cur_lock, cur_fs, RunSpawner.collect_steel_coords(forced_piece))
	else:
		var rolled: Dictionary = RunSpawner.pick_piece_with_constraints(board_state, boss, relic_manager, rng, guarantee_playable, cur_lock, hp_ratio, cur_fs)
		root_piece = rolled["piece"]; active_constraints = rolled["constraints"]
	if forced_piece == null and guarantee_playable:
		if DeadlockSolver.is_true_deadlock(board_state, root_piece, active_constraints):
			board_state.clear_3x3(Bitboard64.find_densest_3x3(board_state.board))
			var re: Dictionary = RunSpawner.pick_piece_with_constraints(board_state, boss, relic_manager, rng, true, cur_lock, hp_ratio, cur_fs)
			root_piece = re["piece"]; active_constraints = re["constraints"]
		_save(); state_changed.emit(); return
	if DeadlockSolver.is_true_deadlock(board_state, root_piece, active_constraints): true_deadlock_triggered.emit(root_piece); _trigger_boss_slam("true_deadlock"); return
	_save(); state_changed.emit()
func apply_cut(pa: BlockPiece, pb: BlockPiece, ctx: Dictionary) -> void:
	if phase != Phase.READY or pa == null or pb == null: return
	intro_quote_active = false; piece_a = pa; piece_b = pb; placed_a = false; placed_b = false
	var ctx_d: Dictionary = ctx.duplicate(); ctx_d["size_diff"] = absi(pa.cells.size() - pb.cells.size())
	slash_context = ctx_d; RelicEffectsV04b.on_cut_completed(relic_manager, pa, pb, ctx_d, rng)
	soft_stuck = not DeadlockSolver.is_split_playable(board_state, pa, pb); phase = Phase.SLASHED
	var both_stuck: bool = not DeadlockSolver.can_place_single(board_state.board, pa) and not DeadlockSolver.can_place_single(board_state.board, pb)
	bad_cut_pending = both_stuck
	if both_stuck and not TowerFlowHelper.has_bad_cut_escape(self): _trigger_boss_slam("bad_cut"); return
	_save(); state_changed.emit()
func can_undo_cut() -> bool: return phase == Phase.SLASHED and not placed_a and not placed_b and undo_charges > 0
func undo_cut() -> bool: return TowerFlowHelper.undo_cut(self)
func forfeit_bad_cut() -> bool:
	if phase == Phase.SLASHED and (bad_cut_pending or soft_stuck): _trigger_boss_slam("bad_cut"); return true
	return false
func discard_piece(slot_id: int) -> bool:
	if not relic_manager.can_use_sacrifice() or phase not in [Phase.SLASHED, Phase.PIECE_1_PLACED] or slot_id not in [1, 2]: return false
	if (slot_id == 1 and placed_a) or (slot_id == 2 and placed_b): return false
	relic_manager.consume_sacrifice()
	if slot_id == 1: placed_a = true
	else: placed_b = true
	soft_stuck = false; bad_cut_pending = false; piece_discarded.emit(slot_id); _after_slot_consumed(slot_id); return true
func place_piece(slot_id: int, gx: int, gy: int) -> bool:
	var piece: BlockPiece = _resolve_slot_piece(slot_id)
	if piece == null: return false
	var pre_board: BoardState = board_state.clone()
	var ctx: Dictionary = GridSeamSlasher.make_uncut_context() if slot_id == 0 else slash_context
	var res: Dictionary = board_state.place_piece(piece, gx, gy)
	if not bool(res["placed"]): return false
	intro_quote_active = false; player_shield += int(terrain_grid.on_piece_placed(piece, gx, gy)["shield_gain"])
	var cc: int = int(res["clear_count"])
	if cc > 0:
		turn_had_clear = true; combo_streak += 1; max_combo = maxi(max_combo, combo_streak)
		var bd: Dictionary = TowerFlowHelper.resolve_line_clear_extras(self, res, ctx, cc, pre_board)
		damage_dealt.emit(int(bd["final_dmg"]), bd, res["rows"], res["cols"])
	if boss.is_defeated(): TowerFlowHelper.on_boss_defeated(self); return true
	if slot_id == 0: _advance_after_turn(); return true
	if slot_id == 1: placed_a = true
	else: placed_b = true
	soft_stuck = false; bad_cut_pending = false; _after_slot_consumed(slot_id); return true
func _after_slot_consumed(slot_id: int) -> void:
	if phase == Phase.SLASHED:
		phase = Phase.PIECE_1_PLACED; var rem: BlockPiece = piece_b if slot_id == 1 else piece_a
		if not DeadlockSolver.can_finish_turn(board_state, rem): mid_turn_stuck_triggered.emit(rem); _trigger_boss_slam("mid_turn"); return
		_save(); state_changed.emit()
	else: _advance_after_turn()
func use_consumable(slot_idx: int) -> Dictionary: return consumables.use_slot(slot_idx, self)
func choose_intermission_door(choice: String) -> bool: return TowerFlowHelper.choose_intermission_door(self, choice)
func select_draft_relic(relic_id: String) -> bool:
	if phase != Phase.RELIC_DRAFT or not pending_draft_options.has(relic_id): return false
	relic_manager.add_relic(relic_id); pending_drafts_remaining = maxi(0, pending_drafts_remaining - 1)
	if pending_drafts_remaining > 0:
		pending_draft_options = relic_manager.roll_draft_options_for_floor(rng, boss.biome_id, false, false, 3)
		_save(); state_changed.emit(); relic_draft_ready.emit(pending_draft_options.duplicate(), floor_index + 1); return true
	pending_draft_options.clear(); floor_index += 1; turn_count += 1; _setup_floor(); return true
func enter_overdrive() -> bool: return TowerFlowHelper.enter_overdrive(self)
func get_next_floor_preview() -> Dictionary: return TowerFlowHelper.get_next_floor_preview(self)
func get_stats() -> Dictionary:
	return {
		"floors_cleared": floor_index + (1 if phase == Phase.VICTORY else 0), "total_floors": BossDatabase.FLOOR_COUNT,
		"turns": turn_count, "total_damage": total_damage_dealt, "max_combo": max_combo,
		"player_hp": player_hp, "max_player_hp": max_player_hp, "player_shield": player_shield,
		"boss_hp": boss.hp, "owned_relics": relic_manager.owned_ids.duplicate(),
		"can_overdrive": phase == Phase.VICTORY and not overdrive_mode, "bounty_completed": bounty_completed,
	}
func serialize() -> Dictionary: return RunSerializer.serialize_run(self)
func _apply_clear_effects(cleared_cells: Array[CellData]) -> Dictionary:
	var sv: int = relic_manager.get_shield_cell_value(); var ss: int = 0; var hs: int = 0; var fc: int = 0
	for cell in cleared_cells:
		if cell.is_shield(): player_shield += sv; ss += sv
		elif cell.is_heal(): player_hp = mini(max_player_hp, player_hp + HEAL_CELL_AMOUNT); hs += HEAL_CELL_AMOUNT
		elif cell.is_freeze(): fc += 1
	var delay: int = mini(MAX_FREEZE_DELAY, fc)
	if delay > 0: boss.delay_turn(delay)
	return {"freeze_delay": delay, "heal_total": hs, "shield_total": ss}
func _apply_player_damage(raw_dmg: int) -> int:
	var abs_s: int = mini(player_shield, maxi(0, raw_dmg)); player_shield -= abs_s
	var hp_loss: int = maxi(0, raw_dmg - abs_s); player_hp = maxi(0, player_hp - hp_loss); return hp_loss
func _advance_after_turn() -> void:
	floor_turns_elapsed += 1; terrain_grid.on_turn_end(board_state, turn_had_clear, rng)
	if not turn_had_clear:
		if not consumables.combo_shield_active: combo_streak = 0
		BossMechanicsHelper.on_turn_end_no_clear(boss, floor_index)
	if relic_manager.has_relic("sands_of_time") and floor_turns_elapsed % 4 == 0: boss.delay_turn(1)
	BossMechanicsHelper.on_turn_end_damage_check(boss, board_state, turn_damage_dealt, rng, floor_index)
	var p_dmg: int = boss.tick_poison(RelicEffectsV04b.get_poison_dmg_per_stack(relic_manager))
	if p_dmg > 0: total_damage_dealt += p_dmg
	if boss.is_defeated(): TowerFlowHelper.on_boss_defeated(self); return
	player_shield += relic_manager.get_straight_cut_end_shield(slash_context)
	if axis_lock_turns > 0:
		axis_lock_turns -= 1
		if axis_lock_turns == 0: active_constraints.locked_axis = CutConstraints.AxisLock.NONE
	if forbid_straight_turns > 0:
		forbid_straight_turns -= 1
		if forbid_straight_turns == 0: active_constraints.forbid_straight = false
	if null_double_turns > 0: null_double_turns -= 1
	var b_act: Dictionary = boss.tick_turn(board_state, rng); var boss_acted: bool = bool(b_act["acted"])
	if boss_acted:
		player_shield -= BossMechanicsHelper.on_before_boss_attack_player(boss, player_shield)
		var dmg: int = int(b_act["dmg"]); _apply_player_damage(dmg)
		var trash: Array[Vector2i] = board_state.spawn_garbage(rng, int(b_act["garbage_count"]), bool(b_act.get("prefer_center", false)))
		BossMechanicsHelper.on_boss_attack_board(boss, board_state, rng)
		var new_lock: int = int(b_act.get("lock_axis", CutConstraints.AxisLock.NONE))
		if new_lock != CutConstraints.AxisLock.NONE: active_constraints.locked_axis = new_lock; axis_lock_turns = 1
		if bool(b_act.get("forbid_straight", false)): active_constraints.forbid_straight = true; forbid_straight_turns = 1
		if bool(b_act.get("null_double", false)): null_double_turns = 1
		boss_attacked.emit(dmg, trash, new_lock)
		if player_hp <= 0: _end_defeat(); return
	turn_count += 1; begin_turn(null, boss_acted)
func _trigger_boss_slam(reason: String) -> void:
	if RelicEffectsV04b.try_block_slam(relic_manager):
		var blk_origin: Vector2i = Bitboard64.find_densest_3x3(board_state.board); board_state.clear_3x3(blk_origin)
		boss_slammed.emit(0, blk_origin, reason); turn_count += 1; begin_turn(null, true); return
	var mod: Dictionary = relic_manager.modify_slam_penalty(boss.slam_dmg, combo_streak)
	var dmg: int = int(mod["dmg"]); combo_streak = int(mod["next_combo"]); _apply_player_damage(dmg)
	var origin: Vector2i = Bitboard64.find_densest_3x3(board_state.board); board_state.clear_3x3(origin)
	boss_slammed.emit(dmg, origin, reason)
	if player_hp <= 0: _end_defeat(); return
	turn_count += 1; begin_turn(null, true)
func _end_defeat() -> void: phase = Phase.DEFEAT; save_manager.clear_save(); state_changed.emit(); match_ended.emit(false, get_stats())
func _resolve_slot_piece(slot_id: int) -> BlockPiece:
	if slot_id == 0 and phase == Phase.READY: return root_piece
	if slot_id == 1 and phase in [Phase.SLASHED, Phase.PIECE_1_PLACED] and not placed_a: return piece_a
	if slot_id == 2 and phase in [Phase.SLASHED, Phase.PIECE_1_PLACED] and not placed_b: return piece_b
	return null
func _save() -> void: save_manager.save_state(serialize())
