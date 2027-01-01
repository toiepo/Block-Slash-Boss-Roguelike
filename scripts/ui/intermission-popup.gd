class_name IntermissionPopup
extends ColorRect

## 2-Door Intermission modal: Door A (Loot/Relic Draft) vs Door B (Rest / Forge / Temper).

signal choice_selected(choice_id: String)

const COOLDOWN_SEC: float = 0.5

var _title_label: Label = null
var _next_boss_label: Label = null
var _buttons: Array[Button] = []
var _loot_btn: Button = null
var _rest_btn: Button = null
var _forge_btn: Button = null
var _temper_btn: Button = null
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
	card.custom_minimum_size = Vector2(610, 520)
	card.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(Color(0.09, 0.12, 0.18, 0.98), Color(0.28, 0.78, 0.94, 0.85), 14, 2))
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
	_title_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.28))
	vbox.add_child(_title_label)

	_next_boss_label = Label.new()
	_next_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_boss_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_next_boss_label.add_theme_font_size_override("font_size", 16)
	_next_boss_label.add_theme_color_override("font_color", Color(0.76, 0.90, 1.0))
	vbox.add_child(_next_boss_label)

	var a_hdr := _make_section_label("CỬA A — CHIẾN LỢI PHẨM")
	vbox.add_child(a_hdr)
	_loot_btn = _make_btn("loot", "🎁  Chọn 1 trong 3 Cổ vật / Nâng cấp Lv.2–3", Color(0.20, 0.16, 0.06), Color(0.96, 0.76, 0.22))
	vbox.add_child(_loot_btn)

	var b_hdr := _make_section_label("CỬA B — TRẠM NGHỈ & LÒ RÈN")
	vbox.add_child(b_hdr)
	_rest_btn = _make_btn("rest", "⛺  Nghỉ ngơi: Hồi ngay +35 HP", Color(0.07, 0.18, 0.12), Color(0.22, 0.82, 0.48))
	_forge_btn = _make_btn("forge", "🔨  Rèn Vũ Khí", Color(0.20, 0.11, 0.08), Color(0.96, 0.50, 0.22))
	_temper_btn = _make_btn("temper", "❤  Tôi Luyện: +20 Max HP & hồi +20 HP", Color(0.14, 0.10, 0.20), Color(0.68, 0.48, 0.96))
	vbox.add_child(_rest_btn); vbox.add_child(_forge_btn); vbox.add_child(_temper_btn)
	_buttons = [_loot_btn, _rest_btn, _forge_btn, _temper_btn]


func show_intermission(floor_cleared: int, next_preview: Dictionary, forge_option: String, cooldown_sec: float = COOLDOWN_SEC) -> void:
	if _loot_btn == null: _build_ui()
	_show_token += 1; var token: int = _show_token
	visible = true; _locked = true
	_title_label.text = "VƯỢT TẦNG %d! CHỌN LỐI ĐI" % floor_cleared
	if not next_preview.is_empty():
		var aff: Array = next_preview.get("affix_names", [])
		var aff_txt: String = ("  [%s]" % ", ".join(aff)) if not aff.is_empty() else ""
		_next_boss_label.text = "Tầng tiếp theo (%d): %s — %s%s" % [int(next_preview["floor_num"]), str(next_preview["boss_name"]), str(next_preview["desc"]), aff_txt]
	match forge_option:
		"forge_shield": _forge_btn.text = "🔨  Rèn Giáp: Mọi ô SHIELD +4 giáp vĩnh viễn"
		"forge_rates": _forge_btn.text = "🔨  Rèn Ngọc: Tăng tỷ lệ SWORD & DOUBLE"
		_: _forge_btn.text = "🔨  Rèn Vũ Khí: Mọi ô SWORD +8 DMG vĩnh viễn"

	for b in _buttons: b.disabled = true; b.modulate.a = 0.45
	if is_inside_tree():
		var t: SceneTreeTimer = get_tree().create_timer(maxf(0.0, cooldown_sec))
		t.timeout.connect(func() -> void:
			if token == _show_token and visible:
				_locked = false
				for b in _buttons:
					if is_instance_valid(b): b.disabled = false; b.modulate.a = 1.0
		)


func hide_popup() -> void: _show_token += 1; _locked = false; visible = false
func is_locked() -> bool: return _locked
func _make_section_label(txt: String) -> Label:
	var l := Label.new(); l.text = txt
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	return l
func _make_btn(cid: String, txt: String, bg: Color, bd: Color) -> Button:
	var b := Button.new(); b.text = txt; b.custom_minimum_size = Vector2(0, 68)
	b.add_theme_font_size_override("font_size", 18)
	ThemePalette.apply_button_theme(b, bg, bd, Color(0.96, 0.97, 0.99), 10, 2)
	b.pressed.connect(func() -> void:
		if _locked: return
		hide_popup(); choice_selected.emit(cid)
	)
	return b
