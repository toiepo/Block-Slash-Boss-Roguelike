class_name EndlessScoreCalculator
extends RefCounted

## Block Blast-style high-scale scoring calculator for Endless mode.

const PLACEMENT_PTS_PER_CELL: int = 10
const BASE_LINE_SCORES: Array[int] = [0, 200, 600, 1400, 2800]
const COMBO_STEP: float = 0.5
const MAX_ENDLESS_DOUBLE_MULT: float = 8.0
const UNCUT_MULT: float = 1.5
const EQUAL_SIZES_MULT: float = 1.2
const ALL_CLEAR_BASE: int = 5000


static func calculate_placement_points(cell_count: int) -> int:
	return maxi(0, cell_count) * PLACEMENT_PTS_PER_CELL


static func get_combo_mult(combo_streak: int) -> float:
	return 1.0 + COMBO_STEP * float(maxi(0, combo_streak - 1))


static func get_slash_mult(slash_context: Dictionary) -> float:
	if bool(slash_context.get("was_uncut", false)):
		return UNCUT_MULT
	if bool(slash_context.get("equal_sizes", false)):
		return EQUAL_SIZES_MULT
	return 1.0


static func calculate_clear(
	cleared_cells: Array[CellData],
	clear_count: int,
	combo_streak: int,
	slash_context: Dictionary = {},
	is_all_clear: bool = false
) -> Dictionary:
	if clear_count <= 0:
		return {
			"base_multi_line": 0,
			"combo_mult": 1.0,
			"double_count": 0,
			"double_mult": 1.0,
			"slash_mult": 1.0,
			"clear_points": 0,
			"is_all_clear": false,
			"all_clear_bonus": 0,
			"total_clear_points": 0,
		}

	var idx: int = mini(clear_count, BASE_LINE_SCORES.size() - 1)
	var base_multi_line: int = BASE_LINE_SCORES[idx]
	var double_count: int = 0
	for cell in cleared_cells:
		if cell != null and cell.is_double():
			double_count += 1
	var double_mult: float = minf(pow(2.0, float(double_count)), MAX_ENDLESS_DOUBLE_MULT)
	var combo_mult: float = get_combo_mult(combo_streak)
	var slash_mult: float = get_slash_mult(slash_context)
	var clear_points: int = int(round(float(base_multi_line) * combo_mult * double_mult * slash_mult))
	var all_clear_bonus: int = int(round(float(ALL_CLEAR_BASE) * combo_mult)) if is_all_clear else 0

	return {
		"base_multi_line": base_multi_line,
		"combo_mult": combo_mult,
		"double_count": double_count,
		"double_mult": double_mult,
		"slash_mult": slash_mult,
		"clear_points": clear_points,
		"is_all_clear": is_all_clear,
		"all_clear_bonus": all_clear_bonus,
		"total_clear_points": clear_points + all_clear_bonus,
	}


static func calculate_preview(
	piece_cell_count: int,
	cleared_cells: Array[CellData],
	clear_count: int,
	next_combo: int,
	slash_context: Dictionary,
	is_all_clear: bool
) -> Dictionary:
	var place_pts: int = calculate_placement_points(piece_cell_count)
	var clr: Dictionary = calculate_clear(cleared_cells, clear_count, next_combo, slash_context, is_all_clear)
	var total_clr: int = int(clr["total_clear_points"])
	var total_pts: int = place_pts + total_clr
	var badge: String = ""
	if clear_count > 0:
		badge = "+%s" % format_score(total_pts)
		if is_all_clear:
			badge += " ★ALL CLEAR"
	return {
		"placement_points": place_pts,
		"total_clear_points": total_clr,
		"total_points": total_pts,
		"is_all_clear": is_all_clear and clear_count > 0,
		"badge": badge,
	}


static func format_score(val: int) -> String:
	var neg: bool = val < 0
	var s: String = str(absi(val))
	var out: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return ("-" + out) if neg else out
