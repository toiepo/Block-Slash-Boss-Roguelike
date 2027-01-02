class_name SlashInputController
extends RefCounted

## Handles forgiving grid-seam snapping, fast-swipe interpolation, and live split offsets.

const SNAP_RADIUS_FACTOR: float = 0.48
const BORDER_START_MARGIN: float = 1.35
const LIVE_SPLIT_GAP_PX: float = 10.0

var slasher := GridSeamSlasher.new()
var active: bool = false
var last_eval: Dictionary = {}


func reset() -> void:
	slasher.reset()
	active = false
	last_eval = {}


func begin_drag(local_pos: Vector2, root_piece: BlockPiece, grid_origin: Vector2, cell_px: float, constraints: CutConstraints = null) -> bool:
	reset()
	if root_piece == null or cell_px <= 1.0:
		return false
	var w: int = root_piece.width
	var h: int = root_piece.height
	var start_v: Vector2i = _find_nearest_border_vertex(local_pos, grid_origin, cell_px, w, h)
	if start_v.x < 0:
		return false
	if slasher.start_cut(root_piece, start_v, constraints):
		active = true
		last_eval = slasher.evaluate_current()
		return true
	return false


func update_drag(local_pos: Vector2, grid_origin: Vector2, cell_px: float) -> bool:
	if not active or slasher.root_piece == null or cell_px <= 1.0:
		return false
	var w: int = slasher.root_piece.width
	var h: int = slasher.root_piece.height
	var target: Vector2i = _snap_vertex(local_pos, grid_origin, cell_px, w, h)
	if target.x < 0:
		return false

	var changed: bool = false
	var guard: int = 0
	while guard < 16:
		guard += 1
		var cur: Vector2i = slasher.path[slasher.path.size() - 1]
		if target == cur:
			break
		var step_v: Vector2i = _next_step_toward(cur, target)
		if slasher.step_vertex(step_v):
			changed = true
		elif cur.x != target.x and cur.y != target.y:
			# Fallback to the alternate orthogonal axis when the primary axis is locked after turning.
			var alt_v: Vector2i = cur + (Vector2i(0, signi(target.y - cur.y)) if step_v.x != cur.x else Vector2i(signi(target.x - cur.x), 0))
			if slasher.step_vertex(alt_v):
				changed = true
			else:
				break
		else:
			break

	if changed:
		last_eval = slasher.evaluate_current()
	return changed


func end_drag() -> Dictionary:
	if not active:
		return {"valid": false, "components": 0, "piece_a": null, "piece_b": null, "slash_context": {}}
	var res: Dictionary = slasher.evaluate_current()
	active = false
	last_eval = res
	return res


func get_path() -> Array[Vector2i]:
	return slasher.get_path()


func is_current_valid() -> bool:
	return bool(last_eval.get("valid", false))


static func compute_split_offsets(piece_a: BlockPiece, piece_b: BlockPiece, sep_px: float = LIVE_SPLIT_GAP_PX) -> Array[Vector2]:
	if piece_a == null or piece_b == null:
		return [Vector2.ZERO, Vector2.ZERO]
	var ca: Vector2 = _centroid_in_parent(piece_a)
	var cb: Vector2 = _centroid_in_parent(piece_b)
	var delta: Vector2 = cb - ca
	if delta.length_squared() < 0.001:
		delta = Vector2(1.0, 0.0)
	var dir: Vector2 = delta.normalized()
	return [-dir * (sep_px * 0.5), dir * (sep_px * 0.5)]


static func _centroid_in_parent(piece: BlockPiece) -> Vector2:
	if piece.cells.is_empty():
		return Vector2(piece.parent_offset)
	var acc := Vector2.ZERO
	for entry in piece.cells:
		acc += Vector2(float(piece.parent_offset.x + int(entry["x"])), float(piece.parent_offset.y + int(entry["y"])))
	return acc / float(piece.cells.size())


static func _find_nearest_border_vertex(local_pos: Vector2, grid_origin: Vector2, cell_px: float, w: int, h: int) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_dist: float = cell_px * BORDER_START_MARGIN
	for vy in range(h + 1):
		for vx in range(w + 1):
			if not GridSeamSlasher.is_border_vertex(Vector2i(vx, vy), w, h):
				continue
			var vp := grid_origin + Vector2(vx, vy) * cell_px
			var d: float = local_pos.distance_to(vp)
			if d <= best_dist:
				best_dist = d
				best = Vector2i(vx, vy)
	return best


static func _snap_vertex(local_pos: Vector2, grid_origin: Vector2, cell_px: float, w: int, h: int) -> Vector2i:
	var rel: Vector2 = (local_pos - grid_origin) / cell_px
	var vx: int = clampi(int(round(rel.x)), 0, w)
	var vy: int = clampi(int(round(rel.y)), 0, h)
	var vp := grid_origin + Vector2(vx, vy) * cell_px
	if local_pos.distance_to(vp) <= cell_px * SNAP_RADIUS_FACTOR:
		return Vector2i(vx, vy)
	return Vector2i(-1, -1)


static func _next_step_toward(cur: Vector2i, target: Vector2i) -> Vector2i:
	var dx: int = target.x - cur.x
	var dy: int = target.y - cur.y
	if absi(dx) >= absi(dy):
		return cur + Vector2i(signi(dx), 0)
	return cur + Vector2i(0, signi(dy))


static func is_point_in_piece(pos: Vector2, piece: BlockPiece, origin: Vector2, cell_px: float) -> bool:
	if piece == null: return false
	for entry in piece.cells:
		if Rect2(origin + Vector2(int(entry["x"]), int(entry["y"])) * cell_px, Vector2(cell_px, cell_px)).has_point(pos):
			return true
	return false


static func dist_to_border_vertex(pos: Vector2, piece: BlockPiece, origin: Vector2, cell_px: float) -> float:
	if piece == null: return 99999.0
	var best: float = 99999.0
	for vy in range(piece.height + 1):
		for vx in range(piece.width + 1):
			if GridSeamSlasher.is_border_vertex(Vector2i(vx, vy), piece.width, piece.height):
				best = minf(best, pos.distance_to(origin + Vector2(vx, vy) * cell_px))
	return best
