class_name EndlessFxHelper
extends RefCounted

## Endless FX coordinator: delegates wave bursts/fireworks, tiered +PTS with combo avoidance, tailed score orbs, callouts.


static func get_callout_text(clear_count: int, combo_streak: int) -> String:
	if clear_count >= 4 or combo_streak >= 10: return "UNSTOPPABLE!"
	if clear_count == 3 or combo_streak >= 6: return "AWESOME!"
	if clear_count == 2 or combo_streak >= 3: return "GREAT!"
	return ""


static func get_combo_tier_style(combo: int, skin_id: String) -> Dictionary:
	if combo >= 10: return {"bg": Color("#B45309") if skin_id != "cyber_neon" else Color("#2E1D06F0"), "border": Color("#FFE97D"), "text": Color("#FFFCE0"), "pulse": true, "sparks": true}
	if combo >= 5: return {"bg": Color("#E11D48") if skin_id == "chunky_toy" else Color("#3B1028F0"), "border": Color("#FF8FA3"), "text": Color.WHITE, "pulse": true, "sparks": false}
	var bg: Color = Color("#FF8A1E") if skin_id == "chunky_toy" else (Color("#1D1633E8") if skin_id == "cyber_neon" else Color("#5E320F"))
	var bd: Color = Color("#FFE47A") if skin_id == "chunky_toy" else EndlessSkinConfig.get_skin(skin_id)["combo_color"]
	return {"bg": bg, "border": bd, "text": Color.WHITE if skin_id == "chunky_toy" else bd, "pulse": false, "sparks": false}


static func compute_score_label_pos(from_global: Vector2, combo_center: Vector2, combo_active: bool) -> Vector2:
	if not combo_active:
		return from_global
	if absf(from_global.y - combo_center.y) < 95.0:
		var push_y: float = combo_center.y - 105.0 if from_global.y <= combo_center.y else combo_center.y + 105.0
		return Vector2(from_global.x, push_y)
	return from_global


static func play_endless_clear_fx(
	fx_layer: Control, board_view: BoardView, hud_view: EndlessHudView,
	pts: int, bd: Dictionary, rows: Array[int], cols: Array[int],
	skin_id: String, origin_cell: Vector2i = Vector2i(3, 3), combo_stage: ComboStageOverlay = null
) -> void:
	if fx_layer == null or board_view == null: return
	if not fx_layer.is_inside_tree() or DisplayServer.get_name() == "headless": return
	TileBurstFx.play_wave_clear(fx_layer, board_view, origin_cell, int(bd.get("clear_mask", 0)), bd.get("cleared_cells", []), rows, cols, skin_id)
	var from_pt: Vector2 = board_view.get_clear_center_global(rows, cols)
	var to_pt: Vector2 = hud_view.get_score_center_global() if hud_view != null else (from_pt + Vector2(0, -240))
	var orbs := _ScoreOrbOverlay.new()
	orbs.setup_orbs(fx_layer.global_position, from_pt, to_pt, EndlessSkinConfig.get_skin(skin_id)["spark_color"], hud_view)
	fx_layer.add_child(orbs)
	var c_active: bool = combo_stage != null and combo_stage.is_stage_active()
	var c_center: Vector2 = combo_stage.get_stage_center_global() if c_active else from_pt
	_spawn_tiered_score_label(fx_layer, compute_score_label_pos(from_pt, c_center, c_active), pts, bd, skin_id)


static func _spawn_tiered_score_label(fx_layer: Control, pos_global: Vector2, pts: int, bd: Dictionary, skin_id: String) -> void:
	if pts <= 0: return
	var is_ac: bool = bool(bd.get("is_all_clear", false))
	var fsize: int = 38; var col := Color(0.98, 0.99, 1.0); var out_sz: int = 7; var pop: float = 1.12
	if is_ac or pts >= 5000:
		fsize = 54; col = Color("#FF5A2A"); out_sz = 9; pop = 1.32
		spawn_combo_sparks(fx_layer, pos_global, skin_id)
	elif pts >= 1000:
		fsize = 44; col = Color("#FFD84D"); out_sz = 8; pop = 1.25
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	box.size = Vector2(280, 96); box.pivot_offset = Vector2(140, 40)
	box.position = pos_global - fx_layer.global_position - Vector2(140, 40)
	var lbl := Label.new(); lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.text = "+%s" % EndlessScoreCalculator.format_score(pts)
	lbl.add_theme_font_size_override("font_size", fsize); lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.06))
	lbl.add_theme_constant_override("outline_size", out_sz)
	box.add_child(lbl)
	var tag_txt: String = "FULL DROP x1.5" if bool(bd.get("was_uncut", false)) else ("EVEN CUT x1.2" if bool(bd.get("equal_sizes", false)) else "")
	if not tag_txt.is_empty():
		var pill := PanelContainer.new(); pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pill.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(Color(0.06, 0.05, 0.12, 0.86), col, 10, 2))
		var tlbl := Label.new(); tlbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tlbl.text = "  %s  " % tag_txt; tlbl.add_theme_font_size_override("font_size", 15)
		tlbl.add_theme_color_override("font_color", col.lightened(0.25))
		pill.add_child(tlbl); box.add_child(pill)
	box.scale = Vector2(0.60, 0.60); fx_layer.add_child(box)
	var tw := box.create_tween().set_parallel(true)
	tw.tween_property(box, "scale", Vector2(pop, pop), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "scale", Vector2.ONE, 0.16).set_delay(0.12)
	tw.tween_property(box, "position:y", box.position.y - 52.0, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "modulate:a", 0.0, 0.24).set_delay(0.42)
	tw.chain().tween_callback(box.queue_free)


static func play_combo_callout(fx_layer: Control, board_rect_global: Rect2, clear_count: int, combo_streak: int, skin_id: String) -> String:
	var txt: String = get_callout_text(clear_count, combo_streak)
	if txt.is_empty() or fx_layer == null or not fx_layer.is_inside_tree() or DisplayServer.get_name() == "headless": return txt
	var col: Color = Color("#FFE47A") if txt == "GREAT!" else (Color("#FF7A2F") if txt == "AWESOME!" else Color("#FF4D6D"))
	if skin_id == "cyber_neon" and txt == "GREAT!": col = Color("#67E8F9")
	var lbl := Label.new(); lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 36); lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.06)); lbl.add_theme_constant_override("outline_size", 8)
	var cx: float = board_rect_global.get_center().x - fx_layer.global_position.x
	var cy: float = board_rect_global.position.y + 32.0 - fx_layer.global_position.y
	lbl.size = Vector2(420, 54); lbl.pivot_offset = Vector2(210, 27); lbl.position = Vector2(cx - 210, cy); lbl.scale = Vector2(0.5, 0.5)
	fx_layer.add_child(lbl)
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2(1.18, 1.18), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.14).set_delay(0.14)
	tw.tween_property(lbl, "position:y", cy - 26.0, 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.22).set_delay(0.40)
	tw.chain().tween_callback(lbl.queue_free)
	return txt


static func play_all_clear_fx(fx_layer: Control, board_rect_global: Rect2, skin_id: String) -> void:
	TileBurstFx.play_all_clear_fireworks(fx_layer, board_rect_global, skin_id)


static func spawn_combo_sparks(fx_layer: Control, center_global: Vector2, skin_id: String) -> void:
	if fx_layer == null or not fx_layer.is_inside_tree() or DisplayServer.get_name() == "headless": return
	var sp := _ScoreOrbOverlay.new()
	sp.setup_sparks(fx_layer.global_position, center_global, EndlessSkinConfig.get_skin(skin_id)["spark_color"])
	fx_layer.add_child(sp)


class _ScoreOrbOverlay extends Control:
	var _orbs: Array[Dictionary] = []
	var _sparks: Array[Dictionary] = []
	var _t: float = 0.0; var _dur: float = 0.42
	var _hud_ref: EndlessHudView = null; var _popped: bool = false

	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; set_anchors_preset(Control.PRESET_FULL_RECT)

	func setup_orbs(layer_g: Vector2, from_g: Vector2, to_g: Vector2, col: Color, hud: EndlessHudView) -> void:
		_hud_ref = hud; _dur = 0.44
		var p0 := from_g - layer_g; var p2 := to_g - layer_g
		for i in range(6):
			var ctrl := (p0 + p2) * 0.5 + Vector2((float(i) - 2.5) * 85.0, -56.0)
			_orbs.append({"p0": p0 + Vector2(randf_range(-18, 18), randf_range(-12, 12)), "ctrl": ctrl, "p2": p2, "col": col, "delay": float(i) * 0.022})

	func setup_sparks(layer_g: Vector2, center_g: Vector2, col: Color) -> void:
		_dur = 0.46; var base := center_g - layer_g
		for _k in range(12):
			_sparks.append({"pos": base + Vector2(randf_range(-46, 46), randf_range(-14, 14)), "vel": Vector2(randf_range(-55, 55), randf_range(-180, -75)), "col": col, "sz": randf_range(4.5, 8.0)})

	func _process(delta: float) -> void:
		_t += delta
		for s in _sparks: s["vel"] += Vector2(0, 320.0 * delta); s["pos"] += (s["vel"] as Vector2) * delta
		if not _popped and not _orbs.is_empty() and _t >= 0.30:
			_popped = true
			if _hud_ref != null and is_instance_valid(_hud_ref): _hud_ref.pop_score_label(1.24)
		queue_redraw()
		if _t >= _dur: set_process(false); queue_free()

	func _draw() -> void:
		for o in _orbs:
			var ot: float = clampf((_t - float(o["delay"])) / 0.30, 0.0, 1.0)
			if ot <= 0.0 or ot >= 1.0: continue
			var p0: Vector2 = o["p0"]; var ctrl: Vector2 = o["ctrl"]; var p2: Vector2 = o["p2"]
			var pos: Vector2 = p0.bezier_interpolate(ctrl, ctrl, p2, ot)
			var prev_pos: Vector2 = p0.bezier_interpolate(ctrl, ctrl, p2, maxf(0.0, ot - 0.11))
			var oc: Color = o["col"]; oc.a = 0.55 * (1.0 - ot * 0.35)
			draw_line(prev_pos, pos, oc, 6.0)
			draw_circle(pos, 10.5, Color(oc.r, oc.g, oc.b, 0.42))
			draw_circle(pos, 5.2, Color(1, 1, 1, 0.96))
		var sa: float = clampf(1.0 - _t / _dur, 0.0, 1.0)
		for s in _sparks:
			var c: Color = s["col"]; c.a = sa
			var sz: float = float(s["sz"]) * (0.45 + 0.55 * sa)
			draw_rect(Rect2((s["pos"] as Vector2) - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), c, true)
