class_name Bitboard64
extends RefCounted

## Pure 64-bit bitboard utilities for an 8x8 grid.
## GDScript int is signed 64-bit (bit 63 is the sign bit).
## Never use arithmetic right-shift (>>) on board masks; use mask checks instead.

const BOARD_SIZE: int = 8
const CELL_COUNT: int = 64
const ROW_BASE: int = 0xFF
const COL_BASE: int = 0x0101010101010101


static func bit_index(x: int, y: int) -> int:
	return y * BOARD_SIZE + x


static func bit_mask(x: int, y: int) -> int:
	if not is_in_bounds(x, y):
		return 0
	return 1 << (y * BOARD_SIZE + x)


static func is_in_bounds(x: int, y: int) -> bool:
	return x >= 0 and x < BOARD_SIZE and y >= 0 and y < BOARD_SIZE


static func is_occupied(board: int, x: int, y: int) -> bool:
	if not is_in_bounds(x, y):
		return false
	return (board & (1 << (y * BOARD_SIZE + x))) != 0


static func set_bit(board: int, x: int, y: int) -> int:
	if not is_in_bounds(x, y):
		return board
	return board | (1 << (y * BOARD_SIZE + x))


static func clear_bit(board: int, x: int, y: int) -> int:
	if not is_in_bounds(x, y):
		return board
	return board & ~(1 << (y * BOARD_SIZE + x))


static func row_mask(y: int) -> int:
	if y < 0 or y >= BOARD_SIZE:
		return 0
	return ROW_BASE << (y * BOARD_SIZE)


static func col_mask(x: int) -> int:
	if x < 0 or x >= BOARD_SIZE:
		return 0
	return COL_BASE << x


static func popcount(board: int) -> int:
	# Brian Kernighan's loop is safe for signed 64-bit ints, including bit 63 and -1.
	var b: int = board
	var count: int = 0
	while b != 0:
		b = b & (b - 1)
		count += 1
	return count


static func get_full_lines(board: int) -> Dictionary:
	var rows: Array[int] = []
	var cols: Array[int] = []
	var clear_mask: int = 0

	for y in range(BOARD_SIZE):
		var rm: int = row_mask(y)
		if (board & rm) == rm:
			rows.append(y)
			clear_mask |= rm

	for x in range(BOARD_SIZE):
		var cm: int = col_mask(x)
		if (board & cm) == cm:
			cols.append(x)
			clear_mask |= cm

	return {
		"rows": rows,
		"cols": cols,
		"clear_mask": clear_mask,
		"clear_count": rows.size() + cols.size(),
	}


static func make_3x3_mask(ox: int, oy: int) -> int:
	var mask: int = 0
	for dy in range(3):
		var y: int = oy + dy
		if y < 0 or y >= BOARD_SIZE:
			continue
		for dx in range(3):
			var x: int = ox + dx
			if x < 0 or x >= BOARD_SIZE:
				continue
			mask |= 1 << (y * BOARD_SIZE + x)
	return mask


static func find_densest_3x3(board: int) -> Vector2i:
	var best_origin := Vector2i(0, 0)
	var best_count: int = -1
	for oy in range(BOARD_SIZE - 2):
		for ox in range(BOARD_SIZE - 2):
			var count: int = popcount(board & make_3x3_mask(ox, oy))
			if count > best_count:
				best_count = count
				best_origin = Vector2i(ox, oy)
	return best_origin
