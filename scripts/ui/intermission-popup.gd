class_name IntermissionPopup
extends ColorRect

## 2-Door Crossroads modal: Door A (Loot Draft / Bounty x2) vs Door B (Rest / Forge / Black Market / Shrine).

signal choice_selected(choice_id: String)

const COOLDOWN_SEC: float = 0.5

var _title_label: Label = null
var _next_boss_label: Label = null
var _station_header: Label = null
var _loot_btn: Button = null
var _b_btn1: Button = null
var _b_btn2: Button = null
var _buttons: Array[Button] = []
var _choice_1: String = "rest"
var _choice_2: String = "temper"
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
	card.custom_minimum_size = Vector2(610, 480)
	card.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(Color(0.09, 0.12, 0.18, 0.98), Color(0.28, 0.78, 0.94, 0.85), 14, 2))
	center.add_child(card)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 22)
	card.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	_title_label = Label.new(); _title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 26)
	_title_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.28))
	vbox.add_child(_title_label)

	_next_boss_label = Label.new(); _next_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_boss_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_next_boss_label.add_theme_font_size_override("font_size", 16)
	_next_boss_label.add_theme_color_override("font_color", Color(0.76, 0.90, 1.0))
	vbox.add_child(_next_boss_label)

	vbox.add_child(_make_section_label("CỬA A — CHIẾN LỢI PHẨM"))
	_loot_btn = _make_btn("🎁  Chọn 1 trong 3 Cổ vật / Nâng cấp Lv.2–3", Color(0.20, 0.16, 0.06), Color(0.96, 0.76, 0.22), func() -> void: _emit_choice("loot"))
	vbox.add_child(_loot_btn)

	_station_header = _make_section_label("CỬA B — TRẠM NGÃ BA")
	vbox.add_child(_station_header)
	_b_btn1 = _make_btn("⛺  Nghỉ ngơi: Hồi +35 HP", Color(0.07, 0.18, 0.12), Color(0.22, 0.82, 0.48), func() -> void: _emit_choice(_choice_1))
	_b_btn2 = _make_btn("❤  Tôi Luyện: +20 Max HP & hồi +20 HP", Color(0.14, 0.10, 0.20), Color(0.68, 0.48, 0.96), func() -> void: _emit_choice(_choice_2))
	vbox.add_child(_b_btn1); vbox.add_child(_b_btn2)
	_buttons = [_loot_btn, _b_btn1, _b_btn2]


func show_intermission(
	floor_cleared: int,
	next_preview: Dictionary,
	forge_option: String,
	cooldown_sec: float = COOLDOWN_SEC,
	station_type: String = "rest",
	bounty_done: bool = false,
	player_hp: int = 100
) -> void:
	if _loot_btn == null: _build_ui()
	_show_token += 1; var token: int = _show_token
	visible = true; _locked = true
	_title_label.text = "VƯỢT TẦNG %d! TRẠM NGÃ BA" % floor_cleared
	if not next_preview.is_empty():
		var aff: Array = next_preview.get("affix_names", [])
		var b_name: String = str(next_preview.get("biome_name", ""))
		var prefix: String = ("%s • " % b_name) if not b_name.is_empty() else ""
		var aff_txt: String = ("  [%s]" % ", ".join(aff)) if not aff.is_empty() else ""
		_next_boss_label.text = "Tầng tiếp theo (%d): %s%s — %s%s" % [int(next_preview["floor_num"]), prefix, str(next_preview["boss_name"]), str(next_preview["desc"]), aff_txt]
	_loot_btn.text = "💰  KHO BÁU x2: Chọn 2 lượt Cổ vật!" if bounty_done else "🎁  Chọn 1 trong 3 Cổ vật / Nâng cấp Lv.2–3"

	var b2_allowed := true
	match station_type:
		"forge":
			_station_header.text = "CỬA B — LÒ RÈN"
			_choice_1 = "forge"; _choice_2 = "rest"
			match forge_option:
				"forge_shield": _b_btn1.text = "🔨  Rèn Giáp: Mọi ô SHIELD +4 giáp vĩnh viễn"
				"forge_item": _b_btn1.text = "🎁  Chế Tạo: Nhận 1 Đạo cụ Bản địa"
				_: _b_btn1.text = "🔨  Rèn Vũ Khí: Mọi ô SWORD +8 DMG vĩnh viễn"
			_b_btn2.text = "⛺  Nghỉ ngơi: Hồi ngay +35 HP"; _b_btn2.visible = true
		"black_market":
			_station_header.text = "CỬA B — CHỢ ĐEN"
			_choice_1 = "black_market"; _choice_2 = "rest"
			_b_btn1.text = "💀  Đổi -15 HP → 1 Cổ vật + 1 Đạo cụ"
			b2_allowed = player_hp > 20
			_b_btn2.text = "⛺  Bỏ qua & Nghỉ ngơi: Hồi +35 HP"; _b_btn2.visible = true
		"shrine":
			_station_header.text = "CỬA B — ĐỀN HIẾN TẾ"
			_choice_1 = "shrine"; _choice_2 = "temper"
			_b_btn1.text = "⛩  Nâng cấp ngay +1 Lv cho 1 Cổ vật"
			_b_btn2.text = "❤  Tôi Luyện: +20 Max HP & hồi +20 HP"; _b_btn2.visible = true
		_:
			_station_header.text = "CỬA B — TRẠM NGHỈ"
			_choice_1 = "rest"; _choice_2 = "temper"
			_b_btn1.text = "⛺  Nghỉ ngơi: Hồi ngay +35 HP"
			_b_btn2.text = "❤  Tôi Luyện: +20 Max HP & hồi +20 HP"; _b_btn2.visible = true

	for b in _buttons: b.disabled = true; b.modulate.a = 0.45
	if is_inside_tree():
		var t: SceneTreeTimer = get_tree().create_timer(maxf(0.0, cooldown_sec))
		t.timeout.connect(func() -> void:
			if token == _show_token and visible:
				_locked = false
				for b in _buttons:
					if is_instance_valid(b):
						var dis: bool = (b == _b_btn1 and not b2_allowed)
						b.disabled = dis; b.modulate.a = 0.4 if dis else 1.0
		)


func hide_popup() -> void: _show_token += 1; _locked = false; visible = false
func is_locked() -> bool: return _locked
func _emit_choice(cid: String) -> void:
	if _locked: return
	hide_popup(); choice_selected.emit(cid)
func _make_section_label(txt: String) -> Label:
	var l := Label.new(); l.text = txt
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	return l
func _make_btn(txt: String, bg: Color, bd: Color, cb: Callable) -> Button:
	var b := Button.new(); b.text = txt; b.custom_minimum_size = Vector2(0, 74)
	b.add_theme_font_size_override("font_size", 18)
	ThemePalette.apply_button_theme(b, bg, bd, Color(0.96, 0.97, 0.99), 10, 2)
	b.pressed.connect(cb); return b
