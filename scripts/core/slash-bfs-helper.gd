class_name SlashBfsHelper
extends RefCounted

## Static BFS / wall-mapping helpers for grid-seam polyomino splitting.

const DIRS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(-1, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
]


static func edge_key(a: Vector2i, b: Vector2i) -> String:
	if a.y < b.y or (a.y == b.y and a.x < b.x):
		return "%d,%d|%d,%d" % [a.x, a.y, b.x, b.y]
	return "%d,%d|%d,%d" % [b.x, b.y, a.x, a.y]


static func build_wall_set(path: Array[Vector2i]) -> Dictionary:
	var walls: Dictionary = {}
	for i in range(path.size() - 1):
		var v0: Vector2i = path[i]
		var v1: Vector2i = path[i + 1]
		if v0.y == v1.y:
			# Horizontal seam segment blocks vertical adjacency between rows vy-1 and vy.
			var min_vx: int = mini(v0.x, v1.x)
			var vy: int = v0.y
			walls[edge_key(Vector2i(min_vx, vy - 1), Vector2i(min_vx, vy))] = true
		elif v0.x == v1.x:
			# Vertical seam segment blocks horizontal adjacency between cols vx-1 and vx.
			var vx: int = v0.x
			var min_vy: int = mini(v0.y, v1.y)
			walls[edge_key(Vector2i(vx - 1, min_vy), Vector2i(vx, min_vy))] = true
	return walls


static func split_by_walls(root_piece: BlockPiece, walls: Dictionary) -> Dictionary:
	if root_piece == null or root_piece.cells.is_empty():
		return {"components": 0, "piece_a": null, "piece_b": null, "cut_adjacent_count": 0}

	var cell_map: Dictionary = {}
	for entry in root_piece.cells:
		var pos := Vector2i(int(entry["x"]), int(entry["y"]))
		cell_map[pos] = entry["data"]

	var adj_map: Dictionary = {}
	var cut_adj_count: int = 0
	for pos_key in cell_map.keys():
		var pos: Vector2i = pos_key
		var touches: bool = false
		for d in DIRS:
			if walls.has(edge_key(pos, pos + d)):
				touches = true
				cut_adj_count += 1
				break
		adj_map[pos] = touches

	var visited: Dictionary = {}
	var groups: Array = []

	for pos_key in cell_map.keys():
		var start: Vector2i = pos_key
		if visited.has(start):
			continue
		var group: Array[Dictionary] = []
		var queue: Array[Vector2i] = [start]
		visited[start] = true
		var head: int = 0
		while head < queue.size():
			var cur: Vector2i = queue[head]
			head += 1
			group.append({"x": cur.x, "y": cur.y, "data": cell_map[cur]})
			for d in DIRS:
				var nxt: Vector2i = cur + d
				if not cell_map.has(nxt) or visited.has(nxt):
					continue
				if walls.has(edge_key(cur, nxt)):
					continue
				visited[nxt] = true
				queue.append(nxt)
		groups.append(group)

	var piece_a: BlockPiece = null
	var piece_b: BlockPiece = null
	if groups.size() == 2:
		piece_a = _build_sub_piece(groups[0], adj_map)
		piece_b = _build_sub_piece(groups[1], adj_map)

	return {
		"components": groups.size(),
		"piece_a": piece_a,
		"piece_b": piece_b,
		"cut_adjacent_count": cut_adj_count,
	}


static func canonical_pair_key(piece_a: BlockPiece, piece_b: BlockPiece) -> String:
	var ma: int = piece_a.to_board_mask(0, 0)
	var mb: int = piece_b.to_board_mask(0, 0)
	return "%d:%d" % [mini(ma, mb), maxi(ma, mb)]


static func _build_sub_piece(group: Array[Dictionary], adj_map: Dictionary) -> BlockPiece:
	var min_x: int = 2147483647
	var min_y: int = 2147483647
	for entry in group:
		var cx: int = int(entry["x"])
		var cy: int = int(entry["y"])
		if cx < min_x:
			min_x = cx
		if cy < min_y:
			min_y = cy
	var sub: BlockPiece = BlockPiece.from_cells(group, Vector2i(min_x, min_y))
	for entry in sub.cells:
		var orig_pos := Vector2i(min_x + int(entry["x"]), min_y + int(entry["y"]))
		(entry["data"] as CellData).cut_adjacent = bool(adj_map.get(orig_pos, false))
	return sub


static func is_border_vertex(v: Vector2i, w: int, h: int) -> bool:
	return v.x == 0 or v.x == w or v.y == 0 or v.y == h


static func segment_axis(a: Vector2i, b: Vector2i) -> int:
	return 0 if a.y == b.y else 1


static func path_has_turn(cut_path: Array[Vector2i]) -> bool:
	if cut_path.size() < 3:
		return false
	var first_axis: int = segment_axis(cut_path[0], cut_path[1])
	for i in range(1, cut_path.size() - 1):
		if segment_axis(cut_path[i], cut_path[i + 1]) != first_axis:
			return true
	return false


static func is_valid_geometry(cut_path: Array[Vector2i], w: int, h: int) -> bool:
	if not is_border_vertex(cut_path[0], w, h) or not is_border_vertex(cut_path[cut_path.size() - 1], w, h):
		return false
	var visited: Dictionary = {cut_path[0]: true}
	var turns: int = 0
	var prev_axis: int = -1
	for i in range(cut_path.size() - 1):
		var a: Vector2i = cut_path[i]
		var b: Vector2i = cut_path[i + 1]
		if b.x < 0 or b.x > w or b.y < 0 or b.y > h:
			return false
		if absi(b.x - a.x) + absi(b.y - a.y) != 1 or visited.has(b):
			return false
		visited[b] = true
		var axis: int = segment_axis(a, b)
		if prev_axis != -1 and axis != prev_axis:
			turns += 1
			if turns > 1:
				return false
		prev_axis = axis
	return true


static func build_l_path(vx: int, vy: int, dx: int, dy: int, w: int, h: int) -> Array[Vector2i]:
	var pts: Array[Vector2i] = []
	var cur_x: int = 0 if dx < 0 else w
	while cur_x != vx:
		pts.append(Vector2i(cur_x, vy))
		cur_x -= dx
	pts.append(Vector2i(vx, vy))
	var end_y: int = 0 if dy < 0 else h
	var cur_y: int = vy + dy
	while (dy < 0 and cur_y >= end_y) or (dy > 0 and cur_y <= end_y):
		pts.append(Vector2i(vx, cur_y))
		cur_y += dy
	return pts
