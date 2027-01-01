class_name RunSpawner
extends RefCounted

## Smart Block Spawner aware of Boss cut constraints (axis lock + Ironclad steel cells) and Relic spawn rates.


static func pick_piece_with_constraints(
	board_state: BoardState,
	boss: BossController,
	relic_manager: RelicManager,
	rng: RandomNumberGenerator,
	guarantee_playable: bool,
	lock_axis: int,
	player_hp_ratio: float = 1.0
) -> Dictionary:
	var n: int = BlockTemplates.get_template_count()
	var scan_count: int = n if guarantee_playable else mini(5, n)
	var off: int = rng.randi_range(0, n - 1)
	var rates: Dictionary = relic_manager.get_spawn_rate_overrides()
	var first_out: Dictionary = {}
	var fallback_out: Dictionary = {}
	var best_count: int = -1

	for i in range(scan_count):
		var cand: BlockPiece = BlockTemplates.build_piece((off + i) % n, rng, rates, player_hp_ratio)
		var steel_pts: Array[Vector2i] = []
		if boss.mechanic == "steel_cells":
			steel_pts = BlockTemplates.apply_steel_cells(cand, rng, rng.randi_range(1, 2))
		var cons := CutConstraints.new(lock_axis, steel_pts)
		var out := {"piece": cand, "constraints": cons}
		if first_out.is_empty():
			first_out = out
		var q: Dictionary = DeadlockSolver.evaluate_spawn_quality(board_state, cand, cons)
		if bool(q["comfortable"]):
			return out
		if bool(q["playable"]) and int(q["playable_count"]) > best_count:
			best_count = int(q["playable_count"])
			fallback_out = out

	return fallback_out if not fallback_out.is_empty() else first_out


static func collect_steel_coords(piece: BlockPiece) -> Array[Vector2i]:
	var pts: Array[Vector2i] = []
	if piece == null:
		return pts
	for e in piece.cells:
		if (e["data"] as CellData).is_steel:
			pts.append(Vector2i(int(e["x"]), int(e["y"])))
	return pts
