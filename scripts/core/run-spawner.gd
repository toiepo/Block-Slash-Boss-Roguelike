class_name RunSpawner
extends RefCounted

## Smart Block Spawner aware of all 12 Boss cut constraints, Floor Affixes, and Relic spawn rates.


static func pick_piece_with_constraints(
	board_state: BoardState,
	boss: BossController,
	relic_manager: RelicManager,
	rng: RandomNumberGenerator,
	guarantee_playable: bool,
	lock_axis: int,
	player_hp_ratio: float = 1.0,
	forbid_straight: bool = false
) -> Dictionary:
	var n: int = BlockTemplates.get_template_count()
	var scan_count: int = n if guarantee_playable else mini(5, n)
	var off: int = rng.randi_range(0, n - 1)
	var rates: Dictionary = relic_manager.get_spawn_rate_overrides()
	var bonus: Dictionary = BossMechanicsHelper.get_spawn_rate_bonus(boss)
	rates["extra_sword_chance"] = float(rates.get("extra_sword_chance", 0.0)) + float(bonus["extra_sword_chance"])
	rates["double_chance"] = float(rates.get("double_chance", 0.30)) + float(bonus["double_chance_bonus"])
	var first_out: Dictionary = {}
	var fallback_out: Dictionary = {}
	var best_count: int = -1

	for i in range(scan_count):
		var cand: BlockPiece = BlockTemplates.build_piece((off + i) % n, rng, rates, player_hp_ratio)
		var steel_cnt: int = BossMechanicsHelper.get_steel_cell_count(boss, rng)
		if steel_cnt == 0 and relic_manager != null and relic_manager.has_relic("steel_edge"):
			steel_cnt = 1
		var steel_pts: Array[Vector2i] = []
		if steel_cnt > 0:
			steel_pts = BlockTemplates.apply_steel_cells(cand, rng, steel_cnt)
		var cons: CutConstraints = BossMechanicsHelper.build_turn_constraints(boss, lock_axis, forbid_straight, steel_pts)
		var out := {"piece": cand, "constraints": cons}
		if first_out.is_empty():
			first_out = out
		var q: Dictionary = DeadlockSolver.evaluate_spawn_quality(board_state, cand, cons)
		if bool(q["comfortable"]):
			BossMechanicsHelper.apply_spawn_debuff(boss, cand, rng)
			return out
		if bool(q["playable"]) and int(q["playable_count"]) > best_count:
			best_count = int(q["playable_count"])
			fallback_out = out

	var chosen: Dictionary = fallback_out if not fallback_out.is_empty() else first_out
	if not chosen.is_empty(): BossMechanicsHelper.apply_spawn_debuff(boss, chosen["piece"], rng)
	return chosen


static func collect_steel_coords(piece: BlockPiece) -> Array[Vector2i]:
	var pts: Array[Vector2i] = []
	if piece == null: return pts
	for e in piece.cells:
		if (e["data"] as CellData).is_steel:
			pts.append(Vector2i(int(e["x"]), int(e["y"])))
	return pts
