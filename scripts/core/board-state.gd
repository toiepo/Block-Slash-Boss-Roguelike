class_name BoardState
extends RefCounted

## Holds the 8x8 occupancy bitboard and parallel CellData[64] array.

var board: int = 0
var cells: Array[CellData] = []


func _init() -> void:
	clear_all()


func clear_all() -> void:
	board = 0
	cells.clear()
	cells.resize(Bitboard64.CELL_COUNT)
	for i in range(Bitboard64.CELL_COUNT):
		cells[i] = CellData.empty()


func get_cell(x: int, y: int) -> CellData:
	if not Bitboard64.is_in_bounds(x, y):
		return CellData.empty()
	return cells[Bitboard64.bit_index(x, y)]


func set_cell(x: int, y: int, data: CellData) -> void:
	if not Bitboard64.is_in_bounds(x, y):
		return
	var idx: int = Bitboard64.bit_index(x, y)
	if data == null or data.is_empty():
		board = Bitboard64.clear_bit(board, x, y)
		cells[idx] = CellData.empty()
	else:
		board = Bitboard64.set_bit(board, x, y)
		cells[idx] = data.clone()


func init_random(rng: RandomNumberGenerator, fill_min: int = 22, fill_max: int = 29) -> void:
	clear_all()
	var indices: Array[int] = []
	for i in range(Bitboard64.CELL_COUNT): indices.append(i)
	_shuffle_ints(indices, rng)
	var target: int = rng.randi_range(fill_min, fill_max)
	var placed_indices: Array[int] = []
	for idx in indices:
		if placed_indices.size() >= target: break
		var candidate_board: int = board | (1 << idx)
		if Bitboard64.get_full_lines(candidate_board)["clear_count"] > 0: continue
		board = candidate_board; cells[idx] = CellData.normal(); placed_indices.append(idx)
	if placed_indices.size() >= 2:
		cells[placed_indices[0]] = CellData.heal()
		cells[placed_indices[1]] = CellData.shield()


func can_place(piece: BlockPiece, ox: int, oy: int) -> bool:
	if piece == null:
		return false
	return piece.can_fit_at(board, ox, oy)


func preview_clear(piece: BlockPiece, ox: int, oy: int) -> Dictionary:
	if not can_place(piece, ox, oy):
		return _empty_clear_result(false)
	var piece_mask: int = piece.to_board_mask(ox, oy)
	var combined_board: int = board | piece_mask
	var line_info: Dictionary = Bitboard64.get_full_lines(combined_board)
	var blast: Dictionary = BombBlastHelper.resolve_cleared(board, cells, piece, ox, oy, int(line_info["clear_mask"]))
	return {
		"placed": true,
		"rows": line_info["rows"],
		"cols": line_info["cols"],
		"clear_mask": int(blast["clear_mask"]),
		"clear_count": int(line_info["clear_count"]),
		"cleared_cells": blast["cleared_cells"],
		"bomb_origins": blast["bomb_origins"],
	}


func place_piece(piece: BlockPiece, ox: int, oy: int) -> Dictionary:
	var result: Dictionary = preview_clear(piece, ox, oy)
	if not bool(result["placed"]):
		return result
	for entry in piece.cells:
		var gx: int = ox + int(entry["x"])
		var gy: int = oy + int(entry["y"])
		set_cell(gx, gy, entry["data"])
	var clear_mask: int = int(result["clear_mask"])
	if clear_mask != 0:
		for idx in range(Bitboard64.CELL_COUNT):
			if (clear_mask & (1 << idx)) != 0:
				cells[idx] = CellData.empty()
		board = board & ~clear_mask
	return result


func count_cell_type(cell_type: int) -> int:
	var n: int = 0
	for c in cells:
		if c.type == cell_type: n += 1
	return n


func spawn_garbage(rng: RandomNumberGenerator, count: int, prefer_center: bool = false) -> Array[Vector2i]:
	var spawned: Array[Vector2i] = []
	if count <= 0: return spawned
	var empty: Array[int] = []
	var outer: Array[int] = []
	for idx in range(Bitboard64.CELL_COUNT):
		if (board & (1 << idx)) != 0: continue
		if prefer_center:
			var cx: int = idx % Bitboard64.BOARD_SIZE; var cy: int = int(idx / Bitboard64.BOARD_SIZE)
			if cx >= 2 and cx <= 5 and cy >= 2 and cy <= 5: empty.append(idx)
			else: outer.append(idx)
		else: empty.append(idx)
	_shuffle_ints(empty, rng)
	if prefer_center: _shuffle_ints(outer, rng); empty.append_array(outer)
	var fallback: Array[int] = []
	for idx in empty:
		if spawned.size() >= count: break
		if Bitboard64.get_full_lines(board | (1 << idx))["clear_count"] > 0: fallback.append(idx); continue
		_place_garbage_idx(idx, spawned)
	for idx in fallback:
		if spawned.size() >= count: break
		_place_garbage_idx(idx, spawned)
	return spawned


func _place_garbage_idx(idx: int, spawned: Array[Vector2i]) -> void:
	var x: int = idx % Bitboard64.BOARD_SIZE
	var y: int = int(idx / Bitboard64.BOARD_SIZE)
	set_cell(x, y, CellData.garbage())
	spawned.append(Vector2i(x, y))


func _shuffle_ints(arr: Array[int], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = arr[i]; arr[i] = arr[j]; arr[j] = tmp


func clear_3x3(origin: Vector2i) -> int:
	var cleared: int = 0
	for dy in range(3):
		for dx in range(3):
			var gx: int = origin.x + dx
			var gy: int = origin.y + dy
			if not Bitboard64.is_in_bounds(gx, gy):
				continue
			if Bitboard64.is_occupied(board, gx, gy):
				cleared += 1
				set_cell(gx, gy, CellData.empty())
	return cleared


func clone() -> BoardState:
	var copy := BoardState.new()
	copy.board = board
	for i in range(Bitboard64.CELL_COUNT):
		copy.cells[i] = cells[i].clone()
	return copy


func to_dict() -> Dictionary:
	var cell_types: Array[int] = []
	var cell_variants: Array[int] = []
	cell_types.resize(Bitboard64.CELL_COUNT); cell_variants.resize(Bitboard64.CELL_COUNT)
	for i in range(Bitboard64.CELL_COUNT):
		cell_types[i] = cells[i].type
		cell_variants[i] = cells[i].color_variant
	return {"cells": cell_types, "variants": cell_variants}


static func from_dict(d: Dictionary) -> BoardState:
	var state := BoardState.new()
	var arr_val: Variant = d.get("cells", [])
	if not (arr_val is Array) or arr_val.size() != Bitboard64.CELL_COUNT:
		return state
	var var_val: Variant = d.get("variants", [])
	var has_vars: bool = (var_val is Array) and (var_val as Array).size() == Bitboard64.CELL_COUNT
	for idx in range(Bitboard64.CELL_COUNT):
		var cdata := CellData.from_dict({"type": arr_val[idx], "color_variant": int(var_val[idx]) if has_vars else 0})
		state.cells[idx] = cdata
		if not cdata.is_empty():
			state.board |= 1 << idx
	return state


func _empty_clear_result(placed: bool) -> Dictionary:
	var rows: Array[int] = []
	var cols: Array[int] = []
	var cleared: Array[CellData] = []
	var origins: Array[Vector2i] = []
	return {"placed": placed, "rows": rows, "cols": cols, "clear_mask": 0, "clear_count": 0, "cleared_cells": cleared, "bomb_origins": origins}
