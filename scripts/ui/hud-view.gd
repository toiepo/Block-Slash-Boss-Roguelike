class_name HudView
extends PanelContainer

## Compact Top HUD with dynamic 12-Boss SVG avatars, Boss Shield, Phase 2 tag, colored HP/Shield bars, and Relics.

signal mute_toggled(muted: bool)
signal restart_requested()
signal menu_requested()
signal boss_info_requested()

@onready var boss_avatar_frame: PanelContainer = %BossAvatarFrame
@onready var boss_avatar: TextureRect = %BossAvatar
@onready var boss_hp_label: Label = %BossHpLabel
@onready var boss_intent_box: PanelContainer = %BossIntentBox
@onready var boss_intent_label: Label = %BossIntentLabel
@onready var boss_hp_bar: ProgressBar = %BossHpBar
@onready var player_hud: PanelContainer = %PlayerHud
@onready var player_hp_label: Label = %PlayerHpLabel
@onready var shield_badge_label: Label = %ShieldBadgeLabel
@onready var combo_label: Label = %ComboLabel
@onready var player_hp_bar: ProgressBar = %PlayerHpBar
@onready var shield_bar: ProgressBar = %ShieldBar
@onready var status_label: Label = %StatusLabel
@onready var relic_bar: RelicBarView = %RelicBarView
@onready var boss_info_button: Button = %BossInfoButton
@onready var menu_button: Button = %MenuButton
@onready var mute_button: Button = %MuteButton
@onready var restart_button: Button = %RestartButton

var _boss_hp_tween: Tween = null
var _shake_tween: Tween = null
var _avatar_shake_tween: Tween = null
var _base_pos_x: float = 0.0
var _avatar_base_x: float = 0.0
var _is_muted: bool = false
var _last_hp_color := Color.TRANSPARENT
var _avatar_cache: Dictionary = {}
var _last_svg_path: String = ""


func _ready() -> void:
	mute_button.pressed.connect(_on_mute_pressed)
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	if menu_button != null: menu_button.pressed.connect(func() -> void: menu_requested.emit())
	if boss_info_button != null: boss_info_button.pressed.connect(func() -> void: boss_info_requested.emit())
	_base_pos_x = player_hud.position.x if player_hud != null else position.x
	if boss_avatar_frame != null:
		_avatar_base_x = boss_avatar_frame.position.x
		boss_avatar_frame.mouse_filter = Control.MOUSE_FILTER_STOP
		boss_avatar_frame.gui_input.connect(_on_avatar_gui_input)
	_init_bar_styles()


func _init_bar_styles() -> void:
	boss_hp_bar.add_theme_stylebox_override("background", ThemePalette.make_bar_bg_style(6))
	boss_hp_bar.add_theme_stylebox_override("fill", ThemePalette.make_bar_fill_style(ThemePalette.COLOR_BOSS_HP, 6))
	player_hp_bar.add_theme_stylebox_override("background", ThemePalette.make_bar_bg_style(6))
	player_hp_bar.add_theme_stylebox_override("fill", ThemePalette.make_bar_fill_style(ThemePalette.COLOR_HP_HIGH, 6))
	_last_hp_color = ThemePalette.COLOR_HP_HIGH
	if shield_bar != null:
		shield_bar.add_theme_stylebox_override("background", ThemePalette.make_bar_bg_style(6))
		shield_bar.add_theme_stylebox_override("fill", ThemePalette.make_bar_fill_style(ThemePalette.COLOR_SHIELD, 6))


func set_muted(muted: bool) -> void:
	_is_muted = muted; mute_button.text = "🔇" if _is_muted else "🔊"


func set_status(text: String) -> void:
	status_label.text = text


func set_player_hud_visible(show_bar: bool) -> void:
	if player_hud != null: player_hud.visible = show_bar


func apply_palette(palette: Dictionary) -> void:
	add_theme_stylebox_override("panel", ThemePalette.make_panel_style(palette["panel_bg"], palette["panel_border"], 14, 2))
	if player_hud != null:
		player_hud.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(palette["panel_bg"], palette["panel_border"], 12, 2))
	combo_label.add_theme_color_override("font_color", palette["accent"])
	if boss_avatar_frame != null:
		boss_avatar_frame.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(palette["board_bg"], palette["panel_border"], 12, 2))


func get_boss_bar_center_global() -> Vector2:
	if boss_avatar_frame != null: return boss_avatar_frame.global_position + boss_avatar_frame.size * 0.5
	return boss_hp_bar.global_position + boss_hp_bar.size * 0.5


func update_state(controller: GameController) -> void:
	if controller == null: return
	var b: BossController = controller.boss
	_apply_boss_avatar(b.svg_path)

	boss_hp_bar.max_value = b.max_hp
	if _boss_hp_tween != null and _boss_hp_tween.is_valid(): _boss_hp_tween.kill()
	_boss_hp_tween = create_tween()
	_boss_hp_tween.tween_property(boss_hp_bar, "value", float(b.hp), 0.18)

	var floor_tag: String = ("OVERDRIVE F%d" % (controller.floor_index + 1)) if controller.overdrive_mode else ("F%d/%d" % [controller.floor_index + 1, BossDatabase.FLOOR_COUNT])
	var scen_tag: String = (" [%s]" % controller.current_scenario) if controller.current_scenario != "STANDARD" else ""
	var phase_tag: String = " [PHASE 2 • ENRAGED]" if (b.boss_phase >= 2 and controller.floor_index == 9) else (" [PHASE 2]" if b.boss_phase >= 2 else "")
	var bsh_tag: String = ("  🛡%d" % b.boss_shield) if b.boss_shield > 0 else ""
	boss_hp_label.text = "%s%s • %s%s  %d/%d%s" % [floor_tag, scen_tag, b.boss_name, phase_tag, b.hp, b.max_hp, bsh_tag]
	var bar_col: Color = ThemePalette.COLOR_BOSS_SHIELD if b.boss_shield > 0 else ThemePalette.COLOR_BOSS_HP
	boss_hp_bar.add_theme_stylebox_override("fill", ThemePalette.make_bar_fill_style(bar_col, 6))

	boss_intent_label.text = b.get_intent_text(controller.board_state)
	var urgent: bool = b.turns_left == 1
	boss_intent_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.36) if urgent else Color(1.0, 0.84, 0.32))
	if boss_intent_box != null:
		var ibg := Color(0.28, 0.08, 0.09, 0.92) if urgent else Color(0.08, 0.10, 0.15, 0.88)
		var ibd := Color(0.96, 0.28, 0.30, 0.95) if urgent else Color(0.96, 0.72, 0.18, 0.65)
		boss_intent_box.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(ibg, ibd, 8, 2 if urgent else 1))

	player_hp_bar.max_value = controller.max_player_hp
	player_hp_bar.value = controller.player_hp
	var hp_ratio: float = float(controller.player_hp) / float(maxi(1, controller.max_player_hp))
	var target_hp_col: Color = ThemePalette.player_hp_color(hp_ratio)
	if target_hp_col != _last_hp_color:
		_last_hp_color = target_hp_col
		player_hp_bar.add_theme_stylebox_override("fill", ThemePalette.make_bar_fill_style(target_hp_col, 6))

	player_hp_label.text = "HP %d/%d" % [controller.player_hp, controller.max_player_hp]
	var has_sh: bool = controller.player_shield > 0
	if shield_badge_label != null:
		shield_badge_label.visible = has_sh; shield_badge_label.text = "🛡 +%d" % controller.player_shield
	if shield_bar != null:
		shield_bar.visible = has_sh; shield_bar.max_value = maxi(40, controller.player_shield); shield_bar.value = controller.player_shield

	combo_label.text = "COMBO x%d" % controller.combo_streak if controller.combo_streak > 0 else "COMBO -"
	if controller.intro_quote_active and not b.intro_quote.is_empty():
		status_label.text = "\"%s\"" % b.intro_quote
	if relic_bar != null: relic_bar.set_owned_relics(controller.relic_manager.owned_ids, controller.relic_manager.relic_levels)


func _apply_boss_avatar(path: String) -> void:
	if boss_avatar == null or path == _last_svg_path: return
	_last_svg_path = path
	if not _avatar_cache.has(path):
		var res: Resource = load(path)
		if res is Texture2D: _avatar_cache[path] = res
	if _avatar_cache.has(path): boss_avatar.texture = _avatar_cache[path]


func play_boss_hit_feedback() -> void:
	if boss_avatar_frame != null:
		boss_avatar_frame.modulate = Color(2.2, 2.2, 2.2)
		create_tween().tween_property(boss_avatar_frame, "modulate", Color.WHITE, 0.18)
		if _avatar_shake_tween != null and _avatar_shake_tween.is_valid():
			_avatar_shake_tween.kill(); boss_avatar_frame.position.x = _avatar_base_x
		_avatar_base_x = boss_avatar_frame.position.x
		_avatar_shake_tween = create_tween()
		_avatar_shake_tween.tween_property(boss_avatar_frame, "position:x", _avatar_base_x + 6.0, 0.035)
		_avatar_shake_tween.tween_property(boss_avatar_frame, "position:x", _avatar_base_x - 6.0, 0.035)
		_avatar_shake_tween.tween_property(boss_avatar_frame, "position:x", _avatar_base_x, 0.035)
	boss_hp_bar.modulate = Color(1.8, 1.5, 1.4)
	create_tween().tween_property(boss_hp_bar, "modulate", Color.WHITE, 0.18)


func play_player_hit_feedback() -> void:
	var target: Control = player_hud if player_hud != null else self
	target.modulate = Color(1.0, 0.55, 0.55)
	create_tween().tween_property(target, "modulate", Color.WHITE, 0.25)
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill(); target.position.x = _base_pos_x
	_base_pos_x = target.position.x
	_shake_tween = create_tween()
	_shake_tween.tween_property(target, "position:x", _base_pos_x + 8.0, 0.04)
	_shake_tween.tween_property(target, "position:x", _base_pos_x - 8.0, 0.04)
	_shake_tween.tween_property(target, "position:x", _base_pos_x + 4.0, 0.04)
	_shake_tween.tween_property(target, "position:x", _base_pos_x, 0.04)


func _on_mute_pressed() -> void:
	_is_muted = not _is_muted; mute_button.text = "🔇" if _is_muted else "🔊"; mute_toggled.emit(_is_muted)


func _on_avatar_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		boss_info_requested.emit()
