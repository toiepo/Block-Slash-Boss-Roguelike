class_name ComboStageOverlay
extends Control

## Giant tilted COMBO xN center-board overlay with rotating starburst, praise banner, and spark ramp.

var _active: bool = false
var _combo: int = 0
var _praise: String = ""
var _tilt_sign: float = -1.0
var _tilt_deg: float = 0.0
var _center := Vector2.ZERO
var _anim_tween: Tween = null
var _t: float = 0.0
var _dur: float = 0.92
var _starburst_rot: float = 0.0
var _tier_col := Color("#FFB703")
var _tier_sec := Color("#FFE46B")
var _particles: Array[Dictionary] = []

var _stage_node: Control = null
var _praise_lbl: Label = null
var _combo_lbl: Label = null
var _is_headless: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_is_headless = (DisplayServer.get_name() == "headless")
	set_process(false)
	_build_labels()


func _exit_tree() -> void:
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()


func _build_labels() -> void:
	_stage_node = Control.new()
	_stage_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_node.size = Vector2(460, 170)
	_stage_node.pivot_offset = Vector2(230, 85)
	_stage_node.visible = false
	add_child(_stage_node)

	_praise_lbl = Label.new()
	_praise_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_praise_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_praise_lbl.size = Vector2(460, 44)
	_praise_lbl.position = Vector2(0, 6)
	_praise_lbl.add_theme_font_size_override("font_size", 32)
	_praise_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.05))
	_praise_lbl.add_theme_constant_override("outline_size", 7)
	_stage_node.add_child(_praise_lbl)

	_combo_lbl = Label.new()
	_combo_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_lbl.size = Vector2(460, 118)
	_combo_lbl.position = Vector2(0, 40)
	_combo_lbl.add_theme_font_size_override("font_size", 82)
	_combo_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.05))
	_combo_lbl.add_theme_constant_override("outline_size", 11)
	_combo_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_combo_lbl.add_theme_constant_override("shadow_offset_y", 6)
	_stage_node.add_child(_combo_lbl)


static func resolve_praise(combo: int, clear_count: int) -> String:
	if clear_count >= 4 or combo >= 10: return "UNSTOPPABLE!"
	if clear_count == 3 or combo >= 6: return "AWESOME!"
	if clear_count == 2 or combo >= 2: return "GREAT!"
	return ""


static func resolve_tier(combo: int) -> Dictionary:
	if combo >= 10: return {"main": Color("#FFE46B"), "sec": Color("#FF5A1F"), "count": 24, "size": 94}
	if combo >= 7: return {"main": Color("#22D3EE"), "sec": Color("#A855F7"), "count": 18, "size": 88}
	if combo >= 4: return {"main": Color("#FF4D79"), "sec": Color("#FFB703"), "count": 12, "size": 82}
	return {"main": Color("#FFC933"), "sec": Color("#FF8A1E"), "count": 6, "size": 76}


func show_combo(board_rect_global: Rect2, combo_streak: int, clear_count: int, _skin_id: String) -> Dictionary:
	if combo_streak < 2 and clear_count < 2:
		return {"active": false}
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
		_anim_tween = null
	_particles.clear()
	_combo = maxi(combo_streak, 1)
	_tilt_sign = -_tilt_sign
	_tilt_deg = 6.0 * _tilt_sign
	_center = board_rect_global.get_center()
	_praise = resolve_praise(combo_streak, clear_count)
	var tier: Dictionary = resolve_tier(combo_streak)
	_tier_col = tier["main"]
	_tier_sec = tier["sec"]
	_active = true
	_t = 0.0

	_praise_lbl.text = _praise
	_praise_lbl.add_theme_color_override("font_color", _tier_sec.lightened(0.25))
	_combo_lbl.text = "COMBO x%d" % combo_streak if combo_streak >= 2 else "%d LINES!" % clear_count
	_combo_lbl.add_theme_font_size_override("font_size", int(tier["size"]))
	_combo_lbl.add_theme_color_override("font_color", _tier_col)
	_stage_node.position = _center - global_position - _stage_node.pivot_offset
	_stage_node.rotation_degrees = _tilt_deg

	if _is_headless or not is_inside_tree():
		_stage_node.visible = false
		return {"active": true, "tilt_deg": _tilt_deg, "center": _center, "praise": _praise}

	var cnt: int = int(tier["count"])
	var local_c := _center - global_position
	for i in range(cnt):
		var ang: float = (TAU * float(i) / float(cnt)) + randf_range(-0.2, 0.2)
		var spd: float = randf_range(160.0, 340.0)
		_particles.append({"pos": local_c, "vel": Vector2(cos(ang), sin(ang)) * spd, "col": _tier_col if i % 2 == 0 else _tier_sec, "sz": randf_range(6.0, 11.0)})

	_stage_node.visible = true
	_stage_node.modulate.a = 1.0
	_stage_node.scale = Vector2(2.15, 2.15)
	_anim_tween = create_tween()
	_anim_tween.tween_property(_stage_node, "scale", Vector2(0.90, 0.90), 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_anim_tween.tween_property(_stage_node, "scale", Vector2(1.06, 1.06), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(_stage_node, "scale", Vector2.ONE, 0.08)
	_anim_tween.tween_property(_stage_node, "modulate:a", 0.0, 0.28).set_delay(0.37)
	_anim_tween.finished.connect(_on_anim_done)
	set_process(true)
	return {"active": true, "tilt_deg": _tilt_deg, "center": _center, "praise": _praise}


func _on_anim_done() -> void:
	_active = false
	_stage_node.visible = false
	_particles.clear()
	set_process(false)
	queue_redraw()


func is_stage_active() -> bool: return _active
func get_stage_center_global() -> Vector2: return _center
func get_last_tilt_deg() -> float: return _tilt_deg


func _process(delta: float) -> void:
	_t += delta
	_starburst_rot += delta * 1.4
	for p in _particles:
		p["vel"] *= pow(0.05, delta)
		p["pos"] += (p["vel"] as Vector2) * delta
	queue_redraw()
	if _t >= _dur:
		_on_anim_done()


func _draw() -> void:
	if not _active or _is_headless: return
	var local_c := _center - global_position
	var fade: float = clampf(1.0 - maxf(0.0, _t - 0.50) / 0.36, 0.0, 1.0)
	var rays: int = 12
	var ray_r: float = lerpf(70.0, 195.0, clampf(_t / 0.22, 0.0, 1.0))
	for i in range(rays):
		var a0: float = _starburst_rot + TAU * float(i) / float(rays)
		var a1: float = a0 + 0.14
		var col: Color = _tier_sec if i % 2 == 0 else _tier_col
		col.a = 0.20 * fade
		draw_colored_polygon(PackedVector2Array([local_c, local_c + Vector2(cos(a0), sin(a0)) * ray_r, local_c + Vector2(cos(a1), sin(a1)) * ray_r]), col)
	for p in _particles:
		var pc: Color = p["col"]; pc.a = fade
		var pp: Vector2 = p["pos"]; var sz: float = float(p["sz"]) * (0.45 + 0.55 * fade)
		draw_line(pp - Vector2(sz, 0), pp + Vector2(sz, 0), pc, 2.8)
		draw_line(pp - Vector2(0, sz), pp + Vector2(0, sz), pc, 2.8)
