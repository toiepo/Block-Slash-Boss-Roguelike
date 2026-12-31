class_name BlockPiece
extends RefCounted

## Polyomino piece normalized to local origin (0, 0).
## Each cell entry is {"x": int, "y": int, "data": CellData}.

var width: int = 0
var height: int = 0
var cells: Array[Dictionary] = []
var parent_offset: Vector2i = Vector2i.ZERO


static func from_cells(raw_cells: Array[Dictionary], p_offset: Vector2i = Vector2i.ZERO) -> BlockPiece:
	var piece := BlockPiece.new()
	piece.parent_offset = p_offset
	if raw_cells.is_empty():
		return piece

	var min_x: int = 2147483647
	var min_y: int = 2147483647
	var max_x: int = -2147483648
	var max_y: int = -2147483648

	for entry in raw_cells:
		var cx: int = int(entry.get("x", 0))
		var cy: int = int(entry.get("y", 0))
		if cx < min_x:
			min_x = cx
		if cy < min_y:
			min_y = cy
		if cx > max_x:
			max_x = cx
		if cy > max_y:
			max_y = cy

	for entry in raw_cells:
		var data_val: Variant = entry.get("data", null)
		var cell_data: CellData = data_val.clone() if data_val is CellData else CellData.normal()
		piece.cells.append({
			"x": int(entry.get("x", 0)) - min_x,
			"y": int(entry.get("y", 0)) - min_y,
			"data": cell_data,
		})

	piece.width = (max_x - min_x) + 1
	piece.height = (max_y - min_y) + 1
	return piece


func cell_count() -> int:
	return cells.size()


func to_board_mask(ox: int, oy: int) -> int:
	if cells.is_empty():
		return 0
	var mask: int = 0
	for entry in cells:
		var gx: int = ox + int(entry["x"])
		var gy: int = oy + int(entry["y"])
		if not Bitboard64.is_in_bounds(gx, gy):
			return 0
		mask |= 1 << (gy * Bitboard64.BOARD_SIZE + gx)
	return mask


func can_fit_at(board: int, ox: int, oy: int) -> bool:
	var mask: int = to_board_mask(ox, oy)
	if mask == 0:
		return false
	return (board & mask) == 0


func has_any_placement(board: int) -> bool:
	if cells.is_empty() or width > Bitboard64.BOARD_SIZE or height > Bitboard64.BOARD_SIZE:
		return false
	var max_ox: int = Bitboard64.BOARD_SIZE - width
	var max_oy: int = Bitboard64.BOARD_SIZE - height
	for oy in range(max_oy + 1):
		for ox in range(max_ox + 1):
			if can_fit_at(board, ox, oy):
				return true
	return false


func clone() -> BlockPiece:
	return BlockPiece.from_cells(cells, parent_offset)


func to_dict() -> Dictionary:
	var serialized_cells: Array[Dictionary] = []
	for entry in cells:
		var cdata: CellData = entry["data"]
		serialized_cells.append({
			"x": int(entry["x"]),
			"y": int(entry["y"]),
			"data": cdata.to_dict(),
		})
	return {
		"parent_offset": {"x": parent_offset.x, "y": parent_offset.y},
		"cells": serialized_cells,
	}


static func from_dict(d: Dictionary) -> BlockPiece:
	var raw_cells: Array[Dictionary] = []
	var cells_val: Variant = d.get("cells", [])
	if cells_val is Array:
		for item in cells_val:
			if item is Dictionary:
				var data_dict: Variant = item.get("data", {})
				var cdata := CellData.from_dict(data_dict) if data_dict is Dictionary else CellData.normal()
				raw_cells.append({
					"x": int(item.get("x", 0)),
					"y": int(item.get("y", 0)),
					"data": cdata,
				})
	var p_off := Vector2i.ZERO
	var off_val: Variant = d.get("parent_offset", {})
	if off_val is Dictionary:
		p_off = Vector2i(int(off_val.get("x", 0)), int(off_val.get("y", 0)))
	return BlockPiece.from_cells(raw_cells, p_off)
