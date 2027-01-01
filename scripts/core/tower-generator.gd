class_name TowerGenerator
extends RefCounted

## Backward-compatible wrapper delegating tower generation to RunDirector.


static func generate_tower(rng: RandomNumberGenerator) -> Array[Dictionary]:
	return RunDirector.generate_run(rng.randi())["tower_plan"]


static func generate_overdrive_floor(floor_index: int, rng: RandomNumberGenerator, prev_boss_id: String = "") -> Dictionary:
	return RunDirector.generate_overdrive_floor(floor_index, rng, prev_boss_id)


static func build_floor_boss_config(entry: Dictionary) -> Dictionary:
	return RunDirector.build_floor_boss_config(entry)
