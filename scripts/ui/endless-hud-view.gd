class_name EndlessHudView
extends PanelContainer

## Dedicated 20% top HUD for Endless mode: rolling score counter, live BEST, record badge, and combo.

signal menu_requested()
signal mute_toggled(muted: bool)
signal restart_requested()
signal settings_requested()

var best_label: Label = null
var turn_label: Label = null
var new_record_badge: Label = null
var score_label: Label = null
var combo_label: Label = null
var status_label: Label = null
var menu_button: Button = null
var mute_button: Button = null
var restart_button: Button = null
var settings_button: Button = null
var _caption_label: Label = null

var _displayed_score: float = 0.0
var _score_tween: Tween = null
var _muted: bool = false
var _built: bool = false
var _is_headless: bool = false


func _ready() -> void:
	_is_headless = (DisplayServer.get_name() == "headless")
	_build_if_needed()


func _build_if_needed() -> void:
	if _built:
		return
	_built = true
	var margin := MarginContainer.new()
	for side in ["left", "right"]: margin.add_theme_constant_override("margin_" + side, 14)
	for side in ["top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	margin.add_child(root_vbox)

	var top_row := HBoxContainer.new()
	top_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_row.add_theme_constant_override("separation", 8)
	root_vbox.add_child(top_row)

	# Left column: BEST + Turn + NEW RECORD badge
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(165, 0)
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_child(left_col)
	best_label = _make_label("BEST  0", 19, Color(0.98, 0.82, 0.28), HORIZONTAL_ALIGNMENT_LEFT)
	turn_label = _make_label("Lượt 1", 17, Color(0.76, 0.85, 0.96), HORIZONTAL_ALIGNMENT_LEFT)
	new_record_badge = _make_label("★ KỶ LỤC MỚI", 16, Color(1.0, 0.90, 0.25), HORIZONTAL_ALIGNMENT_LEFT)
	new_record_badge.visible = false
	left_col.add_child(best_label); left_col.add_child(turn_label); left_col.add_child(new_record_badge)

	# Center column: large rolling score
	var mid_col := VBoxContainer.new()
	mid_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_col.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_child(mid_col)
	var cap := _make_label("ĐIỂM", 15, Color(0.68, 0.80, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	_caption_label = cap
	score_label = _make_label("0", 48, Color(1.0, 1.0, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	mid_col.add_child(cap); mid_col.add_child(score_label)

	# Right column: icons + COMBO
	var right_col := VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(172, 0)
	right_col.alignment = BoxContainer.ALIGNMENT_CENTER
	right_col.add_theme_constant_override("separation", 6)
	top_row.add_child(right_col)
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 5)
	settings_button = _make_icon_btn("⚙"); menu_button = _make_icon_btn("☰"); mute_button = _make_icon_btn("🔊"); restart_button = _make_icon_btn("↻")
	settings_button.pressed.connect(func() -> void: settings_requested.emit())
	menu_button.pressed.connect(func() -> void: menu_requested.emit())
	mute_button.pressed.connect(_on_mute_pressed)
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	btn_row.add_child(settings_button); btn_row.add_child(menu_button); btn_row.add_child(mute_button); btn_row.add_child(restart_button)
	combo_label = _make_label("COMBO -", 21, Color(0.25, 0.92, 0.84), HORIZONTAL_ALIGNMENT_RIGHT)
	right_col.add_child(btn_row); right_col.add_child(combo_label)

	status_label = _make_label("Vuốt cắt khối thành 2 mảnh • Bàn trống bắt đầu!", 16, Color(0.84, 0.90, 0.97), HORIZONTAL_ALIGNMENT_CENTER)
	root_vbox.add_child(status_label)
	apply_palette(ThemePalette.get_endless_palette())


func apply_palette(palette: Dictionary) -> void:
	add_theme_stylebox_override("panel", ThemePalette.make_panel_style(palette["panel_bg"], palette["panel_border"], 12, 2))


func apply_skin(skin_id: String) -> void:
	_build_if_needed()
	var sk: Dictionary = EndlessSkinConfig.get_skin(skin_id)
	add_theme_stylebox_override("panel", EndlessSkinConfig.make_hud_style(skin_id))
	score_label.add_theme_color_override("font_color", sk["hud_score_color"])
	score_label.add_theme_color_override("font_outline_color", sk["hud_score_outline"])
	best_label.add_theme_color_override("font_color", sk["best_color"])
	combo_label.add_theme_color_override("font_color", sk["combo_color"])
	if _caption_label != null: _caption_label.add_theme_color_override("font_color", sk["best_color"])
	status_label.add_theme_color_override("font_color", sk["cut_hint_color"])
	var b_style: StyleBoxFlat = EndlessSkinConfig.make_btn_style(skin_id)
	for b in [settings_button, menu_button, mute_button, restart_button]:
		if b != null:
			b.add_theme_stylebox_override("normal", b_style)
			b.add_theme_color_override("font_color", sk["hud_btn_text"])


func update_state(ec: EndlessController) -> void:
	_build_if_needed()
	best_label.text = "👑 BEST %s" % EndlessScoreCalculator.format_score(ec.best_score)
	turn_label.text = "Lượt %d" % ec.turn_count
	combo_label.text = "COMBO x%d" % ec.combo_streak if ec.combo_streak > 0 else "COMBO -"
	combo_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24) if ec.combo_streak >= 3 else Color(0.25, 0.92, 0.84))
	if ec.new_record_announced:
		new_record_badge.visible = true
	_animate_score_to(ec.score)


func reset_record_badge() -> void:
	_build_if_needed()
	new_record_badge.visible = false
	_displayed_score = 0.0
	score_label.text = "0"


func trigger_new_record_feedback() -> void:
	_build_if_needed()
	new_record_badge.visible = true
	if _is_headless or not is_inside_tree(): return
	new_record_badge.scale = Vector2(1.3, 1.3)
	create_tween().tween_property(new_record_badge, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK)


func set_status(text: String) -> void:
	_build_if_needed(); status_label.text = text


func set_muted(muted: bool) -> void:
	_build_if_needed(); _muted = muted; mute_button.text = "🔇" if _muted else "🔊"


func get_score_center_global() -> Vector2:
	_build_if_needed(); return score_label.global_position + score_label.size * 0.5


func _animate_score_to(target: int) -> void:
	if _score_tween != null and _score_tween.is_valid(): _score_tween.kill()
	if _is_headless or not is_inside_tree() or target <= int(_displayed_score):
		_displayed_score = float(target)
		score_label.text = EndlessScoreCalculator.format_score(target)
		return
	var start_val: float = _displayed_score
	_score_tween = create_tween()
	_score_tween.tween_method(func(v: float) -> void:
		_displayed_score = v
		score_label.text = EndlessScoreCalculator.format_score(int(round(v)))
	, start_val, float(target), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_mute_pressed() -> void:
	set_muted(not _muted); mute_toggled.emit(_muted)


func _make_label(text: String, font_sz: int, col: Color, align: int) -> Label:
	var lbl := Label.new()
	lbl.text = text; lbl.horizontal_alignment = align as HorizontalAlignment
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04))
	lbl.add_theme_constant_override("outline_size", 4 if font_sz >= 32 else 2)
	return lbl


func _make_icon_btn(icon_txt: String) -> Button:
	var btn := Button.new()
	btn.text = icon_txt; btn.custom_minimum_size = Vector2(38, 32)
	btn.add_theme_font_size_override("font_size", 16)
	return btn
