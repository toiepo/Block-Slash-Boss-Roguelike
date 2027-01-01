class_name BossController
extends RefCounted

## Data-driven Boss supporting all 22 Bosses, Boss Shield caps, 2-Phase transitions, and Affixes.

var boss_id: String = "stone_golem"
var boss_name: String = "Stone Golem"
var biome_id: String = "stone_cavern"
var desc: String = ""
var intro_quote: String = ""
var svg_path: String = "res://assets/boss-stone-golem.svg"
var max_hp: int = 550
var hp: int = 550
var boss_shield: int = 0
var boss_phase: int = 1
var attack_interval: int = 3
var turns_left: int = 3
var attack_dmg: int = 15
var garbage_count: int = 2
var slam_dmg: int = 20
var mechanic: String = "garbage"
var affixes: Array[String] = []
var next_lock_axis: int = CutConstraints.AxisLock.VERTICAL
var next_forbid_straight: bool = true
var next_recharge_shield: bool = false
var sphinx_wants_l_cut: bool = true
var copied_mechanic: String = ""
var visited_biomes: Array[String] = []
var poison_stacks: int = 0
var golden_seal_delayed_this_cycle: bool = false


func _init(config: Dictionary = {}) -> void:
	setup(config)


func setup(config: Dictionary = {}) -> void:
	var cfg: Dictionary = BossDatabase.get_boss_config(str(config.get("id", "stone_golem")))
	for k in config.keys(): cfg[k] = config[k]
	boss_id = str(cfg.get("id", "stone_golem")); boss_name = str(cfg["boss_name"])
	biome_id = str(cfg.get("biome_id", "stone_cavern")); desc = str(cfg.get("desc", ""))
	intro_quote = str(cfg.get("intro_quote", "")); svg_path = str(cfg.get("svg_path", "res://assets/boss-stone-golem.svg"))
	max_hp = maxi(1, int(cfg["max_hp"])); hp = max_hp; boss_phase = 1
	attack_interval = maxi(1, int(cfg["attack_interval"])); turns_left = attack_interval
	attack_dmg = maxi(0, int(cfg["attack_dmg"])); garbage_count = maxi(0, int(cfg["garbage_count"]))
	slam_dmg = maxi(0, int(cfg["slam_dmg"])); mechanic = str(cfg.get("mechanic", "garbage"))
	affixes.clear(); var raw_aff: Variant = cfg.get("affixes", [])
	if raw_aff is Array:
		for a in raw_aff: affixes.append(str(a))
	next_lock_axis = CutConstraints.AxisLock.VERTICAL; next_forbid_straight = true
	next_recharge_shield = false; sphinx_wants_l_cut = true; copied_mechanic = ""; poison_stacks = 0
	golden_seal_delayed_this_cycle = false
	boss_shield = BossMechanicsHelper.get_initial_boss_shield(self)


func has_affix(affix_id: String) -> bool: return affixes.has(affix_id)
func is_defeated() -> bool: return hp <= 0
func delay_turn(amount: int) -> int:
	var cap: int = attack_interval + 2
	var room: int = maxi(0, cap - turns_left)
	var added: int = mini(maxi(0, amount), room)
	turns_left += added
	return added


func tick_poison(dmg_per_stack: int = 12) -> int:
	if poison_stacks <= 0 or hp <= 0: return 0
	return apply_damage(poison_stacks * maxi(1, dmg_per_stack))


func apply_damage(dmg: int) -> int:
	var rem: int = maxi(0, dmg)
	var absorbed: int = mini(boss_shield, rem)
	boss_shield -= absorbed; rem -= absorbed
	var applied_hp: int = clampi(rem, 0, hp); hp -= applied_hp
	BossMechanicsHelper.check_phase_transition(self)
	return absorbed + applied_hp


func tick_turn(board_state: BoardState = null, rng: RandomNumberGenerator = null) -> Dictionary:
	turns_left -= 1
	if turns_left > 0:
		return {"acted": false, "dmg": 0, "garbage_count": 0, "prefer_center": false, "lock_axis": CutConstraints.AxisLock.NONE, "forbid_straight": false, "null_double": false}
	turns_left = attack_interval
	golden_seal_delayed_this_cycle = false
	if boss_id == "apex_amalgam":
		var r := rng if rng != null else RandomNumberGenerator.new()
		copied_mechanic = BossMechanicsHelper.pick_amalgam_mechanic(self, r)
	var lock_to_apply: int = CutConstraints.AxisLock.NONE
	var fs_apply: bool = false
	var uses_lock: bool = (mechanic == "lock_axis") or (copied_mechanic == "lock_axis") or (boss_id == "obsidian_overlord" and boss_phase >= 2)
	if uses_lock:
		lock_to_apply = next_lock_axis
		next_lock_axis = CutConstraints.AxisLock.HORIZONTAL if next_lock_axis == CutConstraints.AxisLock.VERTICAL else CutConstraints.AxisLock.VERTICAL
	if boss_id == "void_weaver" or copied_mechanic == "forbid_straight":
		fs_apply = next_forbid_straight; next_forbid_straight = not next_forbid_straight
	if boss_id == "mirage_sphinx": sphinx_wants_l_cut = not sphinx_wants_l_cut
	var recharge: int = BossMechanicsHelper.get_recharge_shield(self)
	if recharge > 0:
		if next_recharge_shield:
			boss_shield = mini(BossMechanicsHelper.get_max_boss_shield(self), boss_shield + recharge)
		next_recharge_shield = not next_recharge_shield
	var g_cnt: int = garbage_count + (1 if copied_mechanic == "garbage" else 0)
	return {
		"acted": true, "dmg": BossMechanicsHelper.get_effective_attack_dmg(self, board_state),
		"garbage_count": g_cnt, "prefer_center": boss_id == "rift_crawler",
		"lock_axis": lock_to_apply, "forbid_straight": fs_apply,
		"null_double": boss_id == "null_sentinel",
	}


func get_intent_text(board_state: BoardState = null) -> String:
	var dmg_txt: String = "???" if BossMechanicsHelper.should_hide_intent_dmg(self) else str(BossMechanicsHelper.get_effective_attack_dmg(self, board_state))
	if boss_id == "frost_warden" or copied_mechanic == "lock_axis" or (boss_id == "obsidian_overlord" and boss_phase >= 2):
		return "Đập %s DMG + Khóa cắt %s trong %d lượt" % [dmg_txt, "dọc" if next_lock_axis == CutConstraints.AxisLock.VERTICAL else "ngang", turns_left]
	if boss_id == "void_weaver" or copied_mechanic == "forbid_straight":
		return "Đập %s DMG%s trong %d lượt" % [dmg_txt, " + Cấm cắt thẳng" if next_forbid_straight else "", turns_left]
	if boss_id == "crystal_golem" or (boss_id == "abyssal_architect" and boss_phase == 1):
		return ("Đập %s DMG + Nạp Giáp (%d) trong %d lượt" % [dmg_txt, BossMechanicsHelper.get_recharge_shield(self), turns_left]) if next_recharge_shield else ("Đập %s DMG trong %d lượt" % [dmg_txt, turns_left])
	if boss_id == "mirage_sphinx":
		return "Đập %s DMG (x1.5 %s) trong %d lượt" % [dmg_txt, "chữ L" if sphinx_wants_l_cut else "thẳng", turns_left]
	if boss_id == "rift_crawler": return "Đập %s DMG + %d Đá tâm trong %d lượt" % [dmg_txt, garbage_count, turns_left]
	if boss_id == "null_sentinel": return "Đập %s DMG + Khóa x2 trong %d lượt" % [dmg_txt, turns_left]
	if boss_id == "blight_leech": return "Hút ½ Shield + Đập %s DMG trong %d lượt" % [dmg_txt, turns_left]
	return "Đập %s DMG + %d Đá trong %d lượt" % [dmg_txt, garbage_count, turns_left]


func serialize() -> Dictionary:
	return {
		"boss_id": boss_id, "boss_name": boss_name, "biome_id": biome_id, "desc": desc, "intro_quote": intro_quote,
		"svg_path": svg_path, "max_hp": max_hp, "hp": hp, "boss_shield": boss_shield, "boss_phase": boss_phase,
		"attack_interval": attack_interval, "turns_left": turns_left, "attack_dmg": attack_dmg,
		"garbage_count": garbage_count, "slam_dmg": slam_dmg, "mechanic": mechanic, "affixes": affixes.duplicate(),
		"next_lock_axis": next_lock_axis, "next_forbid_straight": next_forbid_straight,
		"next_recharge_shield": next_recharge_shield, "sphinx_wants_l_cut": sphinx_wants_l_cut,
		"copied_mechanic": copied_mechanic, "visited_biomes": visited_biomes.duplicate(), "poison_stacks": poison_stacks,
		"golden_seal_delayed_this_cycle": golden_seal_delayed_this_cycle,
	}


func deserialize(d: Dictionary) -> void:
	var base: Dictionary = BossDatabase.get_boss_config(str(d.get("boss_id", "stone_golem")))
	boss_id = str(d.get("boss_id", base["id"])); boss_name = str(d.get("boss_name", base["boss_name"]))
	biome_id = str(d.get("biome_id", base.get("biome_id", "stone_cavern"))); desc = str(d.get("desc", base.get("desc", "")))
	intro_quote = str(d.get("intro_quote", base.get("intro_quote", ""))); svg_path = str(d.get("svg_path", base.get("svg_path", "res://assets/boss-stone-golem.svg")))
	max_hp = maxi(1, int(d.get("max_hp", base["max_hp"]))); hp = clampi(int(d.get("hp", max_hp)), 0, max_hp)
	boss_shield = maxi(0, int(d.get("boss_shield", 0))); boss_phase = clampi(int(d.get("boss_phase", 1)), 1, 2)
	attack_interval = maxi(1, int(d.get("attack_interval", base["attack_interval"]))); turns_left = maxi(1, int(d.get("turns_left", attack_interval)))
	attack_dmg = maxi(0, int(d.get("attack_dmg", base["attack_dmg"]))); garbage_count = maxi(0, int(d.get("garbage_count", base["garbage_count"])))
	slam_dmg = maxi(0, int(d.get("slam_dmg", base["slam_dmg"]))); mechanic = str(d.get("mechanic", base["mechanic"]))
	affixes.clear(); var raw_aff: Variant = d.get("affixes", [])
	if raw_aff is Array:
		for a in raw_aff: affixes.append(str(a))
	var nl: int = int(d.get("next_lock_axis", CutConstraints.AxisLock.VERTICAL))
	next_lock_axis = nl if nl in [CutConstraints.AxisLock.HORIZONTAL, CutConstraints.AxisLock.VERTICAL] else CutConstraints.AxisLock.VERTICAL
	next_forbid_straight = bool(d.get("next_forbid_straight", true)); next_recharge_shield = bool(d.get("next_recharge_shield", false))
	sphinx_wants_l_cut = bool(d.get("sphinx_wants_l_cut", true)); copied_mechanic = str(d.get("copied_mechanic", ""))
	poison_stacks = maxi(0, int(d.get("poison_stacks", 0)))
	golden_seal_delayed_this_cycle = bool(d.get("golden_seal_delayed_this_cycle", false))
	visited_biomes.clear(); var vb: Variant = d.get("visited_biomes", [])
	if vb is Array:
		for item in vb: visited_biomes.append(str(item))
