class_name ResultPopup
extends ColorRect

## Run Victory / Defeat modal overlay enforcing 0.7s anti-misclick cooldown on Play Again.

signal play_again_requested()
signal overdrive_requested()

const DEFAULT_COOLDOWN_SEC: float = 0.7

@onready var title_label: Label = %ResultTitleLabel
@onready var stats_label: Label = %ResultStatsLabel
@onready var play_again_button: Button = %PlayAgainButton

var _overdrive_button: Button = null
var _show_token: int = 0


func _ready() -> void:
	visible = false
	play_again_button.pressed.connect(_on_play_again_pressed)
	_overdrive_button = Button.new()
	_overdrive_button.custom_minimum_size = Vector2(0, 64)
	_overdrive_button.add_theme_font_size_override("font_size", 22)
	_overdrive_button.text = "Vượt Giới Hạn — Leo Tầng 11+"
	_overdrive_button.visible = false
	ThemePalette.apply_button_theme(_overdrive_button, Color(0.96, 0.72, 0.18), Color(1.0, 0.88, 0.45), Color(0.08, 0.06, 0.04), 10, 2)
	_overdrive_button.pressed.connect(func() -> void:
		if _overdrive_button.disabled: return
		hide_popup(); overdrive_requested.emit()
	)
	play_again_button.get_parent().add_child(_overdrive_button)


func show_result(victory: bool, stats: Dictionary, cooldown_sec: float = DEFAULT_COOLDOWN_SEC) -> void:
	_show_token += 1
	var token: int = _show_token
	visible = true

	var can_od: bool = victory and bool(stats.get("can_overdrive", false))
	title_label.text = "CHINH PHỤC THÁP 10 TẦNG!" if can_od else ("RUN VICTORY!" if victory else "DEFEAT")
	title_label.add_theme_color_override(
		"font_color",
		Color(0.25, 0.92, 0.72) if victory else Color(0.98, 0.32, 0.38)
	)
	var relic_names: Array[String] = []
	var owned: Variant = stats.get("owned_relics", [])
	if owned is Array:
		for rid in owned:
			var info: Dictionary = RelicDatabase.get_relic(str(rid))
			if not info.is_empty():
				relic_names.append("%s %s" % [str(info["icon"]), str(info["name"])])
	var relics_line: String = "Cổ vật: " + (", ".join(relic_names) if not relic_names.is_empty() else "Không")
	stats_label.text = "Tầng: %d/%d\nSố lượt: %d\nTổng sát thương: %d\nCombo cao nhất: x%d\n%s" % [
		int(stats.get("floors_cleared", 0)),
		int(stats.get("total_floors", BossDatabase.FLOOR_COUNT)),
		int(stats.get("turns", 1)),
		int(stats.get("total_damage", 0)),
		int(stats.get("max_combo", 0)),
		relics_line,
	]
	if _overdrive_button != null: _overdrive_button.visible = can_od
	play_again_button.text = "Hoàn tất & Lưu chiến tích" if can_od else "Chơi lại"
	_arm_cooldown(token, cooldown_sec)


func show_endless_result(stats: Dictionary, cooldown_sec: float = DEFAULT_COOLDOWN_SEC) -> void:
	_show_token += 1
	var token: int = _show_token
	visible = true
	var is_new: bool = bool(stats.get("is_new_record", false))
	title_label.text = "GAME OVER"
	title_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.26) if is_new else Color(0.98, 0.36, 0.40))
	var rec_tag: String = "  ★ KỶ LỤC MỚI!" if is_new else ""
	stats_label.text = "Điểm: %s\nKỷ lục: %s%s\nSố lượt: %d\nCombo cao nhất: x%d\nAll Clear: %d" % [
		EndlessScoreCalculator.format_score(int(stats.get("score", 0))),
		EndlessScoreCalculator.format_score(int(stats.get("best_score", 0))),
		rec_tag,
		int(stats.get("turns", 1)),
		int(stats.get("max_combo", 0)),
		int(stats.get("all_clears", 0)),
	]
	if _overdrive_button != null: _overdrive_button.visible = false
	play_again_button.text = "Chơi lại"
	_arm_cooldown(token, cooldown_sec)


func _arm_cooldown(token: int, cooldown_sec: float) -> void:
	play_again_button.disabled = true; play_again_button.modulate.a = 0.45
	if _overdrive_button != null: _overdrive_button.disabled = true; _overdrive_button.modulate.a = 0.45
	if is_inside_tree():
		var timer: SceneTreeTimer = get_tree().create_timer(maxf(0.0, cooldown_sec))
		timer.timeout.connect(func() -> void:
			if token == _show_token and visible:
				play_again_button.disabled = false; play_again_button.modulate.a = 1.0
				if _overdrive_button != null: _overdrive_button.disabled = false; _overdrive_button.modulate.a = 1.0
		)


func hide_popup() -> void:
	_show_token += 1
	visible = false


func _on_play_again_pressed() -> void:
	if play_again_button.disabled:
		return
	hide_popup()
	play_again_requested.emit()
