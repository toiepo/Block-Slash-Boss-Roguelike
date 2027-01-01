class_name CutSeamDotsPainter
extends RefCounted

## Clean-Idle seam renderer: subtle internal seams when idle; glowing outward-offset circles only while cutting.


static func compute_valid_paths(piece: BlockPiece, constraints: CutConstraints = null) -> Array:
	var out: Array = []
	if piece == null or piece.cells.is_empty(): return out
	var w: int = piece.width; var h: int = piece.height
	var cons: CutConstraints = constraints if (constraints != null and not constraints.is_empty()) else null
	var lock_axis: int = cons.locked_axis if cons != null else CutConstraints.AxisLock.NONE
	var no_straight: bool = cons.forbid_straight if cons != null else false

	if not no_straight and lock_axis != CutConstraints.AxisLock.VERTICAL:
		for vx in range(1, w):
			var vp: Array[Vector2i] = []
			for vy in range(h + 1): vp.append(Vector2i(vx, vy))
			if bool(GridSeamSlasher.evaluate_path(piece, vp, cons)["valid"]): out.append(vp)
	if not no_straight and lock_axis != CutConstraints.AxisLock.HORIZONTAL:
		for vy in range(1, h):
			var hp: Array[Vector2i] = []
			for vx in range(w + 1): hp.append(Vector2i(vx, vy))
			if bool(GridSeamSlasher.evaluate_path(piece, hp, cons)["valid"]): out.append(hp)
	if lock_axis == CutConstraints.AxisLock.NONE:
		for vx in range(1, w):
			for vy in range(1, h):
				for dx in [-1, 1]:
					for dy in [-1, 1]:
						var lp: Array[Vector2i] = SlashBfsHelper.build_l_path(vx, vy, dx, dy, w, h)
						if bool(GridSeamSlasher.evaluate_path(piece, lp, cons)["valid"]): out.append(lp)
	return out


static func compute_cuttable_seams(piece: BlockPiece, constraints: CutConstraints = null) -> Array:
	var seams: Array = []
	if piece == null or piece.cells.is_empty(): return seams
	var occ: Dictionary = _build_occ(piece)
	var cons: CutConstraints = constraints if (constraints != null and not constraints.is_empty()) else null
	var w: int = piece.width; var h: int = piece.height
	for k in occ.keys():
		var c: Vector2i = k
		if occ.has(Vector2i(c.x + 1, c.y)):
			var a := Vector2i(c.x + 1, c.y); var b := Vector2i(c.x + 1, c.y + 1)
			if cons == null or cons.is_segment_allowed(a, b, w, h): seams.append([a, b])
		if occ.has(Vector2i(c.x, c.y + 1)):
			var a2 := Vector2i(c.x, c.y + 1); var b2 := Vector2i(c.x + 1, c.y + 1)
			if cons == null or cons.is_segment_allowed(a2, b2, w, h): seams.append([a2, b2])
	return seams


static func compute_contour_dots(piece: BlockPiece, constraints: CutConstraints = null, precomputed_paths: Array = []) -> Array[Vector2i]:
	var dots: Array[Vector2i] = []
	if piece == null or piece.cells.is_empty(): return dots
	var occ: Dictionary = _build_occ(piece)
	var paths: Array = precomputed_paths if not precomputed_paths.is_empty() else compute_valid_paths(piece, constraints)
	var seen: Dictionary = {}
	for raw_p in paths:
		for v in raw_p:
			var pt: Vector2i = v
			if seen.has(pt): continue
			if _is_contour_vertex(pt, occ):
				seen[pt] = true; dots.append(pt)
	return dots


static func get_visible_dot_count(is_dragging: bool, dots_alpha: float, contour_dots: Array[Vector2i]) -> int:
	return contour_dots.size() if (is_dragging or dots_alpha > 0.01) else 0


static func draw_idle_seams(canvas: CanvasItem, seams: Array, origin: Vector2, cell_px: float, skin_id: String) -> void:
	if seams.is_empty(): return
	var base: Color = EndlessSkinConfig.get_skin(skin_id)["slash_color"]
	var col := Color(base.r, base.g, base.b, 0.22)
	for seg in seams:
		canvas.draw_line(origin + Vector2(seg[0]) * cell_px, origin + Vector2(seg[1]) * cell_px, col, 1.5, true)


static func draw_dots(
	canvas: CanvasItem,
	dots: Array[Vector2i],
	valid_paths: Array,
	active_drag_path: Array[Vector2i],
	is_dragging: bool,
	origin: Vector2,
	cell_px: float,
	skin_id: String,
	fade_alpha: float,
	piece: BlockPiece = null
) -> void:
	if dots.is_empty() or fade_alpha <= 0.01: return
	var occ: Dictionary = _build_occ(piece) if piece != null else {}
	var target_pts: Dictionary = {}
	if is_dragging and not active_drag_path.is_empty():
		for raw_p in valid_paths:
			var p: Array[Vector2i] = raw_p
			if _matches_prefix(p, active_drag_path) or _matches_prefix(_reversed(p), active_drag_path):
				target_pts[p[p.size() - 1]] = true
				target_pts[p[0]] = true
				var corner := _find_corner(p)
				if corner.x >= 0: target_pts[corner] = true

	var halo_base: Color = EndlessSkinConfig.get_skin(skin_id)["slash_color"]
	for v in dots:
		var out_dir: Vector2 = _outward_offset(v, occ) if not occ.is_empty() else Vector2.ZERO
		var pt := origin + Vector2(v) * cell_px + out_dir * 5.5
		var a: float = 0.72 * fade_alpha
		var sc: float = 1.0
		if is_dragging and not active_drag_path.is_empty():
			if active_drag_path.has(v): a = 0.96 * fade_alpha; sc = 1.12
			elif target_pts.has(v): a = 1.0 * fade_alpha; sc = 1.25
			else: a = 0.20 * fade_alpha; sc = 0.85
		canvas.draw_circle(pt, 7.6 * sc, Color(halo_base.r, halo_base.g, halo_base.b, 0.34 * a))
		canvas.draw_circle(pt, 3.5 * sc, Color(1.0, 1.0, 1.0, a))


static func _build_occ(piece: BlockPiece) -> Dictionary:
	var occ: Dictionary = {}
	if piece == null: return occ
	for e in piece.cells: occ[Vector2i(int(e["x"]), int(e["y"]))] = true
	return occ


static func _outward_offset(v: Vector2i, occ: Dictionary) -> Vector2:
	var inward := Vector2.ZERO
	for off in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		if occ.has(v + off): inward += Vector2(float(off.x) + 0.5, float(off.y) + 0.5)
	return (-inward).normalized() if inward.length_squared() > 0.01 else Vector2.ZERO


static func _is_contour_vertex(v: Vector2i, occ: Dictionary) -> bool:
	var cnt: int = 0
	if occ.has(Vector2i(v.x - 1, v.y - 1)): cnt += 1
	if occ.has(Vector2i(v.x, v.y - 1)): cnt += 1
	if occ.has(Vector2i(v.x - 1, v.y)): cnt += 1
	if occ.has(Vector2i(v.x, v.y)): cnt += 1
	return cnt >= 1 and cnt <= 3


static func _matches_prefix(full_path: Array[Vector2i], prefix: Array[Vector2i]) -> bool:
	if prefix.size() > full_path.size(): return false
	for i in range(prefix.size()):
		if full_path[i] != prefix[i]: return false
	return true


static func _reversed(p: Array[Vector2i]) -> Array[Vector2i]:
	var r: Array[Vector2i] = []
	for i in range(p.size() - 1, -1, -1): r.append(p[i])
	return r


static func _find_corner(p: Array[Vector2i]) -> Vector2i:
	for i in range(1, p.size() - 1):
		if SlashBfsHelper.segment_axis(p[i - 1], p[i]) != SlashBfsHelper.segment_axis(p[i], p[i + 1]):
			return p[i]
	return Vector2i(-1, -1)
