class_name MainMenu
extends Control

## Dual-Mode portrait main menu: Endless card + Boss Challenge card with independent Continue slots.

const GAME_SCENE_PATH: String = "res://scenes/game-screen.tscn"
const COLOR_PRIMARY_BG := Color(0.96, 0.72, 0.18)       # #F5B82E
const COLOR_PRIMARY_BORDER := Color(1.0, 0.88, 0.45)
const COLOR_PRIMARY_TEXT := Color(0.08, 0.06, 0.04)
const COLOR_SECONDARY_BG := Color(0.11, 0.15, 0.22)
const COLOR_SECONDARY_BORDER := Color(0.23, 0.27, 0.35) # #3A4659
const COLOR_SECONDARY_TEXT := Color(0.90, 0.94, 0.98)
const COLOR_TOGGLE_ON_BG := Color(0.08, 0.18, 0.20)
const COLOR_TOGGLE_ON_ACCENT := Color(0.18, 0.83, 0.75) # #2DD4BF
const COLOR_TOGGLE_OFF_BG := Color(0.10, 0.12, 0.16)
const COLOR_TOGGLE_OFF_TEXT := Color(0.52, 0.58, 0.67)

@onready var subtitle_label: Label = %Subtitle
@onready var endless_card: PanelContainer = %EndlessCard
@onready var endless_best_label: Label = %EndlessBestLabel
@onready var endless_continue_button: Button = %EndlessContinueButton
@onready var endless_new_button: Button = %EndlessNewButton
@onready var boss_card: PanelContainer = %BossCard
@onready var boss_clears_label: Label = %BossClearsLabel
@onready var continue_button: Button = %ContinueButton
@onready var new_run_button: Button = %NewRunButton
@onready var sfx_toggle_button: Button = %SfxToggleButton
@onready var haptics_toggle_button: Button = %HapticsToggleButton
@onready var settings_button: Button = %SettingsButton
@onready var settings_popup: SettingsPopup = %SettingsPopup

var save_manager := SaveManager.new()
var _muted: bool = false
var _haptics: bool = true
var _primary_button_name: String = "new_run"


func _ready() -> void:
	resized.connect(queue_redraw)
	endless_continue_button.pressed.connect(_on_endless_continue_pressed)
	endless_new_button.pressed.connect(_on_endless_new_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	new_run_button.pressed.connect(_on_new_run_pressed)
	sfx_toggle_button.pressed.connect(_on_sfx_toggle_pressed)
	haptics_toggle_button.pressed.connect(_on_haptics_toggle_pressed)
	if settings_button != null:
		settings_button.pressed.connect(func() -> void: settings_popup.open_settings(save_manager))
	if settings_popup != null:
		settings_popup.sfx_toggled.connect(func(m: bool) -> void: _muted = m; _refresh_toggles())
		settings_popup.haptics_toggled.connect(func(h: bool) -> void: _haptics = h; _refresh_toggles())
	refresh_ui()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.055, 0.075, 0.135), true)
	var grid_side: float = maxf(240.0, minf(size.x * 0.92, size.y * 0.56))
	var cell: float = grid_side / 8.0
	var origin := Vector2((size.x - grid_side) * 0.5, (size.y - grid_side) * 0.5)
	var line_col := Color(0.32, 0.44, 0.64, 0.11)
	var tile_col := Color(0.18, 0.83, 0.75, 0.05)
	for y in range(8):
		for x in range(8):
			var r := Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell)).grow(-3.0)
			if (x * 7 + y * 5) % 9 == 0:
				draw_rect(r, tile_col, true)
			draw_rect(r, line_col, false, 1.5)


func refresh_ui() -> void:
	var settings: Dictionary = save_manager.load_settings()
	_muted = bool(settings["muted"])
	_haptics = bool(settings["haptics_enabled"])
	_refresh_toggles()

	endless_card.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(Color(0.08, 0.12, 0.21, 0.95), Color(0.96, 0.76, 0.22, 0.65), 14, 2))
	boss_card.add_theme_stylebox_override("panel", ThemePalette.make_panel_style(Color(0.11, 0.09, 0.14, 0.95), Color(0.92, 0.36, 0.32, 0.58), 14, 2))

	var stats: Dictionary = save_manager.load_stats()
	endless_best_label.text = "Kỷ lục: %s điểm" % EndlessScoreCalculator.format_score(int(stats["endless_best_score"]))
	boss_clears_label.text = "Đã phá đảo: %d lần" % int(stats["boss_clears_count"])

	var e_pv: Dictionary = save_manager.get_endless_save_preview()
	var has_e: bool = bool(e_pv["has_save"])
	endless_continue_button.visible = has_e
	if has_e:
		endless_continue_button.text = "Tiếp tục (%s điểm)" % EndlessScoreCalculator.format_score(int(e_pv["score"]))
		endless_new_button.text = "Chơi mới"
		ThemePalette.apply_button_theme(endless_continue_button, COLOR_PRIMARY_BG, COLOR_PRIMARY_BORDER, COLOR_PRIMARY_TEXT, 10, 2)
		ThemePalette.apply_button_theme(endless_new_button, COLOR_SECONDARY_BG, COLOR_SECONDARY_BORDER, COLOR_SECONDARY_TEXT, 10, 2)
	else:
		endless_new_button.text = "Chơi ngay"
		ThemePalette.apply_button_theme(endless_new_button, COLOR_PRIMARY_BG, COLOR_PRIMARY_BORDER, COLOR_PRIMARY_TEXT, 10, 2)

	var preview: Dictionary = save_manager.get_save_preview()
	var has_save: bool = bool(preview["has_save"])
	continue_button.visible = has_save
	if has_save:
		var floor_num: int = int(preview["floor_index"]) + 1
		var b_name: String = str(preview.get("biome_name", ""))
		var b_seg: String = (" • %s" % b_name) if not b_name.is_empty() else ""
		if bool(preview.get("overdrive_mode", false)) or floor_num > BossDatabase.FLOOR_COUNT:
			continue_button.text = "Tiếp tục (Tầng %d Overdrive • %s)" % [floor_num, str(preview["boss_name"])]
		else:
			continue_button.text = "Tiếp tục (Tầng %d/%d%s • %s)" % [floor_num, BossDatabase.FLOOR_COUNT, b_seg, str(preview["boss_name"])]
		ThemePalette.apply_button_theme(continue_button, COLOR_PRIMARY_BG, COLOR_PRIMARY_BORDER, COLOR_PRIMARY_TEXT, 10, 2)
		ThemePalette.apply_button_theme(new_run_button, COLOR_SECONDARY_BG, COLOR_SECONDARY_BORDER, COLOR_SECONDARY_TEXT, 10, 2)
		_primary_button_name = "continue"
	else:
		ThemePalette.apply_button_theme(new_run_button, COLOR_PRIMARY_BG, COLOR_PRIMARY_BORDER, COLOR_PRIMARY_TEXT, 10, 2)
		_primary_button_name = "new_run"


func get_primary_button_name() -> String:
	return _primary_button_name


func _refresh_toggles() -> void:
	sfx_toggle_button.text = "Âm thanh: TẮT" if _muted else "Âm thanh: BẬT"
	haptics_toggle_button.text = "Rung: BẬT" if _haptics else "Rung: TẮT"
	if not _muted:
		ThemePalette.apply_button_theme(sfx_toggle_button, COLOR_TOGGLE_ON_BG, COLOR_TOGGLE_ON_ACCENT, COLOR_TOGGLE_ON_ACCENT, 10, 2)
	else:
		ThemePalette.apply_button_theme(sfx_toggle_button, COLOR_TOGGLE_OFF_BG, COLOR_SECONDARY_BORDER, COLOR_TOGGLE_OFF_TEXT, 10, 1)
	ThemePalette.apply_button_theme(haptics_toggle_button, COLOR_TOGGLE_ON_BG if _haptics else COLOR_TOGGLE_OFF_BG, COLOR_TOGGLE_ON_ACCENT if _haptics else COLOR_SECONDARY_BORDER, COLOR_TOGGLE_ON_ACCENT if _haptics else COLOR_TOGGLE_OFF_TEXT, 10, 2 if _haptics else 1)
	if settings_button != null:
		ThemePalette.apply_button_theme(settings_button, COLOR_SECONDARY_BG, Color(0.36, 0.72, 0.96, 0.8), COLOR_SECONDARY_TEXT, 10, 2)


func _on_endless_continue_pressed() -> void:
	GameMode.current_mode = GameMode.Mode.ENDLESS
	GameMode.start_fresh_requested = false
	if is_inside_tree(): get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_endless_new_pressed() -> void:
	GameMode.current_mode = GameMode.Mode.ENDLESS
	GameMode.start_fresh_requested = true
	save_manager.clear_endless_save()
	if is_inside_tree(): get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_continue_pressed() -> void:
	GameMode.current_mode = GameMode.Mode.BOSS_CHALLENGE
	GameMode.start_fresh_requested = false
	if is_inside_tree(): get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_new_run_pressed() -> void:
	GameMode.current_mode = GameMode.Mode.BOSS_CHALLENGE
	GameMode.start_fresh_requested = true
	save_manager.clear_save()
	if is_inside_tree(): get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_sfx_toggle_pressed() -> void:
	_muted = not _muted; save_manager.save_muted(_muted); _refresh_toggles()


func _on_haptics_toggle_pressed() -> void:
	_haptics = not _haptics; save_manager.save_haptics_enabled(_haptics); _refresh_toggles()
