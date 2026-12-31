class_name TutorialOverlay
extends Control

## Non-blocking 3-step interactive first-run tutorial with Skip button and settings persistence.

signal tutorial_finished()

enum Step { NONE = 0, SLASH = 1, PLACE = 2, INTENT = 3 }

var current_step: int = Step.NONE
var _card: PanelContainer = null
var _step_label: Label = null
var _hint_label: Label = null
var _skip_btn: Button = null
var _done_btn: Button = null
var _pulse_tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_ui()


func _build_ui() -> void:
	_card = PanelContainer.new()
	_card.anchor_left = 0.04
	_card.anchor_right = 0.96
	_card.offset_top = 264.0
	_card.offset_bottom = 352.0
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(Color(0.08, 0.11, 0.18, 0.94), Color(0.98, 0.80, 0.22), 14, 2))
	add_child(_card)

	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 12)
	_card.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	margin.add_child(hbox)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 2)
	hbox.add_child(vbox)

	_step_label = Label.new()
	_step_label.add_theme_font_size_override("font_size", 15)
	_step_label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.25))
	vbox.add_child(_step_label)

	_hint_label = Label.new()
	_hint_label.add_theme_font_size_override("font_size", 18)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_hint_label)

	_done_btn = Button.new()
	_done_btn.text = "Đã hiểu"
	_done_btn.custom_minimum_size = Vector2(92, 42)
	_done_btn.visible = false
	_done_btn.pressed.connect(finish)
	hbox.add_child(_done_btn)

	_skip_btn = Button.new()
	_skip_btn.text = "Bỏ qua"
	_skip_btn.custom_minimum_size = Vector2(82, 42)
	_skip_btn.pressed.connect(skip)
	hbox.add_child(_skip_btn)


func start_if_needed(already_completed: bool) -> void:
	if already_completed:
		current_step = Step.NONE
		visible = false
		return
	if _card == null:
		_build_ui()
	_set_step(Step.SLASH)


func is_active() -> bool:
	return current_step != Step.NONE


func on_cut_done() -> void:
	if current_step == Step.SLASH:
		_set_step(Step.PLACE)


func on_turn_done() -> void:
	if current_step in [Step.SLASH, Step.PLACE]:
		_set_step(Step.INTENT)


func skip() -> void:
	finish()


func finish() -> void:
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	current_step = Step.NONE
	visible = false
	tutorial_finished.emit()


func _set_step(step: int) -> void:
	current_step = step
	visible = true
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	match step:
		Step.SLASH:
			_step_label.text = "HƯỚNG DẪN 1/3 • CHẺ KHỐI"
			_hint_label.text = "Vuốt từ mép khối lớn theo rãnh (thẳng hoặc chữ L) thành 2 mảnh."
			_done_btn.visible = false
		Step.PLACE:
			_step_label.text = "HƯỚNG DẪN 2/3 • ĐẶT & XÓA HÀNG"
			_hint_label.text = "Kéo cả 2 mảnh lên bàn 8x8 — theo dõi dự báo +DMG khi sắp nổ!"
			_done_btn.visible = false
		Step.INTENT:
			_step_label.text = "HƯỚNG DẪN 3/3 • Ý ĐỊNH BOSS"
			_hint_label.text = "Xem đòn kế của Boss ở trên. Kéo cả khối lớn để nhận x1.5!"
			_done_btn.visible = true
	_card.modulate.a = 0.85
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.tween_property(_card, "modulate:a", 1.0, 0.55)
	_pulse_tween.tween_property(_card, "modulate:a", 0.84, 0.55)
