class_name TileBurstFx
extends RefCounted

## Wave-staggered tile compression flash, high-drag rotating shards, cross-shockwaves, and 3-wave ALL CLEAR fireworks.

static var _add_mat: CanvasItemMaterial = null


static func _get_add_mat() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat


static func play_wave_clear(fx_layer: Control, board_view: BoardView, origin_cell: Vector2i, clear_mask: int, cleared_cells: Array, rows: Array[int], cols: Array[int], skin_id: String) -> void:
	if fx_layer == null or board_view == null: return
	if not fx_layer.is_inside_tree() or DisplayServer.get_name() == "headless": return
	var gr: Rect2 = board_view.get_grid_rect()
	var g_pos: Vector2 = board_view.global_position + gr.position
	var cell_px: float = board_view.get_cell_size()
	_spawn_beams(fx_layer, g_pos, gr.size, cell_px, rows, cols, skin_id)
	var ov := _WaveBurstOverlay.new()
	ov.setup_wave(fx_layer.global_position, g_pos, cell_px, origin_cell, clear_mask, cleared_cells, rows, cols, skin_id)
	fx_layer.add_child(ov)


static func _spawn_beams(fx_layer: Control, g_pos: Vector2, g_size: Vector2, cell_px: float, rows: Array[int], cols: Array[int], skin_id: String) -> void:
	var c_a: Color = Color("#FFF4B8") if skin_id == "chunky_toy" else (Color("#22D3EE") if skin_id == "cyber_neon" else Color("#F5B841"))
	var c_b: Color = Color("#EC4899") if skin_id == "cyber_neon" else c_a
	var lg: Vector2 = g_pos - fx_layer.global_position
	var idx: int = 0
	for ry in rows:
		_beam_rect(fx_layer, c_a if idx % 2 == 0 else c_b, lg + Vector2(0, ry * cell_px + cell_px * 0.14), Vector2(g_size.x, cell_px * 0.72), true)
		_beam_rect(fx_layer, Color(1, 1, 1, 0.92), lg + Vector2(0, ry * cell_px + cell_px * 0.36), Vector2(g_size.x, cell_px * 0.28), true)
		idx += 1
	for cx in cols:
		_beam_rect(fx_layer, c_a if idx % 2 == 0 else c_b, lg + Vector2(cx * cell_px + cell_px * 0.14, 0), Vector2(cell_px * 0.72, g_size.y), false)
		_beam_rect(fx_layer, Color(1, 1, 1, 0.92), lg + Vector2(cx * cell_px + cell_px * 0.36, 0), Vector2(cell_px * 0.28, g_size.y), false)
		idx += 1


static func _beam_rect(fx_layer: Control, col: Color, pos: Vector2, sz: Vector2, horiz: bool) -> void:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = _get_add_mat()
	r.color = col
	r.position = pos
	r.size = sz
	r.pivot_offset = sz * 0.5
	fx_layer.add_child(r)
	var tw := r.create_tween().set_parallel(true)
	tw.tween_property(r, "scale:y" if horiz else "scale:x", 0.08, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(r, "modulate:a", 0.0, 0.18).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(r.queue_free)


static func play_all_clear_fireworks(fx_layer: Control, board_rect_global: Rect2, skin_id: String) -> void:
	if fx_layer == null or not fx_layer.is_inside_tree() or DisplayServer.get_name() == "headless": return
	var ov := _WaveBurstOverlay.new()
	ov.setup_fireworks(fx_layer.global_position, board_rect_global, EndlessSkinConfig.get_skin(skin_id)["spark_color"])
	fx_layer.add_child(ov)
	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.text = "ALL CLEAR!"
	lbl.add_theme_font_size_override("font_size", 58)
	lbl.add_theme_color_override("font_color", Color("#FFE875"))
	lbl.add_theme_color_override("font_outline_color", Color("#9E2B00"))
	lbl.add_theme_constant_override("outline_size", 11)
	var c: Vector2 = board_rect_global.get_center() - fx_layer.global_position
	lbl.size = Vector2(480, 82); lbl.pivot_offset = Vector2(240, 41); lbl.position = c - Vector2(240, 41); lbl.scale = Vector2(0.35, 0.35)
	fx_layer.add_child(lbl)
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2(1.24, 1.24), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.18).set_delay(0.18)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.30).set_delay(0.75)
	tw.chain().tween_callback(lbl.queue_free)


class _WaveBurstOverlay extends Control:
	var _cells: Array[Dictionary] = []
	var _rings: Array[Dictionary] = []
	var _shards: Array[Dictionary] = []
	var _stars: Array[Dictionary] = []
	var _t: float = 0.0
	var _dur: float = 0.65

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func setup_wave(layer_g: Vector2, grid_g: Vector2, cell_px: float, origin: Vector2i, clear_mask: int, cleared: Array, rows: Array[int], cols: Array[int], skin_id: String) -> void:
		var max_delay: float = 0.0
		var c_idx: int = 0
		for bit in range(Bitboard64.CELL_COUNT):
			if (clear_mask & (1 << bit)) == 0: continue
			var gx: int = bit % 8; var gy: int = int(bit / 8)
			var col: Color = BlockSkinPainter.resolve_color(cleared[c_idx], skin_id) if c_idx < cleared.size() else Color("#FFE066")
			c_idx += 1
			var dist: int = absi(gx - origin.x) + absi(gy - origin.y)
			var delay: float = minf(0.18, float(dist) * 0.022)
			max_delay = maxf(max_delay, delay)
			var cp := grid_g - layer_g + (Vector2(gx, gy) + Vector2(0.5, 0.5)) * cell_px
			_cells.append({"pos": cp, "col": col, "delay": delay, "px": cell_px, "popped": false})
		for ry in rows:
			for cx in cols:
				var ic := grid_g - layer_g + (Vector2(cx, ry) + Vector2(0.5, 0.5)) * cell_px
				_rings.append({"pos": ic, "max_r": cell_px * 1.9, "col": Color("#FFF5B8"), "delay": 0.0, "dur": 0.28})
		_dur = max_delay + 0.52

	func setup_fireworks(layer_g: Vector2, board_g: Rect2, col: Color) -> void:
		_dur = 1.05
		var c := board_g.get_center() - layer_g
		_rings.append({"pos": c, "max_r": board_g.size.x * 0.65, "col": col, "delay": 0.0, "dur": 0.50})
		var waves: Array = [
			{"pos": Vector2(board_g.position.x + 56, board_g.end.y - 60) - layer_g, "d": 0.0},
			{"pos": Vector2(board_g.end.x - 56, board_g.end.y - 60) - layer_g, "d": 0.14},
			{"pos": c, "d": 0.28},
		]
		var palette: Array[Color] = [Color("#FFE066"), Color("#FF5A5F"), Color("#22D3EE"), Color("#6EE042"), Color("#A855F7")]
		for w in waves:
			for _k in range(18):
				var ang: float = randf_range(0.0, TAU); var spd: float = randf_range(180.0, 440.0)
				_shards.append({"pos": w["pos"], "vel": Vector2(cos(ang), sin(ang)) * spd, "col": palette[randi() % palette.size()], "sz": randf_range(6.0, 11.0), "rot": randf_range(0, TAU), "vrot": randf_range(-10, 10), "life": 0.0, "max_l": 0.68, "delay": float(w["d"])})

	func _process(delta: float) -> void:
		_t += delta
		for c in _cells:
			if not bool(c["popped"]) and _t >= float(c["delay"]) + 0.05:
				c["popped"] = true
				_spawn_cell_shards(c["pos"], c["col"], float(c["px"]))
		for s in _shards:
			if _t < float(s.get("delay", 0.0)): continue
			s["life"] = float(s["life"]) + delta
			s["vel"] = (s["vel"] as Vector2) * pow(0.04, delta) + Vector2(0, 360.0 * delta)
			s["pos"] += (s["vel"] as Vector2) * delta
			s["rot"] = float(s["rot"]) + float(s["vrot"]) * delta
		for st in _stars:
			st["life"] = float(st["life"]) + delta
			st["vel"] = (st["vel"] as Vector2) * pow(0.08, delta)
			st["pos"] += (st["vel"] as Vector2) * delta
		queue_redraw()
		if _t >= _dur: set_process(false); queue_free()

	func _spawn_cell_shards(cp: Vector2, col: Color, cell_px: float) -> void:
		for _k in range(6):
			var ang: float = randf_range(0.0, TAU); var spd: float = randf_range(170.0, 360.0)
			_shards.append({"pos": cp + Vector2(randf_range(-8, 8), randf_range(-8, 8)), "vel": Vector2(cos(ang), sin(ang)) * spd + Vector2(0, -80), "col": col, "sz": randf_range(6.0, maxf(9.0, cell_px * 0.2)), "rot": randf_range(0, TAU), "vrot": randf_range(-12, 12), "life": 0.0, "max_l": 0.42, "delay": 0.0})
		for _m in range(2):
			var ang2: float = randf_range(0.0, TAU); var spd2: float = randf_range(110.0, 230.0)
			_stars.append({"pos": cp, "vel": Vector2(cos(ang2), sin(ang2)) * spd2, "col": Color.WHITE if _m == 0 else Color("#FFE875"), "sz": randf_range(6.0, 10.0), "life": 0.0, "max_l": 0.34})

	func _draw() -> void:
		for c in _cells:
			var dt: float = _t - float(c["delay"])
			if dt >= 0.0 and dt < 0.05:
				var px: float = float(c["px"]) * 1.20
				draw_rect(Rect2((c["pos"] as Vector2) - Vector2(px, px) * 0.5, Vector2(px, px)), Color(1, 1, 1, 0.92), true)
		for rg in _rings:
			var rt: float = (_t - float(rg["delay"])) / float(rg["dur"])
			if rt > 0.0 and rt < 1.0:
				var rc: Color = rg["col"]; rc.a = 1.0 - rt
				draw_arc(rg["pos"], lerpf(16.0, float(rg["max_r"]), 1.0 - pow(1.0 - rt, 2.0)), 0.0, TAU, 40, rc, maxf(2.0, 10.0 * (1.0 - rt)))
		for s in _shards:
			if _t < float(s.get("delay", 0.0)): continue
			var a: float = clampf(1.0 - float(s["life"]) / float(s["max_l"]), 0.0, 1.0)
			if a <= 0.01: continue
			var col: Color = s["col"]; col.a = a
			var sz: float = float(s["sz"]) * (0.45 + 0.55 * a)
			var p: Vector2 = s["pos"]; var r: float = float(s["rot"]); var u := Vector2(cos(r), sin(r)) * sz * 0.5; var v := Vector2(-sin(r), cos(r)) * sz * 0.5
			draw_colored_polygon(PackedVector2Array([p - u - v, p + u - v, p + u + v, p - u + v]), col)
		for st in _stars:
			var a: float = clampf(1.0 - float(st["life"]) / float(st["max_l"]), 0.0, 1.0)
			if a <= 0.01: continue
			var sc: Color = st["col"]; sc.a = a
			var sp: Vector2 = st["pos"]; var sz: float = float(st["sz"]) * a
			draw_line(sp - Vector2(sz, 0), sp + Vector2(sz, 0), sc, 2.4)
			draw_line(sp - Vector2(0, sz), sp + Vector2(0, sz), sc, 2.4)
