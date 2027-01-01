class_name BottomSheetPainter
extends RefCounted

## Draws the Full-Bleed Bottom Sheet (curved arch / chamfered neon / beveled slate), radial glow, and crest pill.

static var _sb := StyleBoxFlat.new()
static var _glow_cache: Dictionary = {}


static func draw_sheet(canvas: CanvasItem, sz: Vector2, skin_id: String) -> void:
	var sk: Dictionary = EndlessSkinConfig.get_skin(skin_id)
	var bg_top: Color = sk["cut_bg"]
	var bg_bot: Color = sk["cut_bg_bot"]
	var rim_col: Color = sk["cut_border"]

	var top_pts := PackedVector2Array()
	if skin_id == "cyber_neon":
		var ch: float = 54.0
		top_pts = PackedVector2Array([
			Vector2(0, 26), Vector2(ch, 26), Vector2(ch + 44, 10),
			Vector2(sz.x - ch - 44, 10), Vector2(sz.x - ch, 26), Vector2(sz.x, 26),
		])
	elif skin_id == "dark_fantasy":
		var bevel: float = 84.0
		top_pts = PackedVector2Array([
			Vector2(0, 26), Vector2(bevel, 12), Vector2(sz.x - bevel, 12), Vector2(sz.x, 26),
		])
	else:
		# Smooth sapphire curved arch (chunky_toy — zero brown wood)
		var segs: int = 24
		for i in range(segs + 1):
			var t: float = float(i) / float(segs)
			var x: float = t * sz.x
			var arch: float = sin(t * PI)
			var y: float = 28.0 - arch * 20.0
			top_pts.append(Vector2(x, y))

	var poly := top_pts.duplicate()
	poly.append(Vector2(sz.x, sz.y))
	poly.append(Vector2(0, sz.y))
	var colors := PackedColorArray()
	for p in poly:
		var ty: float = clampf((p.y - 8.0) / maxf(1.0, sz.y - 8.0), 0.0, 1.0)
		colors.append(bg_top.lerp(bg_bot, ty))
	canvas.draw_polygon(poly, colors)

	# Rim highlight along arch crest
	if skin_id == "cyber_neon":
		canvas.draw_polyline(top_pts, Color(rim_col.r, rim_col.g, rim_col.b, 0.32), 6.0, true)
		canvas.draw_polyline(top_pts, rim_col, 2.4, true)
		var acc: Color = sk["hud_accent"]
		canvas.draw_line(Vector2(0, 26), Vector2(54, 26), acc, 3.0)
		canvas.draw_line(Vector2(sz.x - 54, 26), Vector2(sz.x, 26), acc, 3.0)
	elif skin_id == "dark_fantasy":
		canvas.draw_polyline(top_pts, rim_col, 2.2, true)
		# Small antique gold diamond centered under crest pill
		var dc := Vector2(sz.x * 0.5, 42.0)
		var dpts := PackedVector2Array([dc + Vector2(0, -6), dc + Vector2(7, 0), dc + Vector2(0, 6), dc + Vector2(-7, 0)])
		canvas.draw_colored_polygon(dpts, rim_col)
		canvas.draw_polyline(PackedVector2Array([dpts[0], dpts[1], dpts[2], dpts[3], dpts[0]]), Color("#2A1B0A"), 1.2)
	else:
		canvas.draw_polyline(top_pts, Color(rim_col.r, rim_col.g, rim_col.b, 0.25), 5.0, true)
		canvas.draw_polyline(top_pts, Color(rim_col.r, rim_col.g, rim_col.b, 0.78), 2.2, true)


static func get_radial_glow_texture(skin_id: String) -> GradientTexture2D:
	if _glow_cache.has(skin_id): return _glow_cache[skin_id]
	var sk: Dictionary = EndlessSkinConfig.get_skin(skin_id)
	var base: Color = sk["board_frame"] if skin_id == "chunky_toy" else sk["slash_color"]
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([Color(base.r, base.g, base.b, 0.24), Color(base.r, base.g, base.b, 0.08), Color(base.r, base.g, base.b, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad; tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5); tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 128; tex.height = 128
	_glow_cache[skin_id] = tex
	return tex


static func draw_radial_glow(canvas: CanvasItem, center: Vector2, radius: float, skin_id: String) -> void:
	var tex: GradientTexture2D = get_radial_glow_texture(skin_id)
	if tex == null: return
	canvas.draw_texture_rect(tex, Rect2(center - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0)), false)


static func draw_crest_pill(canvas: CanvasItem, sz: Vector2, text: String, skin_id: String, text_col: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null: return
	var sk: Dictionary = EndlessSkinConfig.get_skin(skin_id)
	var fsz: int = 15
	var ts: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz)
	var pw: float = clampf(ts.x + 38.0, 150.0, sz.x - 230.0)
	var pr := Rect2((sz.x - pw) * 0.5, 2.0, pw, 28.0)
	_sb.bg_color = Color("#103270") if skin_id == "chunky_toy" else (Color("#09182EEB") if skin_id == "cyber_neon" else Color("#192028"))
	_sb.border_color = sk["cut_border"]
	_sb.set_border_width_all(2)
	_sb.set_corner_radius_all(14 if skin_id == "chunky_toy" else (4 if skin_id == "cyber_neon" else 8))
	canvas.draw_style_box(_sb, pr)
	var tx: float = pr.position.x + (pr.size.x - ts.x) * 0.5
	canvas.draw_string(font, Vector2(tx, pr.position.y + 19.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, text_col)
