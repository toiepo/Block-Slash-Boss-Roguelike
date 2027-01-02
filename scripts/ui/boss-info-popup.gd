class_name BossInfoPopup
extends ColorRect

## Modal displaying Boss skills, stats, biome terrain rules, floor scenario/affixes, and active cut restrictions.

const BIOME_TERRAIN_DESC: Dictionary = {
	"stone_cavern": "Shatter Stone: Clearing through it destroys 1 random Garbage tile.",
	"frost_cavern": "Frost Tile: Placing on it grants +4 Shield; clearing deals -10% DMG.",
	"iron_forge": "Forge Tile: Clearing on it deals +25 bonus DMG.",
	"venom_marsh": "Spore Tile: Grows a tile if left empty 2 turns; clearing deals +15 Poison DMG.",
	"sunken_ruins": "Quicksand (bottom row): Row 7 tiles shift down if no line cleared.",
	"void_citadel": "Void Portal (linked pair): Clearing 1 portal detonates its twin.",
	"obsidian_spire": "Obsidian Tile (2 tiles): Clearing on it deals +15 bonus DMG.",
}

const SCENARIO_DESC: Dictionary = {
	"BLITZ": "Blitz: 70% HP • Faster ATK • Beat in ≤ 4 turns for +5 HP & +1 Item.",
	"BOUNTY": "Bounty: Clear 2 Chest tiles before winning for double Relic draft.",
	"CURSED": "Cursed: Extra Affix • Higher Relic upgrade odds.",
}

var _card: PanelContainer = null
var _avatar: TextureRect = null
var _floor_label: Label = null
var _name_label: Label = null
var _quote_label: Label = null
var _stats_label: Label = null
var _skill_label: Label = null
var _map_label: Label = null
var _restrict_label: Label = null
var _close_btn: Button = null
var _avatar_cache: Dictionary = {}


func _ready() -> void:
	visible = false
	color = Color(0.03, 0.05, 0.09, 0.86)
	gui_input.connect(_on_backdrop_input)
	_build_ui()


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(620, 0)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(Color(0.09, 0.11, 0.17, 0.98), Color(0.95, 0.72, 0.24, 0.90), 14, 2))
	center.add_child(_card)

	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 22)
	_card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	vbox.add_child(header)

	var av_frame := PanelContainer.new()
	av_frame.custom_minimum_size = Vector2(80, 80)
	av_frame.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(Color(0.06, 0.08, 0.12, 1.0), Color(0.95, 0.72, 0.24, 0.75), 10, 2))
	header.add_child(av_frame)
	_avatar = TextureRect.new()
	_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	av_frame.add_child(_avatar)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 3)
	header.add_child(title_col)

	_floor_label = _make_label(15, Color(0.68, 0.86, 1.0))
	_name_label = _make_label(24, Color(1.0, 0.86, 0.34))
	_quote_label = _make_label(15, Color(0.92, 0.78, 0.56))
	title_col.add_child(_floor_label); title_col.add_child(_name_label); title_col.add_child(_quote_label)

	_stats_label = _make_label(16, Color(0.90, 0.94, 0.98))
	vbox.add_child(_stats_label)

	vbox.add_child(_make_section_header("BOSS SKILLS"))
	_skill_label = _make_label(17, Color(0.96, 0.97, 0.99))
	vbox.add_child(_skill_label)

	vbox.add_child(_make_section_header("MAP TERRAIN & SCENARIO"))
	_map_label = _make_label(16, Color(0.84, 0.92, 0.98))
	vbox.add_child(_map_label)

	vbox.add_child(_make_section_header("ACTIVE RESTRICTIONS THIS TURN"))
	_restrict_label = _make_label(16, Color(1.0, 0.55, 0.45))
	vbox.add_child(_restrict_label)

	_close_btn = Button.new()
	_close_btn.custom_minimum_size = Vector2(0, 56)
	_close_btn.add_theme_font_size_override("font_size", 20)
	ThemePalette.apply_button_theme(_close_btn, Color(0.18, 0.14, 0.05), Color(0.96, 0.76, 0.22), Color(1.0, 0.96, 0.80), 10, 2)
	_close_btn.pressed.connect(hide_popup)
	vbox.add_child(_close_btn)


func show_boss_info(controller: GameController, is_floor_intro: bool = false) -> void:
	if controller == null: return
	if _close_btn == null: _build_ui()
	var b: BossController = controller.boss
	var biome: Dictionary = BossDatabase.get_biome(b.biome_id)
	var pal: Dictionary = ThemePalette.get_biome_palette(b.biome_id, 0)
	_card.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(Color(0.09, 0.11, 0.17, 0.98), pal["panel_border"], 14, 2))
	if not b.svg_path.is_empty():
		if not _avatar_cache.has(b.svg_path):
			var res: Resource = load(b.svg_path)
			if res is Texture2D: _avatar_cache[b.svg_path] = res
		if _avatar_cache.has(b.svg_path): _avatar.texture = _avatar_cache[b.svg_path]

	var floor_txt: String = ("OVERDRIVE F%d" % (controller.floor_index + 1)) if controller.overdrive_mode else ("FLOOR %d/%d" % [controller.floor_index + 1, BossDatabase.FLOOR_COUNT])
	_floor_label.text = "%s • %s" % [floor_txt, str(biome.get("name", b.biome_id))]
	_name_label.text = b.boss_name
	_quote_label.text = ("\"%s\"" % b.intro_quote) if not b.intro_quote.is_empty() else ""
	_quote_label.visible = not b.intro_quote.is_empty()
	var eff_dmg: int = BossMechanicsHelper.get_effective_attack_dmg(b, controller.board_state)
	var dmg_txt: String = "???" if BossMechanicsHelper.should_hide_intent_dmg(b) else str(eff_dmg)
	_stats_label.text = "HP: %d/%d  |  🛡 Shield: %d  |  ATK: %s / %d turns  |  Slam: %d DMG" % [b.hp, b.max_hp, b.boss_shield, dmg_txt, b.attack_interval, b.slam_dmg]

	var skill_lines: Array[String] = ["• " + b.desc]
	if b.boss_phase >= 2: skill_lines.append("• Status: PHASE 2 • ENRAGED")
	if b.boss_id == "apex_amalgam" and not b.copied_mechanic.is_empty():
		skill_lines.append("• Mimicked mechanic: %s" % b.copied_mechanic)
	if b.poison_stacks > 0:
		var pdmg: int = RelicEffectsV04b.get_poison_dmg_per_stack(controller.relic_manager)
		skill_lines.append("• Poison stacks: %d (-%d DMG/turn)" % [b.poison_stacks, b.poison_stacks * maxi(12, pdmg)])
	_skill_label.text = "\n".join(skill_lines)

	var map_lines: Array[String] = ["• " + str(BIOME_TERRAIN_DESC.get(b.biome_id, "No special terrain."))]
	if controller.current_scenario != "STANDARD" and SCENARIO_DESC.has(controller.current_scenario):
		map_lines.append("• " + str(SCENARIO_DESC[controller.current_scenario]))
	for aid in b.affixes:
		var af: Dictionary = BossDatabase.get_affix(aid)
		if not af.is_empty():
			map_lines.append("• Affix [%s]: %s" % [str(af["name"]), str(af["desc"])])
	_map_label.text = "\n".join(map_lines)

	var rests: Array[String] = []
	var ac: CutConstraints = controller.active_constraints
	if ac != null:
		if ac.locked_axis == CutConstraints.AxisLock.HORIZONTAL: rests.append("• Horizontal cut locked (vertical or Full Drop only).")
		elif ac.locked_axis == CutConstraints.AxisLock.VERTICAL: rests.append("• Vertical cut locked (horizontal or Full Drop only).")
		if ac.forbid_straight: rests.append("• Straight cuts banned (L-cut or Full Drop only).")
		if ac.forbid_uncut: rests.append("• Full Drop (0-cut) is banned.")
		if not ac.steel_cells.is_empty(): rests.append("• Block has %d Steel tile(s) blocking adjacent cuts." % ac.steel_cells.size())
	if controller.null_double_turns > 0:
		rests.append("• DOUBLE (x2) tiles are disabled this turn.")
	if rests.is_empty():
		_restrict_label.text = "• No active cut restrictions this turn."
		_restrict_label.add_theme_color_override("font_color", Color(0.55, 0.88, 0.68))
	else:
		_restrict_label.text = "\n".join(rests)
		_restrict_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))

	_close_btn.text = "⚔  Fight!" if is_floor_intro else "Close"
	visible = true


func hide_popup() -> void: visible = false
func get_summary_text() -> String:
	return "%s\n%s\n%s\n%s\n%s" % [_floor_label.text, _name_label.text, _skill_label.text, _map_label.text, _restrict_label.text]
func get_close_button_text() -> String: return _close_btn.text if _close_btn != null else ""


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _card != null and not _card.get_global_rect().has_point(event.global_position):
			hide_popup()


func _make_section_header(title: String) -> Label:
	var l := _make_label(14, Color(0.98, 0.80, 0.30)); l.text = title; return l


func _make_label(font_sz: int, col: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_sz)
	l.add_theme_color_override("font_color", col)
	return l
