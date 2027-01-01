class_name RunDirector
extends RefCounted

## Seeded run generator: 3/6 distinct Biomes (9 Bosses) + 1/4 Final Boss + Scenarios + Overdrive T11+.

const SCENARIOS: Array[String] = ["STANDARD", "BLITZ", "BOUNTY", "CURSED"]


static func generate_run(run_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	var biomes: Array[String] = _shuffled(BossDatabase.get_all_biome_ids(true), rng)
	var selected: Array[String] = [biomes[0], biomes[1], biomes[2]]
	var plan: Array[Dictionary] = []

	for b_idx in range(3):
		var biome_id: String = selected[b_idx]
		var boss_pool: Array[String] = _shuffled(BossDatabase.get_bosses_by_biome(biome_id), rng)
		for depth in range(3):
			var floor_idx: int = b_idx * 3 + depth
			var is_ch_boss: bool = (depth == 2)
			var scenario: String = "STANDARD" if is_ch_boss else SCENARIOS[rng.randi_range(0, SCENARIOS.size() - 1)]
			var affixes: Array[String] = []
			var hp_scale: float = 1.15 if floor_idx == 2 else 1.0
			var int_delta: int = 0
			if is_ch_boss and floor_idx >= 5:
				affixes = _pick_affixes(rng, 1)
			elif scenario == "BLITZ":
				hp_scale *= 0.70; int_delta = -1
			elif scenario == "CURSED":
				affixes = _pick_affixes(rng, 1)
			plan.append(_make_entry(floor_idx, boss_pool[depth], biome_id, b_idx + 1, depth, scenario, affixes, hp_scale, int_delta, is_ch_boss))

	var finals: Array[String] = _shuffled(BossDatabase.get_bosses_by_biome("obsidian_spire"), rng)
	plan.append(_make_entry(9, finals[0], "obsidian_spire", 4, 2, "STANDARD", [], 1.0, 0, true))
	return {"run_seed": run_seed, "selected_biomes": selected, "tower_plan": plan}


static func generate_overdrive_floor(floor_index: int, rng: RandomNumberGenerator, prev_boss_id: String = "") -> Dictionary:
	var pool: Array[String] = BossDatabase.get_all_boss_ids()
	if pool.size() > 1 and not prev_boss_id.is_empty():
		pool.erase(prev_boss_id)
	var boss_id: String = pool[rng.randi_range(0, pool.size() - 1)]
	var cfg: Dictionary = BossDatabase.get_boss_config(boss_id)
	var steps: int = maxi(1, floor_index - 9)
	return {
		"floor_index": floor_index,
		"boss_id": boss_id,
		"biome_id": str(cfg["biome_id"]),
		"chapter": int(cfg["chapter"]),
		"depth": 2,
		"scenario": "STANDARD",
		"affixes": _pick_affixes(rng, 2),
		"hp_override": int(round(float(BossDatabase.FLOOR_HP[9]) * pow(1.3, float(steps)))),
		"atk_override": BossDatabase.FLOOR_ATK[9] + steps * 2,
		"slam_override": mini(60, BossDatabase.FLOOR_SLAM[9] + steps * 2),
		"interval_delta": 0,
		"is_chapter_boss": true,
	}


static func build_floor_boss_config(entry: Dictionary) -> Dictionary:
	var boss_id: String = str(entry.get("boss_id", "stone_golem"))
	var cfg: Dictionary = BossDatabase.get_boss_config(boss_id)
	var hp_mult: float = float(cfg.get("hp_mult", 1.0))
	var atk_mult: float = float(cfg.get("atk_mult", 1.0))
	var affixes: Array[String] = []
	var raw_aff: Variant = entry.get("affixes", [])
	if raw_aff is Array:
		for a in raw_aff: affixes.append(str(a))
	if affixes.has("blood_frenzy"): atk_mult *= 1.25
	cfg["max_hp"] = maxi(1, int(round(float(entry.get("hp_override", cfg["max_hp"])) * hp_mult)))
	cfg["attack_dmg"] = maxi(1, int(round(float(entry.get("atk_override", cfg["attack_dmg"])) * atk_mult)))
	cfg["slam_dmg"] = maxi(1, int(entry.get("slam_override", cfg["slam_dmg"])))
	cfg["attack_interval"] = maxi(1, int(cfg["attack_interval"]) + int(entry.get("interval_delta", 0)))
	cfg["affixes"] = affixes
	return cfg


static func _make_entry(
	floor_idx: int, boss_id: String, biome_id: String, chapter: int, depth: int,
	scenario: String, affixes: Array[String], hp_scale: float, int_delta: int, is_ch_boss: bool
) -> Dictionary:
	return {
		"floor_index": floor_idx, "boss_id": boss_id, "biome_id": biome_id,
		"chapter": chapter, "depth": depth, "scenario": scenario, "affixes": affixes,
		"hp_override": int(round(float(BossDatabase.FLOOR_HP[floor_idx]) * hp_scale)),
		"atk_override": BossDatabase.FLOOR_ATK[floor_idx],
		"slam_override": BossDatabase.FLOOR_SLAM[floor_idx],
		"interval_delta": int_delta, "is_chapter_boss": is_ch_boss,
	}


static func _pick_affixes(rng: RandomNumberGenerator, count: int) -> Array[String]:
	var pool: Array[String] = _shuffled(BossDatabase.get_all_affix_ids(), rng)
	var out: Array[String] = []
	for i in range(mini(count, pool.size())): out.append(pool[i])
	return out


static func _shuffled(arr: Array[String], rng: RandomNumberGenerator) -> Array[String]:
	var copy: Array[String] = arr.duplicate()
	for i in range(copy.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = copy[i]; copy[i] = copy[j]; copy[j] = tmp
	return copy
