class_name GridSeamSlasher
extends RefCounted

## Interactive and static grid-seam slash engine on a piece's (W+1) x (H+1) seam lattice.
## Allows straight cuts and 90-degree L-cuts from outer border to outer border yielding 2 pieces.

var root_piece: BlockPiece = null
var active_constraints: CutConstraints = null
var path: Array[Vector2i] = []
var has_turned: bool = false
var is_active: bool = false


func reset() -> void:
	root_piece = null; active_constraints = null
	path.clear(); has_turned = false; is_active = false


func start_cut(piece: BlockPiece, start_vertex: Vector2i, constraints: CutConstraints = null) -> bool:
	reset()
	if piece == null or piece.cells.is_empty(): return false
	if not is_border_vertex(start_vertex, piece.width, piece.height): return false
	root_piece = piece; active_constraints = constraints
	path.append(start_vertex); is_active = true
	return true


func step_vertex(next_v: Vector2i) -> bool:
	if not is_active or root_piece == null or path.is_empty():
		return false
	var w: int = root_piece.width
	var h: int = root_piece.height
	if next_v.x < 0 or next_v.x > w or next_v.y < 0 or next_v.y > h:
		return false

	var last: Vector2i = path[path.size() - 1]
	if absi(next_v.x - last.x) + absi(next_v.y - last.y) != 1:
		return false

	# Backtrack cleanly; recompute has_turned so backing across the corner unlocks turning.
	if path.size() >= 2 and next_v == path[path.size() - 2]:
		path.pop_back()
		has_turned = SlashBfsHelper.path_has_turn(path)
		return true

	# Reject self-intersection and extending past a border-to-border cut (ignore slides along start border).
	if path.has(next_v): return false
	if path.size() >= 2 and is_border_vertex(last, w, h) and not _all_on_same_border(path, w, h): return false
	if active_constraints != null and not active_constraints.is_segment_allowed(last, next_v, w, h): return false

	if path.size() >= 2:
		var prev_axis: int = SlashBfsHelper.segment_axis(path[path.size() - 2], last)
		var next_axis: int = SlashBfsHelper.segment_axis(last, next_v)
		if next_axis != prev_axis:
			if has_turned:
				return false
			has_turned = true

	path.append(next_v)
	return true


func get_path() -> Array[Vector2i]:
	return path.duplicate()


func evaluate_current() -> Dictionary:
	if root_piece == null: return _invalid_result(0)
	return evaluate_path(root_piece, path, active_constraints)


static func is_border_vertex(v: Vector2i, w: int, h: int) -> bool:
	return SlashBfsHelper.is_border_vertex(v, w, h)


static func make_uncut_context() -> Dictionary:
	return {
		"was_uncut": true,
		"was_straight_cut": false,
		"equal_sizes": false,
		"cut_adjacent_count": 0,
	}


static func evaluate_path(piece: BlockPiece, cut_path: Array[Vector2i], constraints: CutConstraints = null) -> Dictionary:
	if piece == null or piece.cells.is_empty() or cut_path.size() < 2:
		return _invalid_result(1 if piece != null and not piece.cells.is_empty() else 0)
	if not SlashBfsHelper.is_valid_geometry(cut_path, piece.width, piece.height):
		return _invalid_result(1)
	if constraints != null and not constraints.is_empty():
		if constraints.forbid_straight and not SlashBfsHelper.path_has_turn(cut_path):
			return _invalid_result(1)
		if not constraints.is_path_allowed(cut_path, piece.width, piece.height):
			return _invalid_result(1)

	var walls: Dictionary = SlashBfsHelper.build_wall_set(cut_path)
	var split: Dictionary = SlashBfsHelper.split_by_walls(piece, walls)
	var components: int = int(split["components"])
	if components != 2:
		return _invalid_result(components)

	var piece_a: BlockPiece = split["piece_a"]
	var piece_b: BlockPiece = split["piece_b"]
	return {
		"valid": true,
		"components": 2,
		"piece_a": piece_a,
		"piece_b": piece_b,
		"slash_context": {
			"was_uncut": false,
			"was_straight_cut": not SlashBfsHelper.path_has_turn(cut_path),
			"equal_sizes": piece_a.cell_count() == piece_b.cell_count(),
			"cut_adjacent_count": int(split["cut_adjacent_count"]),
		},
	}


static func enumerate_valid_splits(piece: BlockPiece, constraints: CutConstraints = null) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if piece == null or piece.cells.is_empty(): return results
	var w: int = piece.width; var h: int = piece.height; var seen_pairs: Dictionary = {}
	var active_cons: CutConstraints = constraints if (constraints != null and not constraints.is_empty()) else null
	var lock_axis: int = active_cons.locked_axis if active_cons != null else CutConstraints.AxisLock.NONE
	var no_straight: bool = active_cons.forbid_straight if active_cons != null else false

	if not no_straight and lock_axis != CutConstraints.AxisLock.VERTICAL:
		for vx in range(1, w):
			var vp: Array[Vector2i] = []
			for vy in range(h + 1): vp.append(Vector2i(vx, vy))
			_try_record_split(piece, vp, seen_pairs, results, active_cons)
	if not no_straight and lock_axis != CutConstraints.AxisLock.HORIZONTAL:
		for vy in range(1, h):
			var hp: Array[Vector2i] = []
			for vx in range(w + 1): hp.append(Vector2i(vx, vy))
			_try_record_split(piece, hp, seen_pairs, results, active_cons)
	if lock_axis == CutConstraints.AxisLock.NONE:
		for vx in range(1, w):
			for vy in range(1, h):
				for dx in [-1, 1]:
					for dy in [-1, 1]:
						_try_record_split(piece, SlashBfsHelper.build_l_path(vx, vy, dx, dy, w, h), seen_pairs, results, active_cons)
	return results


static func _try_record_split(piece: BlockPiece, cut_path: Array[Vector2i], seen: Dictionary, out: Array[Dictionary], constraints: CutConstraints = null) -> void:
	var res: Dictionary = evaluate_path(piece, cut_path, constraints)
	if not bool(res["valid"]): return
	var key: String = SlashBfsHelper.canonical_pair_key(res["piece_a"], res["piece_b"])
	if seen.has(key): return
	seen[key] = true; res["path"] = cut_path; out.append(res)


static func _all_on_same_border(pts: Array[Vector2i], w: int, h: int) -> bool:
	var l := true; var r := true; var t := true; var b := true
	for v in pts:
		if v.x != 0: l = false
		if v.x != w: r = false
		if v.y != 0: t = false
		if v.y != h: b = false
	return l or r or t or b


static func _invalid_result(components: int) -> Dictionary:
	return {"valid": false, "components": components, "piece_a": null, "piece_b": null, "slash_context": {}}
