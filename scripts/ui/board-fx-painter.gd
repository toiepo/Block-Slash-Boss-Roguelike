class_name BoardFxPainter
extends RefCounted

## Endless board visual juice painter: Fever Border, Color-Sync Preview rim, and BOMB 3x3 warnings.


static func is_in_bomb_zone(x: int, y: int, bomb_origins: Array[Vector2i]) -> bool:
	for b in bomb_origins:
		if absi(x - b.x) <= 1 and absi(y - b.y) <= 1:
			return true
	return false


static func draw_fever_border(canvas: CanvasItem, grid_rect: Rect2, combo: int, anim_time: float, _skin_id: String) -> void:
	if combo < 3:
		return
	var pulse: float = 0.72 + 0.28 * sin(anim_time * 5.2)
	var col: Color
	var sec: Color
	if combo >= 8:
		col = Color("#E879F9"); sec = Color("#FFE066")
	elif combo >= 5:
		col = Color("#FF4D2A"); sec = Color("#FFB703")
	else:
		col = Color("#FBBF24"); sec = Color("#FFE999")
	var outer := grid_rect.grow(8.0)
	for pass_i in range(3):
		var grow_px: float = float(pass_i) * 4.0 + 1.0
		var a: float = (0.34 - float(pass_i) * 0.09) * pulse
		var pc := col if pass_i < 2 else sec
		pc.a = a
		canvas.draw_rect(outer.grow(grow_px), pc, false, 6.0 - float(pass_i))
	if combo >= 8:
		for i in range(6):
			var p: float = fmod(anim_time * 0.9 + float(i) * 0.17, 1.0)
			var sy: float = lerpf(outer.end.y, outer.position.y, p)
			var sx: float = outer.position.x - 4.0 if i % 2 == 0 else outer.end.x + 4.0
			var sc: Color = sec if i % 2 == 0 else col
			sc.a = sin(p * PI) * 0.9
			canvas.draw_circle(Vector2(sx, sy), 3.6, sc)


static func draw_color_sync_overlays(canvas: CanvasItem, grid_rect: Rect2, cell_size: float, rows: Array[int], cols: Array[int], tint_col: Color, anim_time: float) -> void:
	if rows.is_empty() and cols.is_empty():
		return
	var pulse_a: float = 0.20 + 0.25 * (0.5 + 0.5 * sin(anim_time * 8.5))
	var fill := Color(tint_col.r, tint_col.g, tint_col.b, pulse_a)
	var edge := Color(1.0, 0.96, 0.72, clampf(pulse_a * 2.2, 0.45, 0.95))
	for ry in rows:
		var rr := Rect2(grid_rect.position.x, grid_rect.position.y + ry * cell_size, grid_rect.size.x, cell_size)
		canvas.draw_rect(rr, fill, true)
		canvas.draw_rect(rr, edge, false, 3.2)
	for cx in cols:
		var cr := Rect2(grid_rect.position.x + cx * cell_size, grid_rect.position.y, cell_size, grid_rect.size.y)
		canvas.draw_rect(cr, fill, true)
		canvas.draw_rect(cr, edge, false, 3.2)


static func draw_bomb_preview_warnings(canvas: CanvasItem, grid_rect: Rect2, cell_size: float, bomb_origins: Array[Vector2i], anim_time: float) -> void:
	if bomb_origins.is_empty():
		return
	var pulse: float = 0.55 + 0.45 * sin(anim_time * 12.0)
	var warn_fill := Color("#FF6B1A"); warn_fill.a = 0.16 * pulse
	var warn_edge := Color("#FF7A1F"); warn_edge.a = 0.92 * pulse
	for b in bomb_origins:
		var x0: int = maxi(0, b.x - 1)
		var y0: int = maxi(0, b.y - 1)
		var x1: int = mini(7, b.x + 1)
		var y1: int = mini(7, b.y + 1)
		var wr := Rect2(grid_rect.position + Vector2(x0, y0) * cell_size, Vector2(x1 - x0 + 1, y1 - y0 + 1) * cell_size)
		canvas.draw_rect(wr, warn_fill, true)
		canvas.draw_rect(wr, warn_edge, false, 3.6)
