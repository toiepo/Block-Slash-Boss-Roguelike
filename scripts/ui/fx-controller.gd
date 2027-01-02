class_name FxController
extends Control

## Lightweight gl_compatibility visual FX overlay: slash glow shader, GPUParticles2D bursts, and floating +DMG.

const SLASH_SHADER: Shader = preload("res://shaders/slash-glow.gdshader")

var _is_headless: bool = false
var _combo_stage: ComboStageOverlay = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_headless = (DisplayServer.get_name() == "headless")


func get_combo_stage() -> ComboStageOverlay:
	if _combo_stage == null:
		_combo_stage = ComboStageOverlay.new()
		add_child(_combo_stage)
	return _combo_stage


func play_placement_fx(board_view: BoardView, piece: BlockPiece, gx: int, gy: int, is_uncut: bool, show_pts: bool, skin_id: String) -> void:
	PlacementFxHelper.play_placement_fx(self, board_view, piece, gx, gy, is_uncut, show_pts, skin_id)


func show_combo_stage(board_rect_global: Rect2, combo_streak: int, clear_count: int, skin_id: String) -> Dictionary:
	return get_combo_stage().show_combo(board_rect_global, combo_streak, clear_count, skin_id)


func is_headless_safe() -> bool: return _is_headless
func spawn_line_clear_burst(global_pos: Vector2, color: Color) -> void: _spawn_burst(global_pos, color, 16, 220.0, 0.42, 7.0)
func spawn_boss_hit_sparks(global_pos: Vector2, color: Color) -> void: _spawn_burst(global_pos, color, 14, 260.0, 0.36, 6.0)
func spawn_slam_dust(global_pos: Vector2) -> void: _spawn_burst(global_pos, Color(0.88, 0.76, 0.62), 16, 180.0, 0.48, 9.0)
func spawn_bomb_blast(global_pos: Vector2) -> void: _spawn_burst(global_pos, Color(0.98, 0.45, 0.09), 24, 300.0, 0.46, 10.0)
func spawn_freeze_burst(global_pos: Vector2) -> void: _spawn_burst(global_pos, Color(0.13, 0.83, 0.93), 18, 210.0, 0.50, 7.5)
func spawn_new_record_burst(global_pos: Vector2) -> void: _spawn_burst(global_pos, Color(1.0, 0.86, 0.22), 26, 280.0, 0.62, 8.5)
func spawn_skin_clear_burst(global_pos: Vector2, skin_id: String, is_all_clear: bool = false) -> void:
	var col: Color = Color(1.0, 0.45, 0.22) if is_all_clear else EndlessSkinConfig.get_skin(skin_id)["spark_color"]
	_spawn_burst(global_pos, col, 28 if is_all_clear else 18, 300.0 if is_all_clear else 240.0, 0.56 if is_all_clear else 0.42, 8.5 if is_all_clear else 7.0)
func play_endless_clear_fx(board_view: BoardView, hud_view: EndlessHudView, pts: int, bd: Dictionary, rows: Array[int], cols: Array[int], skin_id: String, origin_cell: Vector2i = Vector2i(3, 3)) -> void:
	EndlessFxHelper.play_endless_clear_fx(self, board_view, hud_view, pts, bd, rows, cols, skin_id, origin_cell, _combo_stage)
func play_combo_callout(board_rect_global: Rect2, clear_count: int, combo_streak: int, skin_id: String) -> String:
	return EndlessFxHelper.play_combo_callout(self, board_rect_global, clear_count, combo_streak, skin_id)
func play_all_clear_fx(board_rect_global: Rect2, skin_id: String) -> void: TileBurstFx.play_all_clear_fireworks(self, board_rect_global, skin_id)
func play_bomb_explosion(board_view: BoardView, bomb_origins: Array, skin_id: String, sfx: ProceduralSfx = null, haptics: HapticsManager = null) -> void:
	BombFxHelper.play_bomb_explosion(self, board_view, bomb_origins, skin_id, sfx, haptics)
func trigger_hit_stop(duration_sec: float = 0.032) -> void:
	if _is_headless or not is_inside_tree(): return
	Engine.time_scale = 0.08
	get_tree().create_timer(duration_sec, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)


func spawn_floating_score(from_global: Vector2, to_global: Vector2, pts: int, is_all_clear: bool = false) -> void:
	if pts <= 0:
		return
	var col: Color = Color(0.96, 0.98, 1.0)
	var fsize: int = 26
	var tag: String = ""
	if is_all_clear:
		col = Color(1.0, 0.36, 0.22); fsize = 38; tag = "ALL CLEAR!\n"
	elif pts >= 5000:
		col = Color(1.0, 0.42, 0.20); fsize = 36; tag = "UNSTOPPABLE!\n" if pts >= 10000 else "AWESOME!\n"
	elif pts >= 1000:
		col = Color(1.0, 0.86, 0.24); fsize = 32
	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.text = "%s+%s" % [tag, EndlessScoreCalculator.format_score(pts)]
	lbl.add_theme_font_size_override("font_size", fsize)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.06))
	lbl.add_theme_constant_override("outline_size", 7)
	var start_pos: Vector2 = from_global - global_position - Vector2(90.0, 28.0)
	var end_pos: Vector2 = to_global - global_position - Vector2(90.0, 28.0)
	lbl.position = start_pos; lbl.scale = Vector2(0.55, 0.55); lbl.pivot_offset = Vector2(90.0, 28.0)
	add_child(lbl)
	if _is_headless or not is_inside_tree():
		lbl.queue_free(); return
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2(1.26, 1.26), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector2(0.96, 0.96), 0.30).set_delay(0.14)
	tw.tween_property(lbl, "position", end_pos, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.26).set_delay(0.45)
	tw.chain().tween_callback(lbl.queue_free)


func spawn_slash_glow(p0_global: Vector2, p1_global: Vector2, color: Color = Color(1.0, 0.90, 0.35)) -> void:
	var local_a: Vector2 = p0_global - global_position
	var local_b: Vector2 = p1_global - global_position
	var diff: Vector2 = local_b - local_a
	var length: float = maxf(16.0, diff.length())
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = Vector2(length, 28.0)
	rect.position = local_a - Vector2(0.0, 14.0)
	rect.pivot_offset = Vector2(0.0, 14.0)
	rect.rotation = diff.angle()

	var mat := ShaderMaterial.new()
	mat.shader = SLASH_SHADER
	mat.set_shader_parameter("glow_color", color)
	mat.set_shader_parameter("progress", 0.0)
	rect.material = mat
	add_child(rect)

	if _is_headless or not is_inside_tree():
		rect.queue_free()
		return
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void:
		if is_instance_valid(mat):
			mat.set_shader_parameter("progress", v)
	, 0.0, 1.0, 0.24)
	tw.finished.connect(rect.queue_free)


func spawn_floating_damage(from_global: Vector2, to_global: Vector2, dmg: int, color: Color = Color(1.0, 0.88, 0.25)) -> void:
	if dmg <= 0:
		return
	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = "+%d" % dmg
	lbl.add_theme_font_size_override("font_size", 34 if dmg >= 150 else 28)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.06))
	lbl.add_theme_constant_override("outline_size", 6)
	var start_pos: Vector2 = from_global - global_position - Vector2(36.0, 18.0)
	var end_pos: Vector2 = to_global - global_position - Vector2(36.0, 18.0)
	lbl.position = start_pos
	lbl.scale = Vector2(0.55, 0.55)
	lbl.pivot_offset = Vector2(36.0, 18.0)
	add_child(lbl)

	if _is_headless or not is_inside_tree():
		lbl.queue_free()
		return
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2(1.22, 1.22), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector2(0.95, 0.95), 0.28).set_delay(0.12)
	tw.tween_property(lbl, "position", end_pos, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.22).set_delay(0.36)
	tw.chain().tween_callback(lbl.queue_free)


func _spawn_burst(global_pos: Vector2, color: Color, amount: int, speed: float, lifetime: float, scale_px: float) -> void:
	if _is_headless or not is_inside_tree():
		return
	var gp := GPUParticles2D.new()
	gp.position = global_pos - global_position
	gp.one_shot = true
	gp.explosiveness = 0.92
	gp.amount = amount
	gp.lifetime = lifetime

	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, -1, 0)
	mat.spread = 180.0
	mat.initial_velocity_min = speed * 0.45
	mat.initial_velocity_max = speed
	mat.gravity = Vector3(0, 260.0, 0)
	mat.scale_min = scale_px * 0.65
	mat.scale_max = scale_px * 1.25
	mat.color = color
	gp.process_material = mat
	add_child(gp)
	gp.emitting = true
	get_tree().create_timer(lifetime + 0.15).timeout.connect(func() -> void:
		if is_instance_valid(gp):
			gp.queue_free()
	)
