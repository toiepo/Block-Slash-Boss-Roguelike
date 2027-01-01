class_name SettingsPopup
extends ColorRect

## Modal Settings panel: SFX/Haptics toggles + 3 live-preview Endless Skin cards.

signal sfx_toggled(muted: bool)
signal haptics_toggled(enabled: bool)
signal endless_skin_changed(skin_id: String)
signal restart_requested()

var _card: PanelContainer = null
var _sfx_btn: Button = null
var _hap_btn: Button = null
var _restart_btn: Button = null
var _skin_cards: Dictionary = {}
var _skin_badges: Dictionary = {}
var _save_mgr: SaveManager = null
var _muted: bool = false
var _haptics: bool = true
var _active_skin: String = EndlessSkinConfig.DEFAULT_SKIN
var _built: bool = false


class SkinPreviewControl extends Control:
	var skin_id: String = EndlessSkinConfig.DEFAULT_SKIN
	func _init(p_skin_id: String) -> void:
		skin_id = p_skin_id
		custom_minimum_size = Vector2(68, 68)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var sk: Dictionary = EndlessSkinConfig.get_skin(skin_id)
		draw_rect(Rect2(Vector2.ZERO, size), sk["board_bg"], true)
		var cs: float = minf(size.x, size.y) * 0.5
		var c0 := CellData.normal(); c0.color_variant = 0
		var c1 := CellData.normal(); c1.color_variant = 1
		var c2 := CellData.normal(); c2.color_variant = 2
		var c3 := CellData.double_mult()
		BlockSkinPainter.draw_cell(self, Rect2(0, 0, cs, cs), c0, skin_id)
		BlockSkinPainter.draw_cell(self, Rect2(cs, 0, cs, cs), c1, skin_id)
		BlockSkinPainter.draw_cell(self, Rect2(0, cs, cs, cs), c2, skin_id)
		BlockSkinPainter.draw_cell(self, Rect2(cs, cs, cs, cs), c3, skin_id)


func _ready() -> void:
	visible = false
	color = Color(0.03, 0.05, 0.09, 0.86)
	gui_input.connect(_on_backdrop_input)
	_build_ui()


func _build_ui() -> void:
	if _built: return
	_built = true
	var center := CenterContainer.new(); center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS; add_child(center)
	_card = PanelContainer.new(); _card.custom_minimum_size = Vector2(610, 0); _card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(Color(0.08, 0.11, 0.17, 0.98), Color(0.36, 0.72, 0.96, 0.88), 16, 2))
	center.add_child(_card)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]: margin.add_theme_constant_override(side, 22)
	_card.add_child(margin)
	var vbox := VBoxContainer.new(); vbox.add_theme_constant_override("separation", 12); margin.add_child(vbox)
	var title := Label.new(); title.text = "⚙  CÀI ĐẶT"; title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26); title.add_theme_color_override("font_color", Color(0.98, 0.84, 0.28))
	vbox.add_child(title)

	var toggles := HBoxContainer.new()
	toggles.add_theme_constant_override("separation", 12)
	_sfx_btn = Button.new(); _sfx_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _sfx_btn.custom_minimum_size = Vector2(0, 52)
	_sfx_btn.add_theme_font_size_override("font_size", 18); _sfx_btn.pressed.connect(_on_sfx_pressed)
	_hap_btn = Button.new(); _hap_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _hap_btn.custom_minimum_size = Vector2(0, 52)
	_hap_btn.add_theme_font_size_override("font_size", 18); _hap_btn.pressed.connect(_on_haptics_pressed)
	toggles.add_child(_sfx_btn); toggles.add_child(_hap_btn)
	vbox.add_child(toggles)

	var sec := Label.new()
	sec.text = "GIAO DIỆN CHẾ ĐỘ ENDLESS"
	sec.add_theme_font_size_override("font_size", 16)
	sec.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0))
	vbox.add_child(sec)

	for sid in EndlessSkinConfig.SKIN_IDS:
		vbox.add_child(_build_skin_card(sid))

	_restart_btn = Button.new(); _restart_btn.text = "↻  Chơi lại ván mới"
	_restart_btn.custom_minimum_size = Vector2(0, 50); _restart_btn.add_theme_font_size_override("font_size", 18)
	ThemePalette.apply_button_theme(_restart_btn, Color(0.24, 0.09, 0.11), Color(0.92, 0.34, 0.34), Color(1.0, 0.85, 0.85), 10, 2)
	_restart_btn.visible = false; _restart_btn.pressed.connect(func() -> void: hide_popup(); restart_requested.emit())
	vbox.add_child(_restart_btn)
	var close_btn := Button.new(); close_btn.text = "Đóng"; close_btn.custom_minimum_size = Vector2(0, 52)
	close_btn.add_theme_font_size_override("font_size", 19)
	ThemePalette.apply_button_theme(close_btn, Color(0.14, 0.18, 0.26), Color(0.42, 0.56, 0.74), Color(0.96, 0.98, 1.0), 10, 2)
	close_btn.pressed.connect(hide_popup); vbox.add_child(close_btn)


func _build_skin_card(skin_id: String) -> PanelContainer:
	var sk: Dictionary = EndlessSkinConfig.get_skin(skin_id)
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			select_skin(skin_id)
	)
	var m := MarginContainer.new()
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		m.add_theme_constant_override(s, 10)
	card.add_child(m)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(row)
	row.add_child(SkinPreviewControl.new(skin_id))

	var info_col := VBoxContainer.new()
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.alignment = BoxContainer.ALIGNMENT_CENTER
	info_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(info_col)

	var name_lbl := Label.new()
	name_lbl.text = str(sk["name"])
	name_lbl.add_theme_font_size_override("font_size", 20)
	name_lbl.add_theme_color_override("font_color", Color(0.98, 0.98, 1.0))
	var sub_lbl := Label.new()
	sub_lbl.text = str(sk["subtitle"])
	sub_lbl.add_theme_font_size_override("font_size", 14)
	sub_lbl.add_theme_color_override("font_color", Color(0.74, 0.82, 0.92))
	info_col.add_child(name_lbl); info_col.add_child(sub_lbl)

	var badge := Label.new()
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 14)
	row.add_child(badge)

	_skin_cards[skin_id] = card
	_skin_badges[skin_id] = badge
	return card


func open_settings(save_mgr: SaveManager, show_restart: bool = false) -> void:
	_build_ui()
	_save_mgr = save_mgr
	if _restart_btn != null: _restart_btn.visible = show_restart
	var s: Dictionary = save_mgr.load_settings() if save_mgr != null else {"muted": false, "haptics_enabled": true, "endless_skin": EndlessSkinConfig.DEFAULT_SKIN}
	_muted = bool(s["muted"]); _haptics = bool(s["haptics_enabled"])
	_active_skin = str(s.get("endless_skin", EndlessSkinConfig.DEFAULT_SKIN))
	_refresh_visuals()
	visible = true


func select_skin(skin_id: String) -> void:
	var clean: String = skin_id if EndlessSkinConfig.is_valid_skin(skin_id) else EndlessSkinConfig.DEFAULT_SKIN
	_active_skin = clean
	if _save_mgr != null: _save_mgr.save_endless_skin(clean)
	_refresh_visuals()
	endless_skin_changed.emit(clean)


func hide_popup() -> void: visible = false
func get_active_skin() -> String: return _active_skin
func get_skin_card_count() -> int: return _skin_cards.size()


func _refresh_visuals() -> void:
	_sfx_btn.text = "Âm thanh: TẮT" if _muted else "Âm thanh: BẬT"
	_hap_btn.text = "Rung: BẬT" if _haptics else "Rung: TẮT"
	ThemePalette.apply_button_theme(_sfx_btn, Color(0.10, 0.12, 0.16) if _muted else Color(0.08, 0.18, 0.20), Color(0.23, 0.27, 0.35) if _muted else Color(0.18, 0.83, 0.75), Color(0.55, 0.60, 0.68) if _muted else Color(0.18, 0.83, 0.75), 10, 2)
	ThemePalette.apply_button_theme(_hap_btn, Color(0.08, 0.18, 0.20) if _haptics else Color(0.10, 0.12, 0.16), Color(0.18, 0.83, 0.75) if _haptics else Color(0.23, 0.27, 0.35), Color(0.18, 0.83, 0.75) if _haptics else Color(0.55, 0.60, 0.68), 10, 2)
	for sid in EndlessSkinConfig.SKIN_IDS:
		var active: bool = (sid == _active_skin)
		var sk: Dictionary = EndlessSkinConfig.get_skin(sid)
		var card: PanelContainer = _skin_cards[sid]
		card.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(Color(0.12, 0.16, 0.24, 0.96) if active else Color(0.07, 0.10, 0.15, 0.92), sk["hud_border"] if active else Color(0.24, 0.30, 0.40), 12, 3 if active else 1))
		var b: Label = _skin_badges[sid]
		b.text = "✓ ĐANG DÙNG" if active else "CHỌN"
		b.add_theme_color_override("font_color", sk["hud_border"] if active else Color(0.58, 0.66, 0.76))


func _on_sfx_pressed() -> void:
	_muted = not _muted
	if _save_mgr != null: _save_mgr.save_muted(_muted)
	_refresh_visuals(); sfx_toggled.emit(_muted)


func _on_haptics_pressed() -> void:
	_haptics = not _haptics
	if _save_mgr != null: _save_mgr.save_haptics_enabled(_haptics)
	_refresh_visuals(); haptics_toggled.emit(_haptics)


func _on_backdrop_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		if _card != null and not _card.get_global_rect().has_point(ev.global_position):
			hide_popup()
