class_name BlockSkinPainter
extends RefCounted

## Draws Endless blocks, board frames, and cutting trays for chunky_toy, cyber_neon, and dark_fantasy.

static var _sb := StyleBoxFlat.new()


static func resolve_color(cell_data: CellData, skin_id: String) -> Color:
	if cell_data.type == CellData.Type.DOUBLE: return Color("#A855F7")
	if cell_data.type == CellData.Type.BOMB: return Color("#EA580C")
	if cell_data.type == CellData.Type.GARBAGE: return Color("#475569")
	var cols: Array = EndlessSkinConfig.get_skin(skin_id)["block_colors"]
	return cols[cell_data.color_variant % cols.size()]


static func draw_cell(canvas: CanvasItem, rect: Rect2, cell_data: CellData, skin_id: String, alpha: float = 1.0, glow: bool = false, sheen: float = 0.0, color_override: Color = Color(0, 0, 0, 0)) -> void:
	if cell_data == null or cell_data.is_empty(): return
	var inner := rect.grow(-maxf(2.0, rect.size.x * 0.055))
	var col: Color = color_override if color_override.a > 0.01 else resolve_color(cell_data, skin_id)
	match skin_id:
		"cyber_neon": _draw_neon_cell(canvas, inner, col, cell_data, alpha, glow)
		"dark_fantasy": _draw_gem_cell(canvas, inner, col, cell_data, alpha, glow)
		_: _draw_chunky_cell(canvas, inner, col, cell_data, alpha, glow)
	if cell_data.type == CellData.Type.DOUBLE:
		var pulse_sheen: float = fmod(sheen / 2.2, 1.0) if sheen > 0.0 else 0.0
		_draw_double_sheen(canvas, inner, pulse_sheen, alpha)
		CellDrawHelper._draw_double_badge(canvas, inner, alpha)
	elif cell_data.type == CellData.Type.BOMB:
		CellDrawHelper._draw_bomb_icon(canvas, inner, alpha)
		var spark_a: float = 0.45 + 0.55 * absf(sin(sheen * 11.0))
		var tip := inner.position + Vector2(inner.size.x * 0.68, inner.size.y * 0.22)
		canvas.draw_circle(tip, 4.2, Color(1.0, 0.85, 0.25, spark_a * alpha))
		canvas.draw_circle(tip, 2.0, Color(1, 1, 1, spark_a * alpha))
	elif cell_data.type == CellData.Type.GARBAGE:
		CellDrawHelper._draw_garbage_cracks(canvas, inner, alpha)
	if cell_data.is_steel:
		_draw_steel_frame(canvas, inner, alpha)


static func draw_piece(canvas: CanvasItem, piece: BlockPiece, origin_px: Vector2, cell_px: float, skin_id: String, alpha: float = 1.0, sheen: float = 0.0) -> void:
	if piece == null: return
	for e in piece.cells:
		var r := Rect2(origin_px.x + float(e["x"]) * cell_px, origin_px.y + float(e["y"]) * cell_px, cell_px, cell_px)
		draw_cell(canvas, r, e["data"], skin_id, alpha, false, sheen)


static func _draw_chunky_cell(canvas: CanvasItem, r: Rect2, col: Color, cd: CellData, alpha: float, glow: bool) -> void:
	var c := col; c.a *= alpha
	var rim: Color = Color("#FFE46B") if (glow or cd.type == CellData.Type.DOUBLE) else c.darkened(0.48)
	rim.a = alpha
	var rad: int = int(minf(9.0, r.size.x * 0.22))
	_sb.bg_color = c.darkened(0.32); _sb.border_color = rim
	_sb.set_border_width_all(3 if glow else 2); _sb.set_corner_radius_all(rad)
	canvas.draw_style_box(_sb, r)
	var face := Rect2(r.position.x + 2.0, r.position.y + 2.0, r.size.x - 7.0, r.size.y - 8.0)
	var hi_side := c.lightened(0.22); hi_side.a = alpha
	_sb.bg_color = hi_side; _sb.set_border_width_all(0); _sb.set_corner_radius_all(int(minf(7.0, face.size.x * 0.18)))
	canvas.draw_style_box(_sb, Rect2(face.position, face.size + Vector2(1.5, 1.5)))
	_sb.bg_color = c; canvas.draw_style_box(_sb, Rect2(face.position + Vector2(2.0, 2.0), face.size - Vector2(2.0, 2.0)))
	var hi := Color(1, 1, 1, 0.48 * alpha)
	_sb.bg_color = hi; _sb.set_border_width_all(0); _sb.set_corner_radius_all(4)
	var pill_w: float = maxf(8.0, face.size.x * 0.44)
	canvas.draw_style_box(_sb, Rect2(face.position + Vector2(6, 4), Vector2(pill_w, maxf(5.0, face.size.y * 0.14))))
	canvas.draw_circle(face.position + Vector2(minf(face.size.x - 7.0, 6.0 + pill_w + 7.0), 6.5), 2.5, Color(1, 1, 1, 0.50 * alpha))


static func _draw_neon_cell(canvas: CanvasItem, r: Rect2, col: Color, cd: CellData, alpha: float, glow: bool) -> void:
	var n_col := col; n_col.a = (0.34 if not glow else 0.54) * alpha
	canvas.draw_rect(r.grow(1.5), n_col, false, 5.0)
	var core := col.darkened(0.46); core.a = 0.90 * alpha
	canvas.draw_rect(r, core, true)
	var inner_hi := col.lightened(0.28); inner_hi.a = 0.28 * alpha
	canvas.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, maxf(3.0, r.size.y * 0.26))), inner_hi, true)
	var inner_rim := col.lightened(0.18); inner_rim.a = 0.36 * alpha
	canvas.draw_rect(r.grow(-3.0), inner_rim, false, 1.5)
	var brd := Color("#FFE066") if cd.type == CellData.Type.DOUBLE else col.lightened(0.32)
	brd.a = alpha
	canvas.draw_rect(r, brd, false, 2.6 if glow else 2.2)


static func _draw_gem_cell(canvas: CanvasItem, r: Rect2, col: Color, cd: CellData, alpha: float, glow: bool) -> void:
	var inset: float = maxf(6.0, minf(r.size.x, r.size.y) * 0.21)
	var p := r.position; var e := r.end
	var ip := p + Vector2(inset, inset); var ie := e - Vector2(inset, inset)
	var c_top := col.lightened(0.32); c_top.a = alpha
	var c_left := col.lightened(0.12); c_left.a = alpha
	var c_mid := col; c_mid.a = alpha
	var c_right := col.darkened(0.24); c_right.a = alpha
	var c_bot := col.darkened(0.42); c_bot.a = alpha
	canvas.draw_colored_polygon(PackedVector2Array([p, Vector2(e.x, p.y), Vector2(ie.x, ip.y), ip]), c_top)
	canvas.draw_colored_polygon(PackedVector2Array([p, ip, Vector2(ip.x, ie.y), Vector2(p.x, e.y)]), c_left)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(e.x, p.y), e, ie, Vector2(ie.x, ip.y)]), c_right)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(ip.x, ie.y), ie, e, Vector2(p.x, e.y)]), c_bot)
	canvas.draw_rect(Rect2(ip, ie - ip), c_mid, true)
	canvas.draw_rect(r, Color("#FFE270") if (glow or cd.type == CellData.Type.DOUBLE) else Color(0.08, 0.06, 0.04, 0.85 * alpha), false, 2.2)
	if cd.type == CellData.Type.NORMAL and cd.color_variant % 2 == 1:
		var c := r.get_center(); var s: float = (ie.x - ip.x) * 0.30; var rc := col.darkened(0.50); rc.a = 0.65 * alpha
		canvas.draw_line(c + Vector2(0, -s), c + Vector2(s, 0), rc, 1.8)
		canvas.draw_line(c + Vector2(s, 0), c + Vector2(0, s), rc, 1.8)
		canvas.draw_line(c + Vector2(0, s), c + Vector2(-s, 0), rc, 1.8)
		canvas.draw_line(c + Vector2(-s, 0), c + Vector2(0, -s), rc, 1.8)


static func _draw_double_sheen(canvas: CanvasItem, r: Rect2, sheen: float, alpha: float) -> void:
	var t: float = fmod(sheen, 1.0)
	var x0: float = r.position.x + t * r.size.x * 1.4 - r.size.x * 0.2
	var col := Color(1, 1, 1, 0.34 * alpha)
	canvas.draw_line(Vector2(clampf(x0, r.position.x, r.end.x), r.end.y - 3), Vector2(clampf(x0 + 10.0, r.position.x, r.end.x), r.position.y + 3), col, 4.0)


static func _draw_steel_frame(canvas: CanvasItem, r: Rect2, alpha: float) -> void:
	canvas.draw_rect(r, Color(0.76, 0.82, 0.88, alpha), false, 3.2)
	CellDrawHelper._draw_steel_rivets(canvas, r, alpha)


static func draw_board_frame(canvas: CanvasItem, grid_rect: Rect2, cell_size: float, skin_id: String) -> void:
	var sk: Dictionary = EndlessSkinConfig.get_skin(skin_id)
	var outer := grid_rect.grow(8.0)
	_sb.bg_color = Color(0.0, 0.0, 0.0, 0.36); _sb.set_border_width_all(0)
	_sb.set_corner_radius_all(16 if skin_id == "chunky_toy" else 6)
	canvas.draw_style_box(_sb, Rect2(outer.position + Vector2(0, 6), outer.size))
	if skin_id == "chunky_toy":
		_sb.bg_color = sk["board_bg"]; _sb.border_color = sk["board_frame"]
		_sb.set_border_width_all(3); _sb.set_corner_radius_all(14)
		canvas.draw_style_box(_sb, outer)
		for y in range(8):
			for x in range(8):
				var tr := Rect2(grid_rect.position + Vector2(x, y) * cell_size, Vector2(cell_size, cell_size)).grow(-2.0)
				_sb.bg_color = sk["tile_a"] if (x + y) % 2 == 0 else sk["tile_b"]
				_sb.set_border_width_all(0); _sb.set_corner_radius_all(6)
				canvas.draw_style_box(_sb, tr)
	elif skin_id == "cyber_neon":
		canvas.draw_rect(outer, sk["board_bg"], true)
		for y in range(8):
			for x in range(8):
				var tr := Rect2(grid_rect.position + Vector2(x, y) * cell_size, Vector2(cell_size, cell_size)).grow(-1.5)
				canvas.draw_rect(tr, Color("#0C182E") if (x + y) % 2 == 0 else Color("#0A1426"), true)
		var gcol := Color(0.13, 0.83, 0.93, 0.28)
		for i in range(9):
			var px: float = grid_rect.position.x + i * cell_size
			var py: float = grid_rect.position.y + i * cell_size
			canvas.draw_line(Vector2(px, grid_rect.position.y), Vector2(px, grid_rect.end.y), gcol, 1.2)
			canvas.draw_line(Vector2(grid_rect.position.x, py), Vector2(grid_rect.end.x, py), gcol, 1.2)
		canvas.draw_rect(outer, sk["board_frame"], false, 2.2)
		var acc: Color = sk["board_frame_accent"]; var b: float = 20.0
		canvas.draw_line(Vector2(outer.position.x, outer.end.y), Vector2(outer.position.x + b, outer.end.y), acc, 4.0)
		canvas.draw_line(outer.end, outer.end - Vector2(b, 0), acc, 4.0)
	else:
		canvas.draw_rect(outer.grow(4.0), Color("#2B3038"), true)
		canvas.draw_rect(outer.grow(4.0), sk["board_frame"], false, 3.0)
		canvas.draw_rect(grid_rect, sk["board_bg"], true)
		for y in range(8):
			for x in range(8):
				var tr := Rect2(grid_rect.position + Vector2(x, y) * cell_size, Vector2(cell_size, cell_size)).grow(-1.5)
				canvas.draw_rect(tr, sk["tile_a"] if (x + y) % 2 == 0 else sk["tile_b"], true)
		var gold: Color = sk["board_frame_accent"]
		for pt in [outer.position, Vector2(outer.end.x, outer.position.y), Vector2(outer.position.x, outer.end.y), outer.end]:
			canvas.draw_rect(Rect2(pt - Vector2(8, 8), Vector2(16, 16)), gold, true)
			canvas.draw_rect(Rect2(pt - Vector2(8, 8), Vector2(16, 16)), Color("#3B2810"), false, 1.5)
