class_name BossDatabase
extends RefCounted

## Static 3-floor Boss definitions for Block Slash v0.2a runs.

const FLOOR_COUNT: int = 3

const BOSSES: Array[Dictionary] = [
	{
		"boss_name": "Stone Golem",
		"max_hp": 550,
		"attack_interval": 3,
		"attack_dmg": 15,
		"garbage_count": 2,
		"slam_dmg": 20,
		"mechanic": "garbage",
	},
	{
		"boss_name": "Frost Warden",
		"max_hp": 850,
		"attack_interval": 3,
		"attack_dmg": 18,
		"garbage_count": 0,
		"slam_dmg": 20,
		"mechanic": "lock_axis",
	},
	{
		"boss_name": "Ironclad",
		"max_hp": 1200,
		"attack_interval": 3,
		"attack_dmg": 22,
		"garbage_count": 1,
		"slam_dmg": 25,
		"mechanic": "steel_cells",
	},
]


static func get_floor_config(floor_index: int) -> Dictionary:
	var idx: int = clampi(floor_index, 0, BOSSES.size() - 1)
	return BOSSES[idx].duplicate(true)
