class_name RelicBarView
extends VBoxContainer

## Compact horizontal row of owned Relic icon buttons showing Lv.2/Lv.3 badges and 1-line tap tooltip.

var _icons_row: HBoxContainer = null
var _tooltip_label: Label = null
var _last_signature: String = "__init__"
var _selected_id: String = ""
var _current_levels: Dictionary = {}


func _ready() -> void:
	add_theme_constant_override("separation", 2)
	_icons_row = HBoxContainer.new()
	_icons_row.add_theme_constant_override("separation", 4)
	add_child(_icons_row)
	_tooltip_label = Label.new()
	_tooltip_label.add_theme_font_size_override("font_size", 14)
	_tooltip_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.45))
	_tooltip_label.visible = false
	add_child(_tooltip_label)


func set_owned_relics(ids: Array[String], levels: Dictionary = {}) -> void:
	var parts: Array[String] = []
	for rid in ids:
		parts.append("%s:%d" % [rid, int(levels.get(rid, 1))])
	var sig: String = ",".join(parts)
	if sig == _last_signature:
		return
	_last_signature = sig
	_current_levels = levels.duplicate()
	if _icons_row == null: return
	for child in _icons_row.get_children(): child.queue_free()
	if ids.is_empty():
		_selected_id = ""; _tooltip_label.visible = false; return
	for rid in ids:
		var info: Dictionary = RelicDatabase.get_relic(rid)
		if info.is_empty(): continue
		var lv: int = maxi(1, int(levels.get(rid, 1)))
		var btn := Button.new()
		btn.text = "%s%d" % [str(info["icon"]), lv] if lv >= 2 else str(info["icon"])
		btn.custom_minimum_size = Vector2(42 if lv >= 2 else 34, 30)
		btn.add_theme_font_size_override("font_size", 15)
		if RelicDatabase.is_boss_relic(rid):
			ThemePalette.apply_button_theme(btn, Color(0.24, 0.17, 0.05), Color(0.98, 0.80, 0.22), Color(1.0, 0.94, 0.65), 6, 2)
		btn.tooltip_text = "%s (Lv.%d): %s" % [str(info["name"]), lv, str(info["desc"])]
		btn.pressed.connect(func() -> void: _on_icon_pressed(rid))
		_icons_row.add_child(btn)
	if not ids.has(_selected_id):
		_selected_id = ""; _tooltip_label.visible = false


func _on_icon_pressed(rid: String) -> void:
	if _selected_id == rid:
		_selected_id = ""; _tooltip_label.visible = false; return
	var info: Dictionary = RelicDatabase.get_relic(rid)
	if info.is_empty(): return
	var lv: int = maxi(1, int(_current_levels.get(rid, 1)))
	_selected_id = rid
	_tooltip_label.text = "%s (Lv.%d): %s" % [str(info["name"]), lv, str(info["desc"])]
	_tooltip_label.visible = true
