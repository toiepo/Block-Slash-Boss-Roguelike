class_name MainMenu
extends Control

## Portrait main menu scene with Continue (valid v2 save only), New Run, SFX & Haptics toggles.

const GAME_SCENE_PATH: String = "res://scenes/game-screen.tscn"

@onready var continue_button: Button = %ContinueButton
@onready var new_run_button: Button = %NewRunButton
@onready var sfx_toggle_button: Button = %SfxToggleButton
@onready var haptics_toggle_button: Button = %HapticsToggleButton

var save_manager := SaveManager.new()
var _muted: bool = false
var _haptics: bool = true


func _ready() -> void:
	continue_button.pressed.connect(_on_continue_pressed)
	new_run_button.pressed.connect(_on_new_run_pressed)
	sfx_toggle_button.pressed.connect(_on_sfx_toggle_pressed)
	haptics_toggle_button.pressed.connect(_on_haptics_toggle_pressed)
	refresh_ui()


func refresh_ui() -> void:
	var settings: Dictionary = save_manager.load_settings()
	_muted = bool(settings["muted"])
	_haptics = bool(settings["haptics_enabled"])
	sfx_toggle_button.text = "Âm thanh: TẮT" if _muted else "Âm thanh: BẬT"
	haptics_toggle_button.text = "Rung: BẬT" if _haptics else "Rung: TẮT"

	var preview: Dictionary = save_manager.get_save_preview()
	var has_save: bool = bool(preview["has_save"])
	continue_button.visible = has_save
	if has_save:
		continue_button.text = "Tiếp tục (Tầng %d/%d • %s)" % [
			int(preview["floor_index"]) + 1,
			BossDatabase.FLOOR_COUNT,
			str(preview["boss_name"]),
		]


func _on_continue_pressed() -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_new_run_pressed() -> void:
	save_manager.clear_save()
	if is_inside_tree():
		get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_sfx_toggle_pressed() -> void:
	_muted = not _muted
	save_manager.save_muted(_muted)
	sfx_toggle_button.text = "Âm thanh: TẮT" if _muted else "Âm thanh: BẬT"


func _on_haptics_toggle_pressed() -> void:
	_haptics = not _haptics
	save_manager.save_haptics_enabled(_haptics)
	haptics_toggle_button.text = "Rung: BẬT" if _haptics else "Rung: TẮT"
