class_name BlockTemplates
extends RefCounted

## Curated 14 polyomino templates (7-10 cells, max 4x5 bounding box) for MVP v0.1.

const TEMPLATES: Array = [
	# 0: I-Beam (7 cells, 3x3)
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)],
	# 1: U-Tray (7 cells, 3x3)
	[Vector2i(0, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)],
	# 2: Heavy L (8 cells, 3x4)
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3)],
	# 3: Reverse Heavy L (8 cells, 3x4)
	[Vector2i(2, 0), Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3)],
	# 4: Fat 3x3 (9 cells, 3x3)
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)],
	# 5: Rect 4x2 (8 cells, 4x2)
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)],
	# 6: Rect 2x5 (10 cells, 2x5)
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 3), Vector2i(1, 3), Vector2i(0, 4), Vector2i(1, 4)],
	# 7: T-Hammer (8 cells, 4x3)
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)],
	# 8: Asymmetric Plus (9 cells, 4x3)
	[Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)],
	# 9: S-Chunk (8 cells, 4x3)
	[Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(0, 2)],
	# 10: Z-Chunk (8 cells, 4x3)
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(3, 2)],
	# 11: Corner-Step (7 cells, 3x3)
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2), Vector2i(1, 2)],
	# 12: Arch (8 cells, 4x3)
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(0, 1), Vector2i(3, 1), Vector2i(0, 2), Vector2i(3, 2)],
	# 13: Tall P-Block (9 cells, 3x4)
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 3)],
]


static func get_template_count() -> int:
	return TEMPLATES.size()


static func get_template_coords(idx: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if idx < 0 or idx >= TEMPLATES.size():
		return result
	for pt in TEMPLATES[idx]:
		result.append(pt)
	return result


static func build_piece(template_idx: int, rng: RandomNumberGenerator, rate_overrides: Dictionary = {}, player_hp_ratio: float = 1.0) -> BlockPiece:
	var coords: Array[Vector2i] = get_template_coords(template_idx)
	if coords.is_empty():
		return BlockPiece.new()

	var indices: Array[int] = []
	for i in range(coords.size()):
		indices.append(i)
	_shuffle_ints(indices, rng)

	var types: Array[int] = []
	types.resize(coords.size())
	types.fill(CellData.Type.NORMAL)

	var cursor: int = 0
	var sword_count: int = rng.randi_range(1, 2)
	if rng.randf() < float(rate_overrides.get("extra_sword_chance", 0.0)):
		sword_count += 1
	for _s in range(sword_count):
		if cursor < indices.size():
			types[indices[cursor]] = CellData.Type.SWORD
			cursor += 1

	var double_chance: float = float(rate_overrides.get("double_chance", 0.30))
	if rng.randf() < double_chance and cursor < indices.size():
		types[indices[cursor]] = CellData.Type.DOUBLE
		cursor += 1
	var low_hp: bool = player_hp_ratio <= 0.45
	var heal_chance: float = 0.24 if low_hp else 0.12
	var has_support: bool = false
	if rng.randf() < 0.25 and cursor < indices.size():
		types[indices[cursor]] = CellData.Type.SHIELD
		cursor += 1
		has_support = true
	if rng.randf() < heal_chance and cursor < indices.size():
		types[indices[cursor]] = CellData.Type.HEAL
		cursor += 1
		has_support = true
	if rng.randf() < 0.18 and cursor < indices.size():
		types[indices[cursor]] = CellData.Type.BOMB
		cursor += 1
		has_support = true
	if rng.randf() < 0.18 and cursor < indices.size():
		types[indices[cursor]] = CellData.Type.FREEZE
		cursor += 1
		has_support = true
	if low_hp and not has_support and cursor < indices.size():
		var support_pool: Array[int] = [CellData.Type.HEAL, CellData.Type.SHIELD, CellData.Type.BOMB, CellData.Type.FREEZE]
		types[indices[cursor]] = support_pool[rng.randi_range(0, support_pool.size() - 1)]
		cursor += 1

	var raw_cells: Array[Dictionary] = []
	for i in range(coords.size()):
		raw_cells.append({
			"x": coords[i].x,
			"y": coords[i].y,
			"data": CellData.create(types[i]),
		})
	return BlockPiece.from_cells(raw_cells)


static func apply_steel_cells(piece: BlockPiece, rng: RandomNumberGenerator, count: int) -> Array[Vector2i]:
	var marked: Array[Vector2i] = []
	if piece == null or piece.cells.is_empty() or count <= 0:
		return marked
	var indices: Array[int] = []
	for i in range(piece.cells.size()):
		indices.append(i)
	_shuffle_ints(indices, rng)
	var limit: int = mini(count, indices.size())
	for k in range(limit):
		var entry: Dictionary = piece.cells[indices[k]]
		var cdata: CellData = entry["data"]
		cdata.is_steel = true
		marked.append(Vector2i(int(entry["x"]), int(entry["y"])))
	return marked


static func roll_random_piece(rng: RandomNumberGenerator, rate_overrides: Dictionary = {}, player_hp_ratio: float = 1.0) -> BlockPiece:
	var idx: int = rng.randi_range(0, TEMPLATES.size() - 1)
	return build_piece(idx, rng, rate_overrides, player_hp_ratio)


static func is_shape_connected(coords: Array[Vector2i]) -> bool:
	if coords.is_empty():
		return false
	var cell_set: Dictionary = {}
	for pt in coords:
		cell_set[pt] = true
	if cell_set.size() != coords.size():
		return false

	var visited: Dictionary = {coords[0]: true}
	var queue: Array[Vector2i] = [coords[0]]
	var head: int = 0
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for d in dirs:
			var nxt: Vector2i = cur + d
			if cell_set.has(nxt) and not visited.has(nxt):
				visited[nxt] = true
				queue.append(nxt)
	return visited.size() == coords.size()


static func _shuffle_ints(arr: Array[int], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
