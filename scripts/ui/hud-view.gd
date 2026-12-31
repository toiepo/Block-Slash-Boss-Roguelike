class_name HudView
extends PanelContainer

## Top HUD displaying Floor, Boss HP/Intent (with white hit-flash), Player HP/Shield, Combo, Relics, Menu/Mute/Restart.

signal mute_toggled(muted: bool)
signal restart_requested()
signal menu_requested()

@onready var boss_row: HBoxContainer = %BossRow
@onready var boss_hp_label: Label = %BossHpLabel
@onready var boss_intent_label: Label = %BossIntentLabel
@onready var boss_hp_bar: ProgressBar = %BossHpBar
@onready var player_hp_label: Label = %PlayerHpLabel
@onready var combo_label: Label = %ComboLabel
@onready var player_hp_bar: ProgressBar = %PlayerHpBar
@onready var status_label: Label = %StatusLabel
@onready var relic_bar: RelicBarView = %RelicBarView
@onready var menu_button: Button = %MenuButton
@onready var mute_button: Button = %MuteButton
@onready var restart_button: Button = %RestartButton

var _boss_hp_tween: Tween = null
var _shake_tween: Tween = null
var _base_pos_x: float = 0.0
var _is_muted: bool = false


func _ready() -> void:
	mute_button.pressed.connect(_on_mute_pressed)
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	if menu_button != null:
		menu_button.pressed.connect(func() -> void: menu_requested.emit())
	_base_pos_x = position.x


func set_muted(muted: bool) -> void:
	_is_muted = muted
	mute_button.text = "🔇" if _is_muted else "🔊"


func set_status(text: String) -> void:
	status_label.text = text


func apply_palette(palette: Dictionary) -> void:
	var sb: StyleBoxFlat = ThemePalette.make_panel_style(palette["panel_bg"], palette["panel_border"], 14, 2)
	add_theme_stylebox_override("panel", sb)
	combo_label.add_theme_color_override("font_color", palette["accent"])


func get_boss_bar_center_global() -> Vector2:
	return boss_hp_bar.global_position + boss_hp_bar.size * 0.5


func update_state(controller: GameController) -> void:
	if controller == null:
		return
	var b: BossController = controller.boss
	boss_hp_bar.max_value = b.max_hp
	if _boss_hp_tween != null and _boss_hp_tween.is_valid():
		_boss_hp_tween.kill()
	_boss_hp_tween = create_tween()
	_boss_hp_tween.tween_property(boss_hp_bar, "value", float(b.hp), 0.18)

	boss_hp_label.text = "T%d/%d • %s  %d/%d" % [controller.floor_index + 1, BossDatabase.FLOOR_COUNT, b.boss_name, b.hp, b.max_hp]
	boss_intent_label.text = b.get_intent_text()
	var urgent: bool = b.turns_left == 1
	boss_intent_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.32) if urgent else Color(1.0, 0.78, 0.25))

	player_hp_bar.max_value = GameController.MAX_PLAYER_HP
	player_hp_bar.value = controller.player_hp
	var sh_txt := "  🛡 %d" % controller.player_shield if controller.player_shield > 0 else ""
	player_hp_label.text = "HP %d/%d%s" % [controller.player_hp, GameController.MAX_PLAYER_HP, sh_txt]
	combo_label.text = "COMBO x%d" % controller.combo_streak if controller.combo_streak > 0 else "COMBO -"
	if relic_bar != null:
		relic_bar.set_owned_relics(controller.relic_manager.owned_ids)


func play_boss_hit_feedback() -> void:
	if boss_row != null:
		boss_row.modulate = Color(2.0, 2.0, 2.0)
		create_tween().tween_property(boss_row, "modulate", Color.WHITE, 0.18)
	boss_hp_bar.modulate = Color(2.0, 1.8, 1.5)
	create_tween().tween_property(boss_hp_bar, "modulate", Color.WHITE, 0.2)
	_micro_shake(6.0)


func play_player_hit_feedback() -> void:
	modulate = Color(1.0, 0.55, 0.55)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.25)
	_micro_shake(8.0)


func _micro_shake(amp: float) -> void:
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
		position.x = _base_pos_x
	_base_pos_x = position.x
	_shake_tween = create_tween()
	_shake_tween.tween_property(self, "position:x", _base_pos_x + amp, 0.04)
	_shake_tween.tween_property(self, "position:x", _base_pos_x - amp, 0.04)
	_shake_tween.tween_property(self, "position:x", _base_pos_x + amp * 0.5, 0.04)
	_shake_tween.tween_property(self, "position:x", _base_pos_x, 0.04)


func _on_mute_pressed() -> void:
	_is_muted = not _is_muted
	mute_button.text = "🔇" if _is_muted else "🔊"
	mute_toggled.emit(_is_muted)
