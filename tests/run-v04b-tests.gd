extends SceneTree

## Headless verification suite for Block Slash v0.4b (Consumables, 12 Biome Relics, 6 Boss Relics, Crossroads, Save v3).

const TMP_BOSS := "user://test_v04b_boss.json"
const TMP_ENDLESS := "user://test_v04b_endless.json"
const TMP_SETTINGS := "user://test_v04b_settings.json"
const TMP_STATS := "user://test_v04b_stats.json"

var _passed: int = 0
var _failed: int = 0


func _init() -> void: _run_all.call_deferred()


func _run_all() -> void:
	_test_6_consumables_and_2_slot_cap()
	_test_12_biome_and_6_boss_relics()
	_test_draft_guarantees_and_lv3_stacking()
	_test_crossroads_4_stations_and_bounty_x2()
	_test_save_v3_round_trip_and_endless_isolation()
	_test_boss_slam_damage_curve()
	_cleanup()
	print("v0.4b tests finished: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _ok(c: bool, msg: String) -> void:
	if c: _passed += 1
	else: _failed += 1; printerr("FAIL: " + msg)
func _eq(a: Variant, b: Variant, msg: String) -> void:
	if a == b: _passed += 1
	else: _failed += 1; printerr("FAIL: %s (expected=%s, actual=%s)" % [msg, str(b), str(a)])
func _rect(w: int, h: int, t: int = CellData.Type.NORMAL) -> BlockPiece:
	var raw: Array[Dictionary] = []
	for y in range(h):
		for x in range(w): raw.append({"x": x, "y": y, "data": CellData.create(t)})
	return BlockPiece.from_cells(raw)
func _sm() -> SaveManager:
	var sm := SaveManager.new(TMP_BOSS, TMP_SETTINGS, TMP_ENDLESS, TMP_STATS)
	sm.clear_save(); sm.clear_endless_save()
	if FileAccess.file_exists(TMP_STATS): DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_STATS))
	return sm


func _test_6_consumables_and_2_slot_cap() -> void:
	_eq(RelicDatabase.get_all_consumable_ids().size(), 6, "6 consumables loaded from JSON")
	var gc := GameController.new(_sm()); gc.start_new_run(401)
	_ok(gc.consumables.add_consumable("siege_hammer"), "slot 0 accepts siege_hammer")
	_ok(gc.consumables.add_consumable("thaw_flame"), "slot 1 accepts thaw_flame")
	_ok(not gc.consumables.add_consumable("hourglass"), "3rd consumable rejected (2-slot cap)")

	# 1. siege_hammer clears 3x3
	gc.board_state.clear_all(); gc.board_state.set_cell(2, 2, CellData.garbage())
	_ok(bool(gc.use_consumable(0)["used"]), "siege_hammer consumed")
	_ok(gc.board_state.get_cell(2, 2).is_empty(), "siege_hammer clears 3x3")

	# 2. thaw_flame clears constraints +10 Shield
	gc.active_constraints = CutConstraints.new(CutConstraints.AxisLock.VERTICAL, [], true, true)
	gc.player_shield = 0; gc.use_consumable(0)
	_ok(gc.active_constraints.is_empty() and gc.player_shield == 10, "thaw_flame removes locks and grants +10 Shield")

	# 3. steel_cutters removes steel + makes 1 SWORD
	gc.root_piece = _rect(2, 2); (gc.root_piece.cells[0]["data"] as CellData).is_steel = true
	gc.active_constraints.steel_cells = [Vector2i(0, 0)]
	gc.consumables.add_consumable("steel_cutters"); gc.use_consumable(0)
	_ok(gc.active_constraints.steel_cells.is_empty() and (gc.root_piece.cells[0]["data"] as CellData).type == CellData.Type.SWORD, "steel_cutters clears steel & adds SWORD")

	# 4. antidote_flask heals +18 HP & combo shield
	gc.player_hp = 50; gc.consumables.add_consumable("antidote_flask"); gc.use_consumable(0)
	_eq(gc.player_hp, 68, "antidote_flask heals +18 HP")
	_ok(gc.consumables.combo_shield_active, "antidote_flask activates combo shield")

	# 5. hourglass delays Boss +2
	var t0: int = gc.boss.turns_left; gc.consumables.add_consumable("hourglass"); gc.use_consumable(0)
	_eq(gc.boss.turns_left, t0 + 2, "hourglass delays boss +2 turns")

	# 6. phase_cube replaces root_piece with playable 0-cut piece containing DOUBLE
	gc.phase = GameController.Phase.READY; gc.board_state.clear_all()
	gc.consumables.add_consumable("phase_cube"); gc.use_consumable(0)
	var has_double := false
	for e in gc.root_piece.cells:
		if (e["data"] as CellData).is_double(): has_double = true
	_ok(has_double and DeadlockSolver.can_place_single(gc.board_state.board, gc.root_piece), "phase_cube gives playable DOUBLE piece")


func _test_12_biome_and_6_boss_relics() -> void:
	_eq(RelicDatabase.get_all_ids().size(), 33, "15 base + 12 biome + 6 boss = 33 relics")
	var gc := GameController.new(_sm()); gc.start_new_run(402)
	var rm := gc.relic_manager; var rng := RandomNumberGenerator.new(); rng.seed = 9
	# Biome relics
	rm.add_relic("ancient_shard"); rm.add_relic("snowfall"); rm.add_relic("molten_hammer")
	rm.add_relic("steel_edge"); rm.add_relic("corrosive_venom"); rm.add_relic("regen_root")
	rm.add_relic("sandstorm"); rm.add_relic("void_prism"); rm.add_relic("spatial_slash")
	rm.add_relic("permafrost_aegis"); rm.add_relic("aftershock")
	var mods := {"flat_bonus": 0, "extra_mult": 1.0, "cell_dmg_bonus_map": {}}
	var cc_list: Array[CellData] = [CellData.freeze(), CellData.double_mult(), CellData.garbage(), CellData.heal()]
	RelicEffectsV04b.apply_damage_mods(rm, mods, cc_list, 1, {"was_uncut": false, "size_diff": 3}, true, 1)
	_ok(int(mods["flat_bonus"]) >= 30 and float(mods["extra_mult"]) > 2.0, "Biome damage relics stack cleanly")
	gc.player_hp = 30; gc.player_shield = 0; gc.boss.poison_stacks = 0
	var exh: int = RelicEffectsV04b.apply_clear_effects(rm, gc, cc_list, 1, 100, {"was_uncut": false})
	_ok(gc.player_shield >= 5 and gc.boss.poison_stacks == 1 and exh >= GameController.HEAL_CELL_AMOUNT, "ancient_shard, corrosive_venom, regen_root active")
	_eq(RelicEffectsV04b.get_carry_shield(rm, 20), 10, "permafrost_aegis carries 50% shield")
	var pa := _rect(2, 1)
	RelicEffectsV04b.on_cut_completed(rm, pa, _rect(1, 1), {"was_straight_cut": false}, rng)
	_eq((pa.cells[0]["data"] as CellData).type, CellData.Type.SWORD, "spatial_slash turns NORMAL into SWORD on L-cut")
	gc.board_state.clear_all(); gc.board_state.set_cell(2, 0, CellData.normal()); gc.board_state.set_cell(0, 2, CellData.normal())
	_eq(RelicEffectsV04b.apply_aftershock(rm, gc.board_state, [Vector2i(0, 0)], rng), 2, "aftershock breaks 2 extra adjacent cells")

	# Boss signature relics
	rm.reset_all(); rm.add_relic("iron_gauntlet"); rm.add_relic("venom_maw"); rm.add_relic("golden_seal")
	rm.add_relic("heart_of_stone"); rm.add_relic("glacial_blade"); rm.add_relic("twin_mirror")
	_ok(RelicEffectsV04b.try_block_slam(rm) and not RelicEffectsV04b.try_block_slam(rm), "iron_gauntlet blocks slam once/floor")
	var d_before: int = gc.boss.turns_left
	var bh: int = RelicEffectsV04b.apply_clear_effects(rm, gc, cc_list, 2, 100, {"was_uncut": true})
	_ok(bh >= 5 and gc.boss.turns_left == d_before + 1, "venom_maw heals + golden_seal delays boss")


func _test_draft_guarantees_and_lv3_stacking() -> void:
	var rm := RelicManager.new(); var rng := RandomNumberGenerator.new(); rng.seed = 11
	var reg_opts := rm.roll_draft_options_for_floor(rng, "frost_cavern", false, false, 3)
	_ok(RelicDatabase.is_biome_relic(reg_opts[0]), "Regular floor Draft guarantees 1 Biome Relic")
	var boss_opts := rm.roll_draft_options_for_floor(rng, "iron_forge", true, false, 3)
	_ok(RelicDatabase.is_boss_relic(boss_opts[0]), "Chapter Boss Draft guarantees Boss Signature Relic")
	rm.add_relic("ancient_shard"); rm.add_relic("ancient_shard"); rm.add_relic("ancient_shard")
	_eq(rm.get_level("ancient_shard"), 3, "Biome Relic stacks up to Lv.3")


func _test_crossroads_4_stations_and_bounty_x2() -> void:
	var gc := GameController.new(_sm()); gc.start_new_run(403)
	# Test BOUNTY double draft
	gc.current_scenario = "BOUNTY"; gc.bounty_completed = true; gc.floor_index = 0
	gc.boss.boss_shield = 0; gc.boss.hp = 10; gc.board_state.clear_all()
	for x in range(1, 8): gc.board_state.set_cell(x, 0, CellData.normal())
	gc.begin_turn(_rect(1, 1)); gc.place_piece(0, 0, 0)
	_eq(gc.phase, GameController.Phase.INTERMISSION, "T1 opens INTERMISSION")
	gc.choose_intermission_door("loot")
	_eq(gc.pending_drafts_remaining, 2, "BOUNTY grants 2 Relic drafts")
	gc.select_draft_relic(gc.pending_draft_options[0])
	_eq(gc.pending_drafts_remaining, 1, "1st draft leaves 1 remaining")
	_eq(gc.phase, GameController.Phase.RELIC_DRAFT, "stays in RELIC_DRAFT for 2nd pick")

	# Black Market blocked when HP <= 20, succeeds when HP > 20
	gc.phase = GameController.Phase.INTERMISSION; gc.player_hp = 18
	_ok(not gc.choose_intermission_door("black_market"), "black_market blocked at HP<=20")
	gc.player_hp = 50; _ok(gc.choose_intermission_door("black_market"), "black_market succeeds at HP=50")
	_eq(gc.player_hp, 35, "black_market costs 15 HP")

	# Shrine upgrades owned relic
	gc.phase = GameController.Phase.INTERMISSION; gc.relic_manager.reset_all(); gc.relic_manager.add_relic("sharp_blade")
	gc.choose_intermission_door("shrine"); _eq(gc.relic_manager.get_level("sharp_blade"), 2, "shrine upgrades relic +1 Lv")

	# T10 Victory -> Overdrive T11+
	gc.floor_index = 9; gc.overdrive_mode = false; gc._setup_floor()
	gc.boss.boss_shield = 0; gc.boss.hp = 10; gc.board_state.clear_all()
	for x in range(1, 8): gc.board_state.set_cell(x, 0, CellData.normal())
	gc.begin_turn(_rect(1, 1)); gc.place_piece(0, 0, 0)
	_eq(gc.phase, GameController.Phase.VICTORY, "T10 clear reaches VICTORY")
	_ok(gc.enter_overdrive(), "enter_overdrive starts T11+ Draft")
	_ok(gc.overdrive_mode and gc.phase == GameController.Phase.RELIC_DRAFT, "overdrive_mode active")


func _test_save_v3_round_trip_and_endless_isolation() -> void:
	var sm := _sm()
	var ec := EndlessController.new(sm); ec.start_new_run(5); ec.score = 2100; ec._save()
	var gc := GameController.new(sm); gc.start_new_run(404)
	gc.consumables.add_consumable("hourglass"); gc.boss.poison_stacks = 3; gc._save()
	var r1 := GameController.new(sm)
	_ok(r1.try_resume_run() and r1.consumables.get_slot_item(0) == "hourglass" and r1.boss.poison_stacks == 3, "Save v3 preserves consumables & poison")
	var ec2 := EndlessController.new(sm)
	_ok(ec2.try_resume_run() and ec2.score == 2100, "Endless v2 save remains completely untouched")


func _test_boss_slam_damage_curve() -> void:
	_eq(BossDatabase.FLOOR_SLAM[0], 25, "Floor 1 slam damage is 25")
	_eq(BossDatabase.FLOOR_SLAM[9], 44, "Floor 10 slam damage is 44")
	var run := RunDirector.generate_run(42)
	_eq(int(run["tower_plan"][0]["slam_override"]), 25, "RunDirector T1 slam_override is 25")
	_eq(int(run["tower_plan"][9]["slam_override"]), 44, "RunDirector T10 slam_override is 44")
	var rng := RandomNumberGenerator.new(); rng.seed = 42
	var od11 := RunDirector.generate_overdrive_floor(10, rng, "")
	_eq(int(od11["slam_override"]), 46, "Overdrive T11 slam_override is 46")
	var od20 := RunDirector.generate_overdrive_floor(19, rng, "")
	_eq(int(od20["slam_override"]), 60, "Overdrive T20 slam_override caps at 60")


func _cleanup() -> void:
	for p in [TMP_BOSS, TMP_ENDLESS, TMP_SETTINGS, TMP_STATS]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
