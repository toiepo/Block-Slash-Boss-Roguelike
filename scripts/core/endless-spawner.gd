class_name EndlessSpawner
extends RefCounted

## Turn-based Endless piece generator: NORMAL (6 vibrant colors), DOUBLE, rare BOMB, and Turn 29+ steel.

const COMPACT_TEMPLATES: Array[int] = [0, 1, 2, 3, 5, 7, 9, 10, 11, 12]
const COLOR_VARIANT_COUNT: int = 6


static func get_tier_config(turn_count: int) -> Dictionary:
	if turn_count <= 12:
		return {
			"tier": 1,
			"compact_only": true,
			"scan_count": 10,
			"double_chance": 0.22,
			"bomb_chance": 0.06,
			"steel_chance": 0.0,
		}
	if turn_count <= 28:
		return {
			"tier": 2,
			"compact_only": false,
			"scan_count": 4,
			"double_chance": 0.25,
			"bomb_chance": 0.10,
			"steel_chance": 0.0,
		}
	return {
		"tier": 3,
		"compact_only": false,
		"scan_count": 2,
		"double_chance": 0.26,
		"bomb_chance": 0.14,
		"steel_chance": 0.22,
	}


static func pick_piece(board_state: BoardState, rng: RandomNumberGenerator, turn_count: int) -> Dictionary:
	var cfg: Dictionary = get_tier_config(turn_count)
	var pool: Array[int] = COMPACT_TEMPLATES.duplicate() if bool(cfg["compact_only"]) else _all_template_indices()
	var scan_count: int = mini(int(cfg["scan_count"]), pool.size())
	var off: int = rng.randi_range(0, pool.size() - 1)
	var first_out: Dictionary = {}
	var fallback_out: Dictionary = {}
	var best_count: int = -1

	for i in range(scan_count):
		var t_idx: int = pool[(off + i) % pool.size()]
		var cand: BlockPiece = build_endless_piece(t_idx, rng, cfg)
		var steel_pts: Array[Vector2i] = []
		if float(cfg["steel_chance"]) > 0.0 and rng.randf() < float(cfg["steel_chance"]):
			steel_pts = _try_apply_valid_steel(cand, rng)
		var cons := CutConstraints.new(CutConstraints.AxisLock.NONE, steel_pts)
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


static func build_endless_piece(template_idx: int, rng: RandomNumberGenerator, cfg: Dictionary) -> BlockPiece:
	var coords: Array[Vector2i] = BlockTemplates.get_template_coords(template_idx)
	if coords.is_empty():
		return BlockPiece.new()
	var variant: int = rng.randi_range(0, COLOR_VARIANT_COUNT - 1)
	var indices: Array[int] = []
	for i in range(coords.size()):
		indices.append(i)
	for i in range(indices.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = indices[i]; indices[i] = indices[j]; indices[j] = tmp

	var types: Array[int] = []
	types.resize(coords.size())
	types.fill(CellData.Type.NORMAL)
	var cursor: int = 0
	if rng.randf() < float(cfg.get("double_chance", 0.22)) and cursor < indices.size():
		types[indices[cursor]] = CellData.Type.DOUBLE
		cursor += 1
	if rng.randf() < float(cfg.get("bomb_chance", 0.06)) and cursor < indices.size():
		types[indices[cursor]] = CellData.Type.BOMB

	var raw_cells: Array[Dictionary] = []
	for i in range(coords.size()):
		raw_cells.append({
			"x": coords[i].x,
			"y": coords[i].y,
			"data": CellData.new(types[i], false, false, variant),
		})
	return BlockPiece.from_cells(raw_cells)


static func _try_apply_valid_steel(piece: BlockPiece, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var order: Array[int] = []
	for i in range(piece.cells.size()):
		order.append(i)
	for i in range(order.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = order[i]; order[i] = order[j]; order[j] = tmp
	for idx in order:
		var entry: Dictionary = piece.cells[idx]
		var pt := Vector2i(int(entry["x"]), int(entry["y"]))
		var cons := CutConstraints.new(CutConstraints.AxisLock.NONE, [pt])
		if GridSeamSlasher.enumerate_valid_splits(piece, cons).size() >= 1:
			(entry["data"] as CellData).is_steel = true
			return [pt]
	return []


static func _all_template_indices() -> Array[int]:
	var arr: Array[int] = []
	for i in range(BlockTemplates.get_template_count()):
		arr.append(i)
	return arr
