class_name PlacementFxHelper
extends RefCounted

## Seat rim flash, skin-matched edge sparks, 0-cut ripple, and compact placement +PTS (headless no-op).

static var _add_mat: CanvasItemMaterial = null


static func _get_add_mat() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat


static func play_placement_fx(fx_layer: Control, board_view: BoardView, piece: BlockPiece, gx: int, gy: int, is_uncut: bool, show_pts: bool, skin_id: String) -> void:
	if fx_layer == null or board_view == null or piece == null: return
	if not fx_layer.is_inside_tree() or DisplayServer.get_name() == "headless": return
	var gr: Rect2 = board_view.get_grid_rect()
	var g_pos: Vector2 = board_view.global_position + gr.position
	var cell_px: float = board_view.get_cell_size()
	var ov := _PlacementOverlay.new()
	ov.setup(fx_layer.global_position, g_pos, cell_px, piece, gx, gy, is_uncut, skin_id)
	fx_layer.add_child(ov)
	if show_pts:
		var pts: int = EndlessScoreCalculator.calculate_placement_points(piece.cells.size())
		if pts > 0:
			var center_g: Vector2 = g_pos + Vector2(float(gx) + float(piece.width) * 0.5, float(gy) + float(piece.height) * 0.5) * cell_px
			_spawn_compact_pts(fx_layer, center_g, pts)


static func _spawn_compact_pts(fx_layer: Control, center_g: Vector2, pts: int) -> void:
	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.text = "+%d" % pts
	lbl.add_theme_font_size_override("font_size", 23)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0, 0.95))
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.06, 0.9))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.size = Vector2(96, 32)
	lbl.position = center_g - fx_layer.global_position - Vector2(48, 16)
	lbl.modulate.a = 0.85
	fx_layer.add_child(lbl)
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 22.0, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.38).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(lbl.queue_free)


class _PlacementOverlay extends Control:
	var _rects: Array[Rect2] = []
	var _center := Vector2.ZERO
	var _radius: float = 48.0
	var _skin: String = ""
	var _is_uncut: bool = false
	var _sparks: Array[Dictionary] = []
	var _t: float = 0.0
	var _dur: float = 0.24

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		material = PlacementFxHelper._get_add_mat()

	func setup(layer_g: Vector2, grid_g: Vector2, cell_px: float, piece: BlockPiece, gx: int, gy: int, is_uncut: bool, skin_id: String) -> void:
		_skin = skin_id
		_is_uncut = is_uncut
		_dur = 0.26 if is_uncut else 0.20
		var sum_c := Vector2.ZERO
		for e in piece.cells:
			var r := Rect2(grid_g - layer_g + Vector2(gx + int(e["x"]), gy + int(e["y"])) * cell_px, Vector2(cell_px, cell_px))
			_rects.append(r)
			sum_c += r.get_center()
		_center = sum_c / float(maxi(1, _rects.size()))
		_radius = maxf(piece.width, piece.height) * cell_px * 0.62
		var p_col: Color = Color("#FFF4B8") if skin_id == "chunky_toy" else (Color("#22D3EE") if skin_id == "cyber_neon" else Color("#F5B841"))
		var count: int = 8 if is_uncut else 6
		for i in range(count):
			var base_r: Rect2 = _rects[i % _rects.size()]
			var ang: float = (TAU * float(i) / float(count)) + randf_range(-0.25, 0.25)
			var origin := base_r.get_center() + Vector2(cos(ang), sin(ang)) * (cell_px * 0.45)
			var spd: float = randf_range(75.0, 145.0) * (1.2 if is_uncut else 1.0)
			_sparks.append({"pos": origin, "vel": Vector2(cos(ang), sin(ang)) * spd, "col": p_col, "sz": randf_range(3.5, 6.0)})

	func _process(delta: float) -> void:
		_t += delta
		for s in _sparks:
			s["vel"] *= pow(0.08, delta)
			s["pos"] += (s["vel"] as Vector2) * delta
		queue_redraw()
		if _t >= _dur:
			set_process(false)
			queue_free()

	func _draw() -> void:
		var rim_p: float = clampf(_t / 0.15, 0.0, 1.0)
		var rim_a: float = 0.65 * (1.0 - rim_p)
		if rim_a > 0.01:
			var rc: Color = Color("#FFF8D6") if _skin == "chunky_toy" else (Color("#67E8F9") if _skin == "cyber_neon" else Color("#FFD580"))
			rc.a = rim_a
			for r in _rects:
				draw_rect(r.grow(1.5), rc, false, 4.0)
				if _skin == "dark_fantasy":
					var glint_x: float = lerpf(r.position.x, r.end.x, rim_p)
					draw_line(Vector2(glint_x, r.position.y + 4), Vector2(minf(r.end.x, glint_x + 12.0), r.end.y - 4), Color(1.0, 0.9, 0.65, rim_a * 0.8), 2.0)
		if _is_uncut or _skin == "chunky_toy":
			var wp: float = clampf(_t / _dur, 0.0, 1.0)
			var wc: Color = Color("#FFE680") if _skin == "chunky_toy" else (Color("#22D3EE") if _skin == "cyber_neon" else Color("#F5B841"))
			wc.a = (0.55 if _is_uncut else 0.30) * (1.0 - wp)
			draw_arc(_center, lerpf(_radius * 0.55, _radius * (1.45 if _is_uncut else 1.15), wp), 0.0, TAU, 36, wc, 4.0 if _is_uncut else 2.2)
		var sa: float = clampf(1.0 - _t / _dur, 0.0, 1.0)
		for s in _sparks:
			var c: Color = s["col"]; c.a = sa
			var p: Vector2 = s["pos"]; var sz: float = float(s["sz"]) * (0.4 + 0.6 * sa)
			if _skin == "cyber_neon":
				var vdir: Vector2 = (s["vel"] as Vector2).normalized()
				draw_line(p - vdir * sz * 2.2, p + vdir * sz, c, 2.5)
			elif _skin == "chunky_toy":
				draw_line(p - Vector2(sz, 0), p + Vector2(sz, 0), c, 2.2)
				draw_line(p - Vector2(0, sz), p + Vector2(0, sz), c, 2.2)
			else:
				draw_circle(p, sz * 0.75, c)
