class_name RelicDraftPopup
extends ColorRect

## Modal 1-of-3 Relic Draft overlay supporting Lv.1-3 upgrades and next-Boss preview banner.

signal relic_selected(relic_id: String)

const DRAFT_COOLDOWN_SEC: float = 0.5

var _title_label: Label = null
var _next_boss_label: Label = null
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
	card.custom_minimum_size = Vector2(610, 470)
	card.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(Color(0.09, 0.11, 0.18, 0.98), Color(0.96, 0.78, 0.24, 0.85), 14, 2))
	center.add_child(card)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 22)
	card.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 26)
	_title_label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.25))
	_title_label.text = "CHỌN 1 CỔ VẬT"
	vbox.add_child(_title_label)

	_next_boss_label = Label.new()
	_next_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_boss_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_next_boss_label.add_theme_font_size_override("font_size", 16)
	_next_boss_label.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0))
	_next_boss_label.visible = false
	vbox.add_child(_next_boss_label)

	_cards_box = VBoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 12)
	vbox.add_child(_cards_box)


func show_draft(
	options: Array[String],
	floor_cleared: int,
	cooldown_sec: float = DRAFT_COOLDOWN_SEC,
	relic_levels: Dictionary = {},
	next_preview: Dictionary = {}
) -> void:
	if _cards_box == null: _build_ui()
	_show_token += 1
	var token: int = _show_token
	visible = true; _locked = true
	_title_label.text = "VƯỢT TẦNG %d! CHỌN 1 CỔ VẬT" % floor_cleared
	if not next_preview.is_empty():
		var aff: Array = next_preview.get("affix_names", [])
		var aff_txt: String = ("  [%s]" % ", ".join(aff)) if not aff.is_empty() else ""
		_next_boss_label.text = "Tầng %d: %s — %s%s" % [int(next_preview["floor_num"]), str(next_preview["boss_name"]), str(next_preview["desc"]), aff_txt]
		_next_boss_label.visible = true
	else:
		_next_boss_label.visible = false

	for c in _cards_box.get_children(): c.queue_free()
	_card_buttons.clear()
	for rid in options:
		var info: Dictionary = RelicDatabase.get_relic(rid)
		if info.is_empty(): continue
		var cur_lv: int = int(relic_levels.get(rid, 0))
		var tag: String = ("  [NÂNG CẤP Lv.%d]" % (cur_lv + 1)) if cur_lv > 0 else "  [MỚI]"
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 90)
		btn.disabled = true; btn.modulate.a = 0.45
		btn.text = "%s  %s%s\n%s" % [str(info["icon"]), str(info["name"]), tag, str(info["desc"])]
		btn.add_theme_font_size_override("font_size", 19)
		btn.pressed.connect(func() -> void: _on_card_pressed(rid))
		_cards_box.add_child(btn); _card_buttons.append(btn)

	if is_inside_tree():
		var t: SceneTreeTimer = get_tree().create_timer(maxf(0.0, cooldown_sec))
		t.timeout.connect(func() -> void:
			if token == _show_token and visible:
				_locked = false
				for b in _card_buttons:
					if is_instance_valid(b): b.disabled = false; b.modulate.a = 1.0
		)


func hide_popup() -> void: _show_token += 1; _locked = false; visible = false
func is_locked() -> bool: return _locked
func get_card_buttons() -> Array[Button]: return _card_buttons
func _on_card_pressed(relic_id: String) -> void:
	if _locked: return
	hide_popup(); relic_selected.emit(relic_id)
