class_name RelicDraftPopup
extends ColorRect

## Modal 1-of-3 Relic Draft overlay shown after clearing Floor 1 and Floor 2, with 0.5s input cooldown.

signal relic_selected(relic_id: String)

const DRAFT_COOLDOWN_SEC: float = 0.5

var _title_label: Label = null
var _cards_box: VBoxContainer = null
var _card_buttons: Array[Button] = []
var _show_token: int = 0
var _locked: bool = false


func _ready() -> void:
	visible = false
	color = Color(0.03, 0.05, 0.09, 0.88)
	_build_ui()


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(580, 420)
	center.add_child(card)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 22)
	card.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)
	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 28)
	_title_label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.25))
	_title_label.text = "CHỌN 1 CỔ VẬT"
	vbox.add_child(_title_label)
	_cards_box = VBoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 12)
	vbox.add_child(_cards_box)


func show_draft(options: Array[String], floor_cleared: int, cooldown_sec: float = DRAFT_COOLDOWN_SEC) -> void:
	if _cards_box == null:
		_build_ui()
	_show_token += 1
	var token: int = _show_token
	visible = true
	_locked = true
	_title_label.text = "VƯỢT TẦNG %d! CHỌN 1 CỔ VẬT" % floor_cleared
	for c in _cards_box.get_children():
		c.queue_free()
	_card_buttons.clear()

	for rid in options:
		var info: Dictionary = RelicDatabase.get_relic(rid)
		if info.is_empty():
			continue
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 86)
		btn.disabled = true
		btn.modulate.a = 0.45
		btn.text = "%s  %s\n%s" % [str(info["icon"]), str(info["name"]), str(info["desc"])]
		btn.add_theme_font_size_override("font_size", 20)
		btn.pressed.connect(func() -> void: _on_card_pressed(rid))
		_cards_box.add_child(btn)
		_card_buttons.append(btn)

	if is_inside_tree():
		var t: SceneTreeTimer = get_tree().create_timer(maxf(0.0, cooldown_sec))
		t.timeout.connect(func() -> void:
			if token == _show_token and visible:
				_locked = false
				for b in _card_buttons:
					if is_instance_valid(b):
						b.disabled = false
						b.modulate.a = 1.0
		)


func hide_popup() -> void:
	_show_token += 1
	_locked = false
	visible = false


func is_locked() -> bool:
	return _locked


func get_card_buttons() -> Array[Button]:
	return _card_buttons


func _on_card_pressed(relic_id: String) -> void:
	if _locked:
		return
	hide_popup()
	relic_selected.emit(relic_id)
