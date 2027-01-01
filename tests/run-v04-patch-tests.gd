extends SceneTree

## Headless test suite for Block Slash v0.4.0 pre-commit balance & limited Undo Cut patch.

const TMP_BOSS := "user://test_v04p_boss.json"; const TMP_ENDLESS := "user://test_v04p_endless.json"
const TMP_SETTINGS := "user://test_v04p_settings.json"; const TMP_STATS := "user://test_v04p_stats.json"
var _passed: int = 0; var _failed: int = 0
func _init() -> void: _run_all.call_deferred()
func _run_all() -> void:
	_test_boss_undo_charges_and_refill(); _test_endless_undo_charges_and_deferred_bad_cut()
	_test_boss_deferred_bad_cut_and_escapes(); _test_undo_autosave_round_trip()
	_test_glacial_blade_conflict_resolution(); _test_golden_seal_anti_stunlock()
	_test_lv3_relic_caps(); _test_steel_edge_and_obsidian_tile()
	_test_plague_maw_and_spore_hydra_scaling(); _test_phase_cube_edge_cases_and_venom_timing()
	_cleanup()
	print("v0.4.0 patch tests finished: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _ok(c: bool, msg: String) -> void:
	if c: _passed += 1
	else: _failed += 1; printerr("FAIL: " + msg)
func _eq(a: Variant, b: Variant, msg: String) -> void:
	if a == b: _passed += 1
	else: _failed += 1; printerr("FAIL: %s (expected=%s, actual=%s)" % [msg, str(b), str(a)])
func _sm() -> SaveManager: return SaveManager.new(TMP_BOSS, TMP_SETTINGS, TMP_ENDLESS, TMP_STATS)
func _rect(w: int, h: int, t: int = CellData.Type.NORMAL) -> BlockPiece:
	var raw: Array[Dictionary] = []
	for y in range(h):
		for x in range(w): raw.append({"x": x, "y": y, "data": CellData.create(t)})
	return BlockPiece.from_cells(raw)
func _checkerboard(bs: BoardState) -> void:
	bs.clear_all()
	for y in range(8):
		for x in range(8):
			if (x + y) % 2 == 0: bs.set_cell(x, y, CellData.normal())
func _fill_full(bs: BoardState) -> void:
	bs.clear_all()
	for y in range(8):
		for x in range(8): bs.set_cell(x, y, CellData.normal())


func _test_boss_undo_charges_and_refill() -> void:
	var gc := GameController.new(_sm()); gc.start_new_run(501)
	_eq(gc.undo_charges, 3, "Boss starts with 3 undo charges")
	gc.board_state.clear_all(); gc.begin_turn(_rect(2, 2))
	gc.apply_cut(_rect(1, 2), _rect(1, 2), {"was_uncut": false})
	_ok(gc.can_undo_cut() and gc.undo_cut(), "undo_cut succeeds in SLASHED")
	_eq(gc.undo_charges, 2, "undo_charges decremented to 2")
	_eq(gc.phase, GameController.Phase.READY, "undo restores READY")
	gc.apply_cut(_rect(1, 2), _rect(1, 2), {"was_uncut": false}); gc.place_piece(1, 0, 0)
	_ok(not gc.can_undo_cut() and not gc.undo_cut(), "undo blocked after Piece 1 placed")
	# Refill on Chapter Boss T3 (floor_index == 2)
	gc.undo_charges = 0; gc.floor_index = 2; gc.boss.boss_shield = 0; gc.boss.hp = 10
	gc.board_state.clear_all()
	for x in range(1, 8): gc.board_state.set_cell(x, 0, CellData.normal())
	gc.begin_turn(_rect(1, 1)); gc.place_piece(0, 0, 0)
	_eq(gc.undo_charges, 3, "T3 clear refills undo_charges to 3")
	# Refill on Overdrive T11+
	gc.undo_charges = 1; gc.phase = GameController.Phase.VICTORY; gc.overdrive_mode = false
	_ok(gc.enter_overdrive(), "enter_overdrive succeeds")
	_eq(gc.undo_charges, 3, "Overdrive refills undo_charges to 3")


func _test_endless_undo_charges_and_deferred_bad_cut() -> void:
	var ec := EndlessController.new(_sm()); ec.start_new_run(502)
	_eq(ec.undo_charges, 3, "Endless starts with 3 undo charges")
	_checkerboard(ec.board_state); ec.phase = EndlessController.Phase.READY
	for i in range(3):
		ec.apply_cut(_rect(2, 2), _rect(2, 2), {"was_uncut": false})
		_ok(ec.bad_cut_pending and ec.phase == EndlessController.Phase.SLASHED, "Endless defers bad_cut when undo left")
		_ok(ec.undo_cut(), "Endless undo succeeds #%d" % (i + 1))
	_eq(ec.undo_charges, 0, "Endless undo reaches 0")
	# Turn advance must NOT refill Endless undo
	ec.board_state.clear_all(); ec.begin_turn(_rect(1, 1)); ec.place_piece(0, 0, 0)
	_eq(ec.undo_charges, 0, "Endless undo does NOT refill across turns")
	_checkerboard(ec.board_state); ec.phase = EndlessController.Phase.READY
	ec.apply_cut(_rect(2, 2), _rect(2, 2), {"was_uncut": false})
	_eq(ec.phase, EndlessController.Phase.GAME_OVER, "Endless triggers GAME_OVER when undo=0 on bad_cut")
	# Forfeit while undo > 0
	var ec2 := EndlessController.new(_sm()); ec2.start_new_run(503)
	_checkerboard(ec2.board_state); ec2.phase = EndlessController.Phase.READY
	ec2.apply_cut(_rect(2, 2), _rect(2, 2), {"was_uncut": false})
	_ok(ec2.forfeit_bad_cut(), "Endless forfeit_bad_cut triggers GAME_OVER")
	_eq(ec2.phase, EndlessController.Phase.GAME_OVER, "Endless phase is GAME_OVER after forfeit")


func _test_boss_deferred_bad_cut_and_escapes() -> void:
	var gc := GameController.new(_sm()); gc.start_new_run(504)
	_checkerboard(gc.board_state); gc.phase = GameController.Phase.READY; gc.player_hp = 100
	gc.apply_cut(_rect(2, 2), _rect(2, 2), {"was_uncut": false})
	_ok(gc.bad_cut_pending and gc.phase == GameController.Phase.SLASHED, "Boss defers bad_cut with undo")
	_eq(gc.player_hp, 100, "No slam HP loss while bad_cut deferred")
	# No undo, but sacrifice_shard still saves from immediate slam
	gc.undo_charges = 0; gc.relic_manager.add_relic("sacrifice_shard")
	gc.phase = GameController.Phase.READY
	gc.apply_cut(_rect(2, 2), _rect(2, 2), {"was_uncut": false})
	_ok(gc.bad_cut_pending and gc.phase == GameController.Phase.SLASHED, "sacrifice_shard defers bad_cut")
	# Forfeit triggers slam
	var slammed := {"hit": false}
	gc.boss_slammed.connect(func(_d: int, _o: Vector2i, r: String) -> void: slammed["hit"] = (r == "bad_cut"))
	_ok(gc.forfeit_bad_cut() and bool(slammed["hit"]), "forfeit_bad_cut triggers Boss Slam")


func _test_undo_autosave_round_trip() -> void:
	var sm := _sm()
	var gc := GameController.new(sm); gc.start_new_run(505)
	gc.undo_charges = 1; _checkerboard(gc.board_state); gc.phase = GameController.Phase.READY
	gc.apply_cut(_rect(2, 2), _rect(2, 2), {"was_uncut": false})
	var r_gc := GameController.new(sm)
	_ok(r_gc.try_resume_run() and r_gc.undo_charges == 1 and r_gc.bad_cut_pending, "Boss save v3 preserves undo_charges & bad_cut_pending")
	var ec := EndlessController.new(sm); ec.start_new_run(506)
	ec.undo_charges = 2; _checkerboard(ec.board_state); ec.phase = EndlessController.Phase.READY
	ec.apply_cut(_rect(2, 2), _rect(2, 2), {"was_uncut": false})
	var r_ec := EndlessController.new(sm)
	_ok(r_ec.try_resume_run() and r_ec.undo_charges == 2 and r_ec.bad_cut_pending, "Endless save v2 preserves undo_charges & bad_cut_pending")


func _test_glacial_blade_conflict_resolution() -> void:
	var rm := RelicManager.new(); rm.add_relic("glacial_blade")
	var rng := RandomNumberGenerator.new(); rng.seed = 9
	_eq(RelicEffectsV04b.resolve_glacial_lock(rm, CutConstraints.AxisLock.NONE, true, rng), CutConstraints.AxisLock.NONE, "glacial_blade yields to forbid_straight")
	_eq(RelicEffectsV04b.resolve_glacial_lock(rm, CutConstraints.AxisLock.HORIZONTAL, false, rng), CutConstraints.AxisLock.HORIZONTAL, "glacial_blade aligns to HORIZONTAL")
	_eq(RelicEffectsV04b.resolve_glacial_lock(rm, CutConstraints.AxisLock.VERTICAL, false, rng), CutConstraints.AxisLock.VERTICAL, "glacial_blade aligns to VERTICAL")
	var picked := RelicEffectsV04b.resolve_glacial_lock(rm, CutConstraints.AxisLock.NONE, false, rng)
	_ok(picked in [CutConstraints.AxisLock.HORIZONTAL, CutConstraints.AxisLock.VERTICAL], "glacial_blade picks 1 axis when unlocked")


func _test_golden_seal_anti_stunlock() -> void:
	var gc := GameController.new(_sm()); gc.start_new_run(507)
	gc.relic_manager.add_relic("golden_seal"); gc.relic_manager.add_relic("golden_seal"); gc.relic_manager.add_relic("golden_seal")
	gc.boss.attack_interval = 3; gc.boss.turns_left = 3; gc.player_shield = 0
	RelicEffectsV04b.apply_clear_effects(gc.relic_manager, gc, [], 1, 100, {"was_uncut": true})
	_eq(gc.boss.turns_left, 4, "golden_seal Lv.3 only delays +1 per cycle")
	var sh1: int = gc.player_shield
	_ok(sh1 > 10, "golden_seal Lv.3 scales Shield (%d)" % sh1)
	RelicEffectsV04b.apply_clear_effects(gc.relic_manager, gc, [], 1, 100, {"was_uncut": true})
	_eq(gc.boss.turns_left, 4, "golden_seal cannot delay twice in same cycle")
	_ok(gc.player_shield > sh1, "golden_seal still grants Shield on 2nd uncut")
	_eq(gc.boss.delay_turn(10), 1, "delay_turn caps at attack_interval + 2")
	_eq(gc.boss.turns_left, 5, "Boss turns_left capped at 5")


func _test_lv3_relic_caps() -> void:
	var rm := RelicManager.new()
	for _i in range(3): rm.add_relic("slam_resist"); rm.add_relic("permafrost_aegis")
	_eq(int(rm.modify_slam_penalty(100, 4)["dmg"]), 20, "slam_resist Lv.3 reduces 80% DMG")
	_eq(RelicEffectsV04b.get_carry_shield(rm, 40), 40, "permafrost_aegis Lv.3 keeps 100% shield")


func _test_steel_edge_and_obsidian_tile() -> void:
	var gc := GameController.new(_sm()); gc.start_new_run(508)
	gc.boss.setup(BossDatabase.get_boss_config("stone_golem"))
	gc.relic_manager.add_relic("steel_edge"); gc.board_state.clear_all()
	var rolled := RunSpawner.pick_piece_with_constraints(gc.board_state, gc.boss, gc.relic_manager, gc.rng, true, CutConstraints.AxisLock.NONE)
	_eq((rolled["constraints"] as CutConstraints).steel_cells.size(), 1, "steel_edge injects 1 cuttable steel cell")
	var mods := {"flat_bonus": 0, "extra_mult": 1.0}
	RelicEffectsV04b.apply_damage_mods(gc.relic_manager, mods, [], 1, {}, false, 1)
	_ok(is_equal_approx(float(mods["extra_mult"]), 1.25), "steel_edge Lv.1 gives +25% DMG per steel cell")
	var tg := TerrainGrid.new(); tg.setup_for_floor("obsidian_spire", "STANDARD", gc.board_state, gc.rng)
	var obs_cnt: int = 0
	for t in tg.tiles:
		if t == TerrainGrid.Tile.OBSIDIAN_TILE: obs_cnt += 1
	_eq(obs_cnt, 2, "obsidian_spire stamps 2 OBSIDIAN_TILEs")


func _test_plague_maw_and_spore_hydra_scaling() -> void:
	var b_pm := BossController.new(BossDatabase.get_boss_config("plague_maw")); b_pm.max_hp = 2000; b_pm.hp = 1000
	_eq(BossMechanicsHelper.on_turn_end_no_clear(b_pm, 4), 100, "Plague Maw heals 5% of 2000 = 100")
	var b_sh := BossController.new(BossDatabase.get_boss_config("spore_hydra")); var bs := BoardState.new(); var rng := RandomNumberGenerator.new(); rng.seed = 3
	_eq(BossMechanicsHelper.on_turn_end_damage_check(b_sh, bs, 110, rng, 4).size(), 1, "Spore Hydra retaliates below 60+15*4=120")
	_eq(BossMechanicsHelper.on_turn_end_damage_check(b_sh, bs, 120, rng, 4).size(), 0, "Spore Hydra skips at >=120")


func _test_phase_cube_edge_cases_and_venom_timing() -> void:
	var gc := GameController.new(_sm()); gc.start_new_run(509)
	gc.consumables.add_consumable("phase_cube")
	gc.phase = GameController.Phase.PIECE_1_PLACED
	var r1 := gc.use_consumable(0)
	_ok(not bool(r1["used"]) and gc.consumables.has_item("phase_cube"), "phase_cube blocked & kept after Piece 1")
	gc.phase = GameController.Phase.READY; _fill_full(gc.board_state)
	var r2 := gc.use_consumable(0)
	_ok(not bool(r2["used"]) and gc.consumables.has_item("phase_cube"), "phase_cube not consumed on full board")
	# corrosive_venom ticks at end of EVERY player turn
	gc.relic_manager.add_relic("corrosive_venom"); gc.boss.boss_shield = 0; gc.boss.hp = 500; gc.boss.poison_stacks = 2
	gc.boss.turns_left = 3; gc.board_state.clear_all(); gc.begin_turn(_rect(1, 1))
	_eq(gc.boss.hp, 500, "corrosive_venom does NOT tick on begin_turn")
	gc.place_piece(0, 0, 0)
	_eq(gc.boss.hp, 476, "corrosive_venom ticks 2*12=24 at end of player turn")


func _cleanup() -> void:
	for p in [TMP_BOSS, TMP_ENDLESS, TMP_SETTINGS, TMP_STATS]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
