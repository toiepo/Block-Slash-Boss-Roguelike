class_name EndlessHudView
extends PanelContainer

## Dedicated 20% top HUD for Endless mode: rolling score counter, live BEST, record badge, and combo.

signal menu_requested()
signal mute_toggled(muted: bool)
signal restart_requested()
signal settings_requested()

var best_label: Label = null; var turn_label: Label = null; var new_record_badge: Label = null
var score_label: Label = null; var combo_label: Label = null; var status_label: Label = null
var menu_button: Button = null; var mute_button: Button = null; var restart_button: Button = null
var settings_button: Button = null; var _plaque: PanelContainer = null; var _caption_label: Label = null
var _combo_pill: PanelContainer = null; var _skin_id: String = EndlessSkinConfig.DEFAULT_SKIN
var _displayed_score: float = 0.0; var _score_tween: Tween = null
var _last_combo: int = 0; var _combo_pulse_tween: Tween = null
var _muted: bool = false; var _built: bool = false; var _is_headless: bool = false


func _ready() -> void:
	_is_headless = (DisplayServer.get_name() == "headless"); _build_if_needed()
func _exit_tree() -> void:
	if _combo_pulse_tween != null and _combo_pulse_tween.is_valid(): _combo_pulse_tween.kill()
	if _score_tween != null and _score_tween.is_valid(): _score_tween.kill()


func _build_if_needed() -> void:
	if _built: return
	_built = true
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	add_child(outer)

	# Top utility strip (separated from score plaque to avoid Restart misclicks)
	var util_row := HBoxContainer.new(); util_row.alignment = BoxContainer.ALIGNMENT_END
	util_row.custom_minimum_size = Vector2(0, 34); util_row.add_theme_constant_override("separation", 8)
	settings_button = _make_icon_btn("⚙"); mute_button = _make_icon_btn("🔊"); menu_button = _make_icon_btn("☰")
	restart_button = _make_icon_btn("↻"); restart_button.visible = false
	settings_button.pressed.connect(func() -> void: settings_requested.emit())
	mute_button.pressed.connect(_on_mute_pressed); menu_button.pressed.connect(func() -> void: menu_requested.emit())
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	util_row.add_child(settings_button); util_row.add_child(mute_button); util_row.add_child(menu_button); util_row.add_child(restart_button); outer.add_child(util_row)

	# Main floating score area (NO enclosing card box)
	_plaque = PanelContainer.new(); _plaque.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_plaque.size_flags_vertical = Control.SIZE_EXPAND_FILL; outer.add_child(_plaque)
	var margin := MarginContainer.new()
	for side in ["left", "right"]: margin.add_theme_constant_override("margin_" + side, 24)
	for side in ["top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 2)
	_plaque.add_child(margin)
	var root_vbox := VBoxContainer.new(); root_vbox.add_theme_constant_override("separation", 2); margin.add_child(root_vbox)
	var top_row := HBoxContainer.new(); top_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_row.add_theme_constant_override("separation", 8); root_vbox.add_child(top_row)
	# Left column: BEST + Turn + NEW RECORD badge
	var left_col := VBoxContainer.new(); left_col.custom_minimum_size = Vector2(160, 0)
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER; top_row.add_child(left_col)
	best_label = _make_label("👑 BEST 0", 19, Color(0.98, 0.82, 0.28), HORIZONTAL_ALIGNMENT_LEFT)
	turn_label = _make_label("Turn 1", 17, Color(0.76, 0.85, 0.96), HORIZONTAL_ALIGNMENT_LEFT)
	new_record_badge = _make_label("★ NEW BEST!", 15, Color(1.0, 0.90, 0.25), HORIZONTAL_ALIGNMENT_LEFT)
	new_record_badge.visible = false
	left_col.add_child(best_label); left_col.add_child(turn_label); left_col.add_child(new_record_badge)
	# Center column: giant rolling score (+16%) with status tucked right beneath
	var mid_col := VBoxContainer.new(); mid_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_col.alignment = BoxContainer.ALIGNMENT_CENTER; mid_col.add_theme_constant_override("separation", -6); top_row.add_child(mid_col)
	_caption_label = _make_label("SCORE", 13, Color(0.68, 0.80, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	score_label = _make_label("0", 72, Color(1.0, 1.0, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	score_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.72)); score_label.add_theme_constant_override("shadow_offset_y", 4)
	status_label = _make_label("Swipe from edge to slash!", 14, Color(0.84, 0.90, 0.97), HORIZONTAL_ALIGNMENT_CENTER)
	mid_col.add_child(_caption_label); mid_col.add_child(score_label); mid_col.add_child(status_label)

	# Right column: COMBO pill badge (bright only when combo >= 2)
	var right_col := VBoxContainer.new(); right_col.custom_minimum_size = Vector2(160, 0); right_col.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_child(right_col); _combo_pill = PanelContainer.new(); _combo_pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	var cm := MarginContainer.new()
	for side in ["margin_left", "margin_right"]: cm.add_theme_constant_override(side, 14)
	for side in ["margin_top", "margin_bottom"]: cm.add_theme_constant_override(side, 5)
	_combo_pill.add_child(cm); combo_label = _make_label("COMBO -", 22, Color(0.25, 0.92, 0.84), HORIZONTAL_ALIGNMENT_CENTER)
	cm.add_child(combo_label); right_col.add_child(_combo_pill); apply_palette(ThemePalette.get_endless_palette())
func apply_palette(_palette: Dictionary) -> void:
	if _plaque != null: _plaque.add_theme_stylebox_override("panel", StyleBoxEmpty.new())


func apply_skin(skin_id: String) -> void:
	_build_if_needed()
	_skin_id = skin_id
	var sk: Dictionary = EndlessSkinConfig.get_skin(skin_id)
	if _plaque != null: _plaque.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	score_label.add_theme_color_override("font_color", sk["hud_score_color"])
	score_label.add_theme_color_override("font_outline_color", sk["hud_score_outline"])
	best_label.add_theme_color_override("font_color", sk["best_color"])
	if _caption_label != null: _caption_label.add_theme_color_override("font_color", sk["best_color"])
	status_label.add_theme_color_override("font_color", sk["cut_hint_color"])
	var b_style: StyleBoxFlat = EndlessSkinConfig.make_btn_style(skin_id)
	for b in [settings_button, menu_button, mute_button]:
		if b != null:
			b.add_theme_stylebox_override("normal", b_style)
			b.add_theme_color_override("font_color", sk["hud_btn_text"])
	_refresh_combo_pill(0)


func update_state(ec: EndlessController) -> void:
	_build_if_needed()
	best_label.text = "👑 BEST %s" % EndlessScoreCalculator.format_score(ec.best_score)
	turn_label.text = "Turn %d" % ec.turn_count
	combo_label.text = "COMBO x%d" % ec.combo_streak if ec.combo_streak > 0 else "COMBO -"
	_refresh_combo_pill(ec.combo_streak)
	if ec.new_record_announced:
		new_record_badge.visible = true
	_animate_score_to(ec.score)


func _refresh_combo_pill(combo: int) -> void:
	if _combo_pill == null: return
	if combo < 2:
		if _combo_pulse_tween != null and _combo_pulse_tween.is_valid(): _combo_pulse_tween.kill(); _combo_pulse_tween = null
		_combo_pill.visible = false; _combo_pill.modulate.a = 1.0; _last_combo = combo; return
	var tier: Dictionary = EndlessFxHelper.get_combo_tier_style(combo, _skin_id)
	var grew: bool = combo > _last_combo
	_last_combo = combo; _combo_pill.visible = true; _combo_pill.modulate.a = 1.0
	_combo_pill.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(tier["bg"], tier["border"], 16, 3 if combo >= 10 else 2))
	combo_label.add_theme_color_override("font_color", tier["text"])
	if _is_headless or not is_inside_tree(): return
	if grew:
		_combo_pill.pivot_offset = _combo_pill.size * 0.5; _combo_pill.scale = Vector2(0.7, 0.7)
		var tw := create_tween()
		tw.tween_property(_combo_pill, "scale", Vector2(1.25, 1.25), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_combo_pill, "scale", Vector2.ONE, 0.14).set_ease(Tween.EASE_OUT)
	if bool(tier["pulse"]):
		if _combo_pulse_tween == null or not _combo_pulse_tween.is_valid():
			_combo_pulse_tween = create_tween().set_loops()
			_combo_pulse_tween.tween_property(_combo_pill, "modulate:a", 0.76, 0.35)
			_combo_pulse_tween.tween_property(_combo_pill, "modulate:a", 1.0, 0.35)
	elif _combo_pulse_tween != null and _combo_pulse_tween.is_valid():
		_combo_pulse_tween.kill(); _combo_pulse_tween = null


func reset_record_badge() -> void:
	_build_if_needed(); new_record_badge.visible = false; _displayed_score = 0.0; score_label.text = "0"
func trigger_new_record_feedback() -> void:
	_build_if_needed(); new_record_badge.visible = true
	if _is_headless or not is_inside_tree(): return
	new_record_badge.scale = Vector2(1.3, 1.3); create_tween().tween_property(new_record_badge, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK)
func set_status(text: String) -> void: _build_if_needed(); status_label.text = text
func set_muted(muted: bool) -> void: _build_if_needed(); _muted = muted; mute_button.text = "🔇" if _muted else "🔊"
func get_score_center_global() -> Vector2: _build_if_needed(); return score_label.global_position + score_label.size * 0.5
func get_combo_center_global() -> Vector2: _build_if_needed(); return _combo_pill.global_position + _combo_pill.size * 0.5
func pop_score_label(pop_scale: float = 1.24) -> void:
	if _is_headless or not is_inside_tree() or score_label == null: return
	score_label.pivot_offset = score_label.size * 0.5; score_label.scale = Vector2(pop_scale, pop_scale)
	create_tween().tween_property(score_label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
func _animate_score_to(target: int) -> void:
	if _score_tween != null and _score_tween.is_valid(): _score_tween.kill()
	if _is_headless or not is_inside_tree() or target <= int(_displayed_score):
		_displayed_score = float(target); score_label.text = EndlessScoreCalculator.format_score(target); return
	var start_val: float = _displayed_score; _score_tween = create_tween()
	_score_tween.tween_method(func(v: float) -> void: _displayed_score = v; score_label.text = EndlessScoreCalculator.format_score(int(round(v))), start_val, float(target), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
func _on_mute_pressed() -> void: set_muted(not _muted); mute_toggled.emit(_muted)
func _make_label(text: String, font_sz: int, col: Color, align: int) -> Label:
	var lbl := Label.new(); lbl.text = text; lbl.horizontal_alignment = align as HorizontalAlignment
	lbl.add_theme_font_size_override("font_size", font_sz); lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04)); lbl.add_theme_constant_override("outline_size", 8 if font_sz >= 48 else 2)
	return lbl
func _make_icon_btn(icon_txt: String) -> Button:
	var btn := Button.new(); btn.text = icon_txt; btn.custom_minimum_size = Vector2(40, 32)
	btn.add_theme_font_size_override("font_size", 16); return btn
