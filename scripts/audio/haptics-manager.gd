class_name HapticsManager
extends RefCounted

## Mobile haptic feedback wrapper with headless/desktop safe no-op and settings persistence.

const MS_SLASH: int = 25
const MS_PLACE: int = 12
const MS_LINE_CLEAR: int = 35
const MS_BIG_CLEAR: int = 55
const MS_BOMB: int = 65
const MS_BOSS_HIT: int = 80

var enabled: bool = true
var _can_vibrate: bool = false


func _init(p_enabled: bool = true) -> void:
	enabled = p_enabled
	var is_headless: bool = (DisplayServer.get_name() == "headless")
	_can_vibrate = (not is_headless) and (OS.has_feature("android") or OS.has_feature("ios"))


func set_enabled(value: bool) -> void:
	enabled = value


func is_enabled() -> bool:
	return enabled


func vibrate_slash() -> void:
	_pulse(MS_SLASH)


func vibrate_place() -> void:
	_pulse(MS_PLACE)


func vibrate_line_clear(clear_count: int, combo_streak: int) -> void:
	_pulse(MS_BIG_CLEAR if (clear_count >= 2 or combo_streak >= 3) else MS_LINE_CLEAR)


func vibrate_bomb() -> void:
	_pulse(MS_BOMB)


func vibrate_boss_hit() -> void:
	_pulse(MS_BOSS_HIT)


func _pulse(duration_ms: int) -> void:
	if not enabled or not _can_vibrate:
		return
	Input.vibrate_handheld(duration_ms)
