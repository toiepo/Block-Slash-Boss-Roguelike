class_name ResultPopup
extends ColorRect

## Run Victory / Defeat modal overlay enforcing 0.7s anti-misclick cooldown on Play Again.

signal play_again_requested()

const DEFAULT_COOLDOWN_SEC: float = 0.7

@onready var title_label: Label = %ResultTitleLabel
@onready var stats_label: Label = %ResultStatsLabel
@onready var play_again_button: Button = %PlayAgainButton

var _show_token: int = 0


func _ready() -> void:
	visible = false
	play_again_button.pressed.connect(_on_play_again_pressed)


func show_result(victory: bool, stats: Dictionary, cooldown_sec: float = DEFAULT_COOLDOWN_SEC) -> void:
	_show_token += 1
	var token: int = _show_token
	visible = true

	title_label.text = "RUN VICTORY!" if victory else "DEFEAT"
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

	play_again_button.disabled = true
	play_again_button.modulate.a = 0.45
	if is_inside_tree():
		var timer: SceneTreeTimer = get_tree().create_timer(maxf(0.0, cooldown_sec))
		timer.timeout.connect(func() -> void:
			if token == _show_token and visible:
				play_again_button.disabled = false
				play_again_button.modulate.a = 1.0
		)


func hide_popup() -> void:
	_show_token += 1
	visible = false


func _on_play_again_pressed() -> void:
	if play_again_button.disabled:
		return
	hide_popup()
	play_again_requested.emit()
