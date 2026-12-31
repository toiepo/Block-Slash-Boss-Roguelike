class_name BossController
extends RefCounted

## Data-driven Boss model and intent tracker (MVP v0.1: Stone Golem).

const DEFAULT_CONFIG: Dictionary = {
	"boss_name": "Stone Golem",
	"max_hp": 600,
	"attack_interval": 3,
	"attack_dmg": 15,
	"garbage_count": 2,
	"slam_dmg": 20,
}

var boss_name: String = "Stone Golem"
var max_hp: int = 600
var hp: int = 600
var attack_interval: int = 3
var turns_left: int = 3
var attack_dmg: int = 15
var garbage_count: int = 2
var slam_dmg: int = 20


func _init(config: Dictionary = {}) -> void:
	setup(config)


func setup(config: Dictionary = {}) -> void:
	var cfg: Dictionary = DEFAULT_CONFIG.duplicate()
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


func apply_damage(dmg: int) -> int:
	var applied: int = clampi(dmg, 0, hp)
	hp -= applied
	return applied


func is_defeated() -> bool:
	return hp <= 0


func tick_turn() -> Dictionary:
	turns_left -= 1
	if turns_left <= 0:
		turns_left = attack_interval
		return {
			"acted": true,
			"dmg": attack_dmg,
			"garbage_count": garbage_count,
		}
	return {"acted": false, "dmg": 0, "garbage_count": 0}


func get_intent_text() -> String:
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
	}


func deserialize(d: Dictionary) -> void:
	boss_name = str(d.get("boss_name", DEFAULT_CONFIG["boss_name"]))
	max_hp = maxi(1, int(d.get("max_hp", DEFAULT_CONFIG["max_hp"])))
	hp = clampi(int(d.get("hp", max_hp)), 0, max_hp)
	attack_interval = maxi(1, int(d.get("attack_interval", DEFAULT_CONFIG["attack_interval"])))
	turns_left = clampi(int(d.get("turns_left", attack_interval)), 1, attack_interval)
	attack_dmg = maxi(0, int(d.get("attack_dmg", DEFAULT_CONFIG["attack_dmg"])))
	garbage_count = maxi(0, int(d.get("garbage_count", DEFAULT_CONFIG["garbage_count"])))
	slam_dmg = maxi(0, int(d.get("slam_dmg", DEFAULT_CONFIG["slam_dmg"])))
