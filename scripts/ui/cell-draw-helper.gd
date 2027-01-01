class_name CellDrawHelper
extends RefCounted

## High-contrast 2D minimalist cell renderer (v0.2.2: BOMB, FREEZE, Shape Language).

const COLOR_NORMAL := Color(0.18, 0.83, 0.75)     # Teal #2DD4BF
const COLOR_SWORD := Color(0.96, 0.25, 0.37)      # Crimson #F43F5E
const COLOR_DOUBLE := Color(0.66, 0.33, 0.97)     # Violet #A855F7
const COLOR_GARBAGE := Color(0.28, 0.33, 0.41)    # Slate #475569
const COLOR_SHIELD := Color(0.22, 0.74, 0.97)     # Sky Blue #38BDF8
const COLOR_HEAL := Color(0.13, 0.77, 0.37)       # Emerald #22C55E
const COLOR_BOMB := Color(0.918, 0.345, 0.047)    # Burnt Orange #EA580C
const COLOR_FREEZE := Color(0.024, 0.714, 0.831)  # Ice Cyan #06B6D4
const COLOR_STEEL := Color(0.75, 0.80, 0.86)      # Metallic Steel
const COLOR_GOLD := Color(0.98, 0.80, 0.08)       # Amber/Gold

const ENDLESS_COLORS: Array[Color] = [
	Color(0.18, 0.83, 0.75), # 0: Teal (matches COLOR_NORMAL)
	Color(0.98, 0.44, 0.52), # 1: Coral
	Color(0.98, 0.75, 0.14), # 2: Amber
	Color(0.22, 0.74, 0.97), # 3: Sky
	Color(0.52, 0.86, 0.25), # 4: Lime
	Color(0.51, 0.55, 0.97), # 5: Indigo
]

static var _sustain_style := StyleBoxFlat.new()


static func base_color(cell_type: int, variant: int = 0) -> Color:
	match cell_type:
		CellData.Type.NORMAL: return ENDLESS_COLORS[variant % ENDLESS_COLORS.size()] if variant > 0 else COLOR_NORMAL
		CellData.Type.SWORD: return COLOR_SWORD
		CellData.Type.DOUBLE: return COLOR_DOUBLE
		CellData.Type.GARBAGE: return COLOR_GARBAGE
		CellData.Type.SHIELD: return COLOR_SHIELD
		CellData.Type.HEAL: return COLOR_HEAL
		CellData.Type.BOMB: return COLOR_BOMB
		CellData.Type.FREEZE: return COLOR_FREEZE
		_: return Color(0.12, 0.16, 0.23)


static func draw_cell(canvas: CanvasItem, rect: Rect2, cell_data: CellData, alpha: float = 1.0, glow: bool = false) -> void:
	if cell_data == null or cell_data.is_empty():
		return
	var inner := rect.grow(-maxf(2.0, rect.size.x * 0.05))
	var col: Color = base_color(cell_data.type, cell_data.color_variant)
	col.a *= alpha
	var border_col: Color = COLOR_GOLD if (glow or cell_data.type == CellData.Type.DOUBLE) else col.darkened(0.42)
	if cell_data.is_steel:
		border_col = COLOR_STEEL
	border_col.a = alpha
	var border_w: float = 3.4 if cell_data.is_steel else (2.5 if glow else 1.8)

	# Shape Language: Sustain (rounded), Attack (sharp square), Control/Blast (double border).
	var is_sustain: bool = cell_data.type == CellData.Type.HEAL or cell_data.type == CellData.Type.SHIELD
	var is_control: bool = cell_data.type == CellData.Type.BOMB or cell_data.type == CellData.Type.FREEZE
	if is_sustain:
		_sustain_style.bg_color = col
		_sustain_style.border_color = border_col
		_sustain_style.set_border_width_all(int(ceilf(border_w)))
		_sustain_style.set_corner_radius_all(int(minf(inner.size.x, inner.size.y) * 0.24))
		canvas.draw_style_box(_sustain_style, inner)
	else:
		canvas.draw_rect(inner, col, true)
		var hi := col.lightened(0.28)
		hi.a = 0.65 * alpha
		canvas.draw_rect(Rect2(inner.position.x + 2.0, inner.position.y + 2.0, inner.size.x - 4.0, maxf(3.0, inner.size.y * 0.16)), hi, true)
		canvas.draw_rect(inner, border_col, false, border_w)
		if is_control:
			var dbl_col := Color(1.0, 0.96, 0.85, 0.85 * alpha)
			canvas.draw_rect(inner.grow(-4.0), dbl_col, false, 1.8)

	match cell_data.type:
		CellData.Type.SWORD: _draw_sword_icon(canvas, inner, alpha)
		CellData.Type.DOUBLE: _draw_double_badge(canvas, inner, alpha)
		CellData.Type.GARBAGE: _draw_garbage_cracks(canvas, inner, alpha)
		CellData.Type.SHIELD: _draw_shield_icon(canvas, inner, alpha)
		CellData.Type.HEAL: _draw_heal_cross(canvas, inner, alpha)
		CellData.Type.BOMB: _draw_bomb_icon(canvas, inner, alpha)
		CellData.Type.FREEZE: _draw_freeze_icon(canvas, inner, alpha)

	if cell_data.is_steel:
		_draw_steel_rivets(canvas, inner, alpha)
	elif cell_data.is_frostbitten:
		canvas.draw_rect(inner, Color(0.72, 0.90, 1.0, 0.42 * alpha), true)
		canvas.draw_line(inner.position + Vector2(5, 5), inner.end - Vector2(5, 5), Color(0.92, 0.98, 1.0, 0.85 * alpha), 2.0)
	elif cell_data.cut_adjacent:
		var glint := Color(1.0, 0.96, 0.65, 0.85 * alpha)
		canvas.draw_circle(inner.position + Vector2(inner.size.x - 6.0, 6.0), 3.0, glint)


static func draw_piece(canvas: CanvasItem, piece: BlockPiece, origin_px: Vector2, cell_px: float, alpha: float = 1.0) -> void:
	if piece == null:
		return
	for entry in piece.cells:
		var rect := Rect2(origin_px.x + float(entry["x"]) * cell_px, origin_px.y + float(entry["y"]) * cell_px, cell_px, cell_px)
		draw_cell(canvas, rect, entry["data"], alpha, false)


static func _draw_sword_icon(canvas: CanvasItem, r: Rect2, alpha: float) -> void:
	var c := r.get_center()
	var s: float = minf(r.size.x, r.size.y) * 0.34
	var tip := c + Vector2(s, -s)
	var hilt := c + Vector2(-s * 0.35, s * 0.35)
	canvas.draw_line(hilt, tip, Color(1.0, 0.98, 0.92, alpha), maxf(3.0, s * 0.32), true)
	canvas.draw_line(hilt + Vector2(-s * 0.42, -s * 0.42), hilt + Vector2(s * 0.42, s * 0.42), Color(0.98, 0.80, 0.08, alpha), maxf(2.5, s * 0.25), true)
	canvas.draw_line(c + Vector2(-s * 0.9, s * 0.9), hilt, Color(0.98, 0.80, 0.08, alpha), maxf(2.5, s * 0.22), true)


static func _draw_double_badge(canvas: CanvasItem, r: Rect2, alpha: float) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null: return
	var font_size: int = maxi(12, int(r.size.y * 0.44))
	var ts: Vector2 = font.get_string_size("x2", HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	var pos := Vector2(r.position.x + (r.size.x - ts.x) * 0.5, r.position.y + (r.size.y + ts.y * 0.62) * 0.5)
	canvas.draw_string(font, pos + Vector2(1.0, 1.5), "x2", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.65 * alpha))
	canvas.draw_string(font, pos, "x2", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1.0, 0.96, 0.65, alpha))


static func _draw_garbage_cracks(canvas: CanvasItem, r: Rect2, alpha: float) -> void:
	var dark := Color(0.11, 0.14, 0.19, 0.85 * alpha)
	var p := r.position; var sz := r.size
	canvas.draw_line(p + sz * Vector2(0.18, 0.18), p + sz * Vector2(0.50, 0.48), dark, 2.2)
	canvas.draw_line(p + sz * Vector2(0.50, 0.48), p + sz * Vector2(0.82, 0.30), dark, 2.0)
	canvas.draw_line(p + sz * Vector2(0.50, 0.48), p + sz * Vector2(0.62, 0.84), dark, 2.2)
	canvas.draw_line(p + sz * Vector2(0.24, 0.76), p + sz * Vector2(0.50, 0.48), dark, 1.8)


static func _draw_shield_icon(canvas: CanvasItem, r: Rect2, alpha: float) -> void:
	var c := r.get_center()
	var s: float = minf(r.size.x, r.size.y) * 0.32
	var pts := PackedVector2Array([
		c + Vector2(0, -s), c + Vector2(s * 0.85, -s * 0.55),
		c + Vector2(s * 0.7, s * 0.35), c + Vector2(0, s),
		c + Vector2(-s * 0.7, s * 0.35), c + Vector2(-s * 0.85, -s * 0.55),
	])
	canvas.draw_colored_polygon(pts, Color(0.95, 0.99, 1.0, 0.92 * alpha))


static func _draw_heal_cross(canvas: CanvasItem, r: Rect2, alpha: float) -> void:
	var c := r.get_center()
	var s: float = minf(r.size.x, r.size.y) * 0.28
	var t: float = maxf(4.0, s * 0.55)
	var col := Color(0.96, 1.0, 0.97, 0.95 * alpha)
	canvas.draw_rect(Rect2(c.x - t * 0.5, c.y - s, t, s * 2.0), col, true)
	canvas.draw_rect(Rect2(c.x - s, c.y - t * 0.5, s * 2.0, t), col, true)


static func _draw_bomb_icon(canvas: CanvasItem, r: Rect2, alpha: float) -> void:
	var c := r.get_center() + Vector2(0.0, r.size.y * 0.06)
	var rad: float = minf(r.size.x, r.size.y) * 0.25
	canvas.draw_circle(c, rad, Color(0.11, 0.09, 0.08, 0.96 * alpha))
	canvas.draw_circle(c + Vector2(-rad * 0.3, -rad * 0.3), rad * 0.24, Color(1.0, 0.85, 0.65, 0.45 * alpha))
	var f0 := c + Vector2(rad * 0.35, -rad * 0.85)
	var f1 := c + Vector2(rad * 0.95, -rad * 1.25)
	canvas.draw_line(f0, f1, Color(0.85, 0.72, 0.50, alpha), 2.5, true)
	canvas.draw_circle(f1, maxf(3.0, rad * 0.28), Color(1.0, 0.92, 0.22, alpha))


static func _draw_freeze_icon(canvas: CanvasItem, r: Rect2, alpha: float) -> void:
	var c := r.get_center()
	var arm: float = minf(r.size.x, r.size.y) * 0.30
	var col := Color(0.92, 0.99, 1.0, 0.95 * alpha)
	for i in range(3):
		var a: float = float(i) * (PI / 3.0)
		var dir := Vector2(cos(a), sin(a)) * arm
		canvas.draw_line(c - dir, c + dir, col, 2.4, true)
	canvas.draw_circle(c, maxf(2.6, arm * 0.22), col)


static func _draw_steel_rivets(canvas: CanvasItem, r: Rect2, alpha: float) -> void:
	var col := Color(0.22, 0.27, 0.34, alpha)
	var d: float = 5.0
	for pt in [r.position + Vector2(d, d), r.position + Vector2(r.size.x - d, d), r.position + Vector2(d, r.size.y - d), r.end - Vector2(d, d)]:
		canvas.draw_circle(pt, 2.2, col)
