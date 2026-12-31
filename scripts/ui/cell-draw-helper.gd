class_name CellDrawHelper
extends RefCounted

## High-contrast 2D minimalist cell and polyomino renderer using CanvasItem draw calls.

const COLOR_NORMAL := Color(0.18, 0.83, 0.75)     # Teal #2DD4BF
const COLOR_SWORD := Color(0.96, 0.25, 0.37)      # Crimson #F43F5E
const COLOR_DOUBLE := Color(0.66, 0.33, 0.97)     # Violet #A855F7
const COLOR_GARBAGE := Color(0.28, 0.33, 0.41)    # Slate #475569
const COLOR_GOLD := Color(0.98, 0.80, 0.08)       # Amber/Gold


static func base_color(cell_type: int) -> Color:
	match cell_type:
		CellData.Type.NORMAL:
			return COLOR_NORMAL
		CellData.Type.SWORD:
			return COLOR_SWORD
		CellData.Type.DOUBLE:
			return COLOR_DOUBLE
		CellData.Type.GARBAGE:
			return COLOR_GARBAGE
		_:
			return Color(0.12, 0.16, 0.23)


static func draw_cell(canvas: CanvasItem, rect: Rect2, cell_data: CellData, alpha: float = 1.0, glow: bool = false) -> void:
	if cell_data == null or cell_data.is_empty():
		return
	var pad: float = maxf(2.0, rect.size.x * 0.05)
	var inner := rect.grow(-pad)
	var col: Color = base_color(cell_data.type)
	col.a *= alpha

	# Base block body + top highlight strip
	canvas.draw_rect(inner, col, true)
	var hi := col.lightened(0.28)
	hi.a = 0.65 * alpha
	canvas.draw_rect(Rect2(inner.position.x + 2.0, inner.position.y + 2.0, inner.size.x - 4.0, maxf(3.0, inner.size.y * 0.16)), hi, true)

	# Crisp border (gold when highlighted or DOUBLE)
	var border_col: Color = COLOR_GOLD if (glow or cell_data.type == CellData.Type.DOUBLE) else col.darkened(0.42)
	border_col.a = alpha
	canvas.draw_rect(inner, border_col, false, 2.5 if glow else 1.8)

	match cell_data.type:
		CellData.Type.SWORD:
			_draw_sword_icon(canvas, inner, alpha)
		CellData.Type.DOUBLE:
			_draw_double_badge(canvas, inner, alpha)
		CellData.Type.GARBAGE:
			_draw_garbage_cracks(canvas, inner, alpha)


static func draw_piece(canvas: CanvasItem, piece: BlockPiece, origin_px: Vector2, cell_px: float, alpha: float = 1.0) -> void:
	if piece == null:
		return
	for entry in piece.cells:
		var cx: float = float(entry["x"]) * cell_px
		var cy: float = float(entry["y"]) * cell_px
		var rect := Rect2(origin_px.x + cx, origin_px.y + cy, cell_px, cell_px)
		draw_cell(canvas, rect, entry["data"], alpha, false)


static func _draw_sword_icon(canvas: CanvasItem, r: Rect2, alpha: float) -> void:
	var c := r.get_center()
	var s: float = minf(r.size.x, r.size.y) * 0.34
	var tip := c + Vector2(s, -s)
	var hilt := c + Vector2(-s * 0.35, s * 0.35)
	var pommel := c + Vector2(-s * 0.9, s * 0.9)
	var guard_a := hilt + Vector2(-s * 0.42, -s * 0.42)
	var guard_b := hilt + Vector2(s * 0.42, s * 0.42)
	var blade_col := Color(1.0, 0.98, 0.92, alpha)
	var hilt_col := Color(0.98, 0.80, 0.08, alpha)
	canvas.draw_line(hilt, tip, blade_col, maxf(3.0, s * 0.32), true)
	canvas.draw_line(guard_a, guard_b, hilt_col, maxf(2.5, s * 0.25), true)
	canvas.draw_line(pommel, hilt, hilt_col, maxf(2.5, s * 0.22), true)


static func _draw_double_badge(canvas: CanvasItem, r: Rect2, alpha: float) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var font_size: int = maxi(12, int(r.size.y * 0.44))
	var txt := "x2"
	var text_size: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	var pos := Vector2(
		r.position.x + (r.size.x - text_size.x) * 0.5,
		r.position.y + (r.size.y + text_size.y * 0.62) * 0.5
	)
	canvas.draw_string(font, pos + Vector2(1.0, 1.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.65 * alpha))
	canvas.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1.0, 0.96, 0.65, alpha))


static func _draw_garbage_cracks(canvas: CanvasItem, r: Rect2, alpha: float) -> void:
	var dark := Color(0.11, 0.14, 0.19, 0.85 * alpha)
	var p := r.position
	var sz := r.size
	canvas.draw_line(p + sz * Vector2(0.18, 0.18), p + sz * Vector2(0.50, 0.48), dark, 2.2)
	canvas.draw_line(p + sz * Vector2(0.50, 0.48), p + sz * Vector2(0.82, 0.30), dark, 2.0)
	canvas.draw_line(p + sz * Vector2(0.50, 0.48), p + sz * Vector2(0.62, 0.84), dark, 2.2)
	canvas.draw_line(p + sz * Vector2(0.24, 0.76), p + sz * Vector2(0.50, 0.48), dark, 1.8)
