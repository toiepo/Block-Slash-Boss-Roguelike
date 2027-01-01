class_name BossController
extends RefCounted

## Data-driven Boss model supporting Stone Golem, Frost Warden (axis lock), and Ironclad (steel cells).

var boss_name: String = "Stone Golem"
var max_hp: int = 550
var hp: int = 550
var attack_interval: int = 3
var turns_left: int = 3
var attack_dmg: int = 15
var garbage_count: int = 2
var slam_dmg: int = 20
var mechanic: String = "garbage"
var next_lock_axis: int = CutConstraints.AxisLock.VERTICAL


func _init(config: Dictionary = {}) -> void:
	setup(config)


func setup(config: Dictionary = {}) -> void:
	var cfg: Dictionary = BossDatabase.get_floor_config(0)
	for k in config.keys():
		cfg[k] = config[k]
	boss_name = str(cfg["boss_name"])
	max_hp = maxi(1, int(cfg["max_hp"]))
	hp = max_hp
	attack_interval = maxi(1, int(cfg["attack_interval"]))
	turns_left = attack_interval
	attack_dmg = maxi(0, int(cfg["attack_dmg"]))
	garbage_count = maxi(0, int(cfg["garbage_count"]))
	slam_dmg = maxi(0, int(cfg["slam_dmg"]))
	mechanic = str(cfg.get("mechanic", "garbage"))
	next_lock_axis = CutConstraints.AxisLock.VERTICAL


func apply_damage(dmg: int) -> int:
	var applied: int = clampi(dmg, 0, hp)
	hp -= applied
	return applied


func is_defeated() -> bool:
	return hp <= 0


func delay_turn(amount: int) -> int:
	var added: int = maxi(0, amount)
	turns_left += added
	return added


func tick_turn() -> Dictionary:
	turns_left -= 1
	if turns_left <= 0:
		turns_left = attack_interval
		var lock_to_apply: int = CutConstraints.AxisLock.NONE
		if mechanic == "lock_axis":
			lock_to_apply = next_lock_axis
			next_lock_axis = CutConstraints.AxisLock.HORIZONTAL if next_lock_axis == CutConstraints.AxisLock.VERTICAL else CutConstraints.AxisLock.VERTICAL
		return {
			"acted": true,
			"dmg": attack_dmg,
			"garbage_count": garbage_count,
			"lock_axis": lock_to_apply,
		}
	return {"acted": false, "dmg": 0, "garbage_count": 0, "lock_axis": CutConstraints.AxisLock.NONE}


func get_intent_text() -> String:
	if mechanic == "lock_axis":
		var axis_txt := "dọc" if next_lock_axis == CutConstraints.AxisLock.VERTICAL else "ngang"
		return "Đập %d DMG + Khóa cắt %s trong %d lượt" % [attack_dmg, axis_txt, turns_left]
	return "Đập %d DMG + %d Đá trong %d lượt" % [attack_dmg, garbage_count, turns_left]


func serialize() -> Dictionary:
	return {
		"boss_name": boss_name,
		"max_hp": max_hp,
		"hp": hp,
		"attack_interval": attack_interval,
		"turns_left": turns_left,
		"attack_dmg": attack_dmg,
		"garbage_count": garbage_count,
		"slam_dmg": slam_dmg,
		"mechanic": mechanic,
		"next_lock_axis": next_lock_axis,
	}


func deserialize(d: Dictionary) -> void:
	var base: Dictionary = BossDatabase.get_floor_config(0)
	boss_name = str(d.get("boss_name", base["boss_name"]))
	max_hp = maxi(1, int(d.get("max_hp", base["max_hp"])))
	hp = clampi(int(d.get("hp", max_hp)), 0, max_hp)
	attack_interval = maxi(1, int(d.get("attack_interval", base["attack_interval"])))
	turns_left = maxi(1, int(d.get("turns_left", attack_interval)))
	attack_dmg = maxi(0, int(d.get("attack_dmg", base["attack_dmg"])))
	garbage_count = maxi(0, int(d.get("garbage_count", base["garbage_count"])))
	slam_dmg = maxi(0, int(d.get("slam_dmg", base["slam_dmg"])))
	mechanic = str(d.get("mechanic", base["mechanic"]))
	var nl: int = int(d.get("next_lock_axis", CutConstraints.AxisLock.VERTICAL))
	next_lock_axis = nl if nl in [CutConstraints.AxisLock.HORIZONTAL, CutConstraints.AxisLock.VERTICAL] else CutConstraints.AxisLock.VERTICAL
