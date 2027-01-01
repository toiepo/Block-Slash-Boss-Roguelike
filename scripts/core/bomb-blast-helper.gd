class_name BombBlastHelper
extends RefCounted

## Resolves BOMB 3x3 chain-explosions safely using a BFS queue and visited set.
## Every cleared cell (including GARBAGE and chained bombs) is collected once.


static func resolve_cleared(
	board: int,
	cells: Array[CellData],
	piece: BlockPiece,
	ox: int,
	oy: int,
	initial_clear_mask: int
) -> Dictionary:
	if initial_clear_mask == 0:
		var empty_cells: Array[CellData] = []
		var empty_origins: Array[Vector2i] = []
		return {
			"clear_mask": 0,
			"cleared_cells": empty_cells,
			"bomb_origins": empty_origins,
		}

	var piece_lookup: Dictionary = {}
	for entry in piece.cells:
		var p_idx: int = Bitboard64.bit_index(ox + int(entry["x"]), oy + int(entry["y"]))
		piece_lookup[p_idx] = entry["data"]
	var combined_board: int = board | piece.to_board_mask(ox, oy)

	var total_mask: int = initial_clear_mask
	var queue: Array[int] = []
	var visited_bombs: Dictionary = {}
	var bomb_origins: Array[Vector2i] = []

	for idx in range(Bitboard64.CELL_COUNT):
		if (initial_clear_mask & (1 << idx)) == 0:
			continue
		var cdata: CellData = _cell_at_idx(idx, cells, piece_lookup)
		if cdata != null and cdata.is_bomb():
			visited_bombs[idx] = true
			queue.append(idx)

	var head: int = 0
	while head < queue.size():
		var b_idx: int = queue[head]
		head += 1
		var bx: int = b_idx % Bitboard64.BOARD_SIZE
		var by: int = int(b_idx / Bitboard64.BOARD_SIZE)
		bomb_origins.append(Vector2i(bx, by))
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var nx: int = bx + dx
				var ny: int = by + dy
				if not Bitboard64.is_in_bounds(nx, ny):
					continue
				var n_idx: int = Bitboard64.bit_index(nx, ny)
				if (combined_board & (1 << n_idx)) == 0:
					continue
				total_mask |= (1 << n_idx)
				var ndata: CellData = _cell_at_idx(n_idx, cells, piece_lookup)
				if ndata != null and ndata.is_bomb() and not visited_bombs.has(n_idx):
					visited_bombs[n_idx] = true
					queue.append(n_idx)

	var cleared_cells: Array[CellData] = []
	for idx in range(Bitboard64.CELL_COUNT):
		if (total_mask & (1 << idx)) == 0:
			continue
		var cdata: CellData = _cell_at_idx(idx, cells, piece_lookup)
		if cdata != null and not cdata.is_empty():
			cleared_cells.append(cdata.clone())

	return {
		"clear_mask": total_mask,
		"cleared_cells": cleared_cells,
		"bomb_origins": bomb_origins,
	}


static func _cell_at_idx(idx: int, cells: Array[CellData], piece_lookup: Dictionary) -> CellData:
	if piece_lookup.has(idx):
		return piece_lookup[idx]
	return cells[idx]
